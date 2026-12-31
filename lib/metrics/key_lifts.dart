/// Key Lifts comparison over 3, 6, and 12 months (Plan 13 A6, roadmap P4-M6).
///
/// Pure Dart, no Flutter and no services (`test/metrics/metrics_test.dart`
/// enforces the import boundary). Reuses the shared load/rep/e1RM rules from
/// `lib/metrics/metrics.dart`, the coach's main-lift selection from
/// `lib/coach/deload_week.dart`, and DST-safe calendar arithmetic from
/// `lib/utils/app_date.dart`.
///
/// Design invariants:
/// - Two 21-day inclusive calendar windows (`[end - 20d .. end]`): "now" ends
///   today; "then" ends 3, 6, or 12 calendar months ago.
/// - Excludes warm-ups (`isWarmup`) and sessions falling in deload weeks.
/// - Shows a change delta ONLY when BOTH windows have at least 2 qualifying
///   sessions and logging style remained consistent across the period.
/// - Measures each lift strictly in its own terms; NEVER averages across lifts
///   and NEVER ranks lifts.
library;

import 'dart:math' as math;

import '../coach/body_load.dart' show BodyLoad;
import '../coach/coach_models.dart' show DeloadWindow;
import '../coach/deload_week.dart' show DeloadWeekPlanner;
import '../coach/today_plan.dart' show TrainedSession, todayWindowDays;
import '../models/exercise.dart' show LoadType;
import '../utils/app_date.dart' show addDays, epochDay, startOfDay;
import 'metrics.dart';

/// Period options shown on the Key Lifts card.
enum KeyLiftPeriod {
  threeMonths(3),
  sixMonths(6),
  twelveMonths(12);

  const KeyLiftPeriod(this.months);

  final int months;
}

/// Inclusive calendar length of each comparison window (`[end - 20d .. end]`).
const int keyLiftWindowDays = 21;

/// Minimum qualifying non-deload sessions required in EACH window before a
/// change delta is produced.
const int keyLiftMinSessions = 2;

/// Maximum number of lifts shown on the Key Lifts card.
const int maxKeyLifts = 6;

const double _weightEpsilonKg = 0.005;

/// Adds [months] calendar months to [date]'s calendar day, clamping the day
/// to the target month's length (e.g. 31 Aug − 6 months = 28 Feb, or 29 Feb
/// in a leap year). Returns local midnight so DST never shifts the calendar
/// day.
DateTime addCalendarMonths(DateTime date, int months) {
  final totalMonths = date.year * 12 + (date.month - 1) + months;
  final year = totalMonths ~/ 12;
  final month = (totalMonths % 12) + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  final day = date.day <= lastDay ? date.day : lastDay;
  return DateTime(year, month, day);
}

/// Earliest local midnight needed to compute all three periods (3, 6, and
/// 12 months): the start of the 12-month "then" 21-day window.
DateTime keyLiftsQuerySince(DateTime now) {
  final today = startOfDay(now);
  final twelveMonthsAgo = addCalendarMonths(
    today,
    -KeyLiftPeriod.twelveMonths.months,
  );
  return addDays(twelveMonthsAgo, -(keyLiftWindowDays - 1));
}

/// Whether [date]'s calendar day falls inside any of [deloadWeeks]
/// (`[start, end)`, DST-safe).
bool isInDeloadWindow(DateTime date, List<DeloadWindow> deloadWeeks) {
  if (deloadWeeks.isEmpty) return false;
  final day = epochDay(date);
  for (final week in deloadWeeks) {
    if (day >= epochDay(week.start) && day < epochDay(week.end)) {
      return true;
    }
  }
  return false;
}

/// One logged set fed into [computeKeyLifts]. Warm-ups are filtered out by the
/// engine via [isWorkingSet].
class KeyLiftSet {
  const KeyLiftSet({
    required this.weightKg,
    required this.reps,
    this.isWarmup = false,
  });

  final double? weightKg;
  final int? reps;
  final bool isWarmup;
}

/// One completed workout's sets for a single exercise.
class KeyLiftSession {
  const KeyLiftSession({
    required this.workoutId,
    required this.date,
    required this.sets,
    this.loadType,
  });

  final int workoutId;
  final DateTime date;
  final List<KeyLiftSet> sets;

  /// Optional per-session load type override. When null, the exercise's
  /// current [KeyLiftExercise.loadType] applies. Differing load types across
  /// sessions inside a period yield [KeyLiftStatus.loggingChanged].
  final LoadType? loadType;
}

/// Exercise metadata needed by [computeKeyLifts].
class KeyLiftExercise {
  const KeyLiftExercise({
    required this.id,
    required this.name,
    this.loadType = LoadType.external,
    this.repsBothSides = false,
    this.isWeightBased = true,
    this.isRepsBased = true,
    this.isTimeBased = false,
    this.isArchived = false,
  });

  final int id;
  final String name;
  final LoadType loadType;
  final bool repsBothSides;
  final bool isWeightBased;
  final bool isRepsBased;
  final bool isTimeBased;
  final bool isArchived;

  /// Matches `CoachService.supports` for default main-lift selection.
  bool get coachSupported =>
      !isArchived && isWeightBased && isRepsBased && !isTimeBased;

  bool get repsSupported => !isArchived && isRepsBased && !isTimeBased;
}

