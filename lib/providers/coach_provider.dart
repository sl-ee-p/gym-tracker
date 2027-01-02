import 'dart:async';

import 'package:flutter/foundation.dart';

import '../coach/coach_models.dart';
import '../coach/confidence.dart';
import '../coach/deload_week.dart';
import '../coach/progression_engine.dart';
import '../coach/readiness.dart';
import '../coach/rest.dart';
import '../coach/today_plan.dart';
import '../coach/training_block.dart';
import '../coach/weekly_review.dart';
import '../coach/workout_context.dart';
import '../models/exercise.dart';
import '../models/exercise_set.dart';
import '../services/coach_review_store.dart';
import '../services/coach_service.dart';
import '../utils/app_date.dart';

/// Caches one [CoachReport] (with its history) per exercise and holds the coach's in-memory
/// choices for the workout in progress ("Not now", "Start deload").
///
/// Reports go stale when what they are built from changed: the finished
/// workouts, the weigh-ins, the settings, the day ([update], wired with a
/// proxy provider in main.dart). A set logged in the running workout is not
/// among them: the engine reads finished workouts only. A stale report keeps
/// being shown while the fresh one loads, so the card never flashes back to
/// its loading state; it loads when a screen asks for it again.
class CoachProvider extends ChangeNotifier {
  CoachProvider({CoachService? service, CoachReviewStore? reviewStore})
    : _service = service ?? CoachService(),
      _reviewStore = reviewStore ?? CoachReviewStore() {
    _service.generation = _generation;
  }

  final CoachService _service;
  final CoachReviewStore _reviewStore;
  final Map<String, CoachAnalysis> _analyses = {};
  final Map<String, int> _loadedGeneration = {};
  final Set<String> _loading = {};
  final Map<String, Exercise> _exercises = {};
  int _generation = 0;

  /// Counts the times the database was replaced ([reset]): what was being
  /// looked up by workout then is another workout's now.
  int _epoch = 0;
  String _unit = 'kg';
  double _defaultBarWeightKg = 20;
  bool _enabled = true;
  CoachGoal _goal = CoachGoal.balanced;
  bool _disposed = false;
  List<TrainedSession>? _sessions;
  List<DeloadWindow>? _deloadWeeks;
  Future<List<DeloadWindow>>? _deloadWeeksFuture;
  int? _deloadWeeksGeneration;
  List<DeloadWindow> _plannedWeeks = const [];
  TrainingBlock? _block;
  List<WeekRecord>? _records;
  DateTime? _dismissedWeek;
  Set<String>? _dismissedKeys;
  int? _sessionsGeneration;
  bool _sessionsLoading = false;
  final Map<String, DateTime?> _asOfs = {};
  int? _backfillWorkoutId;
  DateTime? _backfillStart;
  double? _bodyWeightKg;
  int? _historyVersion;
  int? _weighInVersion;
  DateTime? _day;

  /// The cut-off for [workoutId]'s plan: the date of a workout logged after
  /// the fact (plan 3, H3), so it plans from what came before it only.
  DateTime? _asOfFor(int? workoutId) =>
      workoutId != null && workoutId == _backfillWorkoutId
      ? _backfillStart
      : null;

  /// The Settings switch. When off, nothing is loaded and the card and the
  /// workout row show nothing; stored feedback is kept for when it's back.
  bool get enabled => _enabled;

  /// The display unit the reports are in ('kg' or 'lbs').
  String get unit => _unit;

  /// The training goal the rules follow (docs/COACH.md § 15).
  CoachGoal get goal => _goal;

  /// The rules of [goal].
  CoachConfig get config => _service.engine.config;

  /// Workout id → exercise ids the user dismissed for that workout.
  final Map<int?, Set<int>> _dismissed = {};

  /// Workout id → exercise ids where the user started the suggested deload.
  final Map<int?, Set<int>> _deloadStarted = {};

  /// Workout id → exercise ids where the user declined the deload banner.
  final Map<int?, Set<int>> _deloadDeclined = {};

  /// (workout, exercise) → saved rating; a null value means "looked up,
  /// none yet". Ratings are stored, unlike the choices above.
  final Map<(int, int), CoachRating?> _ratings = {};
  final Set<(int, int)> _ratingsLoading = {};

  /// Ratings the user reopened with "Change".
  final Set<(int, int)> _changingRating = {};

  /// Workout id → its readiness check-in; a null value means "looked up,
  /// none". Stored, like the ratings.
  final Map<int, ReadinessCheckIn?> _checkIns = {};
  final Set<int> _checkInsLoading = {};

  /// Workouts whose check-in the lifter skipped (not stored: a restart
  /// before the first set asks again).
  final Set<int> _checkInSkipped = {};

  ReadinessCalibration? _calibration;
  int? _calibrationGeneration;
  bool _calibrationLoading = false;

  ContextHistory? _contexts;
  int? _contextsGeneration;
  bool _contextsLoading = false;

  /// The running workout and the exercise of each working set logged in it,
  /// in order.
  int? _activeWorkoutId;
  List<int> _activeOrder = const [];

