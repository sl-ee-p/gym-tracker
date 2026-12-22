/// The Coach tab's weekly review: this week against the lifter's own usual,
/// and up to three suggestions, each with one action. Computed on demand from
/// logged workouts, no stored state except which suggestions were dismissed
/// (kept by the UI). Pure Dart like the rest of `lib/coach/`; the UI turns
/// the numbers into text. See docs/COACH.md § 12.
library;

import 'coach_models.dart';
import 'today_plan.dart';

/// A set flagged "New best" ([TrainedSession]'s companion for the review).
class WeekRecord {
  const WeekRecord({
    required this.date,
    required this.exerciseId,
    required this.weightKg,
    required this.reps,
    this.exerciseName,
    this.loadType = LoadType.external,
  });

  final DateTime date;
  final int exerciseId;
  final String? exerciseName;
  final double weightKg;
  final int reps;
  final LoadType loadType;
}

/// A lift whose coach report recommends a deload now.
class DeloadCandidate {
  const DeloadCandidate({
    required this.exerciseId,
    required this.stalledSessions,
  });

  final int exerciseId;
  final int stalledSessions;
}

/// This week's working sets for one muscle group, and the usual.
class GroupVolume {
  const GroupVolume({required this.group, required this.sets, this.usual});

  final String group;
  final int sets;

  /// Mean sets per trained week over the previous weeks; null without
  /// enough history.
  final double? usual;
}

enum ReviewSuggestionKind {
  /// group, sets, usual; [ReviewSuggestion.alsoGroups] are behind too and
  /// the same workout trains them.
  volumeBehind,

  /// sessions done, usualSessions, daysLeft.
  sessionsBehind,

  /// exerciseId = the lift stalled longest (stalledSessions), count = lifts
  /// due a deload.
  deloadDue,
}

enum ReviewActionKind {
  /// Start a copy of a logged workout ([ReviewSuggestion.workoutId]).
  repeatWorkout,

  /// Start a workout from a template ([ReviewSuggestion.templateId]).
  startTemplate,

  /// Open the exercise ([ReviewSuggestion.exerciseId]).
  openExercise,
}

class ReviewSuggestion {
  const ReviewSuggestion({
    required this.kind,
    required this.action,
    required this.severity,
    this.group,
    this.alsoGroups = const [],
    this.sets,
    this.usual,
    this.sessions,
    this.daysLeft,
    this.count,
    this.stalledSessions,
    this.exerciseId,
    this.workoutId,
    this.workoutDate,
    this.templateId,
  });

  final ReviewSuggestionKind kind;
  final ReviewActionKind action;

  /// How far behind, as a share of the usual; ranks the suggestions.
  final double severity;

  final String? group;
  final List<String> alsoGroups;
  final int? sets;
  final double? usual;
  final int? sessions;
  final int? daysLeft;
  final int? count;

  /// deloadDue: how long the named lift has stalled.
  final int? stalledSessions;
  final int? exerciseId;
  final int? workoutId;

  /// The date of the workout [ReviewActionKind.repeatWorkout] copies.
  final DateTime? workoutDate;
  final int? templateId;

  /// Stable within a week: what a dismissal remembers.
  String get key => switch (kind) {
    ReviewSuggestionKind.volumeBehind => 'volume:$group',
    ReviewSuggestionKind.sessionsBehind => 'sessions',
    ReviewSuggestionKind.deloadDue => 'deload',
  };

  /// What dismissing this suggestion hides: its own key and, for a merged
  /// volume nudge, the groups folded into it, so the same advice doesn't
  /// come straight back under the next group's name.
  List<String> get dismissKeys => [
    key,
    for (final g in alsoGroups) 'volume:$g',
  ];
}

class WeeklyReview {
  const WeeklyReview({
    required this.weekStart,
    required this.daysElapsed,
    required this.sessions,
    required this.trainedWeeks,
    required this.groups,
    required this.records,
    required this.suggestions,
    required this.volumeGaps,
    this.usualSessions,
  });

  /// Local midnight of the week's first day.
  final DateTime weekStart;

  /// Days of the week so far, today included (1–7).
  final int daysElapsed;

  /// Days left, today included.
  int get daysLeft => 8 - daysElapsed;

  final int sessions;

  /// Mean sessions per trained week over the previous weeks; null with
  /// fewer than [WeeklyReviewer.minTrainedWeeks] trained weeks.
  final double? usualSessions;
  final int trainedWeeks;

  /// Groups trained this week or usually, most usual first.
  final List<GroupVolume> groups;

