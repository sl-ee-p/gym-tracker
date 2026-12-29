// Plan 2 S2: a copy of the database before anything replaces it wholesale.
// Pins that snapshots are taken and pruned, that Undo after a restore or a
// clear brings the old data back, and that a migration failing halfway
// leaves the old file as it was. Real SQLite through sqflite_common_ffi.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/db_snapshots.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final helper = DatabaseHelper();
  late Directory tempDir;
  late Directory snapshotDir;
  late String dbPath;
  late DateTime clock;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_snapshots_test');
    snapshotDir = Directory(p.join(tempDir.path, 'snapshots'));
    DbSnapshots.directoryOverride = () async => snapshotDir;
    clock = DateTime(2026, 12, 14, 18);
    DbSnapshots.now = () => clock;
    dbPath = p.join(tempDir.path, 'gym_tracker.db');
    DatabaseHelper.setDatabaseForTesting(await helper.openDatabaseAt(dbPath));
  });

  tearDown(() async {
    DatabaseHelper.upgradeFaultForTesting = null;
    DbSnapshots.now = DateTime.now;
    await (await helper.database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    tempDir.deleteSync(recursive: true);
  });

  Future<int> workoutCount() async =>
      (await helper.rawQuery('SELECT COUNT(*) AS n FROM workout_sessions'))
              .single['n']
          as int;

  Future<void> addWorkouts(int n) async {
    for (var i = 0; i < n; i++) {
      await helper.insert('workout_sessions', {
        'date': DateTime(2026, 12, 1 + i, 18).toIso8601String(),
        'isCompleted': 1,
      });
    }
  }

  test('only the newest 3 are kept, plus the one Undo needs', () async {
    final first = await helper.snapshot(DbSnapshots.restoreReason);
    await DbSnapshots.recordUndo(first, DbSnapshots.restoreReason);
    for (var i = 0; i < 5; i++) {
      clock = clock.add(const Duration(minutes: 1));
      await helper.snapshot(DbSnapshots.undoReason);
    }
    final names = [for (final f in await DbSnapshots.all()) p.basename(f.path)];
    expect(names, [
      '20261214T180500000-pre-undo.db',
      '20261214T180400000-pre-undo.db',
      '20261214T180300000-pre-undo.db',
      '20261214T180000000-pre-restore.db',
    ]);

    await DbSnapshots.clearUndo();
    await DbSnapshots.prune();
    expect(await DbSnapshots.all(), hasLength(3));
  });

  test('a snapshot opens and holds the data of its moment', () async {
    await addWorkouts(4);
    final file = await helper.snapshot(DbSnapshots.clearReason);
    await addWorkouts(1);
    final copy = await openDatabase(file.path, readOnly: true);
    final rows = await copy.rawQuery(
      'SELECT COUNT(*) AS n FROM workout_sessions',
    );
    expect(rows.single['n'], 4);
    expect(await copy.getVersion(), DatabaseHelper.schemaVersion);
    await copy.close();
  });

  test('Undo after a restore brings the old data back', () async {
    await addWorkouts(5);
    final backup = await helper.exportAllTables();
    (backup['tables'] as Map<String, dynamic>)['workout_sessions'] =
        <Map<String, dynamic>>[];
    await BackupService.restoreUndoable(backup);
    expect(await workoutCount(), 0);

    final undo = await DbSnapshots.pendingUndo();
    expect(undo?.reason, DbSnapshots.restoreReason);
    await BackupService.undo(undo!);
    expect(await workoutCount(), 5);
    expect(await DbSnapshots.pendingUndo(), isNull);
    // What Undo replaced was copied aside too.
    expect(
      (await DbSnapshots.all()).map((f) => p.basename(f.path)),
      contains(endsWith('-pre-undo.db')),
    );
  });

  test('Undo after Clear all data, but not after 7 days', () async {
    await addWorkouts(3);
    await BackupService.clearUndoable();
    expect(await workoutCount(), 0);

    clock = clock.add(const Duration(days: 8));
    expect(await DbSnapshots.pendingUndo(), isNull);
    clock = clock.subtract(const Duration(days: 2));
    final undo = await DbSnapshots.pendingUndo();
    expect(undo?.reason, DbSnapshots.clearReason);
    await BackupService.undo(undo!);
    expect(await workoutCount(), 3);
  });

  test('a migration that fails halfway leaves the old file intact', () async {
    await addWorkouts(6);
    await (await helper.database).close();
    DatabaseHelper.setDatabaseForTesting(null);

    // A test-only v99 whose upgrade deletes data, then throws.
    DatabaseHelper.upgradeFaultForTesting = (db) async {
      await db.delete('workout_sessions');
      throw StateError('broken migration');
    };
    await expectLater(
      helper.openWithSafetyNet(dbPath, version: 99),
      throwsA(
        isA<DatabaseOpenFailure>()
            .having((f) => f.snapshot, 'snapshot', isNotNull)
            .having((f) => '${f.error}', 'error', contains('broken migration')),
      ),
    );
    DatabaseHelper.upgradeFaultForTesting = null;

    final db = await helper.openWithSafetyNet(dbPath);
    DatabaseHelper.setDatabaseForTesting(db);
    expect(await db.getVersion(), DatabaseHelper.schemaVersion);
    expect(await workoutCount(), 6);
    expect(
      (await DbSnapshots.all()).map((f) => p.basename(f.path)),
      contains(endsWith('-pre-upgrade-v${DatabaseHelper.schemaVersion}.db')),
    );
  });

  test('no upgrade due, no snapshot', () async {
    await (await helper.database).close();
    DatabaseHelper.setDatabaseForTesting(
      await helper.openWithSafetyNet(dbPath),
    );
    expect(await DbSnapshots.all(), isEmpty);
  });

  test('an unreadable file is a DatabaseOpenFailure, not a crash', () async {
    await (await helper.database).close();
    File(dbPath).writeAsStringSync('not a database');
    await expectLater(
      helper.openWithSafetyNet(dbPath),
      throwsA(isA<DatabaseOpenFailure>()),
    );
    DatabaseHelper.setDatabaseForTesting(
      await helper.openDatabaseAt(p.join(tempDir.path, 'other.db')),
    );
  });

  test('a cut-off copy is no snapshot, and the next one clears it', () async {
    final whole = await helper.snapshot(DbSnapshots.restoreReason);
    final cut = File('${whole.path}.part')..writeAsStringSync('half');
    expect(await DbSnapshots.all(), hasLength(1));
    clock = clock.add(const Duration(minutes: 1));
    await helper.snapshot(DbSnapshots.undoReason);
    expect(cut.existsSync(), isFalse);
    expect(await DbSnapshots.all(), hasLength(2));
  });

  test('whoever asks during a swap gets the new database', () async {
    await addWorkouts(2);
    final copy = await helper.snapshot(DbSnapshots.restoreReason);
    await addWorkouts(3);
    late Future<int> asked;
    DatabaseHelper.replaceFaultForTesting = () async {
      asked = workoutCount();
      // Long enough for an open of its own to do the damage.
      await Future<void>.delayed(const Duration(milliseconds: 200));
    };
    addTearDown(() => DatabaseHelper.replaceFaultForTesting = null);
    await helper.replaceWithFile(copy);
    expect(await asked, 2);
    expect(await workoutCount(), 2);
  });

  test('a copy that fails leaves nothing behind', () async {
    await addWorkouts(1);
    final gone = await helper.openDatabaseAt(p.join(tempDir.path, 'gone.db'));
    await gone.close();
    await expectLater(
      DbSnapshots.ofOpenDatabase(gone, DbSnapshots.undoReason),
      throwsA(anything),
    );
    expect(snapshotDir.listSync(), isEmpty);
  });

  test("Android's cloud backup leaves the copies out", () {
    for (final name in ['backup_rules', 'data_extraction_rules']) {
      final rules = File('android/app/src/main/res/xml/$name.xml')
          .readAsStringSync();
      expect(rules, contains('<exclude domain="file" path="snapshots/" />'));
    }
  });

  test('a swap that fails reports its own error, on a working database', () async {
    await addWorkouts(2);
    final copy = await helper.snapshot(DbSnapshots.restoreReason);
    await addWorkouts(1);
    DatabaseHelper.replaceFaultForTesting = () async =>
        throw const FileSystemException('disk full');
    addTearDown(() => DatabaseHelper.replaceFaultForTesting = null);
    await expectLater(
      helper.replaceWithFile(copy),
      throwsA(isA<FileSystemException>()),
    );
    expect(await workoutCount(), 3);
  });
}
