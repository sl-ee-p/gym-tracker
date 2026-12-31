// The coach guard's second made-up backup, with what synthetic_history.dart
// lacks (roadmap P3-M1). No personal data; written by
// `dart run tool/make_synthetic_history.dart --varied`.
//
// 32 weeks ending on [defaultSyntheticEnd], up to four templates a week:
// - bodyweight lifts (pull-ups that end up belted, dips with a belt, push-ups
//   that never are), an assisted lift and two logged as both sides' reps;
// - the same lift sometimes first and sometimes after same-muscle work, which
//   costs it reps, so the order is there to be found (P3-M6);
// - check-ins, whose bad days cost strength;
// - a light week nobody planned, a planned deload week (from a Wednesday, so
//   it covers parts of two calendar weeks) after a plateau, two weeks off, a
//   week with one workout and one without legs;
// - lifts that can't get lighter: in a light week the pull-ups go without the
//   belt and stop at the bottom of the range, and curls with an empty bar lose
//   reps only, while the push-ups go on as always (engine version 6).
//
// The lifter progresses like most: last time's weight, a step more once the
// reps are there, a step less when they aren't. Unlike the first fixture this
// one has the current schema, record flags and the coach's prefs, as today's
// export of the app does.
//
// Change nothing here without regenerating test/fixtures/synthetic_varied.json
// and the synthetic_varied_*.md reports (see .github/workflows/ci.yml).
import 'dart:math';

import 'package:gym_app/metrics/metrics.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/utils/personal_records.dart';

import 'backtest_data.dart' show deloadWeeksPref;
import 'synthetic_history.dart';

const _schemaVersion = 17;
const _weeks = 32;

/// Weeks that aren't business as usual, counted from the first (0).
const _soloWeek = 8;
const _lightWeek = 11;
const _offWeeks = {15, 16};
const _noLegsWeek = 20;
const _plateauFrom = 21;
const _deloadWeek = 27;

/// What each lift starts at: the e1RM in kg (of the load on top of nothing
/// for an external lift, body weight included otherwise; per side for a
/// both-sides lift), the first working weight as logged, and the step.
const _lifts = <String, ({double e1rm, double weight, double step})>{
  'Bench Press': (e1rm: 88, weight: 65, step: 2.5),
  'Incline Bench Press': (e1rm: 74, weight: 55, step: 2.5),
  'Dips': (e1rm: 118, weight: 5, step: 2.5),
  'Push-ups': (e1rm: 118, weight: 0, step: 0),
  'Tricep Extensions': (e1rm: 36, weight: 27.5, step: 2.5),
  'Pull-ups': (e1rm: 107, weight: 0, step: 2.5),
  'Assisted Pull-up': (e1rm: 68, weight: 30, step: 5),
  'Single-arm Row': (e1rm: 40, weight: 30, step: 2),
  'Lat Pulldown': (e1rm: 78, weight: 60, step: 5),
  'Bicep Curls': (e1rm: 34, weight: 25, step: 2.5),
  'Squat': (e1rm: 118, weight: 90, step: 2.5),
  'Romanian Deadlift': (e1rm: 108, weight: 80, step: 2.5),
  'Leg Press': (e1rm: 200, weight: 150, step: 10),
  'Bulgarian Split Squat': (e1rm: 28, weight: 20, step: 2),
  'Calf Raises': (e1rm: 100, weight: 75, step: 5),
  'Overhead Press': (e1rm: 56, weight: 42.5, step: 2.5),
  'Face Pulls': (e1rm: 32, weight: 22.5, step: 2.5),
};

const _loadTypes = {
  'Dips': LoadType.bodyweight,
  'Push-ups': LoadType.bodyweight,
  'Pull-ups': LoadType.bodyweight,
  'Assisted Pull-up': LoadType.assisted,
};
const _bothSides = {'Single-arm Row', 'Bulgarian Split Squat'};

/// The most pull-ups in a light week: the bottom of their range.
const _easyPullUps = 5;

