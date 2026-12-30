// Roadmap P2-M5 (N8): an incomplete or damaged backup is refused before
// anything is replaced, and every complete one, however old, still loads.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/app_version.dart';
import 'package:gym_app/services/backup_inspector.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

typedef Json = Map<String, dynamic>;

/// A value a column of this type takes.
Object _value(BackupColumn column) => switch (column.type) {
  'INTEGER' => 1,
  'REAL' => 1.5,
  _ => column.isDate ? '2026-01-01T10:00:00.000' : '1',
};

/// A backup as schema [version] wrote it: only the tables it is known to
/// have, one row each, and in each row only what no migration added (those
/// columns are all nullable or have a default). Every reference is to id 1.
Json _oldBackup(int version) => _decoded({
  'format': DatabaseHelper.exportFormat,
  'schemaVersion': version,
  'exportedAt': '2026-01-01T10:00:00.000',
  'tables': <String, dynamic>{
    for (final MapEntry(key: table, value: since)
        in BackupInspector.tableSince.entries)
      if (version >= since)
        table: [
          {
            for (final MapEntry(key: name, value: column)
                in BackupInspector.columns[table]!.entries)
              if (!column.nullable && !column.optional) name: _value(column),
          },
        ],
  },
});

/// [backup] as it reads from a file.
Json _decoded(Json backup) => jsonDecode(jsonEncode(backup)) as Json;

List<dynamic> _rows(Json backup, String table) =>
    (backup['tables'] as Json)[table] as List<dynamic>;

Json _row(Json backup, String table) => _rows(backup, table).first as Json;

