// Loads a PlateLog backup for tool/coach_backtest.dart: every weight × reps
// exercise with its non-warm-up sets grouped into one exposure per completed
// workout (in logged order), plus the coach ratings; and what the Today hub
// reads (workouts, records, templates, planned deload weeks).
import 'dart:convert';
import 'dart:io';

import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/weekly_review.dart';
import 'package:gym_app/coach/workout_context.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/workout_template.dart';

/// Where an exercise came in its workout, from the working sets logged before
/// its own first one (in a superset, only those before it started).
typedef WorkoutPlace = ({int position, int sameMuscleSets});

/// Where a backup's prefs keep the planned deload weeks:
/// CoachReviewStore.deloadKey, which this pure-Dart tool can't import.
const deloadWeeksPref = 'coach_deload_weeks';

class BacktestExercise {
  BacktestExercise(
    this.id,
    this.name,
    this.equipment, {
    this.loadType = LoadType.external,
    this.repsBothSides = false,
    this.ownReps,
    this.archived = false,
  });
  final int id;
  final String name;
  final CoachEquipment equipment;

  /// As stored (schema v17); older backups are all external. The session
  /// and `--sets` reports ignore it.
  final LoadType loadType;

  /// Only the replay of the app's reports (tool/coach_replay.dart) reads
  /// these.
  final bool repsBothSides;

  /// The lifter's own range (schema v20).
  final OwnReps? ownReps;
  final bool archived;

  /// Sorted by date.
  final List<CoachExposure> exposures = [];
}

class BacktestRating {
  const BacktestRating(this.exerciseId, this.workoutId, this.feedback);
  final int exerciseId;
  final int workoutId;

  /// Dated with its workout, as the app's repository does.
  final CoachFeedback feedback;
}

class BacktestData {
  BacktestData._(
    this.backup,
    this.exercises,
    this.last,
    this.workoutOf,
    this.ratings,
  );

  factory BacktestData.load(String path) {
    final backup = jsonDecode(File(path).readAsStringSync()) as Map;
    final tables = backup['tables'] as Map;
    final profile = (tables['user_profiles'] as List).cast<Map>().firstOrNull;
    final defaultBar =
        (profile?['defaultBarWeightKg'] as num?)?.toDouble() ?? 20;

    final exercises = <int, BacktestExercise>{};
    for (final e in (tables['exercises'] as List).cast<Map>()) {
      final weighted =
          e['isWeightBased'] == 1 &&
          e['isRepsBased'] == 1 &&
          e['isTimeBased'] != 1;
      if (!weighted) continue;
      exercises[e['id'] as int] = BacktestExercise(
        e['id'] as int,
        e['name'] as String,
        e['usesPlateCalculator'] == 1
            ? CoachEquipment.plates(
                barWeightKg:
                    (e['barWeightKg'] as num?)?.toDouble() ?? defaultBar,
              )
            : const CoachEquipment.stack(),
        loadType: LoadType.fromStored(e['loadType']),
        repsBothSides: e['repsBothSides'] == 1,
        ownReps: Exercise.fromMap(e.cast()).ownReps,
        archived: e['archivedAt'] != null,
      );
    }
    final sessions = <int, DateTime>{
      for (final w in (tables['workout_sessions'] as List).cast<Map>())
        if (w['isCompleted'] == 1) w['id'] as int: DateTime.parse(w['date']),
    };

    // Group working sets by (exercise, session), in logged order.
    final grouped = <int, Map<int, List<Map>>>{};
    final sets = (tables['exercise_sets'] as List).cast<Map>()
      ..sort((a, b) => (a['timestamp'] as String).compareTo(b['timestamp']));
    for (final s in sets) {
      final ex = s['exerciseId'] as int, ws = s['workoutSessionId'] as int;
      if (!exercises.containsKey(ex) || !sessions.containsKey(ws)) continue;
      if (s['isWarmup'] == 1 || s['continuesSet'] == 1) continue;
      grouped.putIfAbsent(ex, () => {}).putIfAbsent(ws, () => []).add(s);
    }
    final workoutOf = Map<CoachExposure, int>.identity();
    DateTime last = DateTime(1970);
    for (final MapEntry(key: ex, value: bySession) in grouped.entries) {
      for (final MapEntry(key: ws, value: list) in bySession.entries) {
        final date = sessions[ws]!;
        if (date.isAfter(last)) last = date;
        final exposure = CoachExposure(
          date: date,
          workoutSessionId: ws,
          sets: [
            for (final s in list)
              CoachSet(
                weightKg: (s['weight'] as num?)?.toDouble() ?? 0,
                reps: (s['reps'] as int?) ?? 0,
                rpe: (s['rpe'] as num?)?.toDouble(),
              ),
          ],
        );
        workoutOf[exposure] = ws;
        exercises[ex]!.exposures.add(exposure);
      }
    }
    for (final e in exercises.values) {
      e.exposures.sort((a, b) => a.date.compareTo(b.date));
    }

    final ratings = <BacktestRating>[
      for (final r
          in ((tables['coach_feedback'] as List?) ?? const []).cast<Map>())
        if (sessions.containsKey(r['workoutSessionId']))
          BacktestRating(
            r['exerciseId'] as int,
            r['workoutSessionId'] as int,
            CoachFeedback(
              date: sessions[r['workoutSessionId']]!,
              action: CoachAction.values.firstWhere(
                (a) => a.name == r['action'],
                orElse: () => CoachAction.repeat,
              ),
              weightKg: (r['weightKg'] as num).toDouble(),
              repsMin: (r['repsMin'] as num).toInt(),
              repsMax: (r['repsMax'] as num).toInt(),
              rating: CoachRating.fromValue((r['rating'] as num).toInt()),
              workoutSessionId: r['workoutSessionId'] as int,
            ),
          ),
    ];
    return BacktestData._(backup, exercises, last, workoutOf, ratings);
  }