/// The templates in rotation order, with the weekday they fall on. The first
/// three exercises are the ones that swap places.
const _templates = <(String, int, int, List<String>)>[
  (
    'Chest and triceps',
    1,
    DateTime.monday,
    [
      'Bench Press',
      'Incline Bench Press',
      'Dips',
      'Push-ups',
      'Tricep Extensions',
    ],
  ),
  (
    'Back and biceps',
    2,
    DateTime.tuesday,
    [
      'Pull-ups',
      'Single-arm Row',
      'Lat Pulldown',
      'Assisted Pull-up',
      'Bicep Curls',
    ],
  ),
  (
    'Legs',
    3,
    DateTime.thursday,
    [
      'Squat',
      'Leg Press',
      'Bulgarian Split Squat',
      'Romanian Deadlift',
      'Calf Raises',
    ],
  ),
  (
    'Shoulders and core',
    6,
    DateTime.saturday,
    ['Overhead Press', 'Bench Press', 'Face Pulls', 'Crunches', 'Planks'],
  ),
];

class _Lift {
  _Lift(this.exercise)
    : strength = _lifts[exercise.name]!.e1rm,
      weight = _lifts[exercise.name]!.weight,
      step = _lifts[exercise.name]!.step;

  final Exercise exercise;
  double strength;

  /// The working weight as logged: added load or assistance for the others.
  double weight;
  final double step;

  /// [weight] made harder by [steps] (negative: easier), never below 0 or,
  /// for assistance, one step.
  double moved(int steps) => exercise.loadType == LoadType.assisted
      ? max(step, weight - steps * step)
      : max(0, weight + steps * step);

  /// The weight for a light session.
  double get light => switch (exercise.loadType) {
    LoadType.external => max(step, (weight * 0.85 / step).floor() * step),
    LoadType.bodyweight => 0,
    LoadType.assisted => weight + 2 * step,
  };
}

