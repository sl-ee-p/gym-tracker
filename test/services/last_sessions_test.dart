// WorkoutRepository.getLastSessions (roadmap P4-M2) against real SQLite.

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

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_last_sessions');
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

  /// A workout on [day] of December with [reps] per working set of exercise
  /// [exerciseId], after a warm-up of 20 reps.
  Future<void> log(
    int day,
    List<int> reps, {
    int exerciseId = 1,
    bool completed = true,
  }) async {
    final date = DateTime(2026, 12, day, 18);
    final workout = await db.insert('workout_sessions', {
      'date': date.toIso8601String(),
      'isCompleted': completed ? 1 : 0,
    });
    for (final (i, count) in [20, ...reps].indexed) {
      await db.insert('exercise_sets', {
        'workoutSessionId': workout,
        'exerciseId': exerciseId,
        'setNumber': i + 1,
        'weight': 60.0,
        'reps': count,
        'isWarmup': i == 0 ? 1 : 0,
        'timestamp': date.toIso8601String(),
      });
    }
  }

  Future<Map<int, List<int?>>> last({DateTime? before}) async => {
    for (final session in await repo.getLastSessions(1, before: before))
      session.date.day: [for (final set in session.sets) set.reps],
  };

  test('the last three finished workouts, newest first', () async {
    // Logged out of order, as a past workout is.
    await log(9, [9, 8]);
    await log(1, [5]);
    await log(3, [6]);
    await log(6, [7]);
    await log(10, [], exerciseId: 1); // only a warm-up
    await log(11, [3], exerciseId: 2);
    await log(12, [4], completed: false);
    final sessions = await last();
    expect(sessions, {
      9: [9, 8],
      6: [7],
      3: [6],
    });
    expect(sessions.keys, [9, 6, 3]);
  });

  test('only what came before a workout logged after the fact', () async {
    await log(1, [5]);
    await log(6, [7]);
    await log(9, [9]);
    expect((await last(before: DateTime(2026, 12, 6, 18))).keys, [1]);
  });

  test('nothing for an exercise never done', () async {
    expect(await last(), isEmpty);
  });
}