List<String> _issues(Json backup) => [
  for (final issue in BackupInspector.inspect(backup).issues) '$issue',
];

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_inspector');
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

  /// What the app writes, decoded: one workout with one set on top of the
  /// seeded exercises.
  Future<Json> export() async {
    final workout = await db.insert('workout_sessions', {
      'date': '2026-12-01T18:00:00.000',
      'name': 'Lunedì',
      'isCompleted': 1,
    });
    await db.insert('exercise_sets', {
      'workoutSessionId': workout,
      'exerciseId': 1,
      'setNumber': 1,
      'weight': 100.0,
      'reps': 8,
      'timestamp': '2026-12-01T18:05:00.000',
    });
    return jsonDecode(await BackupService.exportAllAsJson()) as Json;
  }

  group('the spec is the schema', () {
    test('every exported table, no other', () {
      expect(
        BackupInspector.columns.keys,
        unorderedEquals(DatabaseHelper.dataTables),
      );
      expect(
        BackupInspector.tableSince.keys,
        unorderedEquals(DatabaseHelper.dataTables),
      );
    });

    test('every column, with its type and whether it can be missing', () async {
      for (final table in DatabaseHelper.dataTables) {
        final actual = {
          for (final info in await db.rawQuery('PRAGMA table_info($table)'))
            info['name'] as String: (
              info['type'] as String,
              info['notnull'] == 0 && info['pk'] == 0,
              info['notnull'] == 1 && info['dflt_value'] != null,
            ),
        };
        expect(
          {
            for (final MapEntry(:key, :value)
                in BackupInspector.columns[table]!.entries)
              key: (value.type, value.nullable, value.optional),
          },
          actual,
          reason: table,
        );
      }
    });

    test('every unique index', () async {
      final actual = <String, List<String>>{};
      for (final table in DatabaseHelper.dataTables) {
        for (final index in await db.rawQuery('PRAGMA index_list($table)')) {
          if (index['unique'] != 1) continue;
          actual[table] = [
            for (final info in await db.rawQuery(
              'PRAGMA index_info("${index['name']}")',
            ))
              info['name'] as String,
          ];
        }
      }
      expect(BackupInspector.uniqueKeys, actual);
    });
  });

  group('accepted', () {
    test('what the app writes, with its counts and checksum', () async {
      final backup = await export();
      final integrity = backup['integrity'] as Json;
      expect(integrity['appVersion'], '$appVersion+$appBuildNumber');
      expect(integrity['commit'], isNotEmpty);
      expect(
        (integrity['counts'] as Json).keys,
        unorderedEquals(DatabaseHelper.dataTables),
      );
      expect((integrity['counts'] as Json)['exercise_sets'], 1);
      expect(integrity['tablesSha256'], hasLength(64));
      expect(_issues(backup), isEmpty);
    });

    test('the checksum is that of the tables as sorted JSON', () async {
      Object? sorted(Object? value) => switch (value) {
        final Map<String, dynamic> map => {
          for (final key in map.keys.toList()..sort()) key: sorted(map[key]),
        },
        final List<dynamic> list => [for (final item in list) sorted(item)],
        _ => value,
      };
      final rows = [
        for (var i = 0; i < 2000; i++)
          {
            'note': 'più "forza" \u{1F4AA}\n$i',
            'id': i,
            'weight': i / 7,
            if (i.isEven) 'cut': '\u{1F4AA}'.substring(0, 1),
            'none': null,
          },
      ];
      for (final tables in <Json>[
        (await export())['tables'] as Json,
        {},
        {'b': <Object?>[], 'a': rows, 'c': null},
        {
          'odd': [
            null,
            1,
            'x',
            [1, <String, Object?>{}],
          ],
          'map': {'b': 1, 'a': 2},
        },
      ]) {
        // Every backup already out there carries this one.
        final whole = sha256.convert(utf8.encode(jsonEncode(sorted(tables))));
        expect(BackupInspector.tablesSha256(tables), '$whole');
      }
    });

    test(
      'the same file re-indented, with its columns in another order',
      () async {
        final backup = await export();
        final workout = _row(backup, 'workout_sessions');
        _rows(backup, 'workout_sessions')[0] = Map.fromEntries(
          workout.entries.toList().reversed,
        );
        expect(_issues(_decoded(backup)), isEmpty);
      },
    );

    for (var version = 1; version <= DatabaseHelper.schemaVersion; version++) {
      test('a v$version backup, and it restores', () async {
        final read = BackupService.readBackup(jsonEncode(_oldBackup(version)));
        expect(read.warnings, isEmpty);
        await DatabaseHelper().importAllTables(read.backup);
        for (final table in (read.backup['tables'] as Json).keys) {
          expect(await db.query(table), hasLength(1), reason: table);
        }
      });
    }

    test('the synthetic history', () {
      final read = BackupService.readBackup(
        File('test/fixtures/synthetic_history.json').readAsStringSync(),
      );
      expect(read.warnings, isEmpty);
    });

    test('whole numbers either way: 80 for a weight, 5.0 for reps', () async {
      final backup = _oldBackup(17);
      _row(backup, 'exercise_sets').addAll({'weight': 80, 'reps': 5.0});
      expect(_issues(backup), isEmpty);
    });

    test('tables and columns it does not know', () {
      final backup = _oldBackup(17);
      (backup['tables'] as Json)['something'] = [1];
      _row(backup, 'exercises')['something'] = true;
      expect(_issues(backup), isEmpty);
    });
  });

  group('refused', () {
    test('a missing table, from the version that has it', () {
      for (final MapEntry(key: table, value: since)
          in BackupInspector.tableSince.entries) {
        final backup = _oldBackup(DatabaseHelper.schemaVersion);
        (backup['tables'] as Json).remove(table);
        expect(
          BackupInspector.inspect(backup).errors.map((issue) => '$issue'),
          ['missingTable in $table: 1'],
          reason: table,
        );
        if (since > 1) {
          backup['schemaVersion'] = since - 1;
          expect(BackupInspector.inspect(backup).errors, isEmpty);
        }
      }
    });

    test('a missing table with counts is reported once', () async {
      final backup = await export();
      (backup['tables'] as Json).remove('exercise_sets');
      expect(_issues(backup), ['missingTable in exercise_sets: 1']);
    });

    test('fewer or more rows than were written', () async {
      final backup = await export();
      final sets = _rows(backup, 'exercise_sets');
      sets.add({...sets.single as Json, 'id': 99});
      expect(_issues(backup), ['countMismatch in exercise_sets: 2 of 1']);
      sets.clear();
      expect(_issues(backup), ['countMismatch in exercise_sets: 0 of 1']);
    });

    test('an integrity block in another shape', () async {
      final backup = await export();
      for (final integrity in [
        null,
        'x',
        <String, dynamic>{},
        {
          'counts': {'exercises': '3'},
        },
      ]) {
        backup['integrity'] = integrity;
        expect(_issues(backup), ['invalidIntegrity: 1']);
      }
    });

    test('a table that is not a list, a row that is not an object', () {
      final backup = _oldBackup(17);
      (backup['tables'] as Json)['weight_entries'] = 'x';
      _rows(backup, 'readiness')[0] = 3;
      expect(_issues(backup), [
        'invalidRow in weight_entries: 1',
        'invalidRow in readiness: 1',
      ]);
    });

    test('a value that is missing, null or of the wrong type', () {
      void broken(void Function(Json set) change) {
        final backup = _oldBackup(17);
        change(_row(backup, 'exercise_sets'));
        expect(_issues(backup), ['invalidRow in exercise_sets: 1']);
      }

      broken((set) => set.remove('id'));
      broken((set) => set.remove('timestamp'));
      broken((set) => set['exerciseId'] = null);
      // It has a default, but an explicit null can't be stored.
      broken((set) => set['isWarmup'] = null);
      broken((set) => set['weight'] = '80');
      broken((set) => set['reps'] = 8.5);
      broken((set) => set['isWarmup'] = true);
      broken((set) => set['notes'] = 3);
      broken((set) => set['weight'] = double.infinity);
      broken((set) => set['reps'] = double.infinity);
    });

    test('a repeated id, or a repeated unique value', () {
      final backup = _oldBackup(17);
      _rows(
        backup,
        'workout_sessions',
      ).add({..._row(backup, 'workout_sessions')});
      // Another id, but the same workout checked in twice.
      _rows(backup, 'readiness').add({..._row(backup, 'readiness'), 'id': 2});
      expect(_issues(backup), [
        'duplicateRow in workout_sessions: 1',
        'duplicateRow in readiness: 1',
      ]);
    });

    test('a file cut anywhere, even inside an accented letter', () async {
      await export();
      final bytes = utf8.encode(await BackupService.exportAllAsJson());
      final accent = bytes.indexOf(0xc3);
      expect(accent, isPositive);
      for (final end in [accent + 1, bytes.length ~/ 2, bytes.length - 1]) {
        expect(
          () => BackupService.readBackupBytes(bytes.sublist(0, end)),
          throwsA(
            isA<BackupValidationError>().having(
              (e) => e.code,
              'code',
              BackupErrorCode.truncated,
            ),
          ),
        );
      }
      expect(BackupService.readBackupBytes(bytes).warnings, isEmpty);
    });

    test('another kind of file is not called a damaged backup', () {
      expect(
        () => BackupService.readBackupBytes(
          Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0]),
        ),
        throwsA(
          isA<BackupValidationError>().having(
            (e) => e.code,
            'code',
            BackupErrorCode.notJson,
          ),
        ),
      );
    });
  });

  group('a picked file', () {
    Future<ReadableBackup> read(List<int> bytes, {int chunk = 1000}) =>
        BackupService.readBackupStream(
          Stream.fromIterable([
            for (var i = 0; i < bytes.length; i += chunk)
              bytes.sublist(i, math.min(i + chunk, bytes.length)),
          ]),
        );

    test('reads like its bytes, wherever they are split', () async {
      await export();
      final bytes = utf8.encode(await BackupService.exportAllAsJson());
      expect((await read(bytes)).summary.workouts, 1);
      // As a text editor may save it.
      final marked = [0xef, 0xbb, 0xbf, 0x0a, ...bytes];
      expect((await read(marked, chunk: 1)).summary.workouts, 1);
      await expectLater(
        read(bytes.sublist(0, bytes.length ~/ 2)),
        throwsA(
          isA<BackupValidationError>().having(
            (e) => e.code,
            'code',
            BackupErrorCode.truncated,
          ),
        ),
      );
    });

    test('a film is turned down at its first bytes', () async {
      var asked = 0;
      Stream<List<int>> film() async* {
        for (; asked < 1000; asked++) {
          yield List.filled(1 << 16, 0x20 + asked);
        }
      }

      final isNotJson = throwsA(
        isA<BackupValidationError>().having(
          (e) => e.code,
          'code',
          BackupErrorCode.notJson,
        ),
      );
      await expectLater(BackupService.readBackupStream(film()), isNotJson);
      expect(asked, lessThan(5));
      // Nor does something endless that begins like JSON get far.
      await expectLater(
        BackupService.readBackupStream(
          Stream.fromIterable([
            for (var i = 0; i < 10; i++) utf8.encode('{"a": "'.padRight(100)),
          ]),
          maxBytes: 500,
        ),
        isNotJson,
      );
    });
  });

  test('a date the app could not read is refused', () {
    for (final (table, column) in [
      ('workout_sessions', 'date'),
      ('exercise_sets', 'timestamp'),
      ('weight_entries', 'date'),
      ('user_profiles', 'createdDate'),
      ('user_profiles', 'lastBackupAt'),
      ('daily_habits', 'day'),
    ]) {
      final backup = _oldBackup(18);
      expect(_issues(backup), isEmpty);
      _row(backup, table)[column] = '01/12/2026';
      expect(_issues(backup), ['invalidRow in $table: 1'], reason: column);
    }
  });

  group('restored with a warning', () {
    test('sets whose exercise is gone, which the restore repairs', () async {
      final backup = _oldBackup(9);
      _row(backup, 'exercise_sets')['exerciseId'] = 7;
      final read = BackupService.readBackup(jsonEncode(backup));
      expect(read.warnings.map((issue) => '$issue'), [
        'setWithoutExercise in exercise_sets: 1',
      ]);
      await BackupService.restore(read.backup);
      final repaired = await db.query('exercises', where: 'id = 7');
      expect(repaired.single['name'], 'Deleted exercise #7');
    });

    test('any other row that points nowhere', () {
      final backup = _oldBackup(17);
      _row(backup, 'exercise_sets')['workoutSessionId'] = 7;
      _row(backup, 'workout_exercise_groups')['workoutSessionId'] = 7;
      _row(backup, 'coach_feedback')['exerciseId'] = 7;
      _row(backup, 'readiness')['workoutSessionId'] = 7;
      _row(backup, 'workout_templates')['exerciseIds'] = '1,7';
      final inspection = BackupInspector.inspect(backup);
      expect(inspection.errors, isEmpty);
      expect(inspection.warnings.map((issue) => '$issue'), [
        'danglingReference in exercise_sets: 1',
        'danglingReference in workout_exercise_groups: 1',
        'danglingReference in coach_feedback: 1',
        'danglingReference in readiness: 1',
        'danglingReference in workout_templates: 1',
      ]);
    });

    test('a value changed after the file was written', () async {
      final backup = await export();
      _row(backup, 'exercise_sets')['weight'] = 200.0;
      final inspection = BackupInspector.inspect(backup);
      expect(inspection.errors, isEmpty);
      expect(inspection.warnings.map((issue) => '$issue'), [
        'checksumMismatch: 1',
      ]);
    });
  });
}
