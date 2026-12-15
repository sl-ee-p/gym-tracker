// Roadmap P1-M4 (N1, N2): the pre-upgrade safety net on a database that
// Android killed without closing, so its last commits are still in the
// -wal file, and a put-back that can't leave a half-copied file behind.
// Real SQLite through sqflite_common_ffi.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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
  late String dbPath;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_upgrade_safety');
    DbSnapshots.directoryOverride = () async =>
        Directory(p.join(tempDir.path, 'snapshots'));
    dbPath = p.join(tempDir.path, 'gym_tracker.db');
  });

  tearDown(() async {
    DatabaseHelper.upgradeFaultForTesting = null;
    DatabaseHelper.replaceFaultForTesting = null;
    DbSnapshots.forceFileCopyForTesting = false;
    final db = await helper.database;
    if (db.isOpen) await db.close();
    DatabaseHelper.setDatabaseForTesting(null);
    tempDir.deleteSync(recursive: true);
  });

  Future<int> countAt(String path) async {
    final db = await openDatabase(path, singleInstance: false);
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM workout_sessions',
    );
    await db.close();
    return rows.single['n'] as int;
  }

  /// Leaves at [dbPath] what a killed process leaves: the main file plus a
  /// -wal holding [n] committed workouts that never reached the main file.
  Future<void> crashWithCommitsInWal(int n) async {
    final livePath = p.join(tempDir.path, 'live', 'gym_tracker.db');
    Directory(p.dirname(livePath)).createSync();
    final live = await helper.openDatabaseAt(livePath);
    await live.rawQuery('PRAGMA journal_mode=WAL');
    await live.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    await live.rawQuery('PRAGMA wal_autocheckpoint=0');
    for (var i = 0; i < n; i++) {
      await live.insert('workout_sessions', {
        'date': DateTime(2026, 12, 1 + i, 18).toIso8601String(),
        'isCompleted': 1,
      });
    }
    expect(File('$livePath-wal').lengthSync(), greaterThan(0));
    // Copied while still open: the process "dies" here.
    File(livePath).copySync(dbPath);
    File('$livePath-wal').copySync('$dbPath-wal');
    await live.close();
  }

  test(
    'a failed upgrade keeps the commits that were still in the WAL',
    () async {
      await crashWithCommitsInWal(5);

      // A test-only v99 whose upgrade deletes data, then throws.
      DatabaseHelper.upgradeFaultForTesting = (db) async {
        await db.delete('workout_sessions');
        throw StateError('broken migration');
      };
      final failure = await helper
          .openWithSafetyNet(dbPath, version: 99)
          .then<DatabaseOpenFailure?>((db) async {
            await db.close();
            return null;
          }, onError: (Object e) => e as DatabaseOpenFailure);
      expect(failure, isNotNull);
      DatabaseHelper.upgradeFaultForTesting = null;

      expect(await countAt(failure!.snapshot!), 5);
      expect(await countAt(dbPath), 5);
    },
  );

  test(
    'the same on SQLite without VACUUM INTO (Android 10 and older)',
    () async {
      await crashWithCommitsInWal(5);
      DbSnapshots.forceFileCopyForTesting = true;
      DatabaseHelper.upgradeFaultForTesting = (db) async =>
          throw StateError('broken migration');
      await expectLater(
        helper.openWithSafetyNet(dbPath, version: 99),
        throwsA(isA<DatabaseOpenFailure>()),
      );
      DatabaseHelper.upgradeFaultForTesting = null;
      expect(await countAt((await DbSnapshots.all()).single.path), 5);
      expect(await countAt(dbPath), 5);
    },
  );

  test(
    'a successful upgrade from a crashed state keeps every commit',
    () async {
      await crashWithCommitsInWal(4);
      final db = await helper.openWithSafetyNet(dbPath, version: 99);
      final rows = await db.rawQuery(
        'SELECT COUNT(*) AS n FROM workout_sessions',
      );
      await db.close();
      expect(rows.single['n'], 4);
      final snapshot = (await DbSnapshots.all()).single;
      expect(await countAt(snapshot.path), 4);
    },
  );

  test(
    'a fault between the copy and the rename leaves the old DB intact',
    () async {
      final db = await helper.openDatabaseAt(dbPath);
      DatabaseHelper.setDatabaseForTesting(db);
      for (var i = 0; i < 3; i++) {
        await db.insert('workout_sessions', {
          'date': DateTime(2026, 12, 1 + i, 18).toIso8601String(),
          'isCompleted': 1,
        });
      }
      final empty = p.join(tempDir.path, 'empty.db');
      await (await helper.openDatabaseAt(empty)).close();

      DatabaseHelper.replaceFaultForTesting = () async =>
          throw const FileSystemException('killed mid-swap');
      await expectLater(
        helper.replaceWithFile(File(empty)),
        throwsA(isA<FileSystemException>()),
      );
      DatabaseHelper.replaceFaultForTesting = null;

      // The old file is untouched, no temp copy is left, and the app has
      // its database open again.
      expect(await countAt(dbPath), 3);
      expect(
        tempDir.listSync().map((e) => p.basename(e.path)),
        isNot(contains(startsWith('gym_tracker.db.'))),
      );
      final reopened = await helper.database;
      expect(reopened.isOpen, isTrue);
      expect(reopened.path, dbPath);

      await helper.replaceWithFile(File(empty));
      expect(await countAt(dbPath), 0);
    },
  );

  test('a raw copy of the database lists the -wal with it (N3)', () async {
    await crashWithCommitsInWal(2);
    final names = (await DatabaseHelper.databaseFiles(dbPath))
        .map((f) => p.basename(f.path));
    expect(names, ['gym_tracker.db', 'gym_tracker.db-wal']);

    // The main file and its -wal, copied side by side, are the whole data.
    final copyPath = p.join(tempDir.path, 'export', 'copy.db');
    Directory(p.dirname(copyPath)).createSync();
    for (final file in await DatabaseHelper.databaseFiles(dbPath)) {
      file.copySync('$copyPath${file.path.substring(dbPath.length)}');
    }
    expect(await countAt(copyPath), 2);
  });
}
