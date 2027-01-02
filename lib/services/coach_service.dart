import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../coach/body_load.dart';
import '../coach/coach_models.dart';
import '../coach/confidence.dart';
import '../coach/deload_week.dart';
import '../coach/progression_engine.dart';
import '../coach/readiness.dart';
import '../coach/today_plan.dart';
import '../coach/training_block.dart';
import '../coach/weekly_review.dart';
import '../coach/workout_context.dart';
import '../metrics/metrics.dart' show isCountedSet;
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
  final ReadinessModel model;

  /// The linear training blocks, running and done (docs/COACH.md § 20). Set
  /// by [CoachProvider] before it asks for anything else.
  List<LinearBlock> linearBlocks = const [];

  /// Counts the changes to what the coach reads. Set by [CoachProvider]: the
  /// whole history, the ratings and the weigh-ins are then read once per
  /// change and not once per question. Null (tools, tests) reads them every
  /// time.
  int? generation;
  final _logged = _PerGeneration<Map<int, _LoggedLift>>();
  final _ratings =
      _PerGeneration<List<({int exerciseId, CoachFeedback feedback})>>();
  final _lifts = _PerGeneration<Map<int, SteeredLift>>();
  final _blocks = _PerGeneration<Map<int, List<LinearBlock>>>();
  final _weighIns = _PerGeneration<List<BodyWeightEntry>>();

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
    final (:logged, :feedback, :others) = generation == null
        ? await _read(exercise.id!, asOf)
        : await _kept(exercise.id!, asOf);
    final at = asOf ?? now ?? DateTime.now();

    // Bodyweight and assisted lifts run on effective load (docs/COACH.md
    // § 16); without a body weight there is nothing to add to.
    BodyLoad? bodyLoad;
    BodyWeightEntry? weighed;
    if (exercise.loadType != LoadType.external) {
      weighed = BodyLoad.bodyWeightEntryAt(at, await _bodyWeights());
      bodyLoad = BodyLoad.of(
        exercise.loadType,
        history: logged,
        bodyWeightKg: weighed?.kg ?? profileBodyWeightKg,
        unit: unit,
        config: engine.config,
        ownReps: exercise.ownReps,
      );
      if (bodyLoad == null) return unsupported();
    }

    final history = bodyLoad?.historyToEngine(logged) ?? logged;
    // Body weight alone can't get lighter or heavier by the week.
    final blocks =
        linearBlocks.isEmpty ||
            exercise.loadType == LoadType.bodyweight && !bodyLoad!.usedAddedLoad
        ? const <LinearBlock>[]
        : (await _blocksByLift())[exercise.id] ?? const <LinearBlock>[];
    final equipment =
        bodyLoad?.equipment ??
        (exercise.usesPlateCalculator
            ? CoachEquipment.plates(
                barWeightKg: exercise.barWeightKg ?? defaultBarWeightKg,
              )
            : const CoachEquipment.stack());
    final ratings = bodyLoad?.feedbackToEngine(feedback) ?? feedback;
    final report = engine.analyze(
      history,
      now: at,
      unit: unit,
      equipment: equipment,
      repsBothSides: exercise.repsBothSides,
      ownReps: exercise.ownReps,
      blocks: blocks,
      feedback: ratings,
      prior: priorFrom(others, engine.config),
      deloadWeeks: deloadWeeks,
    );
    return CoachAnalysis(
      report: bodyLoad?.reportToLogged(report) ?? report,
      engineReport: report,
      history: history,
      equipment: equipment,
      bodyLoad: bodyLoad,
      confidence: const ConfidenceModel().of(
        report,
        topSets: engine.topSets(history),
        now: at,
        ratings: ratings,
        bodyWeight: bodyLoad == null ? null : (date: weighed?.date),
      ),
    );
  }

  /// What [analyse] needs to know of [exerciseId] before [asOf], from the
  /// database: for a tool or a test that asks about one lift.
  Future<_LiftPast> _read(int exerciseId, DateTime? asOf) async => (
    logged: exposuresFromRows(
      await _repository.getExerciseProgressData(
        exerciseId,
        endDate: asOf?.subtract(const Duration(microseconds: 1)),
      ),
    ),
    feedback: await _repository.getCoachFeedback(exerciseId, before: asOf),
    others: await _repository.getRecentCoachRatings(
      excludeExerciseId: exerciseId,
      before: asOf,
    ),
  );

  /// The same out of what is kept for this [generation]. The Coach tab asks
  /// about every lift at once: three queries for each, one after the other,
  /// took longer than reading the whole history, which it needs anyway.
  Future<_LiftPast> _kept(int exerciseId, DateTime? asOf) async {
    bool counts(DateTime date) => asOf == null || date.isBefore(asOf);
    final lifts = await _loggedLifts();
    final ratings = [
      for (final each in await _ratings.of(
        generation,
        _repository.getAllCoachFeedback,
      ))
        if (counts(each.feedback.date)) each,
    ];
    // Nothing above waits once it is there: every lift would be worked out in
    // one go.
    await _breathe();
    final logged = lifts[exerciseId]?.history ?? const <CoachExposure>[];
    return (
      logged: asOf == null
          ? logged
          : [
              for (final each in logged)
                if (counts(each.date)) each,
            ],
      feedback: [
        for (final each in ratings.reversed)
          if (each.exerciseId == exerciseId) each.feedback,
      ],
      others: ratings
          .where(
            (each) =>
                each.exerciseId != exerciseId &&
                each.feedback.action != CoachAction.deload,
          )
          .take(WorkoutRepository.recentRatings)
          .map((each) => each.feedback.rating.value)
          .toList(),
    );
  }

  Future<List<BodyWeightEntry>> _bodyWeights() => _weighIns.of(
    generation,
    () async => [
      for (final e in await _weights.getAllWeightEntries())
        (date: e.date, kg: e.weight),
    ],
  );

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

  /// Off in tests: one that ends in the middle of the coach's work would
  /// leave a timer behind, more often the slower the machine.
  @visibleForTesting
  static bool breathes = true;

  final _sinceBreath = Stopwatch()..start();

  /// Between two lifts' maths: lets a frame through once they have held the
  /// screen up for a few milliseconds.
  Future<void> _breathe() async {
    if (!breathes || _sinceBreath.elapsedMilliseconds < 4) return;
    await Future<void>.delayed(Duration.zero);
    _sinceBreath.reset();
  }

  /// Every steered lift's whole history as it was logged, by exercise id.
  Future<Map<int, _LoggedLift>> _loggedLifts() => _logged.of(
    generation,
    () async {
      final byExercise = <int, List<Map<String, dynamic>>>{};
      for (final row in await _repository.getCoachWorkingSets()) {
        byExercise.putIfAbsent(row['exerciseId'] as int, () => []).add(row);
      }
      final lifts = <int, _LoggedLift>{};
      for (final MapEntry(key: id, value: rows) in byExercise.entries) {
        await _breathe();
        lifts[id] = (
          history: exposuresFromRows(rows),
          loadType: LoadType.fromStored(rows.first['loadType']),
          repsBothSides: rows.first['repsBothSides'] == 1,
          ownReps: Exercise.ownRepsOf(
            rows.first['repMin'] as int?,
            rows.first['repMax'] as int?,
          ),
        );
      }
      return lifts;
    },
  );

  /// The linear blocks each lift went through: the main lifts of the eight
  /// weeks before one started follow it (docs/COACH.md § 20), the same ones to
  /// its end whatever is trained meanwhile.
  Future<Map<int, List<LinearBlock>>> _blocksByLift() =>
      _blocks.of(generation, () async {
        final byLift = <int, List<LinearBlock>>{};
        if (linearBlocks.isEmpty) return byLift;
        final lifts = await _loggedLifts();
        for (final block in linearBlocks) {
          final from = DateTime(
            block.start.year,
            block.start.month,
            block.start.day - todayWindowDays,
          );
          final sessions = <int, TrainedSession>{};
          for (final MapEntry(key: id, value: lift) in lifts.entries) {
            for (final x in lift.history) {
              if (x.date.isBefore(from) || !x.date.isBefore(block.start)) {
                continue;
              }
              (sessions[x.workoutSessionId!] ??= TrainedSession(
                date: x.date,
                name: null,
                workingSets: {},
                workoutId: x.workoutSessionId!,
              )).workingSets[id] = x.sets.length;
            }
          }
          final main = const DeloadWeekPlanner().mainLifts(
            sessions.values.toList(),
            (_) => true,
          );
          for (final id in main) {
            (byLift[id] ??= []).add(block);
          }
        }
        return byLift;
      });

  /// Every steered lift's whole history, on effective load for a bodyweight
  /// or assisted one ([BodyLoad.acrossLifts]; left out without a body
  /// weight), by exercise id.
  Future<Map<int, SteeredLift>> _steeredLifts() =>
      _lifts.of(generation, _readSteeredLifts);

  Future<Map<int, SteeredLift>> _readSteeredLifts() async {
    final lifts = await _loggedLifts();
    final bodyWeights = await _bodyWeights();
    final blocks = await _blocksByLift();
    return {
      for (final MapEntry(key: id, value: lift) in lifts.entries)
        if (BodyLoad.acrossLifts(
              lift.loadType,
              lift.history,
              bodyWeights,
              fallbackKg: profileBodyWeightKg,
            )
            case final history?)
          id: (
            history: history,
            repsBothSides: lift.repsBothSides,
            ownReps: lift.ownReps,
            blocks: blocks[id] ?? const <LinearBlock>[],
          ),
    };
  }

  /// The weeks the history shows were deload weeks across lifts
  /// ([DeloadWeekPlanner.detect] on every steered lift's light sessions).
  Future<List<DeloadWindow>> detectedDeloadWeeks() async {
    final lifts = await _steeredLifts();
    final light = <int, List<DateTime>>{};
    for (final MapEntry(key: id, value: lift) in lifts.entries) {
      await _breathe();
      light[id] = engine.lightSessionDates(
        lift.history,
        repsBothSides: lift.repsBothSides,
        ownReps: lift.ownReps,
        blocks: lift.blocks,
      );
    }
    return const DeloadWeekPlanner().detect(
      lightDates: light,
      sessionDates: {
        for (final MapEntry(key: id, value: lift) in lifts.entries)
          id: [for (final e in lift.history) e.date],
      },
    );
  }

  /// What the lifter's past check-ins say about their low days (docs/
  /// COACH.md § 14): each check-in's workout scored by its lifts' e1RM
  /// against their previous sessions, plus that workout's ratings. What was
  /// lifted in [deloadWeeks] is left out: it was light on purpose.
  Future<ReadinessCalibration> readinessCalibration({
    List<DeloadWindow> deloadWeeks = const [],
  }) async {
    final history = await _repository.getReadinessHistory();
    if (history.isEmpty) return model.calibrate(const []);
    final performances = await workoutPerformances(deloadWeeks: deloadWeeks);
    return model.calibrate([
      for (final (workoutId, checkIn, ratings) in history)
        ReadinessOutcome(
          checkIn: checkIn,
          performance: performances[workoutId],
          ratings: ratings,
        ),
    ]);
  }

  /// How each workout went against the ones before it, by its id
  /// ([ReadinessModel.performances]).
  Future<Map<int, double>> workoutPerformances({
    List<DeloadWindow> deloadWeeks = const [],
  }) async {
    final sessions = <ReadinessSession>[];
    for (final MapEntry(key: id, value: lift)
        in (await _steeredLifts()).entries) {
      await _breathe();
      sessions.addAll(
        engine.readinessSessions(
          exerciseId: id,
          history: lift.history,
          deloadWeeks: deloadWeeks,
          repsBothSides: lift.repsBothSides,
          ownReps: lift.ownReps,
          blocks: lift.blocks,
        ),
      );
    }
    return model.performances(sessions);
  }

  /// Where each lift came in every completed workout and what that has cost
  /// the lifter (docs/COACH.md § 19). [deloadWeeks] are left out of the
  /// comparison, like light sessions.
  Future<ContextHistory> contextHistory({
    List<DeloadWindow> deloadWeeks = const [],
  }) async {
    final muscles = await _repository.getMuscleGroups();
    final orders = <int, List<int>>{};
    for (final set in await _repository.getWorkingSetOrder()) {
      orders.putIfAbsent(set.workoutId, () => []).add(set.exerciseId);
    }
    final past = <int, Map<int, WorkoutContext>>{};
    final setCounts = <int, List<int>>{};
    for (final MapEntry(key: workoutId, value: order) in orders.entries) {
      for (final MapEntry(key: id, value: context) in WorkoutContext.ofWorkout(
        order,
        muscles,
      ).entries) {
        (past[id] ??= {})[workoutId] = context;
        (setCounts[id] ??= []).add(order.where((x) => x == id).length);
      }
    }
    final sessions = <ContextSession>[];
    for (final MapEntry(key: id, value: lift)
        in (await _steeredLifts()).entries) {
      await _breathe();
      sessions.addAll(
        engine.contextSessions(
          exerciseId: id,
          history: lift.history,
          contexts: past[id] ?? const {},
          deloadWeeks: deloadWeeks,
          repsBothSides: lift.repsBothSides,
          ownReps: lift.ownReps,
          blocks: lift.blocks,
        ),
      );
    }
    final contextModel = ContextModel(engine.config.context);
    return ContextHistory(
      muscleGroups: muscles,
      past: past,
      setCounts: setCounts,
      calibration: contextModel.calibrate(contextModel.effects(sessions)),
    );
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

  /// Deletes a rating, when the set it was about is taken back.
  Future<void> forgetRating(int workoutId, int exerciseId) =>
      _repository.deleteCoachRating(workoutId, exerciseId);

  /// Groups progress rows (ordered by workout date, then set number) into
  /// one exposure per workout, without warm-ups.
  static List<CoachExposure> exposuresFromRows(
    List<Map<String, dynamic>> rows,
  ) {
    final byWorkout = <int, List<CoachSet>>{};
    final dates = <int, DateTime>{};
    for (final row in rows) {
      if (!isCountedSet(row['isWarmup'], row['continuesSet'])) continue;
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

/// One lift's history as the whole-history questions read it.
typedef SteeredLift = ({
  List<CoachExposure> history,
  bool repsBothSides,
  OwnReps? ownReps,
  List<LinearBlock> blocks,
});

/// The same as it was logged.
typedef _LoggedLift = ({
  List<CoachExposure> history,
  LoadType loadType,
  bool repsBothSides,
  OwnReps? ownReps,
});

/// What [CoachService.analyse] looks back on: the lift's sessions and
/// ratings, oldest first, and the latest ratings of the other lifts.
typedef _LiftPast = ({
  List<CoachExposure> logged,
  List<CoachFeedback> feedback,
  List<int> others,
});

/// Keeps the last answer until the generation changes. One that failed is
/// asked for again.
class _PerGeneration<T> {
  int? _generation;
  Future<T>? _answer;

  Future<T> of(int? generation, Future<T> Function() read) {
    if (generation == null) return read();
    final kept = _answer;
    if (kept != null && _generation == generation) return kept;
    _generation = generation;
    final answer = _answer = read();
    answer.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_answer, answer)) _answer = null;
      },
    );
    return answer;
  }
}

