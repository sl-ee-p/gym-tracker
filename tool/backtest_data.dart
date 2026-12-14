// Loads a PlateLog backup for tool/coach_backtest.dart: every weight × reps
// exercise with its non-warm-up sets grouped into one exposure per completed
// workout (in logged order), plus the coach ratings.
import 'dart:convert';
import 'dart:io';

import 'package:gym_app/coach/coach_models.dart';

class BacktestExercise {
  BacktestExercise(
    this.id,
    this.name,
    this.equipment, {
    this.loadType = LoadType.external,
  });
  final int id;
  final String name;
  final CoachEquipment equipment;

  /// As stored (schema v17); older backups are all external. Only
  /// `--bodyweight` reads it.
  final LoadType loadType;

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
      if (s['isWarmup'] == 1) continue;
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
}
