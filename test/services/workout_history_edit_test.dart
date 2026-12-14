// Plan 3 H1: deleting a finished workout can be undone exactly, and both a
// delete and a date move recompute personal records. Real SQLite.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final repo = WorkoutRepository();
  late int bench;

  Future<int> workout(int day) => db.insert('workout_sessions', {
    'date': DateTime(2026, 12, day, 18).toIso8601String(),
    'isCompleted': 1,
    'duration': 60,
  });

  Future<int> set(
    int workoutId,
    int day,
    int minute,
    double weight,
    int reps,
  ) => db.insert('exercise_sets', {
    'workoutSessionId': workoutId,
    'exerciseId': bench,
    'setNumber': minute,
    'weight': weight,
    'reps': reps,
    'timestamp': DateTime(2026, 12, day, 18, minute).toIso8601String(),
  });

  Future<Map<int, int>> recordFlags() async => {
    for (final row in await db.query('exercise_sets', orderBy: 'id'))
      row['id'] as int: row['isPersonalRecord'] as int,
  };

  Future<Map<String, List<Map<String, Object?>>>> dump() async => {
    for (final table in DatabaseHelper.dataTables)
      table: await db.query(table, orderBy: 'id'),
  };

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_history_edit');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    bench = (await db.query('exercises', limit: 1)).single['id'] as int;
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test('delete then undo is identical, every table', () async {
    final w1 = await workout(1);
    final w2 = await workout(3);
    await set(w1, 1, 1, 60, 8);
    await set(w2, 3, 1, 70, 8);
    await set(w2, 3, 2, 70, 9);
    await db.insert('workout_exercise_groups', {
      'workoutSessionId': w2,
      'exerciseId': bench,
      'groupId': bench,
      'groupOrder': 0,
    });
    await db.insert('coach_feedback', {
      'workoutSessionId': w2,
      'exerciseId': bench,
      'date': DateTime(2026, 12, 3, 19).toIso8601String(),
      'action': 'add',
      'weightKg': 70.0,
      'repsMin': 6,
      'repsMax': 8,
      'rating': 0,
    });
    await db.insert('readiness', {
      'workoutSessionId': w2,
      'date': DateTime(2026, 12, 3, 18).toIso8601String(),
      'sleep': 0,
      'soreness': 0,
      'energy': 1,
      'score': 1,
    });
    await repo.recalculateAllPersonalRecords();
    final before = await dump();

    final rows = await repo.deleteWorkoutKeepingRows(w2);
    expect(rows.sets, hasLength(2));
    expect(rows.records, 2);
    expect(await db.query('exercise_sets'), hasLength(1));
    expect(await db.query('readiness'), isEmpty);

    await repo.restoreWorkoutRows(rows);
    expect(await dump(), before);
  });

  test('deleting a record promotes the next set', () async {
    final w1 = await workout(1);
    final w2 = await workout(2);
    final w3 = await workout(3);
    await set(w1, 1, 1, 60, 8);
    final big = await set(w2, 2, 1, 80, 8);
    final later = await set(w3, 3, 1, 70, 8);
    await repo.recalculateAllPersonalRecords();
    expect((await recordFlags())[big], 1);
    expect((await recordFlags())[later], 0, reason: '80×8 came before');

    await repo.deleteWorkoutKeepingRows(w2);
    expect((await recordFlags())[later], 1);
  });

  test('moving a workout earlier shifts its sets and its records', () async {
    final w0 = await workout(1);
    await set(w0, 1, 1, 50, 5);
    final w1 = await workout(5);
    final w2 = await workout(10);
    final first = await set(w1, 5, 1, 60, 8);
    final moved1 = await set(w2, 10, 1, 60, 10);
    final moved2 = await set(w2, 10, 4, 60, 9);
    await db.insert('readiness', {
      'workoutSessionId': w2,
      'date': DateTime(2026, 12, 10, 18).toIso8601String(),
      'sleep': 0,
      'soreness': 0,
      'energy': 0,
      'score': 0,
    });
    await repo.recalculateAllPersonalRecords();
    expect((await recordFlags())[first], 1);
    expect((await recordFlags())[moved1], 1);

    await repo.moveWorkout(w2, DateTime(2026, 12, 2, 7, 30));
    final session = (await db.query(
      'workout_sessions',
      where: 'id = ?',
      whereArgs: [w2],
    )).single;
    expect(session['date'], DateTime(2026, 12, 2, 7, 30).toIso8601String());
    final sets = {
      for (final row in await db.query('exercise_sets'))
        row['id']: row['timestamp'],
    };
    expect(sets[moved1], DateTime(2026, 12, 2, 7, 31).toIso8601String());
    expect(sets[moved2], DateTime(2026, 12, 2, 7, 34).toIso8601String());
    expect(
      (await db.query('readiness')).single['date'],
      DateTime(2026, 12, 2, 7, 30).toIso8601String(),
    );

    // 60×10 now comes before the 60×8 on the 5th, which stops being a
    // record.
    final flags = await recordFlags();
    expect(flags[first], 0);
    expect(flags[moved1], 1);
    expect(flags[moved2], 0);
  });
}
