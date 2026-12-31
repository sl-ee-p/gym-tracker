// Plan 2 S1: the dated automatic backups. The retention policy is a pure
// function, so it is pinned around the awkward calendar edges; the service
// is then run against real SQLite and a folder standing in for Downloads.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/backup_rotation.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/folder_backup_store.dart';

AutoBackupEntry entry(DateTime day, {int workouts = 20}) => AutoBackupEntry(
  fileName: datedBackupFileName(day),
  writtenAt: DateTime(day.year, day.month, day.day, 18),
  workouts: workouts,
  sets: workouts * 10,
  weightEntries: 0,
);

void main() {
  group('isoWeekKey', () {
    test('1 Jan can belong to the previous year', () {
      expect(isoWeekKey(DateTime(2027, 1, 1)), '2026-W53'); // a Friday
      expect(isoWeekKey(DateTime(2021, 1, 3)), '2020-W53'); // a Sunday
    });

    test('31 Dec can belong to the next year', () {
      expect(isoWeekKey(DateTime(2024, 12, 30)), '2025-W01'); // a Monday
      expect(isoWeekKey(DateTime(2025, 12, 31)), '2026-W01');
    });

    test('a week runs Monday to Sunday', () {
      expect(isoWeekKey(DateTime(2026, 12, 14)), '2026-W51'); // Monday
      expect(isoWeekKey(DateTime(2026, 12, 20)), '2026-W51'); // Sunday
      expect(isoWeekKey(DateTime(2026, 12, 21)), '2026-W52');
      expect(isoWeekKey(DateTime(2026, 12, 28)), '2026-W53');
    });

    test('a DST change does not move the day', () {
      expect(isoWeekKey(DateTime(2026, 3, 29, 23)), '2026-W13');
      expect(isoWeekKey(DateTime(2026, 10, 25, 1)), '2026-W43');
    });
  });

  group('BackupRetention', () {
    const policy = BackupRetention();

    test('keeps everything up to 7 files', () {
      final entries = [
        for (var d = 1; d <= 7; d++) entry(DateTime(2026, 12, d)),
      ];
      expect(policy.toPrune(entries), isEmpty);
    });

    test('a year of daily copies keeps 7 daily plus 8 weekly', () {
      final entries = [
        for (var d = 0; d < 365; d++)
          entry(DateTime(2026, 1, 1).add(Duration(days: d))),
      ];
      final pruned = policy.toPrune(entries);
      final kept = {for (final e in entries) e.fileName}.difference(pruned);
      // 31 Dec 2026 is a Thursday: the last 7 days (25–31 Dec) cover
      // W52 and W53, 2 of the 8 weeks.
      expect(kept, contains('platelog_2026-12-31.json'));
      expect(kept, contains('platelog_2026-12-25.json'));
      expect(kept, isNot(contains('platelog_2026-12-24.json')));
      // The newest file of each of the 6 older weeks is that week's Sunday.
      expect(kept, contains('platelog_2026-12-20.json'));
      expect(kept, contains('platelog_2026-11-15.json'));
      expect(kept, isNot(contains('platelog_2026-11-08.json')));
      expect(kept.length, 7 + 6);
    });

    test('weeks are counted among those with a backup, not from today', () {
      // Two copies a month apart, then a long break: nothing is pruned.
      final entries = [
        for (var m = 1; m <= 9; m++) entry(DateTime(2026, m, 10)),
      ];
      // 9 files in 9 different weeks: 7 newest + 8 weeks covers them all
      // but the oldest.
      expect(policy.toPrune(entries), {'platelog_2026-01-10.json'});
    });

    test('week 53 and week 1 are different weeks', () {
      final entries = [
        entry(DateTime(2026, 12, 29)), // 2026-W53
        entry(DateTime(2027, 1, 5)), // 2027-W01
      ];
      const tight = BackupRetention(daily: 0, weekly: 2);
      expect(tight.toPrune(entries), isEmpty);
      const oneWeek = BackupRetention(daily: 0, weekly: 1);
      expect(oneWeek.toPrune(entries), {'platelog_2026-12-29.json'});
    });
  });

  group('shrunkContents', () {
    test('under half, each with its own least number', () {
      for (final content in BackupContent.values) {
        Set<BackupContent> from(int before, int now) =>
            shrunkContents({content: before}, {content: now});
        final least = content.least;
        expect(from(100, 49), {content});
        expect(from(100, 50), isEmpty);
        expect(from(least, (least - 1) ~/ 2), {content});
        expect(from(least - 1, 0), isEmpty);
      }
    });

    test('names what shrank, and only that', () {
      expect(
        shrunkContents(
          {
            BackupContent.workouts: 86,
            BackupContent.food: 800,
            BackupContent.weighIns: 60,
          },
          {
            BackupContent.workouts: 86,
            BackupContent.food: 0,
            BackupContent.weighIns: 20,
          },
        ),
        {BackupContent.food, BackupContent.weighIns},
      );
    });

    test('an entry from before 1.43.0: unknown, not zero', () {
      final old = AutoBackupEntry.fromJson({
        'fileName': 'a.json',
        'writtenAt': '2026-12-01T18:00:00.000',
        'workouts': 20,
        'sets': 200,
        'weightEntries': 30,
      })!;
      expect(old.contents.keys, {BackupContent.workouts, BackupContent.weighIns});
      final next = {for (final each in BackupContent.values) each: 0};
      expect(shrunkContents(old.contents, next), {
        BackupContent.workouts,
        BackupContent.weighIns,
      });
      expect(shrunkContents(next, old.contents), isEmpty);
      final again = AutoBackupEntry.fromJson(
        jsonDecode(jsonEncode(old.toJson())),
      )!;
      expect(again.foodEntries, isNull);
    });
  });

  group('BackupService dated copies', () {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    late Directory tempDir;
    late Database db;
    late FolderStore store;
    late DateTime clock;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = Directory.systemTemp.createTempSync('gym_app_backup_rotation');
      db = await DatabaseHelper().openDatabaseAt(
        p.join(tempDir.path, 'gym_tracker.db'),
      );
      DatabaseHelper.setDatabaseForTesting(db);
      final auto = Directory(p.join(tempDir.path, 'auto'))..createSync();
      store = FolderStore(auto);
      BackupService.store = store;
      BackupService.writeFixedFiles = false;
      clock = DateTime(2026, 12, 1, 18);
      BackupService.now = () => clock;
    });

    tearDown(() async {
      BackupService.store = const DownloadsBackupFileStore();
      BackupService.writeFixedFiles = true;
      BackupService.now = DateTime.now;
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      tempDir.deleteSync(recursive: true);
    });

    Future<void> addWorkouts(int n) async {
      for (var i = 0; i < n; i++) {
        await db.insert('workout_sessions', {
          'date': clock.toIso8601String(),
          'isCompleted': 1,
        });
      }
    }

    test('one file per day, a later run that day replaces it', () async {
      await addWorkouts(1);
      expect((await BackupService.run()).succeeded, isTrue);
      await addWorkouts(1);
      clock = clock.add(const Duration(hours: 2));
      await BackupService.run();
      expect(store.names, {'platelog_2026-12-01.json'});
      final entries = await BackupService.datedBackups();
      expect(entries.single.workouts, 2);

      final restored = jsonDecode(
        utf8.decode(
          (await BackupService.readDated('platelog_2026-12-01.json'))!,
        ),
      );
      expect(DatabaseHelper.validateBackup(restored).workouts, 2);
    });

    test('after a reinstall the same files are written over', () async {
      await addWorkouts(1);
      final root = _ReinstalledStore(tempDir, {
        BackupService.jsonFileName,
        BackupService.csvFileName,
        '${p.basenameWithoutExtension(BackupService.jsonFileName)} (1).json',
      });
      final dated = _ReinstalledStore(store.dir, {'platelog_2026-12-01.json'});
      BackupService.rootStore = root;
      BackupService.store = dated;
      BackupService.writeFixedFiles = true;
      addTearDown(
        () => BackupService.rootStore = const DownloadsBackupFileStore.root(),
      );
      for (var i = 0; i < 40; i++) {
        expect((await BackupService.run()).succeeded, isTrue);
      }
      expect(root.own, {
        'platelog_auto_backup (2).json',
        'platelog_auto_backup (1).csv',
      });
      expect(dated.own, {'platelog_2026-12-01 (1).json'});
      final entries = await BackupService.datedBackups();
      expect(entries.single.fileName, 'platelog_2026-12-01 (1).json');
      // The list knows the name: storage isn't searched for it.
      expect(dated.lookups, 0);
    });

    test('20 days of workouts keep 7 daily plus the older weeks', () async {
      for (var d = 0; d < 20; d++) {
        await addWorkouts(1);
        await BackupService.run();
        clock = clock.add(const Duration(days: 1));
      }
      // 1–20 Dec 2026: 14–20 daily; weeks W49 (Sun 6), W50 (Sun 13).
      expect(store.names, {
        'platelog_2026-12-06.json',
        for (var d = 13; d <= 20; d++) 'platelog_2026-12-$d.json',
      });
      expect((await BackupService.datedBackups()).length, store.names.length);
    });

    test('a big shrink keeps every copy and today\'s earlier one', () async {
      await addWorkouts(12);
      for (var d = 0; d < 9; d++) {
        await BackupService.run();
        clock = clock.add(const Duration(days: 1));
      }
      clock = clock.subtract(const Duration(days: 1, hours: -1));
      final before = store.names;
      await db.delete('workout_sessions');
      final outcome = await BackupService.run();
      expect(outcome.shrunk, {BackupContent.workouts});
      expect(store.names, {...before, 'platelog_2026-12-09_1900.json'});
      final good = jsonDecode(
        utf8.decode(
          (await BackupService.readDated('platelog_2026-12-09.json'))!,
        ),
      );
      expect(DatabaseHelper.validateBackup(good).workouts, 12);

      // The next run compares with the shrunk copy, so pruning resumes.
      clock = clock.add(const Duration(days: 1));
      expect((await BackupService.run()).shrunk, isEmpty);
    });

    test('food lost with every workout there is noticed too', () async {
      await addWorkouts(12);
      for (var i = 0; i < 60; i++) {
        await db.insert('food_entries', {
          'day': '2026-12-01',
          'name': 'Oats',
          'kcal': 300,
          'protein': 10,
          'carbs': 50,
          'fat': 5,
        });
      }
      for (var i = 1; i <= 20; i++) {
        final day = '2026-11-${'$i'.padLeft(2, '0')}';
        // Two tables, one day.
        await db.insert('daily_habits', {'day': day, 'water': 1});
        await db.insert('habit_logs', {'day': day, 'habitId': 1, 'value': 1});
      }
      await BackupService.run();
      final entry = (await BackupService.datedBackups()).single;
      expect((entry.foodEntries, entry.habitDays), (60, 20));
      clock = clock.add(const Duration(days: 1));
      await db.delete('food_entries');
      expect((await BackupService.run()).shrunk, {BackupContent.food});
      expect(store.names, hasLength(2));
    });

    test('a copy deleted by hand comes off the list, another does not', () async {
      await addWorkouts(1);
      await BackupService.run();
      clock = clock.add(const Duration(days: 1));
      await BackupService.run();
      final entries = await BackupService.datedBackups();
      await store.delete('platelog_2026-12-01.json');
      expect(await BackupService.goneOf(entries), {'platelog_2026-12-01.json'});
      for (final name in ['platelog_2026-12-01.json', 'platelog_2026-12-02.json']) {
        await BackupService.forgetGone(name);
      }
      final left = await BackupService.datedBackups();
      expect(left.single.fileName, 'platelog_2026-12-02.json');
    });
  });
}

/// Downloads after a reinstall: [foreign] names are taken by files the app
/// can no longer see, and MediaStore numbers ours around them, up to 31.
class _ReinstalledStore extends FolderStore {
  _ReinstalledStore(super.dir, this.foreign);

  final Set<String> foreign;
  final own = <String>{};
  int lookups = 0;

  @override
  Future<String> write(String fileName, Uint8List bytes) async {
    own.remove(fileName);
    for (var i = 0; i <= 31; i++) {
      final name = i == 0
          ? fileName
          : '${p.basenameWithoutExtension(fileName)} ($i)'
                '${p.extension(fileName)}';
      if (foreign.contains(name) || own.contains(name)) continue;
      own.add(name);
      return super.write(name, bytes);
    }
    throw StateError('Failed to build unique file: $fileName');
  }

  @override
  Future<bool> exists(String fileName) async {
    lookups++;
    return own.contains(fileName);
  }
}
