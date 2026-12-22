import 'dart:math' as math;

import '../coach/body_load.dart';
import '../coach/coach_models.dart';
import '../coach/deload_week.dart';
import '../coach/progression_engine.dart';
import '../coach/readiness.dart';
import '../coach/today_plan.dart';
import '../coach/weekly_review.dart';
import '../models/exercise.dart';
import 'backup_service.dart';
import 'weight_repository.dart';
import 'workout_repository.dart';

/// Feeds an exercise's logged history to the pure [ProgressionEngine].
///
/// Only completed workouts count (that is what [WorkoutRepository.
/// getExerciseProgressData] returns), so the workout in progress never moves
/// its own suggestion. Warm-ups are dropped here; fragments, light sessions
/// and the rest are the engine's business. See docs/COACH.md.
class CoachService {
  CoachService({
    WorkoutRepository? repository,
    WeightRepository? weights,
    this.engine = const ProgressionEngine(),
    this.model = const ReadinessModel(),
  }) : _repository = repository ?? WorkoutRepository(),
       _weights = weights ?? WeightRepository();

  final WorkoutRepository _repository;
  final WeightRepository _weights;

  /// Swapped by [CoachProvider] when the training goal changes.
  ProgressionEngine engine;

  /// The profile's body weight, for bodyweight lifts when none is logged.
  /// Set by [CoachProvider].
  double? profileBodyWeightKg;

  /// Optional rep-range top offset for a peaking [TrainingBlock], set by
  /// [CoachProvider]. Ignored when [asOf] is set (past backfill).
  int blockRepTopOffset = 0;
  final ReadinessModel model;

  /// Cached per-refresh queries so loading N exercises + deload detection +
  /// readiness calibration never re-scans `weight_entries` or `exercise_sets`
  /// multiple times within one refresh cycle.
  Future<List<BodyWeightEntry>>? _weightEntriesFuture;
  Future<List<Map<String, dynamic>>>? _workingSetsFuture;

  void clearCaches() {
    _weightEntriesFuture = null;
    _workingSetsFuture = null;
  }

  void clearWeightCache() => clearCaches();

  Future<List<BodyWeightEntry>> _loadWeightEntries() =>
      _weightEntriesFuture ??= _weights.getAllWeightEntries().then(
        (list) => [for (final e in list) (date: e.date, kg: e.weight)],
      );

  Future<List<Map<String, dynamic>>> _loadWorkingSets() =>
      _workingSetsFuture ??= _repository.getCoachWorkingSets();

  /// True for exercises the coach can steer: weight × reps, not timed.
  static bool supports(Exercise exercise) =>
      exercise.isWeightBased && exercise.isRepsBased && !exercise.isTimeBased;

