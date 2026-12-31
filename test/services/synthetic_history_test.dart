// test/fixtures/synthetic_history.json and synthetic_varied.json are CI's
// coach-guard inputs (made by tool/make_synthetic_history.dart). These keep
// them backups the app itself would restore, so the same files can be loaded
// on a device for checks, and the second one as varied as it claims.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise_category.dart';
import 'package:gym_app/services/coach_review_store.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  for (final (file, workouts) in [
    ('synthetic_history.json', 150),
    ('synthetic_varied.json', 114),
  ]) {
    group(file, () {
      final backup = jsonDecode(
        File('test/fixtures/$file').readAsStringSync(),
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
        expect(summary.workouts, workouts);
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
    });
  }

  group('synthetic_varied.json', () {
    final backup = jsonDecode(
      File('test/fixtures/synthetic_varied.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final tables = backup['tables'] as Map<String, dynamic>;
    List<Map> rows(String table) => (tables[table] as List).cast<Map>();
    final sets = rows('exercise_sets').where((s) => s['isWarmup'] == 0);

    test('has bodyweight, assisted and both-sides lifts', () {
      int logged(bool Function(Map e) wanted) {
        final ids = {
          for (final e in rows('exercises'))
            if (wanted(e)) e['id'],
        };
        return sets.where((s) => ids.contains(s['exerciseId'])).length;
      }

      expect(logged((e) => e['loadType'] == 'bodyweight'), greaterThan(200));
      expect(logged((e) => e['loadType'] == 'assisted'), greaterThan(50));
      expect(logged((e) => e['repsBothSides'] == 1), greaterThan(100));
    });

    test('has check-ins, good and bad, and a planned deload week', () {
      final scores = {for (final r in rows('readiness')) r['score']};
      expect(rows('readiness').length, greaterThan(50));
      expect(scores, containsAll([-2, 2]));
      expect(
        (backup['prefs'] as Map)[CoachReviewStore.deloadKey],
        ['2026-06-03|2026-06-10'],
      );
    });

    test('has lifts that can\'t get lighter in the planned week', () {
      Iterable<Map> inWeek(String name) {
        final id = rows('exercises').firstWhere((e) => e['name'] == name)['id'];
        final week = {
          for (final w in rows('workout_sessions'))
            if ('${w['date']}'.compareTo('2026-06-03') >= 0 &&
                '${w['date']}'.compareTo('2026-06-10') < 0)
              w['id'],
        };
        return sets.where(
          (s) => s['exerciseId'] == id && week.contains(s['workoutSessionId']),
        );
      }

      // Engine version 6: easy without a belt, easy with an empty bar, and
      // one that trains through the week.
      expect(inWeek('Pull-ups').map((s) => (s['weight'], s['reps'])), [
        (0.0, 5),
        (0.0, 5),
      ]);
      expect(inWeek('Barbell Curl').map((s) => (s['weight'], s['reps'])), [
        (20, 8),
        (20, 8),
      ]);
      expect(inWeek('Push-ups').first['reps'], 10);
    });

    test('has the same lift first and after same-muscle work', () {
      final groups = {
        for (final e in rows('exercises'))
          e['id']: '${e['muscleGroups']}'.split(',').first,
      };
      final fresh = <Object?, int>{}, after = <Object?, int>{};
      for (final w in rows('workout_sessions')) {
        final order = {
          for (final s in sets)
            if (s['workoutSessionId'] == w['id']) s['exerciseId'],
        }.toList();
        for (final (i, id) in order.indexed) {
          final tired = order.take(i).any((o) => groups[o] == groups[id]);
          (tired ? after : fresh).update(id, (n) => n + 1, ifAbsent: () => 1);
        }
      }
      final both = fresh.keys.where(
        (id) => fresh[id]! >= 5 && (after[id] ?? 0) >= 5,
      );
      expect(both.length, greaterThanOrEqualTo(5));
    });
  });
}