  /// Exercise id → what the coach reads of it across lifts, to notice an
  /// edit; and the list last compared.
  final Map<int, String> _traits = {};
  List<Exercise>? _comparedExercises;

  /// Called by the proxy provider whenever the workouts or the profile
  /// notify, which includes every set logged. The reports are marked stale
  /// only when something they use changed; [historyVersion] and
  /// [weighInVersion] say so for the workouts and the weigh-ins. Without a
  /// [historyVersion] every call counts as a change. [activeSets] are the
  /// sets of [activeWorkoutId] so far: what came before a lift can move its
  /// target (docs/COACH.md § 19) without a reload. An edit in [exercises] of
  /// the muscle groups, or of what the numbers mean, changes that for past
  /// workouts too.
  void update({
    required String unit,
    required double defaultBarWeightKg,
    bool enabled = true,
    CoachGoal goal = CoachGoal.balanced,
    int? backfillWorkoutId,
    DateTime? backfillStart,
    double? bodyWeightKg,
    int? historyVersion,
    int? weighInVersion,
    int? activeWorkoutId,
    List<ExerciseSet> activeSets = const [],
    List<Exercise> exercises = const [],
  }) {
    _activeWorkoutId = activeWorkoutId;
    _activeOrder = [
      for (final set in [
        for (final s in activeSets)
          if (s.countsAsSet) s,
      ]..sort(_byLogged))
        set.exerciseId,
    ];
    var traitsEdited = false;
    if (!identical(exercises, _comparedExercises)) {
      _comparedExercises = exercises;
      for (final e in exercises) {
        if (e.id == null) continue;
        final traits =
            '${e.muscleGroups.join(',')}|${e.isWeightBased}|${e.isRepsBased}'
            '|${e.isTimeBased}|${e.repsBothSides}|${e.loadType.name}'
            '|${e.ownReps}';
        final before = _traits[e.id!];
        if (before != null && before != traits) traitsEdited = true;
        _traits[e.id!] = traits;
      }
    }

    // Layoffs and deload weeks are counted to today, so a report made
    // yesterday is stale too.
    final today = startOfDay(DateTime.now());
    final changed =
        historyVersion == null ||
        historyVersion != _historyVersion ||
        weighInVersion != _weighInVersion ||
        bodyWeightKg != _bodyWeightKg ||
        backfillWorkoutId != _backfillWorkoutId ||
        backfillStart != _backfillStart ||
        enabled != _enabled ||
        traitsEdited ||
        today != _day;
    _historyVersion = historyVersion;
    _weighInVersion = weighInVersion;
    _bodyWeightKg = bodyWeightKg;
    _day = today;

    // The plans of a backfill that ended are not asked for again.
    final endedBackfill = _backfillStart;
    if (endedBackfill != null && endedBackfill != backfillStart) {
      _evict((key) => _asOfs[key] == endedBackfill);
    }

    _service.profileBodyWeightKg = bodyWeightKg;
    _backfillWorkoutId = backfillWorkoutId;
    _backfillStart = backfillStart;
    var settingsChanged =
        unit != _unit || defaultBarWeightKg != _defaultBarWeightKg;
    if (goal != _goal) {
      _goal = goal;
      _service.engine = ProgressionEngine(CoachConfig.forGoal(goal));
      settingsChanged = true;
    }
    _unit = unit;
    _defaultBarWeightKg = defaultBarWeightKg;
    final switched = enabled != _enabled;
    _enabled = enabled;
    if (settingsChanged) _analyses.clear();
    if (changed || settingsChanged) _refresh();
    // After the build this may run in.
    if (switched || changed || settingsChanged) {
      scheduleMicrotask(() {
        if (!_disposed) notifyListeners();
      });
    }
  }

  /// Marks the reports stale if a new day has begun since they were made:
  /// the app may have been in the background all night.
  void checkDayRollover() {
    final today = startOfDay(DateTime.now());
    if (_day == null || _day == today) return;
    _day = today;
    _changed();
  }

  static int _byLogged(ExerciseSet a, ExerciseSet b) {
    final byTime = a.timestamp.compareTo(b.timestamp);
    return byTime != 0 ? byTime : (a.id ?? 0).compareTo(b.id ?? 0);
  }

  void _evict(bool Function(String key) test) {
    final keys = _exercises.keys.where(test).toList();
    for (final key in keys) {
      _exercises.remove(key);
      _asOfs.remove(key);
      _analyses.remove(key);
      _loadedGeneration.remove(key);
    }
  }

  /// Marks every report stale. Whoever shows one hears of it next, and asks
  /// for it again: only what is on screen is made anew, not every lift seen
  /// since the app was opened. Stale reports stay shown meanwhile.
  void _refresh() => _service.generation = ++_generation;