  /// This week's new bests, oldest first.
  final List<WeekRecord> records;

  /// Ranked, dismissed ones removed, capped at
  /// [WeeklyReviewer.maxSuggestions].
  final List<ReviewSuggestion> suggestions;

  /// Group → how far behind its usual pace this week is, 0 (on pace) to 1
  /// (nothing yet). Feeds [TodayPlanner.pick].
  final Map<String, double> volumeGaps;
}

class WeeklyReviewer {
  const WeeklyReviewer();

  /// Weeks before this one that make the usual.
  static const int usualWeeks = 4;

  /// Trained weeks (at least one session) needed before comparing.
  static const int minTrainedWeeks = 2;

  static const int maxSuggestions = 3;
  static const int maxVolumeSuggestions = 2;

  /// A group trained less than this per week is not worth a nudge.
  static const double minUsualSets = 4;

  /// Behind means below the usual pace by more than this many sets, or this
  /// share of the usual, whichever is larger.
  static const double volumeMarginSets = 3;
  static const double volumeMarginShare = 0.4;

  /// Behind means at least this many sessions below the usual pace.
  static const double sessionsMargin = 1;

  /// A repeat candidate must have trained the group at least this share of
  /// the most the group got in any one workout of the window.
  static const double repeatShare = 0.5;

  /// Severity of the deload nudge, so a big volume gap outranks it.
  static const double deloadSeverity = 0.25;

