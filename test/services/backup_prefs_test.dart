// Plan 2 S5: the coach's per-device state travels in backups under
// "prefs", and nothing else from SharedPreferences ever does.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/coach_review_store.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/db_snapshots.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;

  const coachState = {
    CoachReviewStore.prefsKey: ['2026-12-07|volume:Chest'],
    CoachReviewStore.deloadKey: ['2026-12-07|2026-12-13'],
    CoachReviewStore.blockKey: '2026-11-16|5',
  };

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      ...coachState,
      // Stand-ins for what must never leave the device.
      'platelog_pro': true,
      'backup_auto_index': '[]',
      'flutter_unrelated': 'x',
    });
    tempDir = Directory.systemTemp.createTempSync('gym_app_backup_prefs');
    DatabaseHelper.setDatabaseForTesting(
      await DatabaseHelper().openDatabaseAt(
        p.join(tempDir.path, 'gym_tracker.db'),
      ),
    );
  });

  tearDown(() async {
    await (await DatabaseHelper().database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    tempDir.deleteSync(recursive: true);
  });

  test('the export carries exactly the coach keys', () async {
    final json = jsonDecode(await BackupService.exportAllAsJson());
    expect(json['prefs'], coachState);
    expect(json.toString(), isNot(contains('platelog_pro')));
    // Still a valid backup for this build and older ones' validator.
    expect(DatabaseHelper.validateBackup(json).workouts, 0);
  });

  test('a restore replaces the coach keys, the rest stays', () async {
    final backup = jsonDecode(
      await BackupService.exportAllAsJson(),
    ) as Map<String, dynamic>;
    backup['prefs'] = {
      CoachReviewStore.deloadKey: ['2026-10-05|2026-10-11'],
    };
    await BackupService.restore(backup);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(CoachReviewStore.deloadKey), [
      '2026-10-05|2026-10-11',
    ]);
    expect(
      prefs.get(CoachReviewStore.blockKey),
      isNull,
      reason: 'no block was running when that backup was made',
    );
    expect(prefs.get(CoachReviewStore.prefsKey), isNull);
    expect(prefs.getBool('platelog_pro'), isTrue);
  });

  test('a backup without prefs leaves this device\'s as they are', () async {
    final backup = await DatabaseHelper().exportAllTables();
    expect(backup.containsKey('prefs'), isFalse);
    await BackupService.restore(backup);
    expect(await BackupService.currentPrefs(), coachState);
  });

  test('Undo after a restore puts the coach keys back too', () async {
    final backup = jsonDecode(
      await BackupService.exportAllAsJson(),
    ) as Map<String, dynamic>;
    backup['prefs'] = <String, dynamic>{};
    await BackupService.restoreUndoable(backup);
    expect(await BackupService.currentPrefs(), isEmpty);

    await BackupService.undo((await DbSnapshots.pendingUndo())!);
    expect(await BackupService.currentPrefs(), coachState);
  });
}
