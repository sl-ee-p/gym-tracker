// Audit F1 (docs/plans/08-audit-2026-12.md): a backfill never stamps a set
// after now (A15), the in-memory workout is dropped when the stored one goes
// away (A17), and a moved workout's span covers its sets and its duration.
// Real SQLite.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/workout_session.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/utils/workout_span.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late int exerciseId;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_lifecycle');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    exerciseId = (await db.query('exercises')).first['id'] as int;
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test(
    'a backfill that started minutes ago never stamps a set in the future',
    () async {
      final provider = WorkoutProvider();
      await provider.startBackfill(
        DateTime.now().subtract(const Duration(minutes: 5)),
      );
      for (var i = 0; i < 6; i++) {
        await provider.addSet(exerciseId: exerciseId, weight: 50, reps: 5);
      }
      final now = DateTime.now();
      final stamps = [for (final s in provider.currentSets) s.timestamp];
      for (final t in stamps) {
        expect(t.isAfter(now), isFalse, reason: '$t is after $now');
      }
      for (var i = 1; i < stamps.length; i++) {
        expect(stamps[i].isAfter(stamps[i - 1]), isTrue);
      }
    },
  );

  test('the in-memory workout goes when the stored one does', () async {
    final provider = WorkoutProvider();
    await provider.startWorkout();
    await provider.addSet(exerciseId: exerciseId, weight: 50, reps: 5);
    provider.selectExercise(exerciseId);

    // What a restore or a clear does underneath the provider.
    await db.delete('exercise_sets');
    await db.delete('workout_sessions');
    await provider.loadActiveWorkout();

    expect(provider.hasActiveWorkout, isFalse);
    expect(provider.currentSets, isEmpty);
    expect(provider.getCurrentWorkoutExercises(), isEmpty);
    expect(provider.workoutStartTime, isNull);
    expect(provider.selectedExerciseId, isNull);
  });

  test(
    'a reload keeps the exercises added to the running workout, in order',
    () async {
      final ids = [
        for (final row in (await db.query('exercises', limit: 4)))
          row['id'] as int,
      ];
      final provider = WorkoutProvider();
      await provider.startWorkout();
      for (final id in ids) {
        await provider.addExerciseToWorkout(id);
      }
      // Only the third has a set: the others exist in memory alone.
      await provider.addSet(exerciseId: ids[2], weight: 50, reps: 5);

      // Deleting an old workout, a merge and an import all reload.
      await db.delete('exercises', where: 'id = ?', whereArgs: [ids[1]]);
      await provider.loadActiveWorkout();

      expect(provider.getCurrentWorkoutExercises(), [ids[0], ids[2], ids[3]]);
    },
  );

  test('a restored workout with the same id takes nothing over', () async {
    final other = (await db.query('exercises')).last['id'] as int;
    final provider = WorkoutProvider();
    await provider.startWorkout();
    await provider.addExerciseToWorkout(other);

    await db.update('workout_sessions', {
      'date': DateTime(2026, 1, 5, 18).toIso8601String(),
    });
    await provider.loadActiveWorkout();

    expect(provider.getCurrentWorkoutExercises(), isEmpty);
  });

  test('a workout spans to its last set, or its duration if longer', () {
    final start = DateTime(2026, 12, 10, 18);
    ExerciseSet at(int minutes) => ExerciseSet(
      workoutSessionId: 1,
      exerciseId: 1,
      setNumber: 1,
      timestamp: start.add(Duration(minutes: minutes)),
    );
    final workout = WorkoutSession(
      date: start,
      duration: const Duration(minutes: 30),
    );

    expect(workoutSpan(workout, [at(5), at(70)]), const Duration(minutes: 70));
    expect(workoutSpan(workout, [at(5)]), const Duration(minutes: 30));
    expect(workoutSpan(WorkoutSession(date: start), const []), Duration.zero);
  });
}
