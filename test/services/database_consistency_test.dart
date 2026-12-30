// Roadmap P2-M4: DatabaseConsistency.check, one seeded broken row per check,
// a clean synthetic history, and 5 years of data under a second on ffi.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/database_consistency.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../tool/synthetic_history.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final now = DateTime(2026, 12, 16, 12);

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_consistency');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<ConsistencyReport> check() => DatabaseConsistency.check(db, now: now);

  Future<int> exercise() => db.insert('exercises', {
    'name': 'Squat ${DateTime.now().microsecondsSinceEpoch}',
    'categoryId': 1,
    'muscleGroups': 'Legs',
  });

  Future<int> workout({bool completed = true}) =>
      db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 1).toIso8601String(),
        'isCompleted': completed ? 1 : 0,
      });

  Future<int> set(
    int workoutId,
    int exerciseId, {
    int setNumber = 1,
    DateTime? at,
  }) => db.insert('exercise_sets', {
    'workoutSessionId': workoutId,
    'exerciseId': exerciseId,
    'setNumber': setNumber,
    'weight': 100.0,
    'reps': 5,
    'timestamp': (at ?? DateTime(2026, 12, 1, 18)).toIso8601String(),
  });

  /// A consistent workout to break: one exercise, one set.
  Future<({int workout, int exercise, int set})> base() async {
    final e = await exercise();
    final w = await workout();
    return (workout: w, exercise: e, set: await set(w, e));
  }

  void expectOnly(
    ConsistencyReport report,
    ConsistencyCheck check,
    List<Object> samples,
  ) {
    expect(report.findings.map((f) => f.check), [check]);
    expect(report[check]!.samples, samples);
    expect(report.isClean, check.informational);
  }

  test('an empty database is clean', () async {
    final report = await check();
    expect(report.findings, isEmpty);
    expect(report.isClean, isTrue);
  });

  test('a set whose workout is gone', () async {
    final b = await base();
    final orphan = await set(9999, b.exercise);
    expectOnly(await check(), ConsistencyCheck.setWithoutWorkout, [orphan]);
  });

  test('a set whose exercise is gone', () async {
    final b = await base();
    final orphan = await set(b.workout, 9999, setNumber: 2);
    expectOnly(await check(), ConsistencyCheck.setWithoutExercise, [orphan]);
  });

  test(
    'a superset group row pointing at a missing workout or exercise',
    () async {
      final b = await base();
      final g1 = await db.insert('workout_exercise_groups', {
        'workoutSessionId': 9999,
        'exerciseId': b.exercise,
        'groupId': 1,
      'groupOrder': 0,
      });
      var report = await check();
      expectOnly(report, ConsistencyCheck.groupWithoutWorkout, [g1]);
      await db.delete('workout_exercise_groups');
      final g2 = await db.insert('workout_exercise_groups', {
        'workoutSessionId': b.workout,
        'exerciseId': 9999,
        'groupId': 1,
      'groupOrder': 0,
      });
      report = await check();
      expectOnly(report, ConsistencyCheck.groupWithoutExercise, [g2]);
    },
  );

  test('a coach rating pointing at a missing workout or exercise', () async {
    final b = await base();
    final columns = {
      for (final c in await db.rawQuery('PRAGMA table_info(coach_feedback)'))
        c['name'] as String: c,
    };
    Map<String, Object?> rating(int workout, int exercise) => {
      'workoutSessionId': workout,
      'exerciseId': exercise,
      'date': DateTime(2026, 12, 1).toIso8601String(),
      // Any other NOT NULL column without a default gets a 1.
      for (final c in columns.values)
        if (c['notnull'] == 1 &&
            c['dflt_value'] == null &&
            c['pk'] == 0 &&
            !{'workoutSessionId', 'exerciseId', 'date'}.contains(c['name']))
          c['name'] as String: 1,
    };
    final f1 = await db.insert('coach_feedback', rating(9999, b.exercise));
    expectOnly(await check(), ConsistencyCheck.feedbackWithoutWorkout, [f1]);
    await db.delete('coach_feedback');
    final f2 = await db.insert('coach_feedback', rating(b.workout, 9999));
    expectOnly(await check(), ConsistencyCheck.feedbackWithoutExercise, [f2]);
  });

  test('a readiness check-in for a missing workout', () async {
    await base();
    final columns = await db.rawQuery('PRAGMA table_info(readiness)');
    final r = await db.insert('readiness', {
      'workoutSessionId': 9999,
      'date': DateTime(2026, 12, 1).toIso8601String(),
      for (final c in columns)
        if (c['notnull'] == 1 &&
            c['dflt_value'] == null &&
            c['pk'] == 0 &&
            !{'workoutSessionId', 'date'}.contains(c['name']))
          c['name'] as String: 1,
    });
    expectOnly(await check(), ConsistencyCheck.readinessWithoutWorkout, [r]);
  });

  test('a habit entry and a saved food whose parent is gone', () async {
    await base();
    final habit = await db.insert('habit_definitions', {
      'name': 'Read',
      'kind': 'check',
      'target': 1,
    });
    await db.insert('habit_logs', {
      'day': '2026-12-01',
      'habitId': habit,
      'value': 1,
    });
    expect((await check()).findings, isEmpty);
    final log = await db.insert('habit_logs', {
      'day': '2026-12-01',
      'habitId': 9999,
      'value': 1,
    });
    expectOnly(await check(), ConsistencyCheck.habitLogWithoutHabit, [log]);
    await db.delete('habit_logs');
    final item = await db.insert('meal_template_items', {
      'templateId': 9999,
      'name': 'Oats',
      'kcal': 1,
      'protein': 1,
      'carbs': 1,
      'fat': 1,
    });
    expectOnly(await check(), ConsistencyCheck.mealItemWithoutMeal, [item]);
  });

  test('a template naming a missing exercise', () async {
    final b = await base();
    await db.insert('workout_templates', {
      'name': 'Fine',
      'exerciseIds': '${b.exercise}',
      'createdDate': now.toIso8601String(),
    });
    final bad = await db.insert('workout_templates', {
      'name': 'Broken',
      'exerciseIds': '${b.exercise},9999',
      'createdDate': now.toIso8601String(),
    });
    expectOnly(await check(), ConsistencyCheck.templateWithMissingExercise, [
      bad,
    ]);
  });

  test('two active workouts', () async {
    await base();
    final a = await workout(completed: false);
    final b = await workout(completed: false);
    expectOnly(await check(), ConsistencyCheck.multipleActiveWorkouts, [a, b]);
  });

  test('one active workout is fine', () async {
    await base();
    await workout(completed: false);
    expect((await check()).findings, isEmpty);
  });

  test('a set dated in the future (beyond a day of slack)', () async {
    final b = await base();
    await set(
      b.workout,
      b.exercise,
      setNumber: 2,
      at: now.add(const Duration(hours: 20)),
    );
    final future = await set(
      b.workout,
      b.exercise,
      setNumber: 3,
      at: now.add(const Duration(days: 3)),
    );
    expectOnly(await check(), ConsistencyCheck.futureSet, [future]);
  });

  test('a duplicate (workout, exercise, setNumber)', () async {
    final b = await base();
    await set(b.workout, b.exercise, setNumber: 1);
    expectOnly(await check(), ConsistencyCheck.duplicateSetNumber, [b.set]);
  });

  test('a completed workout with no sets is counted, still clean', () async {
    await base();
    final empty = await workout();
    expectOnly(await check(), ConsistencyCheck.emptyCompletedWorkout, [empty]);
  });

  test('samples are capped, the count is not', () async {
    final b = await base();
    for (var i = 0; i < 15; i++) {
      await set(9000 + i, b.exercise);
    }
    final f = (await check())[ConsistencyCheck.setWithoutWorkout]!;
    expect(f.count, 15);
    expect(f.samples, hasLength(DatabaseConsistency.sampleSize));
  });

  test('integrity_check on demand runs too', () async {
    await base();
    final report = await DatabaseConsistency.check(
      db,
      fullIntegrityCheck: true,
      now: now,
    );
    expect(report.findings, isEmpty);
  });

  test('the synthetic history is clean', () async {
    final backup = jsonDecode(
      File('test/fixtures/synthetic_history.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    await DatabaseHelper().importAllTables(backup);
    final report = await check();
    expect(report.isClean, isTrue, reason: '$report');
  });

  test('5 years of data checks in under a second', () async {
    // About 3.5 workouts a week for 5 years.
    final backup = jsonDecode(
      jsonEncode(syntheticBackup(workouts: 900, end: DateTime(2026, 12, 1))),
    ) as Map<String, dynamic>;
    await DatabaseHelper().importAllTables(backup);
    final sets =
        (await db.rawQuery('SELECT COUNT(*) AS n FROM exercise_sets'))
                .single['n']
            as int;
    expect(sets, greaterThan(10000));
    await check(); // warm the page cache
    final watch = Stopwatch()..start();
    final report = await check();
    watch.stop();
    expect(report.isClean, isTrue, reason: '$report');
    expect(watch.elapsedMilliseconds, lessThan(1000));
  });
}