  /// The latest report for [exercise], possibly stale, or null while the
  /// first one loads. Starts a load when needed.
  /// With [asOf], the report as it stood then (a past workout's plan).
  CoachReport? reportFor(Exercise exercise, {DateTime? asOf}) {
    if (!_enabled) return null;
    final key = _key(exercise, asOf);
    if (!_exercises.containsKey(key)) {
      // An edited exercise has a new key; its old report would otherwise be
      // reloaded on every refresh from here on.
      _evict((k) => _exercises[k]!.id == exercise.id && _asOfs[k] == asOf);
    }
    _exercises[key] = exercise;
    _asOfs[key] = asOf;
    if (_loadedGeneration[key] != _generation && !_loading.contains(key)) {
      scheduleMicrotask(() => _load(key, exercise));
    }
    return _analyses[key]?.report;
  }

  /// [reportFor] as the workout [workoutId] should start it: one step
  /// lighter after a low check-in when the lifter's low days call for it
  /// (docs/COACH.md § 14), and a step lighter or heavier for the sets that
  /// came before it (§ 19). The plain report without either, or until the
  /// calibrations have loaded.
  CoachReport? sessionReportFor(Exercise exercise, int? workoutId) {
    final report = reportFor(exercise, asOf: _asOfFor(workoutId));
    if (report == null) return null;
    final analysis = _analyses[_key(exercise, _asOfFor(workoutId))];
    final shifted = _engineSessionReport(exercise, workoutId);
    if (analysis == null || shifted == null) return report;
    return identical(shifted, analysis.engineReport)
        ? report
        : analysis.toLogged(shifted);
  }

  /// [reportFor] at [exercise]'s place in a workout that isn't running yet:
  /// after [before], the exercise of each working set planned ahead of it.
  CoachReport? plannedReportFor(Exercise exercise, Iterable<int> before) {
    final report = reportFor(exercise);
    final analysis = _analyses[_key(exercise)];
    if (report == null || analysis == null) return report;
    final shifted = _inContext(
      exercise,
      analysis,
      analysis.engineReport,
      before,
    );
    return identical(shifted, analysis.engineReport)
        ? report
        : analysis.toLogged(shifted);
  }

  /// The working sets [exerciseId] usually gets; null until the first load.
  int? usualSetsFor(int exerciseId) => _contextHistory()?.usualSets(exerciseId);

  CoachReport _inContext(
    Exercise exercise,
    CoachAnalysis analysis,
    CoachReport report,
    Iterable<int> before,
  ) {
    final contexts = _contextHistory();
    if (contexts == null) return report;
    return _service.engine.withContext(
      report,
      contexts.adjustment(exercise.id!, before),
      history: analysis.history,
      equipment: analysis.equipment,
    );
  }

  /// Every past workout's order and what it has cost; null until the first
  /// load. Reloads when workouts change, like the reports.
  ContextHistory? _contextHistory() {
    if (!_enabled) return null;
    if (_contextsGeneration != _generation && !_contextsLoading) {
      _contextsLoading = true;
      final generation = _generation;
      scheduleMicrotask(() async {
        try {
          final contexts = await _service.contextHistory(
            deloadWeeks: await _loadDeloadWeeks(),
          );
          if (_disposed) return;
          // Stale already: notifying gets it asked for again.
          if (generation == _generation) {
            _contexts = contexts;
            _contextsGeneration = generation;
          }
          _contextsLoading = false;
          notifyListeners();
        } catch (e) {
          debugPrint('Coach: could not read past workout orders: $e');
        } finally {
          _contextsLoading = false;
        }
      });
    }
    return _contexts;
  }

  /// Whether [sessionReportFor] knows what past workouts say about order.
  @visibleForTesting
  bool get contextLoaded => _contextHistory() != null;

  /// What past workouts say about doing a lift after other work for the
  /// same muscles; null until the first load. Reloads when workouts change,
  /// like the reports.
  ContextCalibration? get contextCalibration => _contextHistory()?.calibration;

  /// How much history stands behind [sessionReportFor] (docs/COACH.md § 17);
  /// null until that has loaded. The check-in doesn't change it.
  Confidence? confidenceFor(Exercise exercise, {int? workoutId}) => _enabled
      ? _analyses[_key(exercise, _asOfFor(workoutId))]?.confidence
      : null;

  /// [sessionReportFor] before it goes back to logged weights: on effective
  /// load for a bodyweight or assisted lift, where both shifts and the next
  /// set must work (a lighter assisted set is MORE assistance).
  CoachReport? _engineSessionReport(Exercise exercise, int? workoutId) {
    final asOf = _asOfFor(workoutId);
    final analysis = _analyses[_key(exercise, asOf)];
    if (!_enabled || analysis == null) return null;
    if (workoutId == null || asOf != null || exercise.id == null) {
      return analysis.engineReport;
    }
    final order = workoutId == _activeWorkoutId ? _activeOrder : null;
    final from = (
      analysis,
      readinessFor(workoutId),
      readinessCalibration(),
      order == null ? null : _contextHistory(),
    );
    final last = _sessionReports[(workoutId, exercise.id!)];
    if (last != null && last.from == from && listEquals(last.order, order)) {
      return last.report;
    }
    var report = _readyReport(analysis, workoutId);
    // Readiness first: a low day is never the day for more weight.
    if (order != null) report = _inContext(exercise, analysis, report, order);
    _sessionReports[(workoutId, exercise.id!)] = (
      from: from,
      order: order,
      report: report,
    );
    return report;
  }

