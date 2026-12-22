// Roadmap P2-M10: a well-used database of each schema that was on users'
// phones (v8 and v10) goes through every later migration in one go, the way
// an update from the store takes it. database_migration_test.dart checks each
// migration on a few rows; this one checks that a whole history comes out
// row for row as it went in.
//
// test/fixtures/schema_v*.sql are frozen: they are what the shipped builds
// created. A new migration needs no change here, unless it changes stored
// values on purpose.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_consistency.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../tool/synthetic_history.dart';

typedef Rows = List<Map<String, Object?>>;

/// The exercise of [_orphanId]'s set was deleted by an old build, which left
/// the set behind.
const _deletedExerciseId = 99;
const _orphanId = 900001;

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late String dbPath;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_upgrade_chain');
    dbPath = p.join(tempDir.path, 'gym_tracker.db');
  });

  tearDown(() {
    DatabaseHelper.setDatabaseForTesting(null);
    tempDir.deleteSync(recursive: true);
  });

  /// The CREATE statements of a frozen schema.
  List<String> frozenSchema(int version) {
    final sql = File('test/fixtures/schema_v$version.sql')
        .readAsLinesSync()
        .where((line) => !line.startsWith('--'))
        .join('\n');
    return [
      for (final statement in sql.split(';'))
        if (statement.trim().isNotEmpty) statement.trim(),
    ];
  }

  Future<Rows> tableInfo(Database db, String table) =>
      db.rawQuery('PRAGMA table_info($table)');

  Future<Map<String, Rows>> allRows(Database db) async => {
    for (final table in DatabaseHelper.dataTables)
      if ((await tableInfo(db, table)).isNotEmpty)
        table: [
          for (final row in await db.query(table, orderBy: 'id')) {...row},
        ],
  };

  /// What a lifter who used everything the old build had would have on disk:
  /// the synthetic history, plus the tables and columns it leaves empty.
  Map<String, Rows> wellUsed() {
    final tables = syntheticBackup()['tables'] as Map<String, Object?>;
    final rows = <String, Rows>{
      for (final entry in tables.entries)
        entry.key: [
          for (final row in entry.value as List)
            {...row as Map<String, Object?>},
        ],
    };
    rows['user_profiles']!.single.addAll({
      'name': 'Zoë',
      'weightUnit': 'lbs',
      'themeMode': 'dark',
      'defaultBarWeightKg': 15.0,
      'accentColorLight': 0xFF336699,
      'highlightColorDark': 0xFFAA5500,
      'weeklyWorkoutGoal': 4,
      'homeLayout': 'streak,recent',
      'autoBackupEnabled': 0,
      'lastBackupAt': '2026-06-29T21:00:00.000',
      'lastProgressExerciseId': 3,
      'restTimerSeconds': 150,
      'partialRepsEnabled': 1,
      'targetWeight': 78.5,
      'targetWeightStart': 82.0,
      'workoutReminderDays': '1,3,5',
      'workoutReminderMinutes': 1110,
      'weighInReminderDays': '7',
      'weighInReminderMinutes': 480,
      'notificationSoundEnabled': 0,
      'coachEnabled': 0,
    });
    rows['exercises']!.first.addAll({'isFavorite': 1, 'barWeightKg': 12.5});
    rows['exercises']!.add({
      'id': 60,
      'name': 'Panca "alta" — più lenta',
      'categoryId': 1,
      'instructions': 'Scapole addotte;\npausa al petto.',
      'muscleGroups': 'Chest,Triceps',
    });
    final sets = rows['exercise_sets']!;
    for (final set in sets) {
      final id = set['id'] as int;
      if (id % 20 == 0) set['partialReps'] = 2;
      if (id % 50 == 0) set['notes'] = 'Presa stretta, è andata bene';
      if (id % 30 == 0) set['isPersonalRecord'] = 1;
    }
    final last = rows['workout_sessions']!.last;
    last['notes'] = 'Fine blocco 🎉';
    final lastSets = [
      for (final set in sets)
        if (set['workoutSessionId'] == last['id']) set,
    ];
    sets
      // A plank: time, no weight or reps.
      ..add({
        'id': _orphanId - 1,
        'workoutSessionId': last['id'],
        'exerciseId': 60,
        'setNumber': 90,
        'duration': 45,
        'timestamp': lastSets.last['timestamp'],
      })
      ..add({
        'id': _orphanId,
        'workoutSessionId': last['id'],
        'exerciseId': _deletedExerciseId,
        'setNumber': 91,
        'weight': 40.0,
        'reps': 12,
        'timestamp': lastSets.last['timestamp'],
      });
    final paired = {for (final set in lastSets) set['exerciseId']}
        .take(2)
        .toList();
    rows['workout_exercise_groups']!.addAll([
      for (final (order, exercise) in paired.indexed)
        {
          'id': order + 1,
          'workoutSessionId': last['id'],
          'exerciseId': exercise,
          'groupId': 1,
          'groupOrder': order,
        },
    ]);
    rows['workout_templates']!.addAll([
      {
        'id': 1,
        'name': 'Spinta A',
        'categoryId': 1,
        'notes': 'Lunedì',
        'exerciseIds': '1,2,60',
        'createdDate': '2025-09-01T10:00:00.000',
        'exerciseGroupIds': '1,1,',
      },
      {'id': 4, 'name': 'Vuota', 'createdDate': '2025-10-01T10:00:00.000'},
    ]);
    rows['body_measurements']!.addAll([
      for (final (i, (type, value)) in [
        ('waist', 84.5),
        ('bodyFat', 16.2),
        ('waist', 83.0),
      ].indexed)
        {
          'id': i + 1,
          'type': type,
          'value': value,
          'date': DateTime(2026, 1 + i, 2).toIso8601String(),
          if (i == 0) 'notes': 'Al mattino',
        },
    ]);
    return rows;
  }

  /// Creates and fills a [version] database at [dbPath]; returns its rows.
  Future<Map<String, Rows>> populate(int version) async {
    final db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version,
        onCreate: (db, _) async {
          for (final statement in frozenSchema(version)) {
            await db.execute(statement);
          }
        },
      ),
    );
    final rows = wellUsed();
    final batch = db.batch();
    for (final table in DatabaseHelper.dataTables) {
      final columns = {
        for (final column in await tableInfo(db, table)) column['name'],
      };
      if (columns.isEmpty) continue;
      for (final row in rows[table]!) {
        batch.insert(table, {
          for (final entry in row.entries)
            if (columns.contains(entry.key)) entry.key: entry.value,
        });
      }
    }
    await batch.commit(noResult: true);
    final before = await allRows(db);
    await db.close();
    return before;
  }

  /// A table_info row without its position, which ALTER TABLE can't choose.
  Map<String, Object?> column(Map<String, Object?> info) =>
      {...info}..remove('cid');

  for (final version in [8, 10]) {
    test('a well-used v$version database reaches the current schema with '
        'every row as it was', () async {
      final before = await populate(version);
      // The history is worth the name, and nothing the old schema had is
      // left empty.
      expect(before['workout_sessions'], hasLength(150));
      expect(before['exercise_sets']!.length, greaterThan(2000));
      for (final MapEntry(key: table, value: rows) in before.entries) {
        expect(rows, isNotEmpty, reason: table);
      }
      expect(before.containsKey('coach_feedback'), version >= 10);

      final db = await DatabaseHelper().openDatabaseAt(dbPath);
      addTearDown(db.close);
      DatabaseHelper.setDatabaseForTesting(db);
      final fresh = await DatabaseHelper().openDatabaseAt(
        p.join(tempDir.path, 'fresh.db'),
      );
      addTearDown(fresh.close);
      expect(await db.getVersion(), await fresh.getVersion());

      final export = jsonDecode(
        await BackupService.exportAllAsJson(),
      ) as Map<String, dynamic>;
      final after = {
        for (final table in DatabaseHelper.dataTables)
          table: {
            for (final row in export['tables'][table] as List)
              (row as Map<String, dynamic>)['id'] as int: row,
          },
      };

      // The set whose exercise was gone has an archived one (v16).
      final archived = after['exercises']!.remove(_deletedExerciseId)!;
      expect(archived['name'], 'Deleted exercise #$_deletedExerciseId');
      expect(archived['archivedAt'], isNotNull);

      for (final table in DatabaseHelper.dataTables) {
        final info = await tableInfo(db, table);
        expect(
          {for (final c in info) c['name']: column(c)},
          {for (final c in await tableInfo(fresh, table)) c['name']: column(c)},
          reason: '$table has the columns of a fresh install',
        );

        final old = before[table] ?? const [];
        expect(after[table]!.keys, unorderedEquals(old.map((r) => r['id'])));
        if (old.isEmpty) continue;
        // Columns added since hold what a row that never set them holds.
        final added = {
          for (final row in await db.rawQuery(
            'SELECT ${[for (final c in info)
              if (!old.first.containsKey(c['name'])) '${c['dflt_value'] ?? 'NULL'} AS ${c['name']}', '0 AS id'].join(', ')}',
          ))
            ...row,
        }..remove('id');
        for (final row in old) {
          expect(after[table]![row['id']], {
            ...row,
            ...added,
          }, reason: '$table ${row['id']}');
        }
      }

      final report = await DatabaseConsistency.check(
        db,
        fullIntegrityCheck: true,
      );
      expect(report.findings, isEmpty, reason: '$report');

      // And the lifter's next backup is one that restores.
      final readable = BackupService.readBackup(jsonEncode(export));
      expect(readable.warnings, isEmpty);
      await BackupService.trialRestore(readable.backup);
    });
  }
}