  /// Reviews the week containing [now]. Every set counts fully for each
  /// muscle group its exercise lists (as the Analytics tab counts them);
  /// exercises without groups only count as sessions. [dismissed] holds the
  /// [ReviewSuggestion.key]s dismissed this week. [nextTemplateId] is the
  /// Today hub's pick, the action of a sessions nudge. A group nudge whose
  /// workout was started from one of [templateIds] starts that template
  /// instead of repeating the workout. During a [deloadWeek] there are no
  /// nudges and no gaps: doing less is the point.
  WeeklyReview review({
    required List<TrainedSession> sessions,
    required Map<int, List<String>> muscleGroups,
    required DateTime now,
    List<WeekRecord> records = const [],
    List<DeloadCandidate> deloads = const [],
    int? nextTemplateId,
    Set<int> templateIds = const {},
    Set<String> dismissed = const {},
    int firstWeekday = DateTime.monday,
    bool deloadWeek = false,
    List<DeloadWindow> deloadWeeks = const [],
  }) {
    final weekStart = DateTime(
      now.year,
      now.month,
      now.day - (now.weekday - firstWeekday) % 7,
    );
    final elapsed = calendarDaysBetween(weekStart, now) + 1;

    /// 0 = this week, 1 = the week before, … ; null after today.
    int? weekOf(DateTime date) {
      final day = calendarDaysBetween(weekStart, date);
      if (day > elapsed - 1) return null;
      return day >= 0 ? 0 : (-day - 1) ~/ 7 + 1;
    }

    bool isDeloadWeekNumber(int w) {
      if (deloadWeeks.isEmpty) return false;
      final start = DateTime(
        weekStart.year,
        weekStart.month,
        weekStart.day - 7 * w,
      );
      final end = DateTime(start.year, start.month, start.day + 7);
      for (final dw in deloadWeeks) {
        final overlapStart = dw.start.isAfter(start) ? dw.start : start;
        final overlapEnd = dw.end.isBefore(end) ? dw.end : end;
        if (calendarDaysBetween(overlapStart, overlapEnd) >= 3) return true;
      }
      return false;
    }

    final sessionsByWeek = List.filled(usualWeeks + 1, 0);
    final setsByWeek = List.generate(usualWeeks + 1, (_) => <String, int>{});
    // Day-of-week offsets (0..6 from weekStart) on which each muscle group was
    // trained in prior weeks, so 1x/week groups trained late in the week don't
    // trigger false mid-week nudges before their usual day arrives.
    final groupDayOffsets = <String, List<int>>{};
    final groupWeeksTrained = <String, Set<int>>{};
    for (final s in sessions) {
      final week = weekOf(s.date);
      if (week == null || week > usualWeeks) continue;
      sessionsByWeek[week]++;
      final sets = setsByWeek[week];
      final dayOffset = ((s.date.weekday - firstWeekday) % 7 + 7) % 7;
      final trainedGroups = <String>{};
      s.workingSets.forEach((id, count) {
        for (final g in muscleGroups[id] ?? const <String>[]) {
          sets[g] = (sets[g] ?? 0) + count;
          trainedGroups.add(g);
        }
      });
      if (week >= 1) {
        for (final g in trainedGroups) {
          groupDayOffsets.putIfAbsent(g, () => []).add(dayOffset);
          groupWeeksTrained.putIfAbsent(g, () => {}).add(week);
        }
      }
    }

    // Prefer non-deload trained weeks for the usual baseline so taking a
    // deload week doesn't artificially depress the next 4 weeks' targets.
    final allTrained = [
      for (var w = 1; w <= usualWeeks; w++)
        if (sessionsByWeek[w] > 0) w,
    ];
    final normalTrained = [
      for (final w in allTrained)
        if (!isDeloadWeekNumber(w)) w,
    ];
    final trainedWeeks = normalTrained.length >= minTrainedWeeks
        ? normalTrained
        : allTrained;
    final hasUsual = trainedWeeks.length >= minTrainedWeeks;
    double? usualOf(int Function(int week) value) => hasUsual
        ? trainedWeeks.map(value).reduce((a, b) => a + b) / trainedWeeks.length
        : null;

    final usualSessions = usualOf((w) => sessionsByWeek[w]);
    final names = {for (final week in setsByWeek) ...week.keys};
    final groups =
        [
          for (final g in names)
            GroupVolume(
              group: g,
              sets: setsByWeek[0][g] ?? 0,
              usual: usualOf((w) => setsByWeek[w][g] ?? 0),
            ),
        ]..sort((a, b) {
          final byUsual = (b.usual ?? b.sets.toDouble()).compareTo(
            a.usual ?? a.sets.toDouble(),
          );
          return byUsual != 0 ? byUsual : a.group.compareTo(b.group);
        });

    bool beforeUsualSingleDay(String group) {
      final offsets = groupDayOffsets[group];
      final weeks = groupWeeksTrained[group];
      if (offsets == null || weeks == null || weeks.length < minTrainedWeeks) {
        return false;
      }
      // Trained at most once per week on average in the history window.
      if (offsets.length > weeks.length) return false;
      final sorted = [...offsets]..sort();
      final medianOffset = sorted[sorted.length ~/ 2];
      return (elapsed - 1) < medianOffset;
    }

    final pace = elapsed / 7;
    final gaps = <String, double>{};
    final volume = <ReviewSuggestion>[];
    for (final g in groups) {
      final usual = g.usual;
      if (deloadWeek || usual == null || usual <= 0) continue;
      final expected = usual * pace;
      gaps[g.group] = ((expected - g.sets) / usual).clamp(0.0, 1.0);
      if (usual < minUsualSets) continue;
      final margin = _max(volumeMarginSets, volumeMarginShare * usual);
      if (g.sets >= expected - margin) continue;
      if (g.sets == 0 && beforeUsualSingleDay(g.group)) continue;
      final repeat = _repeatFor(
        g.group,
        sessions,
        muscleGroups,
        now: now,
        deloadWeeks: deloadWeeks,
      );
      if (repeat == null) continue;
      final template = templateIds.contains(repeat.templateId)
          ? repeat.templateId
          : null;
      volume.add(
        ReviewSuggestion(
          kind: ReviewSuggestionKind.volumeBehind,
          action: template != null
              ? ReviewActionKind.startTemplate
              : ReviewActionKind.repeatWorkout,
          templateId: template,
          severity: (expected - g.sets) / usual,
          group: g.group,
          sets: g.sets,
          usual: usual,
          workoutId: repeat.workoutId,
          workoutDate: repeat.date,
        ),
      );
    }
    volume.sort(_bySeverity);

    // Groups the same workout would train fold into one suggestion; a
    // dismissed group stays out of the others' "also" list too.
    final merged = <ReviewSuggestion>[];
    for (final s in volume) {
      if (dismissed.contains(s.key)) continue;
      final i = merged.indexWhere((m) => m.workoutId == s.workoutId);
      if (i < 0) {
        merged.add(s);
      } else {
        final m = merged[i];
        merged[i] = ReviewSuggestion(
          kind: m.kind,
          action: m.action,
          severity: m.severity,
          group: m.group,
          alsoGroups: [...m.alsoGroups, s.group!],
          sets: m.sets,
          usual: m.usual,
          workoutId: m.workoutId,
          workoutDate: m.workoutDate,
          templateId: m.templateId,
        );
      }
    }

    final suggestions = [...merged.take(maxVolumeSuggestions)];

    final usualS = usualSessions;
    if (!deloadWeek && usualS != null && usualS >= 2 && volume.isEmpty) {
      final expected = usualS * pace;
      final done = sessionsByWeek[0];
      final latest = _latest(sessions, now);
      if (done < usualS &&
          done < expected - sessionsMargin &&
          (nextTemplateId != null || latest != null)) {
        suggestions.add(
          ReviewSuggestion(
            kind: ReviewSuggestionKind.sessionsBehind,
            action: nextTemplateId != null
                ? ReviewActionKind.startTemplate
                : ReviewActionKind.repeatWorkout,
            severity: (expected - done) / usualS,
            sessions: done,
            usual: usualS,
            daysLeft: 8 - elapsed,
            templateId: nextTemplateId,
            workoutId: nextTemplateId == null ? latest!.workoutId : null,
            workoutDate: nextTemplateId == null ? latest!.date : null,
          ),
        );
      }
    }

    if (!deloadWeek && deloads.isNotEmpty) {
      var top = deloads.first;
      for (final d in deloads) {
        if (d.stalledSessions > top.stalledSessions) top = d;
      }
      suggestions.add(
        ReviewSuggestion(
          kind: ReviewSuggestionKind.deloadDue,
          action: ReviewActionKind.openExercise,
          severity: deloadSeverity,
          count: deloads.length,
          stalledSessions: top.stalledSessions,
          exerciseId: top.exerciseId,
        ),
      );
    }

    final ranked = suggestions.where((s) => !dismissed.contains(s.key)).toList()
      ..sort(_bySeverity);

    return WeeklyReview(
      weekStart: weekStart,
      daysElapsed: elapsed,
      sessions: sessionsByWeek[0],
      usualSessions: usualSessions,
      trainedWeeks: trainedWeeks.length,
      groups: [
        for (final g in groups)
          if (g.sets > 0 || (g.usual ?? 0) > 0) g,
      ],
      records: [
        for (final r in records)
          if (weekOf(r.date) == 0) r,
      ],
      suggestions: ranked.take(maxSuggestions).toList(),
      volumeGaps: gaps,
    );
  }

