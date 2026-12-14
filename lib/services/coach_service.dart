import 'dart:math' as math;

import '../coach/coach_models.dart';
import '../coach/deload_week.dart';
import '../coach/progression_engine.dart';
import '../coach/readiness.dart';
import '../coach/today_plan.dart';
import '../coach/weekly_review.dart';
import '../models/exercise.dart';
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
    this.engine = const ProgressionEngine(),
    this.model = const ReadinessModel(),
  }) : _repository = repository ?? WorkoutRepository();

  final WorkoutRepository _repository;

  /// Swapped by [CoachProvider] when the training goal changes.
  ProgressionEngine engine;
  final ReadinessModel model;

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
    if (!supports(exercise) || exercise.id == null) {
      return CoachAnalysis(
        report: CoachReport(
          status: CoachStatus.unsupported,
          range: engine.config.defaultRange,
          step: unit == 'lbs' ? 5 : 2.5,
          unit: unit,
          exposures: 0,
        ),
      );
    }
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
    final history = exposuresFromRows(rows);
    final equipment = exercise.usesPlateCalculator
        ? CoachEquipment.plates(
            barWeightKg: exercise.barWeightKg ?? defaultBarWeightKg,
          )
        : const CoachEquipment.stack();
    return CoachAnalysis(
      report: engine.analyze(
        history,
        now: asOf ?? now ?? DateTime.now(),
        unit: unit,
        equipment: equipment,
        repsBothSides: exercise.repsBothSides,
        feedback: feedback,
        prior: priorFrom(others, engine.config),
        deloadWeeks: deloadWeeks,
      ),
      history: history,
      equipment: equipment,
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
      ),
  ];

  static DateTime _windowStart(DateTime? now) {
    final today = now ?? DateTime.now();
    return DateTime(today.year, today.month, today.day - todayWindowDays);
  }

  /// The weeks the history shows were deload weeks across lifts
  /// ([DeloadWeekPlanner.detect] on every steered lift's light sessions).
  Future<List<DeloadWindow>> detectedDeloadWeeks() async {
    final byExercise = <int, List<Map<String, dynamic>>>{};
    for (final row in await _repository.getCoachWorkingSets()) {
      byExercise.putIfAbsent(row['exerciseId'] as int, () => []).add(row);
    }
    final light = <int, List<DateTime>>{};
    final sessions = <int, List<DateTime>>{};
    byExercise.forEach((id, rows) {
      final history = exposuresFromRows([
        for (final r in rows) {...r, 'workoutDate': r['date']},
      ]);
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
  /// against their previous sessions, plus that workout's ratings.
  Future<ReadinessCalibration> readinessCalibration() async {
    final history = await _repository.getReadinessHistory();
    if (history.isEmpty) return model.calibrate(const []);
    final sets = <(int, int), List<CoachSet>>{};
    final dates = <int, DateTime>{};
    for (final row in await _repository.getCoachWorkingSets()) {
      final workoutId = row['workoutId'] as int;
      dates[workoutId] ??= DateTime.parse(row['date'] as String);
      sets
          .putIfAbsent((workoutId, row['exerciseId'] as int), () => [])
          .add(
            CoachSet(
              weightKg: (row['weight'] as num?)?.toDouble() ?? 0,
              reps: (row['reps'] as num?)?.toInt() ?? 0,
            ),
          );
    }
    final sessions = [
      for (final MapEntry(key: (workoutId, exerciseId), value: list)
          in sets.entries)
        ReadinessSession(
          workoutId: workoutId,
          exerciseId: exerciseId,
          date: dates[workoutId]!,
          sets: list,
        ),
    ];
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
  Future<int> resetLearned({int? exerciseId}) =>
      _repository.deleteCoachFeedback(exerciseId: exerciseId);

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
        CoachExposure(date: dates[entry.key]!, sets: entry.value),
    ];
  }
}

/// What [CoachService.analyse] found for one exercise.
class CoachAnalysis {
  const CoachAnalysis({
    required this.report,
    this.history = const [],
    this.equipment = const CoachEquipment.stack(),
  });

  final CoachReport report;

  /// Completed workouts only, warm-ups dropped.
  final List<CoachExposure> history;
  final CoachEquipment equipment;
}