/// Period availability and exact 21-day window boundaries (Plan 13 V4).
class KeyLiftPeriodAvailability {
  const KeyLiftPeriodAvailability({
    required this.period,
    required this.available,
    required this.opensOn,
    required this.thenStart,
    required this.thenEnd,
    required this.nowStart,
    required this.nowEnd,
  });

  final KeyLiftPeriod period;

  /// False when `firstWorkoutDate + period` is still in the future (or when
  /// the lifter has no completed workouts yet).
  final bool available;

  /// Calendar date on which [period] unlocks (`firstWorkoutDate + period`),
  /// or null if no completed workout exists yet.
  final DateTime? opensOn;

  /// Inclusive calendar start and end of the "then" 21-day window.
  final DateTime thenStart;
  final DateTime thenEnd;

  /// Inclusive calendar start and end of the "now" 21-day window.
  final DateTime nowStart;
  final DateTime nowEnd;
}

/// Outcome of comparing a lift across a period's two 21-day windows.
enum KeyLiftStatus {
  /// Both windows have at least [keyLiftMinSessions] qualifying sessions and
  /// logging stayed consistent: [KeyLiftComparison.delta] is populated.
  compared,

  /// "Now" qualifies (>= 2 sessions), "then" does not (< 2 sessions).
  notEnoughThen,

  /// "Then" qualifies (>= 2 sessions), "now" does not (< 2 sessions).
  notEnoughNow,

  /// Neither window has at least 2 qualifying sessions.
  notEnoughBoth,

  /// The lift's load type or logging style shifted inside the period, so a
  /// numeric delta would mislead.
  loggingChanged,
}

/// How one lift is measured — always in its own terms.
enum KeyLiftMeasure {
  /// External lift with best sets <= 12 effective reps: e1RM and best weight.
  e1rmAndWeight,

  /// External lift with best set > 12 effective reps: best set only, no e1RM.
  bestSetOnly,

  /// Bodyweight lift: added load (0 = BW) and most reps.
  bodyweight,

  /// Assisted lift: least assistance (less assistance is UP).
  assisted,

  /// Unweighted / reps-only lift: most reps.
  repsOnly,
}

/// Best qualifying session in a 21-day window.
class KeyLiftWindowBest {
  const KeyLiftWindowBest({
    required this.date,
    required this.workoutId,
    required this.weightKg,
    required this.reps,
    required this.mostReps,
    this.e1rmKg,
  });

  final DateTime date;
  final int workoutId;

  /// Best set's weight in kg:
  /// - external: logged weight (null when [KeyLiftMeasure.repsOnly])
  /// - bodyweight: added load (`0` when unweighted or placeholder < 1 kg)
  /// - assisted: least assistance in kg (>= 0)
  final double? weightKg;

  /// Effective reps (per side when `repsBothSides`) of the best set.
  final int reps;

  /// Maximum effective reps (per side when `repsBothSides`) across all working
  /// sets in that session.
  final int mostReps;

  /// Best Epley e1RM (kg) for the session when external and best set <= 12
  /// effective reps; null above 12 reps and for bodyweight/assisted/reps-only.
  final double? e1rmKg;
}

/// Semantic direction of a [KeyLiftDelta]: [up] is always improvement.
enum KeyLiftDirection { up, down, flat }

/// Change between the "then" and "now" windows in the lift's own terms.
class KeyLiftDelta {
  const KeyLiftDelta({
    required this.direction,
    this.e1rmDeltaKg,
    this.e1rmPercent,
    this.weightDeltaKg,
    this.repsDelta,
  });

  final KeyLiftDirection direction;

  /// For [KeyLiftMeasure.e1rmAndWeight]: `now.e1rmKg - then.e1rmKg`.
  final double? e1rmDeltaKg;

  /// Fractional e1RM change `(now - then) / then` (e.g. `0.05` = +5%).
  final double? e1rmPercent;

  /// Signed kg difference `now.weightKg - then.weightKg`.
  /// For [KeyLiftMeasure.assisted], negative values mean LESS assistance
  /// ([KeyLiftDirection.up]).
  final double? weightDeltaKg;

  /// Signed effective rep difference (`now - then`, per side when both-sides).
  final int? repsDelta;
}

/// One point on a lift's period sparkline. Higher [value] always represents
/// stronger performance (e.g. negated assistance for assisted lifts).
class KeyLiftSparkPoint {
  const KeyLiftSparkPoint({
    required this.day,
    required this.date,
    required this.value,
  });

  final int day;
  final DateTime date;
  final double value;
}

/// Full comparison for one lift in one period.
class KeyLiftComparison {
  const KeyLiftComparison({
    required this.exercise,
    required this.period,
    required this.status,
    required this.measure,
    required this.thenSessions,
    required this.nowSessions,
    this.thenBest,
    this.nowBest,
    this.delta,
    this.sparkline = const [],
  });

  final KeyLiftExercise exercise;
  final KeyLiftPeriod period;
  final KeyLiftStatus status;
  final KeyLiftMeasure measure;
  final int thenSessions;
  final int nowSessions;
  final KeyLiftWindowBest? thenBest;
  final KeyLiftWindowBest? nowBest;
  final KeyLiftDelta? delta;
  final List<KeyLiftSparkPoint> sparkline;
}

/// Full Key Lifts output across all three periods (3, 6, 12 months).
class KeyLiftsReport {
  const KeyLiftsReport({
    required this.now,
    required this.firstWorkoutDate,
    required this.isPinned,
    required this.selectedExerciseIds,
    required this.availabilities,
    required this.byPeriod,
  });