  Future<CoachReport> reportFor(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
  }) async => (await analyse(
    exercise,
    unit: unit,
    defaultBarWeightKg: defaultBarWeightKg,
    now: now,
  )).report;

  /// The report plus what [ProgressionEngine.nextSet] needs to re-plan the
  /// sets of the workout in progress: the history and the equipment.
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async {
    CoachAnalysis unsupported() => CoachAnalysis(
      report: CoachReport(
        status: CoachStatus.unsupported,
        range: engine.config.defaultRange,
        step: unit == 'lbs' ? 5 : 2.5,
        unit: unit,
        exposures: 0,
        loadType: exercise.loadType,
      ),
    );
    if (!supports(exercise) || exercise.id == null) return unsupported();
    // [asOf]: the plan as it was then, for a workout logged after the fact
    // (plan 3, H3). Only what came before counts, like the backtest's
    // cut-off.
    final rows = await _repository.getExerciseProgressData(
      exercise.id!,
      endDate: asOf?.subtract(const Duration(microseconds: 1)),
    );
    final feedback =
        await _repository.getCoachFeedback(exercise.id!, before: asOf);
    final others = await _repository.getRecentCoachRatings(
      excludeExerciseId: exercise.id!,
      before: asOf,
    );
    final logged = exposuresFromRows(rows);
    final at = asOf ?? now ?? DateTime.now();

    // Body weight at [at]: never peek at future weigh-ins during a backfill
    // ([asOf] != null), matching CoachReplay.
    final allEntries = await _loadWeightEntries();
    final bwEntries = [
      for (final e in allEntries)
        if (asOf == null || !e.date.isAfter(at)) e,
    ];
    final bodyWeightKg = BodyLoad.bodyWeightAt(
      at,
      bwEntries,
      fallbackKg: profileBodyWeightKg,
    );
    final bwWeeklyRate = BodyLoad.weeklyWeightChangeFraction(at, bwEntries);

    // Bodyweight and assisted lifts run on effective load (docs/COACH.md
    // § 16); without a body weight there is nothing to add to.
    BodyLoad? bodyLoad;
    if (exercise.loadType != LoadType.external) {
      bodyLoad = BodyLoad.of(
        exercise.loadType,
        history: logged,
        bodyWeightKg: bodyWeightKg,
        unit: unit,
        config: engine.config,
      );
      if (bodyLoad == null) return unsupported();
    }

    final history = bodyLoad?.historyToEngine(logged) ?? logged;
    // A barbell's plates don't apply to body weight: the ladder is the
    // lifter's own logged steps.
    final equipment = exercise.usesPlateCalculator && bodyLoad == null
        ? CoachEquipment.plates(
            barWeightKg: exercise.barWeightKg ?? defaultBarWeightKg,
          )
        : const CoachEquipment.stack();
    final report = engine.analyze(
      history,
      now: at,
      unit: unit,
      equipment: equipment,
      repsBothSides: exercise.repsBothSides,
      feedback: bodyLoad?.feedbackToEngine(feedback) ?? feedback,
      prior: priorFrom(others, engine.config),
      deloadWeeks: deloadWeeks,
      minWeight: bodyLoad?.minEngineWeightUnit ?? 0,
      repTopOffset: asOf == null ? blockRepTopOffset : 0,
      bodyWeightKg: bodyWeightKg,
      bodyWeightWeeklyRate: bwWeeklyRate,
    );
    return CoachAnalysis(
      report: bodyLoad?.reportToLogged(report) ?? report,
      engineReport: report,
      history: history,
      equipment: equipment,
      bodyLoad: bodyLoad,
    );
  }

  /// Completed workouts of the last [todayWindowDays] days, for the Today hub.
  Future<List<TrainedSession>> recentSessions({DateTime? now}) =>
      _repository.getTrainedSessionsSince(_windowStart(now));

  /// "New best" sets of the same window, for the weekly review.
  Future<List<WeekRecord>> recentRecords({DateTime? now}) async => [
    for (final row in await _repository.getPersonalRecordsSince(
      _windowStart(now),
    ))
      WeekRecord(
        date: DateTime.parse(row['date'] as String),
        exerciseId: (row['exerciseId'] as num).toInt(),
        exerciseName: row['exerciseName'] as String?,
        weightKg: (row['weight'] as num?)?.toDouble() ?? 0,
        reps: (row['reps'] as num?)?.toInt() ?? 0,
        loadType: LoadType.fromStored(row['loadType']),
      ),
  ];

  static DateTime _windowStart(DateTime? now) {
    final today = now ?? DateTime.now();
    return DateTime(today.year, today.month, today.day - todayWindowDays);
  }

  /// The weeks the history shows were deload weeks across lifts
  /// ([DeloadWeekPlanner.detect] on every steered lift's light sessions).
  /// Non-external lifts are mapped through [BodyLoad] so assisted progress
  /// never masquerades as a light session.
  Future<List<DeloadWindow>> detectedDeloadWeeks() async {
    final byExercise = <int, List<Map<String, dynamic>>>{};
    final loadTypes = <int, LoadType>{};
    for (final row in await _loadWorkingSets()) {
      final id = row['exerciseId'] as int;
      byExercise.putIfAbsent(id, () => []).add(row);
      loadTypes[id] ??= LoadType.fromStored(row['loadType']);
    }
    final hasBodyLoad = loadTypes.values.any((t) => t != LoadType.external);
    final bwEntries = hasBodyLoad
        ? await _loadWeightEntries()
        : const <BodyWeightEntry>[];
    final light = <int, List<DateTime>>{};
    final sessions = <int, List<DateTime>>{};
    byExercise.forEach((id, rows) {
      final logged = exposuresFromRows([
        for (final r in rows) {...r, 'workoutDate': r['date']},
      ]);
      if (logged.isEmpty) return;
      final type = loadTypes[id] ?? LoadType.external;
      List<CoachExposure> history = logged;
      if (type != LoadType.external) {
        final bw = BodyLoad.bodyWeightAt(
          logged.last.date,
          bwEntries,
          fallbackKg: profileBodyWeightKg,
        );
        final load = BodyLoad.of(
          type,
          history: logged,
          bodyWeightKg: bw,
          unit: 'kg',
          config: engine.config,
        );
        if (load == null) return;
        history = load.historyToEngine(logged);
      }
      sessions[id] = [for (final e in history) e.date];
      light[id] = engine.lightSessionDates(history);
    });
    return const DeloadWeekPlanner().detect(
      lightDates: light,
      sessionDates: sessions,
    );
  }

  /// What the lifter's past check-ins say about their low days (docs/
  /// COACH.md § 14): each check-in's workout scored by its lifts' e1RM
  /// against their previous sessions (on effective load and per-side reps),
  /// plus that workout's ratings.
  Future<ReadinessCalibration> readinessCalibration() async {
    final history = await _repository.getReadinessHistory();
    if (history.isEmpty) return model.calibrate(const []);
    final rows = await _loadWorkingSets();
    final hasBodyLoad = rows.any(
      (r) => LoadType.fromStored(r['loadType']) != LoadType.external,
    );
    final bwEntries = hasBodyLoad
        ? await _loadWeightEntries()
        : const <BodyWeightEntry>[];
    final sets = <(int, int), List<CoachSet>>{};
    final dates = <int, DateTime>{};
    final bothSides = <int, bool>{};
    final loadTypes = <int, LoadType>{};
    for (final row in rows) {
      final workoutId = row['workoutId'] as int;
      final exerciseId = row['exerciseId'] as int;
      dates[workoutId] ??= DateTime.parse(row['date'] as String);
      bothSides[exerciseId] ??= row['repsBothSides'] == 1;
      loadTypes[exerciseId] ??= LoadType.fromStored(row['loadType']);
      sets
          .putIfAbsent((workoutId, exerciseId), () => [])
          .add(
            CoachSet(
              weightKg: (row['weight'] as num?)?.toDouble() ?? 0,
              reps: (row['reps'] as num?)?.toInt() ?? 0,
              rpe: (row['rpe'] as num?)?.toDouble(),
            ),
          );
    }
    // One reference body weight per non-external exercise so scale noise
    // never masquerades as strength change between sessions.
    final refBw = <int, double?>{};
    final latestDateByEx = <int, DateTime>{};
    for (final (workoutId, exerciseId) in sets.keys) {
      final d = dates[workoutId]!;
      final prev = latestDateByEx[exerciseId];
      if (prev == null || d.isAfter(prev)) latestDateByEx[exerciseId] = d;
    }
    for (final MapEntry(key: exerciseId, value: type) in loadTypes.entries) {
      if (type == LoadType.external) continue;
      final refDate = latestDateByEx[exerciseId];
      if (refDate == null) continue;
      refBw[exerciseId] = BodyLoad.bodyWeightAt(
        refDate,
        bwEntries,
        fallbackKg: profileBodyWeightKg,
      );
    }

    final sessions = <ReadinessSession>[];
    for (final MapEntry(key: (workoutId, exerciseId), value: list)
        in sets.entries) {
      final type = loadTypes[exerciseId] ?? LoadType.external;
      List<CoachSet> effective = list;
      if (type != LoadType.external) {
        final bw = refBw[exerciseId];
        if (bw == null) continue;
        final load = BodyLoad(type: type, bodyWeightKg: bw, unit: 'kg');
        effective = load.setsToEngine(list);
      }
      sessions.add(
        ReadinessSession(
          workoutId: workoutId,
          exerciseId: exerciseId,
          date: dates[workoutId]!,
          sets: effective,
          repsBothSides: bothSides[exerciseId] ?? false,
        ),
      );
    }
    return model.calibrate([
      for (final (workoutId, checkIn, ratings) in history)
        ReadinessOutcome(
          checkIn: checkIn,
          performance: model.performance(workoutId, sessions),
          ratings: ratings,
        ),
    ]);
  }

  /// The check-in of [workoutId], if one was given.
  Future<ReadinessCheckIn?> readinessFor(int workoutId) =>
      _repository.getReadiness(workoutId);

  Future<void> saveReadiness(int workoutId, ReadinessCheckIn checkIn) =>
      _repository.saveReadiness(workoutId, checkIn);

  /// Forgets the ratings of [exerciseId], or of every exercise when null.
  /// Settings → Backups can undo it.
  Future<int> resetLearned({int? exerciseId}) =>
      BackupService.resetCoachUndoable(exerciseId: exerciseId);

  /// How many ratings [exerciseId] has, or all exercises when null.
  Future<int> ratingCount({int? exerciseId}) =>
      _repository.countCoachFeedback(exerciseId: exerciseId);

  /// Half of what the lifter's ratings on other exercises would make the
  /// calibration: a new exercise leans the way the others do, gently.
  static double priorFrom(List<int> ratings, CoachConfig config) {
    if (ratings.isEmpty) return 0;
    final mean = ratings.reduce((a, b) => a + b) / ratings.length;
    final confidence = math.min(1.0, ratings.length / config.feedbackFullCount);
    return 0.5 * 2 * mean * confidence;
  }

  /// The lifter's rating of [exerciseId] in [workoutId], if any.
  Future<CoachRating?> ratingFor(int workoutId, int exerciseId) =>
      _repository.getCoachRating(workoutId, exerciseId);

  /// Saves (or replaces) a rating. It counts once the workout is completed.
  Future<void> rate({
    required int workoutId,
    required int exerciseId,
    required CoachFeedback feedback,
  }) => _repository.upsertCoachFeedback(
    workoutSessionId: workoutId,
    exerciseId: exerciseId,
    feedback: feedback,
  );

  /// Groups progress rows (ordered by workout date, then set number) into
  /// one exposure per workout, without warm-ups.
  static List<CoachExposure> exposuresFromRows(
    List<Map<String, dynamic>> rows,
  ) {
    final byWorkout = <int, List<CoachSet>>{};
    final dates = <int, DateTime>{};
    for (final row in rows) {
      if (row['isWarmup'] == 1) continue;
      final workoutId = row['workoutId'] as int;
      dates[workoutId] ??= DateTime.parse(row['workoutDate'] as String);
      byWorkout
          .putIfAbsent(workoutId, () => [])
          .add(
            CoachSet(
              weightKg: (row['weight'] as num?)?.toDouble() ?? 0,
              reps: (row['reps'] as num?)?.toInt() ?? 0,
              rpe: (row['rpe'] as num?)?.toDouble(),
            ),
          );
    }
    return [
      for (final entry in byWorkout.entries)
        CoachExposure(
          date: dates[entry.key]!,
          sets: entry.value,
          workoutSessionId: entry.key,
        ),
    ];
  }
}

/// What [CoachService.analyse] found for one exercise.
class CoachAnalysis {
  const CoachAnalysis({
    required this.report,
    CoachReport? engineReport,
    this.history = const [],
    this.equipment = const CoachEquipment.stack(),
    this.bodyLoad,
  }) : engineReport = engineReport ?? report;

  /// What the lifter sees: weights as logged.
  final CoachReport report;

  /// [report] as the engine made it. The same object except for a
  /// bodyweight or assisted lift, where its weights are effective load:
  /// the readiness shift and the next set work on this one.
  final CoachReport engineReport;

  /// Completed workouts only, warm-ups dropped; on effective load when
  /// [bodyLoad] is set.
  final List<CoachExposure> history;
  final CoachEquipment equipment;

  /// Set for a bodyweight or assisted lift with a known body weight.
  final BodyLoad? bodyLoad;

  /// [engineReport]-space [r] as the lifter logs it.
  CoachReport toLogged(CoachReport r) => bodyLoad?.reportToLogged(r) ?? r;
}
