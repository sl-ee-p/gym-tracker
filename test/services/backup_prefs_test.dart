// Plan 2 S5: the coach's per-device state travels in backups under
// "prefs", and nothing else from SharedPreferences ever does.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/feature_settings.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/services/backup_inspector.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/coach_review_store.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/db_snapshots.dart';
import 'package:gym_app/services/key_lifts_store.dart';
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
    CoachReviewStore.linearKey: ['2026-11-16|5|2026-12-14'],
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

  test('what the lifter set about the features is kept, backed up, restored '
      'and undone (plan 14)', () async {
    final user = UserProvider();
    await user.initialize();
    // Not waited for one by one: neither may undo the other.
    await Future.wait([
      user.changeSetting(WorkoutSettings.repsStep, 2),
      user.updateRpeEnabled(true),
      user.changeSetting(WorkoutSettings.counts, false),
    ]);
    expect(user.rpeEnabled, isTrue);

    final again = UserProvider();
    await again.initialize();
    expect(again.settings(WorkoutSettings.repsStep), 2);
    expect(again.settings(WorkoutSettings.counts), isFalse);

    final backup = jsonDecode(
      await BackupService.exportAllAsJson(),
    ) as Map<String, dynamic>;
    await BackupService.clearUndoable();
    await again.initialize();
    expect(again.settings.isDefault(WorkoutSettings.all), isTrue);

    await BackupService.undo((await DbSnapshots.pendingUndo())!);
    await again.initialize();
    expect(again.settings(WorkoutSettings.repsStep), 2);

    await again.resetSettings(WorkoutSettings.all);
    expect(
      (await SharedPreferences.getInstance()).get(FeatureSettings.prefsKey),
      isNull,
    );
    await BackupService.restore(backup);
    await again.initialize();
    expect(again.settings(WorkoutSettings.repsStep), 2);
    expect(again.settings(WorkoutSettings.counts), isFalse);
  });

  test('a restore keeps when this phone last made a backup', () async {
    final db = await DatabaseHelper().database;
    Future<void> backedUpAt(String? at) async {
      if (await db.update('user_profiles', {'lastBackupAt': at}) == 0) {
        await db.insert('user_profiles', {
          'name': 'Ada',
          'createdDate': '2026-12-01T00:00:00.000',
          'lastBackupAt': at,
        });
      }
    }

    Future<Object?> lastBackup() async =>
        (await (await DatabaseHelper().database).query('user_profiles'))
            .single['lastBackupAt'];

    await backedUpAt('2026-12-29T21:12:00.000');
    final backup = await BackupService.exportAll();
    await backedUpAt('2026-12-29T22:12:00.000');
    await BackupService.restoreUndoable(backup);
    expect(await lastBackup(), '2026-12-29T22:12:00.000');

    // A phone that never made one takes what the file says.
    await (await DatabaseHelper().database).update('user_profiles', {
      'lastBackupAt': null,
    });
    await BackupService.restoreUndoable(backup);
    expect(await lastBackup(), '2026-12-29T21:12:00.000');
  });

  group('pinned key lifts (Plan 13 A6)', () {
    test('export carries key_lift_ids and BackupInspector ignores unknown prefs', () async {
      await KeyLiftsStore().savePinnedIds([1, 2, 3]);
      final json =
          jsonDecode(await BackupService.exportAllAsJson())
              as Map<String, dynamic>;
      expect((json['prefs'] as Map)['key_lift_ids'], ['1', '2', '3']);
      expect(BackupInspector.inspect(json).issues, isEmpty);

      // Unknown future prefs keys are ignored cleanly by BackupInspector.
      (json['prefs'] as Map<String, dynamic>)['future_unknown_pref'] = [
        'a',
        'b',
      ];
      expect(BackupInspector.inspect(json).issues, isEmpty);
    });

    test('restore drops pinned exercise ids missing from the restored DB', () async {
      final db = await DatabaseHelper().database;
      final existingIds = [
        for (final r in await db.query('exercises', columns: ['id'], limit: 2))
          (r['id'] as num).toInt(),
      ];
      final backup =
          jsonDecode(await BackupService.exportAllAsJson())
              as Map<String, dynamic>;

      // Mix valid ids with ids that do not exist in the restored DB.
      backup['prefs'] = {
        ...coachState,
        KeyLiftsStore.prefsKey: ['${existingIds[0]}', '99999', '${existingIds[1]}'],
      };
      await BackupService.restore(backup);
      expect(await KeyLiftsStore().pinnedIds(), existingIds);

      // When none of the pinned ids exist, key_lift_ids is cleared (auto mode).
      backup['prefs'] = {
        ...coachState,
        KeyLiftsStore.prefsKey: ['88888', '99999'],
      };
      await BackupService.restore(backup);
      expect(await KeyLiftsStore().pinnedIds(), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(KeyLiftsStore.prefsKey), isFalse);
    });

    test('restoreUndoable prunes missing pins, Undo restores previous pins, trialRestore leaves them untouched', () async {
      final db = await DatabaseHelper().database;
      final existingId = ((await db.query(
        'exercises',
        columns: ['id'],
        limit: 1,
      )).single['id'] as num).toInt();

      await KeyLiftsStore().savePinnedIds([existingId]);
      final backup =
          jsonDecode(await BackupService.exportAllAsJson())
              as Map<String, dynamic>;
      backup['prefs'] = {
        ...coachState,
        KeyLiftsStore.prefsKey: ['$existingId', '77777'],
      };

      // trialRestore must not alter live SharedPreferences.
      await BackupService.trialRestore(backup);
      expect(await KeyLiftsStore().pinnedIds(), [existingId]);

      // restoreUndoable drops 77777, keeping existingId.
      await BackupService.restoreUndoable(backup);
      expect(await KeyLiftsStore().pinnedIds(), [existingId]);

      // Restoring a backup with only nonexistent pins clears them; Undo puts
      // the pre-restore pin back.
      backup['prefs'] = {
        ...coachState,
        KeyLiftsStore.prefsKey: ['77777'],
      };
      await BackupService.restoreUndoable(backup);
      expect(await KeyLiftsStore().pinnedIds(), isEmpty);

      await BackupService.undo((await DbSnapshots.pendingUndo())!);
      expect(await KeyLiftsStore().pinnedIds(), [existingId]);
    });

    group('a merge of pinned exercises', () {
      late List<int> ids;

      setUp(() async {
        final db = await DatabaseHelper().database;
        ids = [
          for (final r in await db.query('exercises', orderBy: 'id', limit: 4))
            (r['id'] as num).toInt(),
        ];
      });

      Future<void> undo() async =>
          BackupService.undo((await DbSnapshots.pendingUndo())!);

      test('moves the pin to the one that stays, and Undo moves it back', () async {
        final [a, source, b, target] = ids;
        await KeyLiftsStore().savePinnedIds([a, source, b]);
        await BackupService.mergeUndoable(source, target);
        expect(await KeyLiftsStore().pinnedIds(), [a, target, b]);
        await undo();
        expect(await KeyLiftsStore().pinnedIds(), [a, source, b]);
      });

      test('leaves one pin when both were pinned, and Undo brings two', () async {
        final [a, source, _, target] = ids;
        await KeyLiftsStore().savePinnedIds([target, source, a]);
        await BackupService.mergeUndoable(source, target);
        expect(await KeyLiftsStore().pinnedIds(), [target, a]);
        await undo();
        expect(await KeyLiftsStore().pinnedIds(), [target, source, a]);
      });

      test('Undo leaves pins chosen since', () async {
        final [a, source, b, target] = ids;
        await KeyLiftsStore().savePinnedIds([source]);
        await BackupService.mergeUndoable(source, target);
        await KeyLiftsStore().savePinnedIds([a, b]);
        await undo();
        expect(await KeyLiftsStore().pinnedIds(), [a, b]);
      });
    });
  });
}