  /// The last answer of [_engineSessionReport] for (workout, exercise), and
  /// what it was made from. Every part of the screen that shows the plan asks
  /// for it on each build, and each shift goes through the whole history.
  final Map<
    (int, int),
    ({
      (
        CoachAnalysis,
        ReadinessCheckIn?,
        ReadinessCalibration?,
        ContextHistory?,
      )
      from,
      List<int>? order,
      CoachReport report,
    })
  >
  _sessionReports = {};

  CoachReport _readyReport(CoachAnalysis analysis, int workoutId) {
    final report = analysis.engineReport;
    final checkIn = readinessFor(workoutId);
    final calibration = readinessCalibration();
    if (checkIn == null || calibration == null) return report;
    return _service.engine.withReadiness(
      report,
      ReadinessAdjustment(checkIn: checkIn, calibration: calibration),
      history: analysis.history,
      equipment: analysis.equipment,
      readinessConfig: _service.model.config,
    );
  }

  /// What the lifter's past check-ins say about low days; null until the
  /// first load. Reloads when workouts change, like the reports.
  ReadinessCalibration? readinessCalibration() {
    if (!_enabled) return null;
    if (_calibrationGeneration != _generation && !_calibrationLoading) {
      _calibrationLoading = true;
      final generation = _generation;
      scheduleMicrotask(() async {
        try {
          final calibration = await _service.readinessCalibration(
            deloadWeeks: await _loadDeloadWeeks(),
          );
          if (_disposed) return;
          // Stale already: notifying gets it asked for again.
          if (generation == _generation) {
            _calibration = calibration;
            _calibrationGeneration = generation;
          }
          _calibrationLoading = false;
          notifyListeners();
        } catch (e) {
          debugPrint('Coach: could not read past check-ins: $e');
        } finally {
          _calibrationLoading = false;
        }
      });
    }
    return _calibration;
  }

  /// How each workout went against the ones before it, by its id: for the
  /// Body screen, which compares it with the day's habits.
  /// Kept until something it reads changes.
  Future<Map<int, double>> workoutPerformances() {
    final kept = _performances;
    if (kept != null && _performancesGeneration == _generation) return kept;
    _performancesGeneration = _generation;
    late final Future<Map<int, double>> read;
    read = () async {
      try {
        return await _service.workoutPerformances(
          deloadWeeks: await loadDeloadWeeks(),
        );
      } catch (_) {
        if (identical(_performances, read)) _performances = null;
        rethrow;
      }
    }();
    return _performances = read;
  }

  Future<Map<int, double>>? _performances;
  int? _performancesGeneration;

  /// The check-in of [workoutId], or null (none, or still loading: see
  /// [readinessLoaded]).
  ReadinessCheckIn? readinessFor(int workoutId) {
    if (!_checkIns.containsKey(workoutId) &&
        !_checkInsLoading.contains(workoutId)) {
      _checkInsLoading.add(workoutId);
      final epoch = _epoch;
      scheduleMicrotask(() async {
        try {
          final checkIn = await _service.readinessFor(workoutId);
          if (_disposed || epoch != _epoch) return;
          // An answer saved while this loaded wins.
          if (!_checkIns.containsKey(workoutId)) {
            _checkIns[workoutId] = checkIn;
            notifyListeners();
          }
        } catch (e) {
          debugPrint('Coach: could not read a check-in: $e');
        } finally {
          if (epoch == _epoch) _checkInsLoading.remove(workoutId);
        }
      });
    }
    return _checkIns[workoutId];
  }

  /// Whether [readinessFor] has looked [workoutId] up.
  bool readinessLoaded(int workoutId) => _checkIns.containsKey(workoutId);

  bool readinessSkipped(int workoutId) => _checkInSkipped.contains(workoutId);

  void skipReadiness(int workoutId) {
    _checkInSkipped.add(workoutId);
    notifyListeners();
  }

  /// Saves the check-in of [workoutId]; its sets re-plan right away.
  Future<void> saveReadiness(int workoutId, ReadinessCheckIn checkIn) async {
    _checkIns[workoutId] = checkIn;
    notifyListeners();
    try {
      await _service.saveReadiness(workoutId, checkIn);
    } catch (e) {
      debugPrint('Coach: could not save a check-in: $e');
    }
  }

  /// How many ratings [exerciseId] (or every exercise, when null) has.
  Future<int> ratingCount({int? exerciseId}) =>
      _service.ratingCount(exerciseId: exerciseId);

  /// "Reset what the coach learned": deletes the ratings of [exerciseId],
  /// or every rating when null, and re-plans every report. Returns how
  /// many were deleted.
  Future<int> resetLearned({int? exerciseId}) async {
    final deleted = await _service.resetLearned(exerciseId: exerciseId);
    _ratings.removeWhere(
      (key, _) => exerciseId == null || key.$2 == exerciseId,
    );
    _changingRating.removeWhere(
      (key) => exerciseId == null || key.$2 == exerciseId,
    );
    if (_disposed) return deleted;
    _refresh();
    notifyListeners();
    return deleted;
  }

