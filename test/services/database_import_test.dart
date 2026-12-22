// Restore from backup is destructive — it replaces every table — so these pin
// the three things that make it safe: an export round-trips exactly, a file
// from an older schema still loads, and anything wrong leaves the current
// data untouched. Real SQLite through sqflite_common_ffi, like the other
// data-layer tests.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final helper = DatabaseHelper();

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_import_test');
    db = await helper.openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db'));
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<void> seed() async {
    await db.insert('user_profiles', {
      'name': 'Sam',
      'createdDate': DateTime(2025, 1, 1).toIso8601String(),
      'weightUnit': 'lbs',
      'targetWeight': 80.0,
      'readinessPrompt': 1,
      'coachGoal': 'strength',
    });
    final workoutId = await db.insert('workout_sessions', {
      'date': DateTime(2026, 1, 1, 10).toIso8601String(),
      'name': 'Push',
      'isCompleted': 1,
    });
    await db.insert('exercise_sets', {
      'workoutSessionId': workoutId,
      'exerciseId': 1,
      'setNumber': 1,
      'weight': 100.0,
      'reps': 8,
      'partialReps': 3,
      'rpe': 8.5,
      'timestamp': DateTime(2026, 1, 1, 10, 5).toIso8601String(),
    });
    await db.insert('readiness', {
      'workoutSessionId': workoutId,
      'date': DateTime(2026, 1, 1, 10).toIso8601String(),
      'sleep': 1,
      'soreness': 2,
      'energy': 3,
      'score': 0,
    });
    await db.insert('weight_entries', {
      'weight': 82.0,
      'date': DateTime(2026, 1, 1, 8).toIso8601String(),
    });
    await db.insert('body_measurements', {
      'type': 'waist',
      'value': 84.5,
      'date': DateTime(2026, 1, 1, 8).toIso8601String(),
    });
  }

  Future<Map<String, List<Map<String, Object?>>>> snapshot() async => {
        for (final table in DatabaseHelper.dataTables)
          table: await db.query(table, orderBy: 'id'),
      };

  /// A backup as it arrives from a file: through JSON and back, so types are
  /// what jsonDecode produces rather than what sqflite returned.
  Future<Map<String, dynamic>> exportRoundTripped() async =>
      jsonDecode(await helper.exportAllTablesAsJson()) as Map<String, dynamic>;

  test('export then import reproduces every row exactly', () async {
    await seed();
    final before = await snapshot();
    final backup = await exportRoundTripped();

    // Change everything, so the import has something to replace.
    await helper.clearAllData(reseedDefaults: false);
    await db.insert('weight_entries', {
      'weight': 999.0,
      'date': DateTime(2026, 5, 1).toIso8601String(),
    });

    await helper.importAllTables(backup);

    expect(await snapshot(), before);
  });

  test('an export from an older schema loads, new columns defaulted',
      () async {
    await seed();
    final backup = await exportRoundTripped();
    final tables = backup['tables'] as Map<String, dynamic>;
    // Shape it like a v7 export: no body_measurements table, and none of
    // the v8 columns on sets or the profile.
    backup['schemaVersion'] = 7;
    tables.remove('body_measurements');
    for (final row in (tables['exercise_sets'] as List).cast<Map>()) {
      row
        ..remove('partialReps')
        ..remove('rpe');
    }
    for (final row in (tables['user_profiles'] as List).cast<Map>()) {
      row
        ..remove('targetWeight')
        ..remove('partialRepsEnabled')
        ..remove('workoutReminderMinutes');
    }

    await helper.importAllTables(backup);

    final set = (await db.query('exercise_sets')).single;
    expect(set['weight'], 100.0);
    expect(set['partialReps'], isNull);
    expect(set['rpe'], isNull);
    final profile = (await db.query('user_profiles')).single;
    expect(profile['name'], 'Sam');
    expect(profile['partialRepsEnabled'], 0);
    expect(profile['workoutReminderMinutes'], 1080);
    expect(await db.query('body_measurements'), isEmpty);
  });

  test('a v11 export loads: no check-ins, the prompt off', () async {
    await seed();
    final backup = await exportRoundTripped();
    final tables = backup['tables'] as Map<String, dynamic>;
    backup['schemaVersion'] = 11;
    tables.remove('readiness');
    for (final row in (tables['user_profiles'] as List).cast<Map>()) {
      row.remove('readinessPrompt');
    }

    await helper.importAllTables(backup);

    expect(await db.query('readiness'), isEmpty);
    expect((await db.query('user_profiles')).single['readinessPrompt'], 0);
  });

  test('the training goal round-trips; a v12 export loads as balanced', () async {
    await seed();
    var backup = await exportRoundTripped();
    await helper.importAllTables(backup);
    expect((await db.query('user_profiles')).single['coachGoal'], 'strength');

    backup = await exportRoundTripped();
    backup['schemaVersion'] = 12;
    for (final row in ((backup['tables'] as Map)['user_profiles'] as List)
        .cast<Map>()) {
      row.remove('coachGoal');
    }
    await helper.importAllTables(backup);
    expect((await db.query('user_profiles')).single['coachGoal'], 'balanced');
  });

  test('repsBothSides round-trips; a v13 export loads with it off', () async {
    await seed();
    await db.insert('exercises', {
      'id': 900,
      'name': 'Low Row',
      'categoryId': 1,
      'repsBothSides': 1,
    });
    var backup = await exportRoundTripped();
    await helper.importAllTables(backup);
    Future<Object?> flag() async => (await db.query(
      'exercises',
      where: 'id = 900',
    )).single['repsBothSides'];
    expect(await flag(), 1);

    backup = await exportRoundTripped();
    backup['schemaVersion'] = 13;
    for (final row
        in ((backup['tables'] as Map)['exercises'] as List).cast<Map>()) {
      row.remove('repsBothSides');
    }
    await helper.importAllTables(backup);
    expect(await flag(), 0);
  });

  test('loadType round-trips; a v16 export loads as external', () async {
    await seed();
    await db.insert('exercises', {
      'id': 901,
      'name': 'Pull-ups',
      'categoryId': 1,
      'loadType': 'assisted',
    });
    var backup = await exportRoundTripped();
    await helper.importAllTables(backup);
    Future<Object?> loadType() async => (await db.query(
      'exercises',
      where: 'id = 901',
    )).single['loadType'];
    expect(await loadType(), 'assisted');

    backup = await exportRoundTripped();
    backup['schemaVersion'] = 16;
    for (final row
        in ((backup['tables'] as Map)['exercises'] as List).cast<Map>()) {
      row.remove('loadType');
    }
    await helper.importAllTables(backup);
    expect(await loadType(), 'external');
  });

  test('template set counts, order and the workout template id round-trip; '
      'a v14 export loads with them unset', () async {
    await seed();
    await db.insert('workout_templates', {
      'id': 900,
      'name': 'Push',
      'exerciseIds': '1,2',
      'setCounts': '3,',
      'sortOrder': 2,
      'createdDate': DateTime(2026, 11, 1).toIso8601String(),
    });
    await db.insert('workout_sessions', {
      'id': 900,
      'date': DateTime(2026, 12, 1).toIso8601String(),
      'isCompleted': 1,
      'templateId': 900,
    });
    var backup = await exportRoundTripped();
    await helper.importAllTables(backup);
    Future<Map<String, Object?>> template() async =>
        (await db.query('workout_templates', where: 'id = 900')).single;
    Future<Object?> sessionTemplate() async => (await db.query(
      'workout_sessions',
      where: 'id = 900',
    )).single['templateId'];
    expect((await template())['setCounts'], '3,');
    expect((await template())['sortOrder'], 2);
    expect(await sessionTemplate(), 900);

    backup = await exportRoundTripped();
    backup['schemaVersion'] = 14;
    final tables = backup['tables'] as Map;
    for (final row in (tables['workout_templates'] as List).cast<Map>()) {
      row.remove('setCounts');
      row.remove('sortOrder');
    }
    for (final row in (tables['workout_sessions'] as List).cast<Map>()) {
      row.remove('templateId');
    }
    for (final row in (tables['user_profiles'] as List).cast<Map>()) {
      row.remove('templateRotation');
    }
    await helper.importAllTables(backup);
    expect((await template())['setCounts'], isNull);
    expect((await template())['sortOrder'], isNull);
    expect(await sessionTemplate(), isNull);
    for (final row in await db.query('user_profiles')) {
      expect(row['templateRotation'], 0);
    }
  });

  test('unknown columns in a row are ignored', () async {
    await seed();
    final backup = await exportRoundTripped();
    final sets = (backup['tables'] as Map)['exercise_sets'] as List;
    (sets.first as Map)['someFutureColumn'] = 'x';

    await helper.importAllTables(backup);

    expect(await db.query('exercise_sets'), hasLength(1));
  });

  group('refuses, leaving the current data untouched,', () {
    Future<void> expectRejected(Map<String, dynamic> backup) async {
      await seed();
      final before = await snapshot();

      await expectLater(
          helper.importAllTables(backup), throwsA(isA<FormatException>()));

      expect(await snapshot(), before);
    }

    test('a file from a newer schema', () async {
      final backup = await exportRoundTripped();
      backup['schemaVersion'] = DatabaseHelper.schemaVersion + 1;
      await expectRejected(backup);
    });

    test('a file that is not an export', () async {
      final backup = await exportRoundTripped();
      backup['format'] = 'something-else';
      await expectRejected(backup);
    });

    test('a file with a malformed row, rolling back the whole import',
        () async {
      final backup = await exportRoundTripped();
      // Valid tables first, so the transaction has already deleted and
      // re-inserted some data by the time it hits the bad row.
      (backup['tables'] as Map)['body_measurements'] = ['not a row'];
      await expectRejected(backup);
    });
  });

  group('BackupService', () {
    test('readBackup reports what the file holds', () async {
      await seed();
      final read = BackupService.readBackup(await helper.exportAllTablesAsJson());

      expect(read.summary.workouts, 1);
      expect(read.summary.sets, 1);
      expect(read.summary.weightEntries, 1);
      expect(read.summary.measurements, 1);
      expect(read.summary.schemaVersion, DatabaseHelper.schemaVersion);
    });

    test('readBackup rejects text that is not JSON', () {
      expect(() => BackupService.readBackup('not json'),
          throwsA(isA<FormatException>()));
    });

    test('restore recomputes record flags under the current rule', () async {
      final backup = await exportRoundTripped();
      final tables = backup['tables'] as Map<String, dynamic>;
      final set = {
        'workoutSessionId': 1,
        'exerciseId': 1,
        'setNumber': 1,
        'isWarmup': 0,
      };
      tables['workout_sessions'] = [
        {
          'id': 1,
          'date': DateTime(2026, 1, 1).toIso8601String(),
          'isCompleted': 1,
        },
      ];
      // Neither flagged, as the old heaviest-weight rule left them: the
      // 100×10 is no heavier than the 100×5. Under the rep rule it's a record.
      tables['exercise_sets'] = [
        {...set, 'id': 1, 'weight': 100.0, 'reps': 5, 'isPersonalRecord': 0,
          'timestamp': DateTime(2026, 1, 1, 10).toIso8601String()},
        {...set, 'id': 2, 'weight': 100.0, 'reps': 10, 'isPersonalRecord': 0,
          'timestamp': DateTime(2026, 1, 1, 10, 5).toIso8601String()},
      ];

      await BackupService.restore(backup);

      final flags = await db.query('exercise_sets',
          columns: ['id', 'isPersonalRecord'], orderBy: 'id');
      expect(flags.map((row) => row['isPersonalRecord']), [0, 1]);
    });
  });

  // Found in the review of the Gemini branch: "Clear all data" deletes the
  // categories but AUTOINCREMENT keeps counting, so the new ones got other
  // ids than the 1 to 6 written on the default exercises.
  group('default exercises keep their category', () {
    Future<Map<String, String?>> categoryByExercise() async => {
          for (final row in await db.rawQuery(
            'SELECT e.name, c.name AS category FROM exercises e '
            'LEFT JOIN exercise_categories c ON c.id = e.categoryId',
          ))
            row['name'] as String: row['category'] as String?,
        };

    test('after Clear all data, twice', () async {
      final fresh = await categoryByExercise();
      expect(fresh.values, everyElement(isNotNull));
      await helper.clearAllData();
      expect(await categoryByExercise(), fresh);
      await helper.clearAllData();
      expect(await categoryByExercise(), fresh);
    });

    // What an install that cleared its data before the fix looks like.
    Future<void> breakCategories() async {
      await db.rawUpdate('UPDATE exercise_categories SET id = id + 6');
      expect(
        (await categoryByExercise()).values,
        everyElement(isNull),
      );
    }

    test('an install already hit is repaired when it opens', () async {
      final fresh = await categoryByExercise();
      await breakCategories();
      // One the lifter moved since, and one pointing at nothing known.
      await db.update('exercises', {'categoryId': 7},
          where: 'name = ?', whereArgs: ['Squat']);
      await db.insert('exercises', {'name': 'Odd one', 'categoryId': 99});
      await db.close();
      db = await helper.openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db'));
      DatabaseHelper.setDatabaseForTesting(db);

      final first = (await db.query('exercise_categories', orderBy: 'id'))
          .first['name'] as String;
      expect(await categoryByExercise(), {
        ...fresh,
        'Squat': first,
        'Odd one': first,
      });
    });

    test('and so is a backup made on one', () async {
      final fresh = await categoryByExercise();
      await breakCategories();
      final backup = jsonDecode(await helper.exportAllTablesAsJson())
          as Map<String, dynamic>;
      await BackupService.restore(backup);
      expect(await categoryByExercise(), fresh);
    });
  });

  test('a schema version below 1 or a date that is not text', () {
    Map<String, dynamic> file({Object? version, Object? exportedAt}) => {
          'format': DatabaseHelper.exportFormat,
          'schemaVersion': version ?? DatabaseHelper.schemaVersion,
          'exportedAt': exportedAt,
          'tables': <String, dynamic>{},
        };
    expect(
      () => DatabaseHelper.validateBackup(file(version: 0)),
      throwsA(isA<BackupValidationError>()
          .having((e) => e.code, 'code', BackupErrorCode.noVersion)),
    );
    expect(
      DatabaseHelper.validateBackup(file(exportedAt: 12345)).exportedAt,
      isNull,
    );
  });

  test('a carriage return in a CSV field is quoted', () async {
    await db.insert('weight_entries', {
      'weight': 82.0,
      'date': '2026-01-01T08:00:00.000',
      'notes': 'a\rb',
    });
    expect(await helper.exportWeightEntriesAsCsv(), contains('"a\rb"'));
  });
}