/// The backup as `BackupService.exportAll` would write it.
Map<String, Object?> variedSyntheticBackup({int seed = 11}) {
  final rnd = Random(seed);
  // The curls' own numbers, so that the rest is the same without them.
  final curlRnd = Random(seed + 1);
  final end = defaultSyntheticEnd;
  // Calendar arithmetic throughout, so the time zone never matters.
  final firstMonday = DateTime(
    end.year,
    end.month,
    end.day - (end.weekday - 1) - 7 * (_weeks - 1),
  );
  DateTime day(int week, int weekday, [int hour = 0, int minute = 0]) =>
      DateTime(
        firstMonday.year,
        firstMonday.month,
        firstMonday.day + 7 * week + weekday - 1,
        hour,
        minute,
      );
  final deloadStart = day(_deloadWeek, DateTime.wednesday);
  final deloadEnd = day(_deloadWeek + 1, DateTime.wednesday);

  final exercises = [
    ...Exercise.getDefaultExercises(),
    Exercise(
      name: 'Assisted Pull-up',
      categoryId: 2,
      muscleGroups: ['Back', 'Biceps'],
    ),
    Exercise(
      name: 'Single-arm Row',
      categoryId: 2,
      muscleGroups: ['Back', 'Biceps'],
    ),
    Exercise(
      name: 'Barbell Curl',
      categoryId: 2,
      muscleGroups: ['Biceps', 'Forearms'],
      usesPlateCalculator: true,
    ),
  ];
  for (final (i, e) in exercises.indexed) {
    e
      ..id = i + 1
      ..loadType = _loadTypes[e.name] ?? LoadType.external
      ..repsBothSides = _bothSides.contains(e.name);
  }
  final byName = {for (final e in exercises) e.name: e};
  final lifts = {for (final name in _lifts.keys) name: _Lift(byName[name]!)};

  final sessions = <Map<String, Object?>>[];
  final sets = <Map<String, Object?>>[];
  final ratings = <Map<String, Object?>>[];
  final checkIns = <Map<String, Object?>>[];
  final weights = <Map<String, Object?>>[];
  var bodyWeight = 82.0;

  for (var week = 0; week < _weeks; week++) {
    // Weighed every Monday morning, on a slow cut.
    bodyWeight += -0.08 + (rnd.nextDouble() - 0.5) * 0.6;
    final scale = (bodyWeight * 10).round() / 10;
    weights.add({
      'id': weights.length + 1,
      'weight': scale,
      'date': day(week, DateTime.monday, 7).toIso8601String(),
    });
    if (_offWeeks.contains(week)) continue;
    if (_offWeeks.contains(week - 1)) {
      // Back from the break: weaker, and a little lighter to start.
      for (final lift in lifts.values) {
        lift
          ..strength *= 0.96
          ..weight = lift.moved(-1);
      }
    }

    for (final (t, (name, categoryId, weekday, planned))
        in _templates.indexed) {
      if (week == _soloWeek && t > 0) continue;
      if (week == _noLegsWeek && name == 'Legs') continue;
      final date = day(week, weekday, 18, rnd.nextInt(60));
      if (date.isAfter(DateTime(end.year, end.month, end.day + 1))) continue;
      final deload =
          week == _lightWeek ||
          (!date.isBefore(deloadStart) && date.isBefore(deloadEnd));
      final sessionId = sessions.length + 1;

      // About one bad day in five; the lifter answers most check-ins.
      final badDay = rnd.nextDouble() < 0.2;
      if (week >= 3 && rnd.nextDouble() < 0.75) {
        int answer() => badDay ? 1 + rnd.nextInt(2) : 2 + rnd.nextInt(2);
        final sleep = answer(), soreness = answer(), energy = answer();
        checkIns.add({
          'id': checkIns.length + 1,
          'workoutSessionId': sessionId,
          'date': date.toIso8601String(),
          'sleep': sleep,
          'soreness': soreness,
          'energy': energy,
          'score': (sleep + soreness + energy - 6).clamp(-2, 2),
        });
      }

      // Half the time in the template's order, else its first three shuffled.
      final order = rnd.nextBool()
          ? planned
          : [...planned.take(3).toList()..shuffle(rnd), ...planned.skip(3)];
      final worked = <String, int>{};
      var clock = date;
      var setNumber = 0;
      void log(
        Exercise e, {
        double? weight,
        int? reps,
        int? seconds,
        double? rpe,
        bool warmup = false,
        Random? random,
      }) {
        clock = clock.add(Duration(minutes: 2 + (random ?? rnd).nextInt(2)));
        sets.add({
          'id': sets.length + 1,
          'workoutSessionId': sessionId,
          'exerciseId': e.id,
          'setNumber': ++setNumber,
          'weight': weight,
          'reps': reps,
          'duration': seconds,
          'timestamp': clock.toIso8601String(),
          'isWarmup': warmup ? 1 : 0,
          'isPersonalRecord': 0,
          'rpe': rpe,
        });
        if (warmup) return;
        for (final g in e.muscleGroups) {
          worked[g] = (worked[g] ?? 0) + 1;
        }
      }

      for (final exerciseName in order) {
        final lift = lifts[exerciseName];
        final e = byName[exerciseName]!;
        if (lift == null) {
          for (var s = 0; s < 3; s++) {
            e.isTimeBased
                ? log(e, seconds: 45 + 5 * rnd.nextInt(4))
                : log(e, reps: 15 + rnd.nextInt(6));
          }
          continue;
        }
        if (!deload && (week < _plateauFrom || week > _deloadWeek)) {
          lift.strength *= 1.002 + rnd.nextDouble() * 0.006;
        }
        // Sets already done for this lift's main muscle cost it strength.
        final before = worked[e.muscleGroups.first] ?? 0;
        final today =
            lift.strength *
            (0.985 + rnd.nextDouble() * 0.03) *
            (1 - min(0.12, 0.012 * before)) *
            (badDay ? 0.96 : 1);
        final weight = deload ? lift.light : lift.weight;
        final load = switch (e.loadType) {
          LoadType.external => weight,
          LoadType.bodyweight => scale + weight,
          LoadType.assisted => scale - weight,
        };
        if (e.usesPlateCalculator) {
          log(e, weight: max(20, weight - 25), reps: 8, warmup: true);
        }
        var topReps = 0;
        for (var s = 0; s < (deload ? 2 : 3); s++) {
          final toFailure = 30 * (today * (1 - 0.025 * s) / load - 1);
          final inReserve = deload ? 4 : 1 + rnd.nextInt(2);
          var reps = max(1, (toFailure - inReserve).round());
          if (deload && exerciseName == 'Pull-ups') {
            reps = min(reps, _easyPullUps);
          }
          if (s == 0) topReps = reps;
          log(
            e,
            weight: weight,
            reps: e.repsBothSides ? 2 * reps : reps,
            rpe: rnd.nextDouble() < 0.8 ? 10.0 - inReserve : null,
          );
        }
        if (rnd.nextDouble() < 0.12) {
          final reps = e.repsBothSides ? 2 * topReps : topReps;
          ratings.add({
            'id': ratings.length + 1,
            'workoutSessionId': sessionId,
            'exerciseId': e.id,
            'date': date.toIso8601String(),
            'action': deload ? 'deload' : 'repeat',
            'weightKg': weight,
            'repsMin': max(1, reps - 1),
            'repsMax': reps + 1,
            'rating': badDay ? -1 : rnd.nextInt(3) - 1,
          });
        }
        if (!deload && topReps >= 10) lift.weight = lift.moved(1);
        if (!deload && topReps <= 5) lift.weight = lift.moved(-1);
      }

      if (name == 'Shoulders and core') {
        final curl = byName['Barbell Curl']!;
        for (var s = 0; s < (deload ? 2 : 3); s++) {
          final reps = deload ? 8 : 11 + curlRnd.nextInt(3) - s;
          log(curl, weight: 20, reps: reps, random: curlRnd);
        }
      }

      // One workout in five wasn't started from its template.
      final fromTemplate = rnd.nextDouble() < 0.8;
      sessions.add({
        'id': sessionId,
        'date': date.toIso8601String(),
        'name': fromTemplate ? name : null,
        'categoryId': fromTemplate ? categoryId : null,
        'duration': clock.difference(date).inMinutes,
        'isCompleted': 1,
        'templateId': fromTemplate ? t + 1 : null,
      });
    }
  }

  // The record flags as WorkoutRepository.recalculatePersonalRecords sets
  // them; the sets are already in logged order.
  for (final e in exercises) {
    final records = findRepRecords([
      for (final s in sets)
        if (s['exerciseId'] == e.id &&
            s['isWarmup'] == 0 &&
            s['weight'] != null &&
            s['reps'] != null)
          (
            id: s['id'] as int,
            weight: recordWeight(e.loadType, s['weight'] as double),
            reps: s['reps'] as int,
          ),
    ]);
    for (final s in sets) {
      if (records.contains(s['id'])) s['isPersonalRecord'] = 1;
    }
  }

  String date(DateTime d) => d.toIso8601String().substring(0, 10);
  return {
    'exportedAt': DateTime(end.year, end.month, end.day, 21).toIso8601String(),
    'schemaVersion': _schemaVersion,
    'format': 'gym-tracker-json-export-v1',
    'tables': {
      'user_profiles': [
        {
          'id': 1,
          'name': 'Synthetic lifter',
          'createdDate': firstMonday.toIso8601String(),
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
      'exercises': [for (final e in exercises) e.toMap()],
      'workout_sessions': sessions,
      'exercise_sets': sets,
      'weight_entries': weights,
      'workout_templates': [
        for (final (t, (name, categoryId, _, planned)) in _templates.indexed)
          {
            'id': t + 1,
            'name': name,
            'categoryId': categoryId,
            'exerciseIds': planned.map((n) => byName[n]!.id).join(','),
            'exerciseGroupIds': ',' * (planned.length - 1),
            'setCounts': planned.map((_) => 3).join(','),
            'sortOrder': t,
            'createdDate': firstMonday.toIso8601String(),
          },
      ],
      'workout_exercise_groups': const <Map<String, Object?>>[],
      'body_measurements': const <Map<String, Object?>>[],
      'coach_feedback': ratings,
      'readiness': checkIns,
    },
    'prefs': {
      deloadWeeksPref: ['${date(deloadStart)}|${date(deloadEnd)}'],
    },
  };
}