  /// The re-planned next working set of [exercise] after [today]'s working
  /// sets (warm-ups already dropped), or null when the session suggestion
  /// still applies (no set yet, a deload, nothing loaded yet). [rating] is
  /// today's rating of the plan; [workoutId]'s check-in shapes the plan
  /// ([sessionReportFor]). Pure maths on the cached history, so it is
  /// cheap enough to run on every build.
  NextSetAdvice? nextSetFor(
    Exercise exercise, {
    required List<CoachSet> today,
    CoachRating? rating,
    int? workoutId,
    int? plannedSets,
  }) {
    if (!_enabled || today.isEmpty) return null;
    final analysis = _analyses[_key(exercise, _asOfFor(workoutId))];
    if (analysis == null || analysis.report.status == CoachStatus.unsupported) {
      return null;
    }
    final bodyLoad = analysis.bodyLoad;
    final plan =
        _engineSessionReport(exercise, workoutId) ?? analysis.engineReport;
    final advice = _service.engine.nextSet(
      bodyLoad?.planAsShown(plan) ?? plan,
      today: bodyLoad?.setsToEngine(today) ?? today,
      history: analysis.history,
      equipment: analysis.equipment,
      rating: rating,
      plannedSets: plannedSets,
      targetRpe: exercise.targetRpe,
    );
    return advice == null || bodyLoad == null
        ? advice
        : bodyLoad.adviceToLogged(advice, step: plan.step);
  }

  /// The rest to take before [advice], in seconds: the exercise's own, or what
  /// the coach suggests.
  static int restSecondsBefore(NextSetAdvice advice, Exercise exercise) =>
      exercise.restSeconds ??
      suggestedRestSeconds(
        advice.rest,
        compound: isCompoundLift(
          name: exercise.name,
          muscleGroups: exercise.muscleGroups,
          plateLoaded: exercise.usesPlateCalculator,
        ),
      );

  /// The rest the coach suggests after [sets], today's of [exercise], or null
  /// where its row in the workout has none: a deload, a lift it doesn't know,
  /// "Not now".
  int? suggestedRestAfter(
    Exercise exercise, {
    required List<ExerciseSet> sets,
    required int workoutId,
    int? plannedSets,
  }) {
    final id = exercise.id;
    if (id == null ||
        !CoachService.supports(exercise) ||
        isDismissed(workoutId, id) ||
        isDeloadStarted(workoutId, id) ||
        sessionReportFor(exercise, workoutId)?.suggestion?.action ==
            CoachAction.deload) {
      return null;
    }
    final advice = nextSetFor(
      exercise,
      today: coachSetsOf(sets),
      rating: ratingFor(workoutId, id),
      workoutId: workoutId,
      plannedSets: plannedSets,
    );
    return advice == null ? null : restSecondsBefore(advice, exercise);
  }

  /// [sets] as the coach takes them: without warm-ups, and without what only
  /// completes another.
  static List<CoachSet> coachSetsOf(List<ExerciseSet> sets) => [
    for (final set in sets)
      if (set.countsAsSet)
        CoachSet(
          weightKg: set.weight ?? 0,
          reps: set.reps ?? 0,
          rpe: set.rpe,
        ),
  ];

  /// The completed workouts of the last [todayWindowDays] days, or null
  /// while the first load runs. Reloads (keeping the stale list on screen)
  /// whenever workouts change, like [reportFor].
  List<TrainedSession>? recentSessions() {
    if (!_enabled) return null;
    if (_sessionsGeneration != _generation && !_sessionsLoading) {
      _sessionsLoading = true;
      final generation = _generation;
      scheduleMicrotask(() async {
        try {
          final (sessions, records) = await (
            _service.recentSessions(),
            _service.recentRecords(),
          ).wait;
          if (_disposed) return;
          // Stale already: notifying gets them asked for again.
          if (generation == _generation) {
            _sessions = sessions;
            _records = records;
            _sessionsGeneration = generation;
          }
          _sessionsLoading = false;
          notifyListeners();
        } catch (e) {
          debugPrint('Coach: could not read recent workouts: $e');
        } finally {
          _sessionsLoading = false;
        }
      });
    }
    return _sessions;
  }

  /// Deload weeks across lifts, planned or found in the history, oldest
  /// first; null until the first load. Every report is analysed with them.
  List<DeloadWindow>? deloadWeeks() {
    if (!_enabled) return null;
    _loadDeloadWeeks();
    return _deloadWeeks;
  }

  /// [deloadWeeks] for a caller that waits for them (Analytics): the same
  /// set, none while the coach is off.
  Future<List<DeloadWindow>> loadDeloadWeeks() async {
    while (_enabled) {
      final generation = _generation;
      final weeks = await _loadDeloadWeeks();
      if (generation == _generation) return weeks;
    }
    return const [];
  }

