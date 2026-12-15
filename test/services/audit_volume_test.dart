// Audit A3 (docs/plans/08-audit-2026-12.md): a workout's volume counts
// external lifts only, as Analytics does, in the model rule and in the
// workouts CSV. Real SQLite.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('volumeFor counts the load of an external lift only', () {
    final set = ExerciseSet(
      workoutSessionId: 1,
      exerciseId: 1,
      setNumber: 1,
      weight: 30,
      reps: 8,
      timestamp: DateTime(2026, 12, 1),
    );
    expect(set.volumeFor(LoadType.external), 240);
    expect(set.volumeFor(LoadType.bodyweight), 0);
    expect(set.volumeFor(LoadType.assisted), 0);
    final timed = ExerciseSet(
      workoutSessionId: 1,
      exerciseId: 1,
      setNumber: 1,
      duration: const Duration(seconds: 30),
      timestamp: DateTime(2026, 12, 1),
    );
    expect(timed.volumeFor(LoadType.external), 0);
  });

  test(
    'the workouts CSV leaves bodyweight and assisted sets out of volume',
    () async {
      final tempDir = Directory.systemTemp.createTempSync('gym_app_volume');
      final db = await DatabaseHelper().openDatabaseAt(
        p.join(tempDir.path, 'gym_tracker.db'),
      );
      DatabaseHelper.setDatabaseForTesting(db);
      addTearDown(() async {
        DatabaseHelper.setDatabaseForTesting(null);
        await db.close();
        tempDir.deleteSync(recursive: true);
      });

      final category = (await db.query('exercise_categories')).first['id'];
      Future<int> exercise(String name, String loadType) => db.insert(
        'exercises',
        {'name': name, 'categoryId': category, 'loadType': loadType},
      );
      final press = await exercise('Press', 'external');
      final dip = await exercise('Dip', 'assisted');
      final pullUp = await exercise('Pull-up', 'bodyweight');
      final workout = await db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 1, 18).toIso8601String(),
        'isCompleted': 1,
      });
      var n = 0;
      for (final (id, weight) in [(press, 50.0), (dip, 30.0), (pullUp, 10.0)]) {
        await db.insert('exercise_sets', {
          'workoutSessionId': workout,
          'exerciseId': id,
          'setNumber': 1,
          'weight': weight,
          'reps': 10,
          'timestamp': DateTime(2026, 12, 1, 18, ++n).toIso8601String(),
        });
      }

      final csv = await DatabaseHelper().exportWorkoutsAsCsv();
      final row = csv.trim().split('\n').last.split(',');
      expect(row[5], '3', reason: 'every set still counts as a set');
      expect(double.parse(row[6]), 500);
    },
  );
}