  final DateTime now;
  final DateTime? firstWorkoutDate;
  final bool isPinned;
  final List<int> selectedExerciseIds;
  final Map<KeyLiftPeriod, KeyLiftPeriodAvailability> availabilities;
  final Map<KeyLiftPeriod, List<KeyLiftComparison>> byPeriod;

  KeyLiftPeriodAvailability availabilityOf(KeyLiftPeriod period) =>
      availabilities[period]!;

  List<KeyLiftComparison> comparisonsFor(KeyLiftPeriod period) =>
      byPeriod[period] ?? const [];

  /// Shortest period that is unlocked (3 -> 6 -> 12 months), or null if none.
  KeyLiftPeriod? get defaultPeriod {
    for (final period in KeyLiftPeriod.values) {
      if (availabilityOf(period).available) return period;
    }
    return null;
  }

  bool get isEmpty => selectedExerciseIds.isEmpty;
}

/// Computes the availability and exact 21-day calendar windows for [period]
/// as of [now].
KeyLiftPeriodAvailability keyLiftPeriodAvailability(
  KeyLiftPeriod period, {
  required DateTime? firstWorkoutDate,
  required DateTime now,
}) {
  final nowEnd = startOfDay(now);
  final nowStart = addDays(nowEnd, -(keyLiftWindowDays - 1));
  final thenEnd = addCalendarMonths(nowEnd, -period.months);
  final thenStart = addDays(thenEnd, -(keyLiftWindowDays - 1));
  if (firstWorkoutDate == null) {
    return KeyLiftPeriodAvailability(
      period: period,
      available: false,
      opensOn: null,
      thenStart: thenStart,
      thenEnd: thenEnd,
      nowStart: nowStart,
      nowEnd: nowEnd,
    );
  }
  final firstDay = startOfDay(firstWorkoutDate);
  final opensOn = addCalendarMonths(firstDay, period.months);
  return KeyLiftPeriodAvailability(
    period: period,
    available: epochDay(nowEnd) >= epochDay(opensOn),
    opensOn: opensOn,
    thenStart: thenStart,
    thenEnd: thenEnd,
    nowStart: nowStart,
    nowEnd: nowEnd,
  );
}