  /// The planned deload weeks, so the UI can tell them from detected ones
  /// (only a planned week can be ended early).
  List<DeloadWindow> get plannedDeloadWeeks => _plannedWeeks;

  Future<List<DeloadWindow>> _loadDeloadWeeks() {
    if (_deloadWeeksFuture != null && _deloadWeeksGeneration == _generation) {
      return _deloadWeeksFuture!;
    }
    final generation = _generation;
    _deloadWeeksGeneration = generation;
    return _deloadWeeksFuture = () async {
      var planned = const <DeloadWindow>[];
      var detected = const <DeloadWindow>[];
      TrainingBlock? block;
      var whole = true;
      try {
        // Before anything is read from the history: what was lifted in them
        // is not what it looks like.
        _service.linearBlocks = await _reviewStore.linearBlocks().timeout(
          const Duration(seconds: 2),
        );
      } catch (e) {
        whole = false;
        debugPrint('Coach: could not read the linear blocks: $e');
      }
      try {
        block = await _reviewStore.trainingBlock().timeout(
          const Duration(seconds: 2),
        );
      } catch (e) {
        whole = false;
        debugPrint('Coach: could not read the training block: $e');
      }
      try {
        // Every report waits for this, so a stuck store must not block them.
        planned = await _reviewStore.plannedDeloadWeeks().timeout(
          const Duration(seconds: 2),
        );
      } catch (e) {
        whole = false;
        debugPrint('Coach: could not read planned deload weeks: $e');
      }
      try {
        detected = await _service.detectedDeloadWeeks();
      } catch (e) {
        whole = false;
        debugPrint('Coach: could not detect deload weeks: $e');
      }
      if (!whole) _retryDeloadWeeks(generation);
      final merged = const DeloadWeekPlanner().merge(planned, detected);
      final stale = generation != _generation;
      final changed = !listEquals(merged, _deloadWeeks) || block != _block;
      if (!stale) {
        _block = block;
        _plannedWeeks = planned;
        _deloadWeeks = merged;
      }
      if (changed || stale) {
        scheduleMicrotask(() {
          if (!_disposed) notifyListeners();
        });
      }
      return merged;
    }();
  }

  Timer? _deloadRetry;
  int _deloadRetries = 0;

  /// A store too slow at startup must not hide a planned deload week until
  /// the next workout is finished: everything is made again shortly after, a
  /// few times at most.
  void _retryDeloadWeeks(int generation) {
    if (_disposed || generation != _generation || _deloadRetries >= 3) return;
    _deloadRetries++;
    _deloadRetry?.cancel();
    _deloadRetry = Timer(Duration(seconds: 5 * _deloadRetries), () {
      if (generation == _generation) _changed();
    });
  }

  /// Starts a deload week today: every report re-plans as a deload.
  Future<void> startDeloadWeek({DateTime? now}) => _saveDeloadWeek(
    const DeloadWeekPlanner().startingOn(now ?? DateTime.now()),
  );

  /// Ends a planned deload week early: from today on, progression is
  /// normal again. The training block it was the last week of is over too.
  Future<void> endDeloadWeek(DeloadWindow week, {DateTime? now}) async {
    try {
      final block = await _reviewStore.trainingBlock();
      if (block?.deloadWeek.start == week.start) {
        await _reviewStore.saveTrainingBlock(null);
      }
    } catch (e) {
      debugPrint('Coach: could not end the training block: $e');
    }
    final today = startOfDay(now ?? DateTime.now());
    if (!today.isAfter(week.start)) {
      try {
        await _reviewStore.removeDeloadWeek(week.start);
      } catch (e) {
        debugPrint('Coach: could not remove a deload week: $e');
        return;
      }
      _changed();
      return;
    }
    await _saveDeloadWeek(DeloadWindow(week.start, today));
  }

  /// The training block the lifter started, or null (also once loaded
  /// with [deloadWeeks], which reads it).
  TrainingBlock? get trainingBlock => _enabled ? _block : null;

  /// Whether the lifter has been through the weeks of a linear block, to
  /// their end, of late.
  bool didLinearBlock(DateTime now) => _service.linearBlocks.any(
    (b) =>
        !now.isBefore(b.end) &&
        calendarDaysBetween(b.start, b.end) == 7 * (b.weeks - 1),
  );

  /// Starts a training block of [weeks] today, with its deload week
  /// planned as the last one. [linear]: fewer reps and more weight by the
  /// week on the main lifts.
  Future<void> startTrainingBlock(
    int weeks, {
    DateTime? now,
    bool linear = false,
  }) async {
    final block = TrainingBlock.startingOn(
      now ?? DateTime.now(),
      weeks,
      linear: linear,
    );
    try {
      final old = await _reviewStore.trainingBlock();
      if (old != null) await _forgetBlockDeload(old, now ?? DateTime.now());
      await _reviewStore.saveTrainingBlock(block);
      await _reviewStore.saveDeloadWeek(block.deloadWeek);
      if (linear) await _reviewStore.saveLinearBlock(LinearBlock.of(block));
    } catch (e) {
      debugPrint('Coach: could not start a training block: $e');
      return;
    }
    _changed();
  }