  /// The most recent workout that trained [group] properly: at least
  /// [repeatShare] of the most the group got in any one workout. Prefers
  /// normal (non-deload) workouts at or before [now] so catching up on volume
  /// never recommends repeating a light deload session.
  static TrainedSession? _repeatFor(
    String group,
    List<TrainedSession> sessions,
    Map<int, List<String>> muscleGroups, {
    required DateTime now,
    List<DeloadWindow> deloadWeeks = const [],
  }) {
    int setsFor(TrainedSession s) {
      var sets = 0;
      s.workingSets.forEach((id, count) {
        if (muscleGroups[id]?.contains(group) ?? false) sets += count;
      });
      return sets;
    }

    bool inDeload(DateTime d) => deloadWeeks.any((w) => w.contains(d));

    final past = [
      for (final s in sessions)
        if (!s.date.isAfter(now)) s,
    ];
    final nonDeload = [
      for (final s in past)
        if (!inDeload(s.date)) s,
    ];
    final pool = nonDeload.any((s) => setsFor(s) > 0) ? nonDeload : past;

    final best = pool.fold(0, (m, s) => _maxInt(m, setsFor(s)));
    if (best == 0) return null;
    TrainedSession? pick;
    for (final s in pool) {
      if (s.workoutId == null || setsFor(s) < repeatShare * best) continue;
      if (pick == null || s.date.isAfter(pick.date)) pick = s;
    }
    return pick;
  }

  static TrainedSession? _latest(List<TrainedSession> sessions, DateTime now) {
    TrainedSession? latest;
    for (final s in sessions) {
      if (s.workoutId == null || s.date.isAfter(now)) continue;
      if (latest == null || s.date.isAfter(latest.date)) latest = s;
    }
    return latest;
  }

  /// Most severe first; ties go to the bigger usual, then the group name,
  /// because List.sort is not stable.
  static int _bySeverity(ReviewSuggestion a, ReviewSuggestion b) {
    final bySeverity = b.severity.compareTo(a.severity);
    if (bySeverity != 0) return bySeverity;
    final byUsual = (b.usual ?? 0).compareTo(a.usual ?? 0);
    if (byUsual != 0) return byUsual;
    return (a.group ?? '').compareTo(b.group ?? '');
  }

  static double _max(double a, double b) => a > b ? a : b;
  static int _maxInt(int a, int b) => a > b ? a : b;
}