/// Selects up to [maxKeyLifts] lift ids in display order (NEVER ranked by gain
/// or performance):
/// - If [pinnedIds] has any ids present in [exercises], uses those in pinned
///   order (up to [maxKeyLifts]).
/// - Otherwise uses the coach's main lifts ([DeloadWeekPlanner.mainLifts])
///   over the last [todayWindowDays] (56) days; if nothing was trained in the
///   last 56 days, falls back to all sessions in [sessionsByExercise].
({List<int> ids, bool isPinned}) selectKeyLiftIds({
  required Map<int, KeyLiftExercise> exercises,
  required Map<int, List<KeyLiftSession>> sessionsByExercise,
  required DateTime now,
  List<int> pinnedIds = const [],
}) {
  final pinned = <int>[];
  final seen = <int>{};
  for (final id in pinnedIds) {
    if (seen.add(id) && exercises.containsKey(id)) {
      pinned.add(id);
      if (pinned.length == maxKeyLifts) break;
    }
  }
  if (pinned.isNotEmpty) {
    return (ids: pinned, isPinned: true);
  }

  final todayDay = epochDay(now);
  final recentCutoffDay = todayDay - todayWindowDays;
  List<TrainedSession> buildTrained({required bool recentOnly}) {
    final byWorkout = <int, ({DateTime date, Map<int, int> sets})>{};
    for (final entry in sessionsByExercise.entries) {
      final exerciseId = entry.key;
      for (final session in entry.value) {
        final day = epochDay(session.date);
        if (day > todayDay) continue;
        if (recentOnly && day < recentCutoffDay) continue;
        final workingCount = session.sets
            .where((s) => isWorkingSet(s.isWarmup))
            .length;
        if (workingCount == 0) continue;
        final bucket = byWorkout.putIfAbsent(
          session.workoutId,
          () => (date: session.date, sets: <int, int>{}),
        );
        bucket.sets[exerciseId] = (bucket.sets[exerciseId] ?? 0) + workingCount;
      }
    }
    final list = [
      for (final entry in byWorkout.entries)
        TrainedSession(
          date: entry.value.date,
          name: null,
          workingSets: entry.value.sets,
          workoutId: entry.key,
        ),
    ]..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  const planner = DeloadWeekPlanner();
  bool coachSupported(int id) => exercises[id]?.coachSupported ?? false;
  bool repsSupported(int id) => exercises[id]?.repsSupported ?? false;

  final recentSessions = buildTrained(recentOnly: true);
  var selected = planner.mainLifts(recentSessions, coachSupported);
  if (selected.isEmpty) {
    selected = planner.mainLifts(recentSessions, repsSupported);
  }
  if (selected.isEmpty) {
    final allSessions = buildTrained(recentOnly: false);
    selected = planner.mainLifts(allSessions, coachSupported);
    if (selected.isEmpty) {
      selected = planner.mainLifts(allSessions, repsSupported);
    }
  }
  return (ids: selected.take(maxKeyLifts).toList(), isPinned: false);
}

/// Computes the complete [KeyLiftsReport] across 3, 6, and 12 months.
KeyLiftsReport computeKeyLifts({
  required Map<int, KeyLiftExercise> exercises,
  required Map<int, List<KeyLiftSession>> sessionsByExercise,
  required DateTime? firstWorkoutDate,
  required DateTime now,
  List<DeloadWindow> deloadWeeks = const [],
  List<int> pinnedIds = const [],
}) {
  final selection = selectKeyLiftIds(
    exercises: exercises,
    sessionsByExercise: sessionsByExercise,
    now: now,
    pinnedIds: pinnedIds,
  );
  final availabilities = <KeyLiftPeriod, KeyLiftPeriodAvailability>{
    for (final period in KeyLiftPeriod.values)
      period: keyLiftPeriodAvailability(
        period,
        firstWorkoutDate: firstWorkoutDate,
        now: now,
      ),
  };
  final byPeriod = <KeyLiftPeriod, List<KeyLiftComparison>>{
    for (final period in KeyLiftPeriod.values)
      period: [
        for (final id in selection.ids)
          compareKeyLift(
            exercise: exercises[id]!,
            sessions: sessionsByExercise[id] ?? const [],
            period: period,
            availability: availabilities[period]!,
            deloadWeeks: deloadWeeks,
          ),
      ],
  };

  return KeyLiftsReport(
    now: now,
    firstWorkoutDate: firstWorkoutDate,
    isPinned: selection.isPinned,
    selectedExerciseIds: selection.ids,
    availabilities: availabilities,
    byPeriod: byPeriod,
  );
}

/// Compares a single [exercise] across [period]'s "then" and "now" 21-day
/// windows.
KeyLiftComparison compareKeyLift({
  required KeyLiftExercise exercise,
  required List<KeyLiftSession> sessions,
  required KeyLiftPeriod period,
  required KeyLiftPeriodAvailability availability,
  List<DeloadWindow> deloadWeeks = const [],
}) {
  final thenStartDay = epochDay(availability.thenStart);
  final thenEndDay = epochDay(availability.thenEnd);
  final nowStartDay = epochDay(availability.nowStart);
  final nowEndDay = epochDay(availability.nowEnd);

  final periodEvaluated = <_EvaluatedSession>[];
  for (final session in sessions) {
    final day = epochDay(session.date);
    if (day < thenStartDay || day > nowEndDay) continue;
    if (isInDeloadWindow(session.date, deloadWeeks)) continue;
    final evaluated = _evaluateSession(session, exercise);
    if (evaluated != null) periodEvaluated.add(evaluated);
  }
  periodEvaluated.sort((a, b) {
    final byDay = a.day.compareTo(b.day);
    if (byDay != 0) return byDay;
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.workoutId.compareTo(b.workoutId);
  });

  final thenList = <_EvaluatedSession>[];
  final nowList = <_EvaluatedSession>[];
  for (final s in periodEvaluated) {
    if (s.day >= thenStartDay && s.day <= thenEndDay) {
      thenList.add(s);
    } else if (s.day >= nowStartDay && s.day <= nowEndDay) {
      nowList.add(s);
    }
  }

  final hasEnoughThen = thenList.length >= keyLiftMinSessions;
  final hasEnoughNow = nowList.length >= keyLiftMinSessions;

  final loggingChanged =
      hasEnoughThen &&
      hasEnoughNow &&
      _hasLoggingChanged(
        exercise: exercise,
        periodSessions: periodEvaluated,
        thenSessions: thenList,
        nowSessions: nowList,
      );

  final KeyLiftStatus status;
  if (!hasEnoughThen && !hasEnoughNow) {
    status = KeyLiftStatus.notEnoughBoth;
  } else if (!hasEnoughThen) {
    status = KeyLiftStatus.notEnoughThen;
  } else if (!hasEnoughNow) {
    status = KeyLiftStatus.notEnoughNow;
  } else if (loggingChanged) {
    status = KeyLiftStatus.loggingChanged;
  } else {
    status = KeyLiftStatus.compared;
  }

  final thenBestSession = thenList.isEmpty
      ? null
      : _pickBestSession(thenList, exercise.loadType);
  final nowBestSession = nowList.isEmpty
      ? null
      : _pickBestSession(nowList, exercise.loadType);

  final measure = _resolveMeasure(
    exercise: exercise,
    thenBest: thenBestSession,
    nowBest: nowBestSession,
    periodSessions: periodEvaluated,
  );

  final thenBest = thenBestSession?.toWindowBest(measure);
  final nowBest = nowBestSession?.toWindowBest(measure);

  final delta =
      status == KeyLiftStatus.compared && thenBest != null && nowBest != null
      ? _computeDelta(measure: measure, thenBest: thenBest, nowBest: nowBest)
      : null;

  final sparkline = status == KeyLiftStatus.loggingChanged
      ? const <KeyLiftSparkPoint>[]
      : _buildSparkline(periodEvaluated, measure);

  return KeyLiftComparison(
    exercise: exercise,
    period: period,
    status: status,
    measure: measure,
    thenSessions: thenList.length,
    nowSessions: nowList.length,
    thenBest: thenBest,
    nowBest: nowBest,
    delta: delta,
    sparkline: sparkline,
  );
}

enum _SessionStyle {
  externalWeighted,
  externalUnweighted,
  bodyweight,
  assisted,
}

class _EvaluatedSession {
  const _EvaluatedSession({
    required this.workoutId,
    required this.date,
    required this.day,
    required this.loadType,
    required this.style,
    required this.weightKg,
    required this.reps,
    required this.mostReps,
    required this.e1rmKg,
  });

  final int workoutId;
  final DateTime date;
  final int day;
  final LoadType loadType;
  final _SessionStyle style;
  final double? weightKg;
  final int reps;
  final int mostReps;
  final double? e1rmKg;

  KeyLiftWindowBest toWindowBest(KeyLiftMeasure measure) => KeyLiftWindowBest(
    date: date,
    workoutId: workoutId,
    weightKg: measure == KeyLiftMeasure.repsOnly ? null : weightKg,
    reps: reps,
    mostReps: mostReps,
    e1rmKg: measure == KeyLiftMeasure.e1rmAndWeight ? e1rmKg : null,
  );
}

_EvaluatedSession? _evaluateSession(
  KeyLiftSession session,
  KeyLiftExercise exercise,
) {
  final type = session.loadType ?? exercise.loadType;
  final bothSides = exercise.repsBothSides;
  final working = <({double? weightKg, int reps})>[];
  for (final set in session.sets) {
    if (!isWorkingSet(set.isWarmup)) continue;
    final rawReps = set.reps;
    if (rawReps == null || rawReps <= 0) continue;
    final effReps = repsPerSide(rawReps, bothSides: bothSides);
    if (effReps < 1) continue;
    working.add((weightKg: set.weightKg, reps: effReps));
  }
  if (working.isEmpty) return null;

  final day = epochDay(session.date);
  var mostReps = 0;
  for (final s in working) {
    if (s.reps > mostReps) mostReps = s.reps;
  }

  switch (type) {
    case LoadType.external:
      final weighted = [
        for (final s in working)
          if (s.weightKg != null && s.weightKg! >= BodyLoad.placeholderKg)
            (weightKg: s.weightKg!, reps: s.reps),
      ];
      if (weighted.isEmpty) {
        return _EvaluatedSession(
          workoutId: session.workoutId,
          date: session.date,
          day: day,
          loadType: type,
          style: _SessionStyle.externalUnweighted,
          weightKg: null,
          reps: mostReps,
          mostReps: mostReps,
          e1rmKg: null,
        );
      }
      var bestWeightSet = weighted.first;
      for (final s in weighted.skip(1)) {
        if (s.weightKg > bestWeightSet.weightKg ||
            (s.weightKg == bestWeightSet.weightKg &&
                s.reps > bestWeightSet.reps)) {
          bestWeightSet = s;
        }
      }
      // If the heaviest set itself is over 12 reps (per side), e1RM drifts
      // and is suppressed: best set only.
      double? bestE1rm;
      if (bestWeightSet.reps <= 12) {
        for (final s in weighted) {
          final est = estimateOneRepMax(s.weightKg, s.reps);
          if (est != null && (bestE1rm == null || est > bestE1rm)) {
            bestE1rm = est;
          }
        }
      }
      return _EvaluatedSession(
        workoutId: session.workoutId,
        date: session.date,
        day: day,
        loadType: type,
        style: _SessionStyle.externalWeighted,
        weightKg: bestWeightSet.weightKg,
        reps: bestWeightSet.reps,
        mostReps: mostReps,
        e1rmKg: bestE1rm,
      );

    case LoadType.bodyweight:
      double? bestAdded;
      var bestRepsAtAdded = 0;
      for (final s in working) {
        final added = s.weightKg == null
            ? 0.0
            : math.max(0.0, addedLoad(LoadType.bodyweight, s.weightKg!));
        if (bestAdded == null ||
            added > bestAdded ||
            (added == bestAdded && s.reps > bestRepsAtAdded)) {
          bestAdded = added;
          bestRepsAtAdded = s.reps;
        }
      }
      return _EvaluatedSession(
        workoutId: session.workoutId,
        date: session.date,
        day: day,
        loadType: type,
        style: _SessionStyle.bodyweight,
        weightKg: bestAdded ?? 0.0,
        reps: bestRepsAtAdded,
        mostReps: mostReps,
        e1rmKg: null,
      );

    case LoadType.assisted:
      double? leastAssist;
      var bestRepsAtAssist = 0;
      for (final s in working) {
        final w = s.weightKg;
        if (w == null || w < 0) continue;
        // Less assistance = higher recordWeight(LoadType.assisted, w).
        if (leastAssist == null ||
            recordWeight(LoadType.assisted, w) >
                recordWeight(LoadType.assisted, leastAssist) ||
            (w == leastAssist && s.reps > bestRepsAtAssist)) {
          leastAssist = w;
          bestRepsAtAssist = s.reps;
        }
      }
      if (leastAssist == null) return null;
      return _EvaluatedSession(
        workoutId: session.workoutId,
        date: session.date,
        day: day,
        loadType: type,
        style: _SessionStyle.assisted,
        weightKg: leastAssist,
        reps: bestRepsAtAssist,
        mostReps: mostReps,
        e1rmKg: null,
      );
  }
}

_EvaluatedSession _pickBestSession(
  List<_EvaluatedSession> sessions,
  LoadType loadType,
) {
  switch (loadType) {
    case LoadType.external:
      final weighted = [
        for (final s in sessions)
          if (s.style == _SessionStyle.externalWeighted) s,
      ];
      if (weighted.isEmpty) {
        return sessions.reduce((a, b) {
          if (b.mostReps != a.mostReps) {
            return b.mostReps > a.mostReps ? b : a;
          }
          return _laterOf(a, b);
        });
      }
      final withE1rm = [
        for (final s in weighted)
          if (s.e1rmKg != null) s,
      ];
      final over12 = [
        for (final s in weighted)
          if (s.e1rmKg == null) s,
      ];
      final bestOver12 = over12.isEmpty
          ? null
          : over12.reduce((a, b) {
              if (b.weightKg! != a.weightKg!) {
                return b.weightKg! > a.weightKg! ? b : a;
              }
              if (b.reps != a.reps) return b.reps > a.reps ? b : a;
              return _laterOf(a, b);
            });
      if (withE1rm.isEmpty) return bestOver12!;
      final bestE1rm = withE1rm.reduce((a, b) {
        if (b.e1rmKg! != a.e1rmKg!) return b.e1rmKg! > a.e1rmKg! ? b : a;
        if (b.weightKg! != a.weightKg!) {
          return b.weightKg! > a.weightKg! ? b : a;
        }
        if (b.reps != a.reps) return b.reps > a.reps ? b : a;
        return _laterOf(a, b);
      });
      if (bestOver12 != null && bestOver12.weightKg! >= bestE1rm.weightKg!) {
        return bestOver12;
      }
      return bestE1rm;

    case LoadType.bodyweight:
      return sessions.reduce((a, b) {
        final aw = a.weightKg ?? 0.0;
        final bw = b.weightKg ?? 0.0;
        if (bw != aw) return bw > aw ? b : a;
        if (b.reps != a.reps) return b.reps > a.reps ? b : a;
        if (b.mostReps != a.mostReps) return b.mostReps > a.mostReps ? b : a;
        return _laterOf(a, b);
      });

    case LoadType.assisted:
      return sessions.reduce((a, b) {
        final aScore = recordWeight(LoadType.assisted, a.weightKg!);
        final bScore = recordWeight(LoadType.assisted, b.weightKg!);
        if (bScore != aScore) return bScore > aScore ? b : a;
        if (b.reps != a.reps) return b.reps > a.reps ? b : a;
        return _laterOf(a, b);
      });
  }
}

_EvaluatedSession _laterOf(_EvaluatedSession a, _EvaluatedSession b) {
  final byDay = a.day.compareTo(b.day);
  if (byDay != 0) return byDay > 0 ? a : b;
  return b.workoutId >= a.workoutId ? b : a;
}

KeyLiftMeasure _resolveMeasure({
  required KeyLiftExercise exercise,
  required _EvaluatedSession? thenBest,
  required _EvaluatedSession? nowBest,
  required List<_EvaluatedSession> periodSessions,
}) {
  switch (exercise.loadType) {
    case LoadType.bodyweight:
      return KeyLiftMeasure.bodyweight;
    case LoadType.assisted:
      return KeyLiftMeasure.assisted;
    case LoadType.external:
      final samples = <_EvaluatedSession>[?thenBest, ?nowBest];
      final source = samples.isNotEmpty ? samples : periodSessions;
      if (source.isEmpty) {
        return exercise.isWeightBased
            ? KeyLiftMeasure.e1rmAndWeight
            : KeyLiftMeasure.repsOnly;
      }
      if (source.every((s) => s.style == _SessionStyle.externalUnweighted)) {
        return KeyLiftMeasure.repsOnly;
      }
      if (samples.isNotEmpty) {
        if (samples.any((s) => s.e1rmKg == null)) {
          return KeyLiftMeasure.bestSetOnly;
        }
        return KeyLiftMeasure.e1rmAndWeight;
      }
      return source.any((s) => s.e1rmKg != null)
          ? KeyLiftMeasure.e1rmAndWeight
          : KeyLiftMeasure.bestSetOnly;
  }
}

bool _hasLoggingChanged({
  required KeyLiftExercise exercise,
  required List<_EvaluatedSession> periodSessions,
  required List<_EvaluatedSession> thenSessions,
  required List<_EvaluatedSession> nowSessions,
}) {
  // 1. Explicit per-session loadType change within the period.
  final loadTypes = {for (final s in periodSessions) s.loadType};
  if (loadTypes.length > 1) return true;

  // 2. External weighted vs unweighted/placeholder style shift between windows.
  if (exercise.loadType == LoadType.external) {
    final thenWeighted = thenSessions.any(
      (s) => s.style == _SessionStyle.externalWeighted,
    );
    final nowWeighted = nowSessions.any(
      (s) => s.style == _SessionStyle.externalWeighted,
    );
    if (thenWeighted != nowWeighted) return true;
  }

  // 3. Abrupt two-block regime split across the period's chronological
  //    sessions (at least 2 sessions on each side), catching loadType edits
  //    and repsBothSides toggles whose historical sets share the single
  //    exercises.loadType column.
  if (periodSessions.length < 4) return false;
  for (var i = 2; i <= periodSessions.length - 2; i++) {
    final before = periodSessions.sublist(0, i);
    final after = periodSessions.sublist(i);
    final gapDays = after.first.day - before.last.day;
    final longGap = gapDays > 45;

    if (exercise.loadType == LoadType.external) {
      final beforeWeighted = before.every(
        (s) => s.style == _SessionStyle.externalWeighted,
      );
      final afterWeighted = after.every(
        (s) => s.style == _SessionStyle.externalWeighted,
      );
      final beforeUnweighted = before.every(
        (s) => s.style == _SessionStyle.externalUnweighted,
      );
      final afterUnweighted = after.every(
        (s) => s.style == _SessionStyle.externalUnweighted,
      );
      if ((beforeWeighted && afterUnweighted) ||
          (beforeUnweighted && afterWeighted)) {
        return true;
      }
      if (beforeWeighted && afterWeighted) {
        final bSpan = _span(before, (s) => s.weightKg!);
        final aSpan = _span(after, (s) => s.weightKg!);
        if (_externalWeightSplit(bSpan, aSpan, longGap: longGap)) return true;
        if (_repsBothSidesSplit(before, after, bSpan, aSpan)) return true;
      }
    } else if (exercise.loadType == LoadType.bodyweight) {
      final bSpan = _span(before, (s) => s.weightKg ?? 0.0);
      final aSpan = _span(after, (s) => s.weightKg ?? 0.0);
      // Abrupt drop from high external/assisted-sized weights (e.g. 80 kg or
      // 25 kg) down to added load (0–5 kg).
      final dropFloor = longGap ? 20.0 : 15.0;
      if (bSpan.lo >= dropFloor &&
          bSpan.lo - aSpan.hi >= dropFloor &&
          (aSpan.hi == 0 || bSpan.lo >= aSpan.hi * 1.8)) {
        return true;
      }
      // Abrupt jump from added load (0–10 kg) up to body-weight-sized numbers
      // (>= 35 kg), while allowing normal 0 -> 5/10/15/20 kg belt progression.
      if (aSpan.lo >= 35.0 &&
          aSpan.lo - bSpan.hi >= 30.0 &&
          (bSpan.hi == 0 || aSpan.lo >= bSpan.hi * 1.8)) {
        return true;
      }
      if (_repsBothSidesSplit(before, after, bSpan, aSpan)) return true;
    } else if (exercise.loadType == LoadType.assisted) {
      final bSpan = _span(before, (s) => s.weightKg!);
      final aSpan = _span(after, (s) => s.weightKg!);
      // Switched from external total load (e.g. 70 kg) into assistance (20 kg),
      // or jumped abruptly up by >= 25 kg.
      if (bSpan.lo - aSpan.hi >= 25.0 &&
          (aSpan.hi == 0 || bSpan.lo >= aSpan.hi * 1.8)) {
        return true;
      }
      if (aSpan.lo - bSpan.hi >= 25.0 &&
          (bSpan.hi == 0 || aSpan.lo >= bSpan.hi * 1.8)) {
        return true;
      }
      // Switched from unweighted bodyweight (0 kg) directly to >= 15 kg assist.
      if (bSpan.hi == 0 && aSpan.lo >= 15.0) return true;
      if (_repsBothSidesSplit(before, after, bSpan, aSpan)) return true;
    }
  }
  return false;
}

bool _externalWeightSplit(
  ({double lo, double hi}) before,
  ({double lo, double hi}) after, {
  required bool longGap,
}) {
  bool apart(double lowMax, double highMin) {
    final diff = highMin - lowMax;
    if (lowMax <= 0) return false;
    final ratio = highMin / lowMax;
    if (longGap) return ratio >= 2.2 && diff >= 20.0;
    return (ratio >= 1.5 && diff >= 10.0) || (ratio >= 1.8 && diff >= 5.0);
  }

  return apart(before.hi, after.lo) || apart(after.hi, before.lo);
}

bool _repsBothSidesSplit(
  List<_EvaluatedSession> before,
  List<_EvaluatedSession> after,
  ({double lo, double hi}) bWeight,
  ({double lo, double hi}) aWeight,
) {
  final minW = math.min(bWeight.lo, aWeight.lo);
  final maxW = math.max(bWeight.hi, aWeight.hi);
  final sameWeight =
      (minW == 0 && maxW == 0) || (minW > 0 && maxW <= minW * 1.15);
  if (!sameWeight) return false;
  final bReps = _span(before, (s) => s.reps.toDouble());
  final aReps = _span(after, (s) => s.reps.toDouble());
  return aReps.lo >= bReps.hi * 1.7 || bReps.lo >= aReps.hi * 1.7;
}

({double lo, double hi}) _span(
  List<_EvaluatedSession> sessions,
  double Function(_EvaluatedSession) value,
) {
  var lo = double.infinity;
  var hi = double.negativeInfinity;
  for (final s in sessions) {
    final v = value(s);
    if (v < lo) lo = v;
    if (v > hi) hi = v;
  }
  return (lo: lo, hi: hi);
}

KeyLiftDelta _computeDelta({
  required KeyLiftMeasure measure,
  required KeyLiftWindowBest thenBest,
  required KeyLiftWindowBest nowBest,
}) {
  switch (measure) {
    case KeyLiftMeasure.e1rmAndWeight:
      final e1rmDelta = nowBest.e1rmKg! - thenBest.e1rmKg!;
      final e1rmPct = thenBest.e1rmKg! > 0
          ? e1rmDelta / thenBest.e1rmKg!
          : null;
      final weightDelta = nowBest.weightKg! - thenBest.weightKg!;
      final repsDelta = nowBest.reps - thenBest.reps;
      final dir = e1rmDelta.abs() < _weightEpsilonKg
          ? KeyLiftDirection.flat
          : (e1rmDelta > 0 ? KeyLiftDirection.up : KeyLiftDirection.down);
      return KeyLiftDelta(
        direction: dir,
        e1rmDeltaKg: e1rmDelta,
        e1rmPercent: e1rmPct,
        weightDeltaKg: weightDelta,
        repsDelta: repsDelta,
      );

    case KeyLiftMeasure.bestSetOnly:
      final weightDelta = nowBest.weightKg! - thenBest.weightKg!;
      final repsDelta = nowBest.reps - thenBest.reps;
      final KeyLiftDirection dir;
      if (weightDelta.abs() >= _weightEpsilonKg) {
        dir = weightDelta > 0 ? KeyLiftDirection.up : KeyLiftDirection.down;
      } else if (repsDelta != 0) {
        dir = repsDelta > 0 ? KeyLiftDirection.up : KeyLiftDirection.down;
      } else {
        dir = KeyLiftDirection.flat;
      }
      return KeyLiftDelta(
        direction: dir,
        weightDeltaKg: weightDelta,
        repsDelta: repsDelta,
      );

    case KeyLiftMeasure.bodyweight:
      final thenAdded = thenBest.weightKg ?? 0.0;
      final nowAdded = nowBest.weightKg ?? 0.0;
      final weightDelta = nowAdded - thenAdded;
      final repsDelta = (thenAdded == 0 && nowAdded == 0)
          ? nowBest.mostReps - thenBest.mostReps
          : nowBest.reps - thenBest.reps;
      final KeyLiftDirection dir;
      if (weightDelta.abs() >= _weightEpsilonKg) {
        dir = weightDelta > 0 ? KeyLiftDirection.up : KeyLiftDirection.down;
      } else if (repsDelta != 0) {
        dir = repsDelta > 0 ? KeyLiftDirection.up : KeyLiftDirection.down;
      } else {
        dir = KeyLiftDirection.flat;
      }
      return KeyLiftDelta(
        direction: dir,
        weightDeltaKg: weightDelta,
        repsDelta: repsDelta,
      );

    case KeyLiftMeasure.assisted:
      final weightDelta = nowBest.weightKg! - thenBest.weightKg!;
      final repsDelta = nowBest.reps - thenBest.reps;
      final KeyLiftDirection dir;
      // Less assistance (negative weightDelta) is improvement (UP).
      if (weightDelta.abs() >= _weightEpsilonKg) {
        dir = weightDelta < 0 ? KeyLiftDirection.up : KeyLiftDirection.down;
      } else if (repsDelta != 0) {
        dir = repsDelta > 0 ? KeyLiftDirection.up : KeyLiftDirection.down;
      } else {
        dir = KeyLiftDirection.flat;
      }
      return KeyLiftDelta(
        direction: dir,
        weightDeltaKg: weightDelta,
        repsDelta: repsDelta,
      );

    case KeyLiftMeasure.repsOnly:
      final repsDelta = nowBest.mostReps - thenBest.mostReps;
      final dir = repsDelta > 0
          ? KeyLiftDirection.up
          : repsDelta < 0
          ? KeyLiftDirection.down
          : KeyLiftDirection.flat;
      return KeyLiftDelta(direction: dir, repsDelta: repsDelta);
  }
}

List<KeyLiftSparkPoint> _buildSparkline(
  List<_EvaluatedSession> sessions,
  KeyLiftMeasure measure,
) {
  if (sessions.isEmpty) return const [];

  bool varies(Iterable<double> values) {
    double? lo, hi;
    for (final v in values) {
      lo = lo == null ? v : math.min(lo, v);
      hi = hi == null ? v : math.max(hi, v);
    }
    return lo != null && hi != null && (hi - lo) >= _weightEpsilonKg;
  }

  final useWeight = switch (measure) {
    KeyLiftMeasure.e1rmAndWeight => false,
    KeyLiftMeasure.bestSetOnly => varies([
      for (final s in sessions)
        if (s.weightKg != null) s.weightKg!,
    ]),
    KeyLiftMeasure.bodyweight => varies([
      for (final s in sessions) s.weightKg ?? 0.0,
    ]),
    KeyLiftMeasure.assisted => varies([
      for (final s in sessions)
        if (s.weightKg != null) s.weightKg!,
    ]),
    KeyLiftMeasure.repsOnly => false,
  };

  // Deduplicate multiple sessions on the same calendar day by taking the
  // stronger point so the sparkline never draws a vertical zig-zag.
  final byDay = <int, KeyLiftSparkPoint>{};
  for (final s in sessions) {
    final double? value;
    switch (measure) {
      case KeyLiftMeasure.e1rmAndWeight:
        value = s.e1rmKg;
      case KeyLiftMeasure.bestSetOnly:
        if (s.weightKg == null) {
          value = null;
        } else {
          value = useWeight ? s.weightKg! : s.reps.toDouble();
        }
      case KeyLiftMeasure.bodyweight:
        value = useWeight ? (s.weightKg ?? 0.0) : s.mostReps.toDouble();
      case KeyLiftMeasure.assisted:
        if (s.weightKg == null) {
          value = null;
        } else {
          // Negate assistance so UP on the sparkline always means improvement.
          value = useWeight
              ? recordWeight(LoadType.assisted, s.weightKg!)
              : s.reps.toDouble();
        }
      case KeyLiftMeasure.repsOnly:
        value = s.mostReps.toDouble();
    }
    if (value == null) continue;
    final existing = byDay[s.day];
    if (existing == null || value > existing.value) {
      byDay[s.day] = KeyLiftSparkPoint(day: s.day, date: s.date, value: value);
    }
  }
  final days = byDay.keys.toList()..sort();
  return [for (final d in days) byDay[d]!];
}