  final Map backup;
  final Map<int, BacktestExercise> exercises;

  /// The latest completed workout with a coached exercise.
  final DateTime last;

  /// The workout id behind each exposure.
  final Map<CoachExposure, int> workoutOf;
  final List<BacktestRating> ratings;

  /// The backup's body-weight log, oldest first.
  List<({DateTime date, double kg})> get bodyWeights {
    final rows =
        ((backup['tables'] as Map)['weight_entries'] as List?) ?? const [];
    return [
      for (final r in rows.cast<Map>())
        (
          date: DateTime.parse(r['date'] as String),
          kg: (r['weight'] as num).toDouble(),
        ),
    ]..sort((a, b) => a.date.compareTo(b.date));
  }

  List<Map> _table(String name) =>
      (((backup['tables'] as Map)[name] as List?) ?? const []).cast<Map>();

  /// The profile's body weight, for when none is logged.
  late final double? profileBodyWeightKg =
      (_table('user_profiles').firstOrNull?['currentWeight'] as num?)
          ?.toDouble();

  /// The "rotate my templates" setting.
  late final bool templateRotation =
      _table('user_profiles').firstOrNull?['templateRotation'] == 1;

  /// Every exercise, coached or not.
  late final Map<int, Exercise> library = {
    for (final e in _table('exercises'))
      e['id'] as int: Exercise.fromMap(e.cast<String, dynamic>()),
  };

  /// Every completed workout with a working set of any exercise, oldest
  /// first: WorkoutRepository.getTrainedSessionsSince over all time.
  late final List<TrainedSession> sessions = () {
    final working = <int, Map<int, int>>{};
    for (final s in _table('exercise_sets')) {
      if (s['isWarmup'] == 1 || s['continuesSet'] == 1) continue;
      working
          .putIfAbsent(s['workoutSessionId'] as int, () => {})
          .update(s['exerciseId'] as int, (n) => n + 1, ifAbsent: () => 1);
    }
    return [
      for (final w in _table('workout_sessions'))
        if (w['isCompleted'] == 1 && working[w['id']] != null)
          TrainedSession(
            date: DateTime.parse(w['date'] as String),
            name: w['name'] as String?,
            workingSets: working[w['id']]!,
            workoutId: w['id'] as int,
            templateId: w['templateId'] as int?,
          ),
    ]..sort((a, b) => a.date.compareTo(b.date));
  }();

  /// Each completed workout's readiness check-in, dated with its workout as
  /// the app's repository does.
  late final Map<int, ReadinessCheckIn> checkIns = () {
    final dates = _completed;
    return {
      for (final r in _table('readiness'))
        if (dates[r['workoutSessionId']] case final date?)
          r['workoutSessionId'] as int: ReadinessCheckIn(
            date: date,
            sleep: (r['sleep'] as num).toInt(),
            soreness: (r['soreness'] as num).toInt(),
            energy: (r['energy'] as num).toInt(),
          ),
    };
  }();

  Map<Object?, DateTime> get _completed => {
    for (final w in _table('workout_sessions'))
      if (w['isCompleted'] == 1) w['id']: DateTime.parse(w['date'] as String),
  };

