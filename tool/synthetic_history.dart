// A made-up PlateLog backup: a seeded, repeatable training history with no
// personal data in it. tool/make_synthetic_history.dart writes it to a file;
// integration_test/perf_test.dart loads a long one into the app.
//
// The default (150 workouts, seed 7, ending 2026-06-30) is
// test/fixtures/synthetic_history.json, the input of CI's coach guard: the
// backtest reports of that file must stay byte-identical, like the real-data
// baselines on the dev box.
//
// tool/synthetic_varied.dart makes the second fixture, with what this one
// lacks: bodyweight, assisted and both-sides lifts, check-ins, templates, a
// planned deload week and varied exercise order.
//
// The lifter trains push / pull / legs three to four times a week. Each lift
// has a strength that drifts up with noise, stalls now and then, and dips
// after the odd week off; the lifter deloads every eighth week or so. Sets
// come out of that strength with fatigue across sets, RPE on most of them,
// warm-ups on barbell lifts, and a rating of the coach now and then.
//
// Change nothing here without regenerating both fixtures:
// test/fixtures/synthetic_history.json and synthetic_backtest*.md (see
// .github/workflows/ci.yml).
import 'dart:math';

import 'package:gym_app/models/exercise.dart';

/// Schema of the rows written below. Older than the app's is fine: the
/// importer fills in later columns.
const _schemaVersion = 15;

/// The fixture's history ends here, so it never depends on today's date.
final defaultSyntheticEnd = DateTime(2026, 6, 30);

/// The app's default categories: name, description, colour.
const syntheticCategories = [
  ('Push', 'Chest, Shoulders, Triceps', 0xFFE57373),
  ('Pull', 'Back, Biceps', 0xFF64B5F6),
  ('Legs', 'Quadriceps, Hamstrings, Glutes, Calves', 0xFF81C784),
  ('Arms', 'Biceps, Triceps, Forearms', 0xFFFFB74D),
  ('Core', 'Abs, Obliques', 0xFFBA68C8),
  ('Full Body', 'Compound movements', 0xFF9575CD),
];

/// Lifts per day, with a starting strength (an e1RM in kg).
const _days = <(String, int, List<(String, double)>)>[
  (
    'Push',
    1,
    [
      ('Bench Press', 80),
      ('Overhead Press', 50),
      ('Dumbbell Press', 30),
      ('Dips', 25),
      ('Tricep Extensions', 30),
    ],
  ),
  (
    'Pull',
    2,
    [
      ('Deadlift', 130),
      ('Lat Pulldown', 70),
      ('Bent-over Row', 75),
      ('Face Pulls', 25),
      ('Bicep Curls', 30),
    ],
  ),
  (
    'Legs',
    3,
    [
      ('Squat', 105),
      ('Romanian Deadlift', 95),
      ('Leg Press', 180),
      ('Leg Curl', 45),
      ('Calf Raises', 90),
    ],
  ),
];

class _Lift {
  _Lift(this.id, this.strength, this.barbell)
    // Plates and light dumbbells or cables move in 2.5 kg, stacks in 5.
    : step = barbell || strength < 60 ? 2.5 : 5.0;
  final int id;
  double strength;
  final bool barbell;
  final double step;
  int stallLeft = 0;
}

double _round(double kg, double step) => max(step, (kg / step).round() * step);

