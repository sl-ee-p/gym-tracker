// Audit F5 (docs/plans/08-audit-2026-12.md): a dated backup is on record
// under the name the store really used (A7), and the plain-copy snapshot
// (SQLite without VACUUM INTO) carries the commits still in the WAL (A9).
// Real SQLite.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/db_snapshots.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/folder_backup_store.dart';

/// Saves every file as "`name` (1)", like MediaStore when a file of that
/// name belongs to an earlier install.
class _RenamingStore extends FolderStore {
  _RenamingStore(super.dir);

  @override
  Future<String> write(String fileName, Uint8List bytes) =>
      super.write(fileName.replaceFirst('.json', ' (1).json'), bytes);
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final helper = DatabaseHelper();
  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_audit_f5');
    DbSnapshots.directoryOverride = () async =>
        Directory(p.join(tempDir.path, 'snapshots'));
    DatabaseHelper.setDatabaseForTesting(
      await helper.openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db')),
    );
  });

  tearDown(() async {
    BackupService.store = const DownloadsBackupFileStore();
    BackupService.writeFixedFiles = true;
    BackupService.now = DateTime.now;
    DbSnapshots.forceFileCopyForTesting = false;
    await (await helper.database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    tempDir.deleteSync(recursive: true);
  });

  test(
    'a renamed dated copy is on record, and restorable, by its real name',
    () async {
      final store = _RenamingStore(
        Directory(p.join(tempDir.path, 'auto'))..createSync(),
      );
      BackupService.store = store;
      BackupService.writeFixedFiles = false;
      BackupService.now = () => DateTime(2026, 12, 15, 18);

      final outcome = await BackupService.run();
      expect(outcome.succeeded, isTrue);
      final entry = (await BackupService.datedBackups()).single;
      expect(store.names, {entry.fileName});
      expect(entry.fileName, endsWith(' (1).json'));
      expect(await BackupService.readDated(entry.fileName), isNotNull);
    },
  );

  test('the plain-copy snapshot holds what is still in the WAL', () async {
    final db = await helper.database;
    await db.rawQuery('PRAGMA journal_mode=WAL');
    await db.rawQuery('PRAGMA wal_autocheckpoint=0');
    for (var i = 0; i < 5; i++) {
      await db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 1 + i, 18).toIso8601String(),
        'isCompleted': 1,
      });
    }
    DbSnapshots.forceFileCopyForTesting = true;

    final snapshot = await helper.snapshot(DbSnapshots.restoreReason);
    final copy = await openDatabase(snapshot.path, readOnly: true);
    final rows = await copy.rawQuery(
      'SELECT COUNT(*) AS n FROM workout_sessions',
    );
    await copy.close();
    expect(rows.single['n'], 5);
  });
}
