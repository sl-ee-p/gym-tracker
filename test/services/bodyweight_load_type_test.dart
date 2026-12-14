// Plan 5 B1: the "looks like a bodyweight lift" check and marking an
// exercise bodyweight, with and without rewriting its placeholder weights.
// Real SQLite through sqflite_common_ffi.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final repo = ExerciseRepository();
  late int category;
  late int workoutId;

  setUp(() async {
    // The rewrite snapshots the database, and pruning reads the Undo key.
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_bodyweight_test');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    category = (await db.query('exercise_categories')).first['id'] as int;
    workoutId = await db.insert('workout_sessions', {
      'date': DateTime(2026, 12, 1, 18).toIso8601String(),
      'isCompleted': 1,
    });
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  var minute = 0;
  Future<void> addSet(int exerciseId, double? weight, int reps,
      {bool warmup = false}) async {
    minute++;
    await db.insert('exercise_sets', {
      'workoutSessionId': workoutId,
      'exerciseId': exerciseId,
      'setNumber': minute,
      'weight': weight,
      'reps': reps,
      'isWarmup': warmup ? 1 : 0,
      'timestamp': DateTime(2026, 12, 1, 18, minute).toIso8601String(),
    });
  }

  Future<int> exercise(String name) =>
      repo.insertExercise(Exercise(name: name, categoryId: category));

  test('a new exercise is external, and loadType is stored', () async {
    final id = await exercise('Pull-up Test');
    expect((await repo.getExerciseById(id))!.loadType, LoadType.external);
    await repo.updateExercise(
      (await repo.getExerciseById(id))!.copyWith(loadType: LoadType.assisted),
    );
    expect((await repo.getExerciseById(id))!.loadType, LoadType.assisted);
  });

  test('placeholder sets: only when every working set is under 1 kg',
      () async {
    final pullUps = await exercise('Pull-up Test');
    final bench = await exercise('Bench Test');
    final empty = await exercise('Never Logged');
    await addSet(pullUps, 0.1, 8);
    await addSet(pullUps, 0.1, 7);
    // A warm-up with a real weight doesn't count against it.
    await addSet(pullUps, 5, 5, warmup: true);
    await addSet(bench, 80, 8);
    await addSet(bench, 0.1, 8);

    expect(await repo.placeholderWorkingSets(pullUps), 2);
    expect(await repo.placeholderWorkingSets(bench), isNull);
    expect(await repo.placeholderWorkingSets(empty), isNull);
  });

  test('mark bodyweight and rewrite: placeholders become 0, records redone',
      () async {
    final pullUps = await exercise('Pull-up Test');
    await addSet(pullUps, 0.1, 5, warmup: true);
    await addSet(pullUps, 0.1, 8);
    await addSet(pullUps, 0.1, 9);

    final rewritten =
        await repo.markBodyweight(pullUps, rewritePlaceholders: true);
    expect(rewritten, 3);
    expect((await repo.getExerciseById(pullUps))!.loadType,
        LoadType.bodyweight);
    final sets = await db.query('exercise_sets', orderBy: 'setNumber');
    expect([for (final s in sets) s['weight']], [0.0, 0.0, 0.0]);
    // The first working set has nothing to beat; 9 reps at 0 kg beats 8.
    expect([for (final s in sets) s['isPersonalRecord']], [0, 0, 1]);
  });

  test('mark bodyweight without the rewrite keeps every weight', () async {
    final pullUps = await exercise('Pull-up Test');
    await addSet(pullUps, 0.1, 8);
    expect(await repo.markBodyweight(pullUps, rewritePlaceholders: false), 0);
    expect((await repo.getExerciseById(pullUps))!.loadType,
        LoadType.bodyweight);
    expect((await db.query('exercise_sets')).single['weight'], 0.1);
    // The hint no longer applies: it only looks at external exercises, and
    // the repository still reports the placeholder for whoever asks.
    expect(await repo.placeholderWorkingSets(pullUps), 1);
  });
}