/// The backup as `DatabaseHelper.exportAllTables` would write it: [workouts]
/// workouts ending on [end] (default [defaultSyntheticEnd]).
Map<String, Object?> syntheticBackup({
  int workouts = 150,
  int seed = 7,
  DateTime? end,
}) {
  final rnd = Random(seed);
  final last = end ?? defaultSyntheticEnd;
  final endDay = DateTime(last.year, last.month, last.day);

  final exercises = Exercise.getDefaultExercises();
  final exerciseRows = <Map<String, Object?>>[];
  final idOf = <String, int>{};
  for (var i = 0; i < exercises.length; i++) {
    final row = exercises[i].toMap()..['id'] = i + 1;
    exerciseRows.add(row);
    idOf[exercises[i].name] = i + 1;
  }
  final lifts = <String, _Lift>{
    for (final (_, _, list) in _days)
      for (final (name, strength) in list)
        name: _Lift(
          idOf[name]!,
          strength,
          Exercise.barbellExerciseNames.contains(name),
        ),
  };

  // Training dates, walking back from endDay: 3-4 days a week, a week off
  // about every 10 weeks.
  final dates = <DateTime>[];
  var weekStart = endDay.subtract(Duration(days: endDay.weekday - 1));
  while (dates.length < workouts) {
    if (rnd.nextDouble() >= 0.1) {
      final days = rnd.nextDouble() < 0.6 ? [0, 2, 4] : [0, 1, 3, 5];
      for (final d in days.reversed) {
        final day = weekStart.add(Duration(days: d));
        if (!day.isAfter(endDay) && dates.length < workouts) dates.add(day);
      }
    }
    weekStart = weekStart.subtract(const Duration(days: 7));
  }
  dates.sort();

  final sessions = <Map<String, Object?>>[];
  final sets = <Map<String, Object?>>[];
  final ratings = <Map<String, Object?>>[];
  final weights = <Map<String, Object?>>[];
  var bodyweight = 82.0;
  DateTime? lastDate;
  DateTime? lastWeighIn;

  for (var w = 0; w < dates.length; w++) {
    final date = dates[w].add(Duration(hours: 18, minutes: rnd.nextInt(60)));
    final (dayName, categoryId, dayLifts) = _days[w % _days.length];
    final sessionId = w + 1;
    // Week index from the first workout; every eighth week is a deload.
    final week = dates[w].difference(dates.first).inDays ~/ 7;
    final deload = week % 8 == 7;
    final gap = lastDate == null ? 0 : dates[w].difference(lastDate).inDays;
    lastDate = dates[w];

    var clock = date;
    var setNumber = 0;
    // Four or five lifts: the last one is skipped on short days.
    final count = rnd.nextDouble() < 0.3 ? 4 : 5;
    for (final (name, _) in dayLifts.take(count)) {
      final lift = lifts[name]!;
      if (gap > 9) lift.strength *= 0.97;
      if (lift.stallLeft > 0) {
        lift.stallLeft--;
      } else if (!deload) {
        lift.strength *= 1 + 0.004 + rnd.nextDouble() * 0.008;
        if (rnd.nextDouble() < 0.06) lift.stallLeft = 3 + rnd.nextInt(4);
      }
      final step = lift.step;
      final today = lift.strength * (0.95 + rnd.nextDouble() * 0.1);
      // A working weight for about 8 reps, lighter on a deload.
      final top = _round(today / (1 + 8 / 30) * (deload ? 0.85 : 1), step);

      if (lift.barbell) {
        setNumber++;
        clock = clock.add(const Duration(minutes: 2));
        sets.add({
          'id': sets.length + 1,
          'workoutSessionId': sessionId,
          'exerciseId': lift.id,
          'setNumber': setNumber,
          'weight': _round(top * 0.5, step),
          'reps': 8,
          'timestamp': clock.toIso8601String(),
          'isWarmup': 1,
        });
      }
      final working = deload ? 2 : 2 + rnd.nextInt(2);
      var weight = top;
      for (var s = 0; s < working; s++) {
        // Fatigue costs reps on later sets; sometimes a step comes off.
        if (s > 0 && rnd.nextDouble() < 0.35) {
          weight = _round(weight - step, step);
        }
        final capacity = 30 * (today * (1 - 0.04 * s) / weight - 1);
        final reps = max(
          1,
          (capacity - (deload ? 3 : 0) + rnd.nextInt(3) - 1).round(),
        );
        final rpe = deload
            ? 7.0
            : min(10.0, 8 + (s * 0.5) + rnd.nextInt(3) * 0.5);
        setNumber++;
        clock = clock.add(Duration(minutes: 2 + rnd.nextInt(3)));
        sets.add({
          'id': sets.length + 1,
          'workoutSessionId': sessionId,
          'exerciseId': lift.id,
          'setNumber': setNumber,
          'weight': weight,
          'reps': reps,
          'timestamp': clock.toIso8601String(),
          'isWarmup': 0,
          if (rnd.nextDouble() < 0.7) 'rpe': rpe,
        });
      }
      // A rating now and then, of a plain "same weight" suggestion.
      if (rnd.nextDouble() < 0.08) {
        ratings.add({
          'id': ratings.length + 1,
          'workoutSessionId': sessionId,
          'exerciseId': lift.id,
          'date': date.toIso8601String(),
          'action': 'repeat',
          'weightKg': top,
          'repsMin': 6,
          'repsMax': 10,
          'rating': rnd.nextInt(3) - 1,
        });
      }
    }
    sessions.add({
      'id': sessionId,
      'date': date.toIso8601String(),
      'name': dayName,
      'categoryId': categoryId,
      'duration': clock.difference(date).inMinutes,
      'isCompleted': 1,
    });
    if (lastWeighIn == null || dates[w].difference(lastWeighIn).inDays >= 7) {
      lastWeighIn = dates[w];
      bodyweight += (rnd.nextDouble() - 0.45) * 0.4;
      weights.add({
        'id': weights.length + 1,
        'weight': (bodyweight * 10).round() / 10,
        'date': dates[w].add(const Duration(hours: 7)).toIso8601String(),
      });
    }
  }

  final backup = {
    'exportedAt': endDay.add(const Duration(hours: 21)).toIso8601String(),
    'schemaVersion': _schemaVersion,
    'format': 'gym-tracker-json-export-v1',
    'tables': {
      'user_profiles': [
        {
          'id': 1,
          'name': 'Synthetic lifter',
          'createdDate': dates.first.toIso8601String(),
          'currentWeight': weights.last['weight'],
          'rpeEnabled': 1,
        },
      ],
      'exercise_categories': [
        for (final (i, (name, description, color))
            in syntheticCategories.indexed)
          {
            'id': i + 1,
            'name': name,
            'description': description,
            'colorValue': color,
          },
      ],
      'exercises': exerciseRows,
      'workout_sessions': sessions,
      'exercise_sets': sets,
      'weight_entries': weights,
      // Empty, but every export of this schema has them.
      'workout_templates': const <Map<String, Object?>>[],
      'workout_exercise_groups': const <Map<String, Object?>>[],
      'body_measurements': const <Map<String, Object?>>[],
      'coach_feedback': ratings,
      'readiness': const <Map<String, Object?>>[],
    },
  };
  return backup;
}
