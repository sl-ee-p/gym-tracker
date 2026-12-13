// test/fixtures/synthetic_history.json is CI's coach-guard input (made by
// tool/make_synthetic_history.dart). These keep it a backup the app itself
// would restore, so the same file can be loaded on a device for checks.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise_category.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final backup = jsonDecode(
    File('test/fixtures/synthetic_history.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final tables = backup['tables'] as Map<String, dynamic>;

  test('its categories are the app defaults', () {
    final rows = (tables['exercise_categories'] as List).cast<Map>();
    final defaults = ExerciseCategory.getDefaultCategories();
    expect(rows.map((r) => r['name']), defaults.map((c) => c.name));
    expect(rows.map((r) => r['colorValue']), defaults.map((c) => c.colorValue));
  });

  test('it restores through the real importer', () async {
    final tempDir = Directory.systemTemp.createTempSync('gym_app_synthetic');
    final db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    addTearDown(() async {
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      tempDir.deleteSync(recursive: true);
    });

    final summary = DatabaseHelper.validateBackup(backup);
    expect(summary.workouts, 150);
    await DatabaseHelper().importAllTables(backup);

    expect(
      (await db.rawQuery('SELECT COUNT(*) AS n FROM exercise_sets'))
          .single['n'],
      (tables['exercise_sets'] as List).length,
    );
    expect(
      (await db.rawQuery('SELECT COUNT(*) AS n FROM coach_feedback'))
          .single['n'],
      (tables['coach_feedback'] as List).length,
    );
    // Every set points at a workout and an exercise that exist.
    final orphans = await db.rawQuery('''
      SELECT COUNT(*) AS n FROM exercise_sets s
      WHERE NOT EXISTS (SELECT 1 FROM workout_sessions w WHERE w.id = s.workoutSessionId)
         OR NOT EXISTS (SELECT 1 FROM exercises e WHERE e.id = s.exerciseId)
    ''');
    expect(orphans.single['n'], 0);
  });
}