/// What [CoachService.contextHistory] found: enough to place any lift in
/// today's workout, or in a planned one.
class ContextHistory {
  const ContextHistory({
    required this.muscleGroups,
    required this.past,
    required this.setCounts,
    required this.calibration,
  });

  final Map<int, List<String>> muscleGroups;

  /// Exercise id → workout id → its context there.
  final Map<int, Map<int, WorkoutContext>> past;

  /// Exercise id → its working sets in each workout, oldest first.
  final Map<int, List<int>> setCounts;
  final ContextCalibration calibration;

  /// [exerciseId]'s place after [logged], the exercise of each working set.
  ContextAdjustment adjustment(int exerciseId, Iterable<int> logged) =>
      ContextAdjustment(
        exerciseId: exerciseId,
        today: WorkoutContext.of(exerciseId, logged, muscleGroups),
        past: past[exerciseId] ?? const {},
        calibration: calibration,
      );

  /// The median of the last five workouts' working sets, 3 without any.
  int usualSets(int exerciseId) {
    final counts = setCounts[exerciseId] ?? const [];
    if (counts.isEmpty) return 3;
    final recent = counts.sublist(math.max(0, counts.length - 5))..sort();
    return recent[recent.length ~/ 2];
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
    this.confidence = const Confidence(ConfidenceLevel.low, [
      ConfidenceReason(ConfidenceReasonCode.unsupported),
    ]),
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

  /// How much history stands behind [report]. It never changes it.
  final Confidence confidence;

  /// [engineReport]-space [r] as the lifter logs it.
  CoachReport toLogged(CoachReport r) => bodyLoad?.reportToLogged(r) ?? r;
}