  /// Ends the training block early. Its deload week is dropped if it hasn't
  /// started yet; a running one ends today, like [endDeloadWeek].
  Future<void> endTrainingBlock({DateTime? now}) async {
    try {
      final block = await _reviewStore.trainingBlock();
      if (block != null) await _forgetBlockDeload(block, now ?? DateTime.now());
      await _reviewStore.saveTrainingBlock(null);
    } catch (e) {
      debugPrint('Coach: could not end the training block: $e');
      return;
    }
    _changed();
  }

  Future<void> _forgetBlockDeload(TrainingBlock block, DateTime now) async {
    final week = block.deloadWeek;
    final today = startOfDay(now);
    if (block.linear) {
      // The weeks done stay known: their sessions stay in the history.
      if (!today.isAfter(block.start)) {
        await _reviewStore.removeLinearBlock(block.start);
      } else if (today.isBefore(week.start)) {
        await _reviewStore.saveLinearBlock(
          LinearBlock(block.start, block.weeks, today),
        );
      }
    }
    if (!today.isAfter(week.start)) {
      await _reviewStore.removeDeloadWeek(week.start);
    } else if (now.isBefore(week.end)) {
      await _reviewStore.saveDeloadWeek(DeloadWindow(week.start, today));
    }
  }

  void _changed() {
    if (_disposed) return;
    _refresh();
    notifyListeners();
  }

  Future<void> _saveDeloadWeek(DeloadWindow week) async {
    try {
      await _reviewStore.saveDeloadWeek(week);
    } catch (e) {
      debugPrint('Coach: could not save a deload week: $e');
      return;
    }
    if (_disposed) return;
    _refresh();
    notifyListeners();
  }

  /// "New best" sets of the same window, loaded with [recentSessions]
  /// (call that first); null until then.
  List<WeekRecord>? recentRecords() => _enabled ? _records : null;

  /// The weekly-review suggestion keys dismissed in the week starting
  /// [weekStart], or null while they load.
  Set<String>? reviewDismissed(DateTime weekStart) {
    if (_dismissedWeek != weekStart) {
      _dismissedWeek = weekStart;
      _dismissedKeys = null;
      scheduleMicrotask(() async {
        try {
          final keys = await _reviewStore.dismissed(weekStart);
          if (_disposed || _dismissedWeek != weekStart) return;
          _dismissedKeys = {...keys, ...?_dismissedKeys};
          notifyListeners();
        } catch (e) {
          debugPrint('Coach: could not read dismissed suggestions: $e');
          if (_disposed || _dismissedWeek != weekStart) return;
          _dismissedKeys ??= {};
          notifyListeners();
        }
      });
    }
    return _dismissedKeys;
  }

  /// Hides a weekly-review suggestion ([ReviewSuggestion.dismissKeys]) for
  /// the rest of the week.
  Future<void> dismissSuggestion(DateTime weekStart, List<String> keys) async {
    if (_dismissedWeek == weekStart) {
      _dismissedKeys = {...?_dismissedKeys, ...keys};
      notifyListeners();
    }
    try {
      for (final key in keys) {
        await _reviewStore.dismiss(weekStart, key);
      }
    } catch (e) {
      debugPrint('Coach: could not save a dismissed suggestion: $e');
    }
  }

  Future<void> _load(String key, Exercise exercise) async {
    if (_loading.contains(key) || _disposed) return;
    _loading.add(key);
    final generation = _generation;
    try {
      final analysis = await _service.analyse(
        exercise,
        unit: _unit,
        defaultBarWeightKg: _defaultBarWeightKg,
        deloadWeeks: await _loadDeloadWeeks(),
        asOf: _asOfs[key],
      );
      if (_disposed) return;
      // Something changed while this loaded: it may be in the old unit, or
      // from a database since replaced. The report shown before stays.
      if (generation == _generation) {
        _analyses[key] = analysis;
        _loadedGeneration[key] = generation;
        _reportsUnseen = true;
      }
    } catch (e) {
      debugPrint('Coach: could not analyse ${exercise.name}: $e');
    } finally {
      _loading.remove(key);
      _showReports();
    }
    final current = _exercises[key];
    if (generation != _generation && _enabled && current != null) {
      await _load(key, current);
    }
  }

  bool _reportsUnseen = false;
  final _sinceShown = Stopwatch();

  /// Tells the screens about new reports: a few at a time while more are on
  /// their way. The Coach tab asks for one per lift, and showing each by
  /// itself rebuilt the whole tab that many times in a row.
  void _showReports() {
    if (!_reportsUnseen || _disposed) return;
    if (_loading.isNotEmpty &&
        _sinceShown.isRunning &&
        _sinceShown.elapsedMilliseconds < 120) {
      return;
    }
    _reportsUnseen = false;
    _sinceShown
      ..reset()
      ..start();
    notifyListeners();
  }