  /// The place of each exercise in each workout, by (workout id, exercise
  /// id). Every exercise counts, coached or not, and warm-ups never do. Two
  /// exercises share a muscle when their lists, as they are now, have a
  /// group in common.
  late final Map<(int, int), WorkoutPlace> places = () {
    final sets =
        [
          for (final s in _table('exercise_sets'))
            if (s['isWarmup'] != 1 && s['continuesSet'] != 1) s,
        ]..sort((a, b) {
          final byTime = (a['timestamp'] as String).compareTo(b['timestamp']);
          return byTime != 0
              ? byTime
              : (a['id'] as int).compareTo(b['id'] as int);
        });
    final before = <int, Map<int, int>>{};
    final places = <(int, int), WorkoutPlace>{};
    for (final s in sets) {
      final workout = s['workoutSessionId'] as int;
      final exercise = s['exerciseId'] as int;
      final counts = before.putIfAbsent(workout, () => {});
      if (!counts.containsKey(exercise)) {
        final groups = {...?library[exercise]?.muscleGroups};
        places[(workout, exercise)] = (
          position: counts.length + 1,
          sameMuscleSets: [
            for (final MapEntry(key: id, value: n) in counts.entries)
              if (library[id]?.muscleGroups.any(groups.contains) ?? false) n,
          ].fold(0, (a, b) => a + b),
        );
      }
      counts.update(exercise, (n) => n + 1, ifAbsent: () => 1);
    }
    return places;
  }();

  /// The context of each exercise in each workout, by workout id: what
  /// CoachService.contextHistory reads.
  late final Map<int, Map<int, WorkoutContext>> contexts = () {
    final sets =
        [
          for (final s in _table('exercise_sets'))
            if (s['isWarmup'] != 1 && s['continuesSet'] != 1) s,
        ]..sort((a, b) {
          final byTime = (a['timestamp'] as String).compareTo(b['timestamp']);
          return byTime != 0
              ? byTime
              : (a['id'] as int).compareTo(b['id'] as int);
        });
    final logged = <int, List<int>>{};
    for (final s in sets) {
      logged
          .putIfAbsent(s['workoutSessionId'] as int, () => [])
          .add(s['exerciseId'] as int);
    }
    final muscles = {
      for (final e in library.entries) e.key: e.value.muscleGroups,
    };
    return {
      for (final MapEntry(key: id, value: list) in logged.entries)
        id: WorkoutContext.ofWorkout(list, muscles),
    };
  }();

  /// The sets flagged "New best", oldest first.
  late final List<WeekRecord> records = () {
    final dates = _completed;
    final flagged = [
      for (final s in _table('exercise_sets'))
        if (s['isPersonalRecord'] == 1 && dates[s['workoutSessionId']] != null)
          s,
    ]..sort((a, b) => '${a['timestamp']}'.compareTo('${b['timestamp']}'));
    return [
      for (final s in flagged)
        WeekRecord(
          date: dates[s['workoutSessionId']]!,
          exerciseId: s['exerciseId'] as int,
          exerciseName: library[s['exerciseId']]?.name,
          weightKg: (s['weight'] as num?)?.toDouble() ?? 0,
          reps: (s['reps'] as num?)?.toInt() ?? 0,
          loadType: library[s['exerciseId']]?.loadType ?? LoadType.external,
        ),
    ];
  }();

  /// The templates as the Today hub sees them, in the app's order.
  late final List<PlanTemplate> templates = () {
    final rows =
        [
          for (final t in _table('workout_templates'))
            WorkoutTemplate.fromMap(t.cast<String, dynamic>()),
        ]..sort((a, b) {
          final x = a.sortOrder, y = b.sortOrder;
          if (x != null && y != null) return x.compareTo(y);
          if (x != null || y != null) return x != null ? -1 : 1;
          return b.createdDate.compareTo(a.createdDate);
        });
    return [
      for (final t in rows)
        PlanTemplate(
          id: t.id!,
          name: t.name,
          exerciseIds: [
            for (final id in t.exerciseIds)
              if (library[id]?.isArchived == false) id,
          ],
        ),
    ];
  }();

  /// The deload weeks the lifter started (in backups since 1.8.0).
  late final List<DeloadWindow> plannedDeloadWeeks = [
    for (final entry
        in ((backup['prefs'] as Map?)?[deloadWeeksPref] as List?) ?? const [])
      if ('$entry'.split('|') case [final start, final end])
        if (DateTime.parse(end).isAfter(DateTime.parse(start)))
          DeloadWindow(DateTime.parse(start), DateTime.parse(end)),
  ]..sort((a, b) => a.start.compareTo(b.start));
}
