// Plan 2 S3: deleting an exercise that has sets archives it instead, so its
// sets never become orphans. Real SQLite through sqflite_common_ffi.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_category.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final repo = ExerciseRepository();
  late int benchId;
  late int flyId;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_archive_test');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    final category = (await db.query('exercise_categories')).first['id'] as int;
    benchId = await repo.insertExercise(
      Exercise(name: 'Bench Press Test', categoryId: category),
    );
    flyId = await repo.insertExercise(
      Exercise(name: 'Cable Fly Test', categoryId: category),
    );
    final workoutId = await db.insert('workout_sessions', {
      'date': DateTime(2026, 12, 1, 18).toIso8601String(),
      'isCompleted': 1,
    });
    for (var i = 1; i <= 3; i++) {
      await db.insert('exercise_sets', {
        'workoutSessionId': workoutId,
        'exerciseId': benchId,
        'setNumber': i,
        'weight': 80.0,
        'reps': 8,
        'timestamp': DateTime(2026, 12, 1, 18, i).toIso8601String(),
      });
    }
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test('an exercise with sets is archived, its sets kept', () async {
    expect(await repo.countSets(benchId), 3);
    final when = DateTime(2026, 12, 14, 9);
    expect(await repo.deleteOrArchive(benchId, now: when), isTrue);

    final bench = (await repo.getExerciseById(benchId))!;
    expect(bench.archivedAt, when);
    expect(bench.isArchived, isTrue);
    expect(await repo.countSets(benchId), 3);

    await repo.setArchived(benchId, null);
    expect((await repo.getExerciseById(benchId))!.isArchived, isFalse);
  });

  test('a deleted exercise leaves nothing behind that names it', () async {
    final category = (await repo.getExerciseById(flyId))!.categoryId;
    final curlId = await repo.insertExercise(
      Exercise(name: 'Curl Test', categoryId: category),
    );
    Future<int> template(List<int> ids, List<int?> groups) => db.insert(
      'workout_templates',
      WorkoutTemplate(
        name: 'Push',
        exerciseIds: ids,
        exerciseGroupIds: groups,
        setCounts: [for (var i = 0; i < ids.length; i++) i + 1],
        createdDate: DateTime(2026, 12, 1),
      ).toMap()..remove('id'),
    );
    final pair = await template([benchId, flyId, curlId], [null, flyId, flyId]);
    final circuit = await template(
      [flyId, benchId, curlId],
      [flyId, flyId, flyId],
    );
    final workoutId = (await db.query('workout_sessions')).first['id']! as int;
    for (final (order, id) in [flyId, curlId].indexed) {
      await db.insert('workout_exercise_groups', {
        'workoutSessionId': workoutId,
        'exerciseId': id,
        'groupId': flyId,
        'groupOrder': order,
      });
    }
    await db.insert('user_profiles', {
      'name': 'Owner',
      'createdDate': DateTime(2026, 12, 1).toIso8601String(),
      'lastProgressExerciseId': flyId,
    });

    expect(await repo.deleteOrArchive(flyId), isFalse);

    Future<WorkoutTemplate> read(int id) async => WorkoutTemplate.fromMap(
      (await db.query(
        'workout_templates',
        where: 'id = ?',
        whereArgs: [id],
      )).single,
    );
    final a = await read(pair);
    expect(a.exerciseIds, [benchId, curlId]);
    expect(a.exerciseGroupIds, [null, null], reason: 'one left: no superset');
    expect(a.setCounts, [1, 3]);
    final b = await read(circuit);
    expect(b.exerciseIds, [benchId, curlId]);
    expect(b.exerciseGroupIds, [benchId, benchId], reason: 'a new anchor');
    expect(b.setCounts, [2, 3]);
    expect(await db.query('workout_exercise_groups'), isEmpty);
    final profile = (await db.query('user_profiles')).single;
    expect(profile['lastProgressExerciseId'], isNull);
  });

  test('a deleted category is cleared where it was a label', () async {
    final id = await repo.insertCategory(
      ExerciseCategory(name: 'Mobility Test', colorValue: 0xFF000000),
    );
    await db.update('workout_sessions', {'categoryId': id});
    await db.insert('workout_templates', {
      ...WorkoutTemplate(
        name: 'Stretch',
        categoryId: id,
        createdDate: DateTime(2026, 12, 1),
      ).toMap()..remove('id'),
    });
    await repo.deleteCategory(id);
    expect((await db.query('workout_sessions')).single['categoryId'], isNull);
    expect((await db.query('workout_templates')).single['categoryId'], isNull);
  });

  test('a new load type redoes the record flags', () async {
    final sets = await db.query('exercise_sets', orderBy: 'id');
    // Placeholders: 0.1 then 0.5 at 8 reps is heavier only while external.
    await db.update('exercise_sets', {'weight': 0.1});
    await db.update(
      'exercise_sets',
      {'weight': 0.5, 'isPersonalRecord': 1},
      where: 'id = ?',
      whereArgs: [sets.last['id']],
    );
    final bench = (await repo.getExerciseById(benchId))!;
    await repo.updateExercise(bench.copyWith(loadType: LoadType.bodyweight));
    expect(
      await db.query('exercise_sets', where: 'isPersonalRecord = 1'),
      isEmpty,
    );
    await repo.updateExercise(bench);
    expect(
      (await db.query(
        'exercise_sets',
        where: 'isPersonalRecord = 1',
      )).single['id'],
      sets.last['id'],
    );
  });

  test('an exercise with no sets is really deleted', () async {
    expect(await repo.deleteOrArchive(flyId), isFalse);
    expect(await repo.getExerciseById(flyId), isNull);
  });

  test(
    'the provider keeps archived names but not in its pickable lists',
    () async {
      final provider = ExerciseProvider();
      await provider.initialize();
      expect(await provider.deleteOrArchive(benchId), isTrue);

      expect(provider.getExerciseById(benchId)?.name, 'Bench Press Test');
      expect(
        provider.activeExercises.map((e) => e.id),
        isNot(contains(benchId)),
      );
      expect(
        provider.filteredExercises.map((e) => e.id),
        isNot(contains(benchId)),
      );
      expect(provider.archivedExercises.map((e) => e.id), [benchId]);

      provider.setShowArchived(true);
      expect(provider.filteredExercises.map((e) => e.id), [benchId]);

      await provider.unarchive(benchId);
      expect(provider.filteredExercises, isEmpty);
      provider.setShowArchived(false);
      expect(provider.filteredExercises.map((e) => e.id), contains(benchId));
    },
  );

  test(
    'archivedAt travels in a backup and an old backup restores with null',
    () async {
      await repo.deleteOrArchive(benchId, now: DateTime(2026, 12, 14));
      final backup = await DatabaseHelper().exportAllTables();
      final rows =
          (backup['tables'] as Map<String, dynamic>)['exercises'] as List;
      expect(
        rows.firstWhere((r) => r['id'] == benchId)['archivedAt'],
        DateTime(2026, 12, 14).toIso8601String(),
      );

      // A v15 backup: no archivedAt column at all.
      backup['schemaVersion'] = 15;
      (backup['tables'] as Map<String, dynamic>)['exercises'] = [
        for (final row in rows)
          {
            for (final entry in (row as Map<String, dynamic>).entries)
              if (entry.key != 'archivedAt') entry.key: entry.value,
          },
      ];
      await BackupService.restore(backup);
      expect((await repo.getExerciseById(benchId))!.archivedAt, isNull);
    },
  );

  test('restoring a backup with orphaned sets repairs them', () async {
    final backup = await DatabaseHelper().exportAllTables();
    final tables = backup['tables'] as Map<String, dynamic>;
    tables['exercises'] = [
      for (final row in tables['exercises'] as List)
        if ((row as Map)['id'] != benchId) row,
    ];
    await BackupService.restore(backup);

    final repaired = (await repo.getExerciseById(benchId))!;
    expect(repaired.name, 'Deleted exercise #$benchId');
    expect(repaired.isArchived, isTrue);
    expect(await repo.countSets(benchId), 3);
    expect(await repo.repairOrphanedSets(), 0, reason: 'nothing left to fix');
  });
}