  // The key covers everything about the exercise that changes the maths, so
  // editing it (e.g. switching on the plate calculator) gives a fresh report.
  // A past date ([reportFor]'s asOf) gets its own entry.
  String _key(Exercise e, [DateTime? asOf]) =>
      '${e.id}|${e.isWeightBased}|${e.isRepsBased}|${e.isTimeBased}'
      '|${e.usesPlateCalculator}|${e.barWeightKg}|${e.repsBothSides}'
      '|${e.loadType.name}|${e.ownReps}'
      '${asOf == null ? '' : '@${asOf.toIso8601String()}'}';

  bool isDismissed(int? workoutId, int exerciseId) =>
      _dismissed[workoutId]?.contains(exerciseId) ?? false;

  void dismiss(int? workoutId, int exerciseId) {
    (_dismissed[workoutId] ??= {}).add(exerciseId);
    notifyListeners();
  }

  bool isDeloadStarted(int? workoutId, int exerciseId) =>
      _deloadStarted[workoutId]?.contains(exerciseId) ?? false;

  void startDeload(int? workoutId, int exerciseId) {
    (_deloadStarted[workoutId] ??= {}).add(exerciseId);
    notifyListeners();
  }

  bool isDeloadDeclined(int? workoutId, int exerciseId) =>
      _deloadDeclined[workoutId]?.contains(exerciseId) ?? false;

  void declineDeload(int? workoutId, int exerciseId) {
    (_deloadDeclined[workoutId] ??= {}).add(exerciseId);
    notifyListeners();
  }

  /// The saved rating for [exerciseId] in [workoutId], or null. Looks it
  /// up the first time, so a rebuilt screen still shows the answer.
  CoachRating? ratingFor(int workoutId, int exerciseId) {
    final key = (workoutId, exerciseId);
    if (!_ratings.containsKey(key) && !_ratingsLoading.contains(key)) {
      _ratingsLoading.add(key);
      final epoch = _epoch;
      scheduleMicrotask(() async {
        try {
          final rating = await _service.ratingFor(workoutId, exerciseId);
          if (_disposed || epoch != _epoch) return;
          // A tap that landed while this loaded wins.
          if (!_ratings.containsKey(key)) {
            _ratings[key] = rating;
            notifyListeners();
          }
        } catch (e) {
          debugPrint('Coach: could not read a rating: $e');
        } finally {
          if (epoch == _epoch) _ratingsLoading.remove(key);
        }
      });
    }
    return _ratings[key];
  }

  /// Saves how [suggestion] felt. It reaches the engine once the workout is
  /// completed, which refreshes every report anyway.
  Future<void> rate(
    int workoutId,
    int exerciseId,
    CoachSuggestion suggestion,
    CoachRating rating,
  ) async {
    final key = (workoutId, exerciseId);
    _ratings[key] = rating;
    _changingRating.remove(key);
    notifyListeners();
    try {
      await _service.rate(
        workoutId: workoutId,
        exerciseId: exerciseId,
        feedback: CoachFeedback(
          date: _asOfFor(workoutId) ?? DateTime.now(),
          action: suggestion.action,
          weightKg: suggestion.weightKg,
          repsMin: suggestion.repsMin,
          repsMax: suggestion.repsMax,
          rating: rating,
        ),
      );
    } catch (e) {
      debugPrint('Coach: could not save a rating: $e');
    }
  }

  /// Forgets the rating given for [exerciseId] in [workoutId]: the only set
  /// it could be about was taken back, so the next one is asked about anew.
  Future<void> forgetRating(int workoutId, int exerciseId) async {
    final key = (workoutId, exerciseId);
    // Known to be none, not unknown: a look-up now could find the old one.
    _ratings[key] = null;
    _changingRating.remove(key);
    notifyListeners();
    try {
      await _service.forgetRating(workoutId, exerciseId);
    } catch (e) {
      debugPrint('Coach: could not delete a rating: $e');
    }
  }

  bool isChangingRating(int workoutId, int exerciseId) =>
      _changingRating.contains((workoutId, exerciseId));

  void changeRating(int workoutId, int exerciseId) {
    _changingRating.add((workoutId, exerciseId));
    notifyListeners();
  }

  /// Forgets everything cached per workout after the database was replaced
  /// (a restore, a clear, an Undo): a workout id may now name another
  /// workout, and the review dismissals may have come back from a backup.
  void reset() {
    _epoch++;
    _checkInsLoading.clear();
    _ratingsLoading.clear();
    _evict((_) => true);
    _sessions = null;
    _records = null;
    _sessionsGeneration = null;
    _calibration = null;
    _calibrationGeneration = null;
    _contexts = null;
    _contextsGeneration = null;
    _deloadWeeks = null;
    _deloadWeeksFuture = null;
    _deloadWeeksGeneration = null;
    _plannedWeeks = const [];
    _block = null;
    _ratings.clear();
    _changingRating.clear();
    _sessionReports.clear();
    _checkIns.clear();
    _checkInSkipped.clear();
    _dismissed.clear();
    _deloadStarted.clear();
    _deloadDeclined.clear();
    _dismissedWeek = null;
    _dismissedKeys = null;
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    _deloadRetry?.cancel();
    super.dispose();
  }
}
