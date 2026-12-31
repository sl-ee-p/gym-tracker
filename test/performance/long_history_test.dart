// Roadmap P2-M10: the app stays usable with five years of training in it.
//
// Times the heavy reads and the backup path on real SQLite, against the
// budgets of docs/quality-bar.md. The budgets are six times or more what the
// dev box takes, so that a slow CI runner passes and only a change in the
// order of growth (a lost index, a query per workout) fails. They say
// nothing about a phone: integration_test/perf_test.dart does that.
//
// The measured times are printed; update quality-bar.md when they move.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/adaptive_energy.dart';
import 'package:gym_app/metrics/key_lifts.dart';
import 'package:gym_app/models/body_settings.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/services/analytics_service.dart';
import 'package:gym_app/services/backup_encryption.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/services/database_consistency.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/services/pdf_report_service.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/utils/app_date.dart';
import 'package:gym_app/utils/round_totals.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_key_vault.dart';
import '../helpers/folder_backup_store.dart';
import '../../tool/synthetic_history.dart';

const _workouts = 1300;
const _days = 5 * 365;

/// The synthetic history with more sets per workout: about 23, like a long
/// session, instead of 13. Done here because the generator's own output is a
/// CI fixture.
Map<String, dynamic> _fiveYears() {
  final backup = syntheticBackup(
    workouts: _workouts,
    end: DateTime.now().subtract(const Duration(days: 1)),
  ).cast<String, dynamic>();
  final sets = backup['tables']['exercise_sets'] as List<Map<String, Object?>>;
  final count = sets.length;
  for (final set in sets.toList()) {
    final id = set['id'] as int;
    if (id % 4 == 0) continue;
    final at = DateTime.parse(set['timestamp'] as String);
    sets.add({
      ...set,
      'id': count + id,
      'setNumber': (set['setNumber'] as int) + 100,
      'timestamp': at.add(const Duration(minutes: 1)).toIso8601String(),
    });
  }
  _addDiary(backup['tables'] as Map<String, dynamic>);
  return backup;
}

/// Five years of days: habits, one of the lifter's own, a weigh-in and five
/// foods on each.
void _addDiary(Map<String, dynamic> tables) {
  final habits = <Map<String, Object?>>[], logs = <Map<String, Object?>>[];
  final food = <Map<String, Object?>>[], weights = <Map<String, Object?>>[];
  final today = DateTime.now();
  for (var i = 0; i < _days; i++) {
    final date = DateTime(today.year, today.month, today.day - _days + i, 7);
    final day = date.toIso8601String().substring(0, 10);
    habits.add({
      'id': i + 1,
      'day': day,
      'water': 4.0 + i % 6,
      'sleep': 6 + i % 5 / 2,
      'steps': 4000.0 + i % 13 * 500,
      'energy': 1 + i % 5,
    });
    logs.add({'id': i + 1, 'day': day, 'habitId': 1, 'value': 1.0});
    weights.add({
      'id': i + 1,
      'weight': 80 - i / 400 + i % 3 / 2,
      'date': date.toIso8601String(),
    });
    for (var meal = 0; meal < 5; meal++) {
      food.add({
        'id': food.length + 1,
        'day': day,
        'name': 'Food $meal',
        'amount': 100.0,
        'kcal': 440.0 + i % 7 * 10,
        'protein': 28.0,
        'carbs': 50.0,
        'fat': 14.0,
        'fiber': 6.0,
        'mealSlot': meal < 1 ? 'breakfast' : 'lunch',
      });
    }
  }
  tables['daily_habits'] = habits;
  tables['habit_logs'] = logs;
  tables['habit_definitions'] = <Map<String, Object?>>[
    {'id': 1, 'key': 'creatine', 'name': '', 'kind': 'check', 'target': 1.0},
  ];
  tables['weight_entries'] = weights;
  tables['food_entries'] = food;
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_long_history');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    await DatabaseHelper().importAllTables(_fiveYears());
    await WorkoutRepository().recalculateAllPersonalRecords();
  });

  tearDownAll(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  /// Runs [body] and expects it within [budget]. A busy machine gets two
  /// more tries: noise passes, a real slowdown fails all three.
  Future<T> within<T>(
    String what,
    Duration budget,
    Future<T> Function() body,
  ) async {
    late T result;
    late Duration best;
    for (var attempt = 0; attempt < 3; attempt++) {
      final watch = Stopwatch()..start();
      result = await body();
      final took = watch.elapsed;
      if (attempt == 0 || took < best) best = took;
      if (best <= budget) break;
    }
    debugPrint(
      '$what: ${best.inMilliseconds} ms (budget ${budget.inMilliseconds})',
    );
    expect(best, lessThanOrEqualTo(budget), reason: what);
    return result;
  }

  test('the history is five years long', () async {
    final sets = await db.rawQuery('SELECT COUNT(*) AS n FROM exercise_sets');
    expect(sets.single['n'], inInclusiveRange(29000, 32000));
    final span = (await db.rawQuery(
      'SELECT MIN(date) AS a, MAX(date) AS b FROM workout_sessions',
    )).single;
    final days = DateTime.parse(span['b'] as String)
        .difference(DateTime.parse(span['a'] as String))
        .inDays;
    expect(days, greaterThan(5 * 365));
  });

  group('History', () {
    final repository = WorkoutRepository();

    test('first page and month counts', () async {
      const all = HistoryQuery();
      final page = await within(
        'History first page',
        const Duration(milliseconds: 250),
        () async {
          final page = await repository.searchWorkouts(all);
          await repository.getSetsByWorkouts([for (final w in page) w.id!]);
          return page;
        },
      );
      expect(page, hasLength(50));
      final months = await within(
        'History month counts',
        const Duration(milliseconds: 250),
        () => repository.countWorkoutsByMonth(all),
      );
      expect(months.values.reduce((a, b) => a + b), _workouts);
    });

    test('paging to the first workout', () async {
      final ids = await within(
        'History every page',
        const Duration(seconds: 4),
        () async {
          final ids = <int>[];
          while (true) {
            final page = await repository.searchWorkouts(
              const HistoryQuery(),
              offset: ids.length,
            );
            if (page.isEmpty) return ids;
            await repository.getSetsByWorkouts([for (final w in page) w.id!]);
            ids.addAll([for (final w in page) w.id!]);
          }
        },
      );
      expect(ids, hasLength(_workouts));
      expect(ids.toSet(), hasLength(_workouts));
    });

    for (final (name, query, found) in [
      ('text', const HistoryQuery(text: 'squat'), isNotEmpty),
      ('text without a match', const HistoryQuery(text: 'zzz'), isEmpty),
      ('exercise', const HistoryQuery(exerciseId: 1), isNotEmpty),
      ('category', const HistoryQuery(categoryId: 3), isNotEmpty),
      ('records', const HistoryQuery(recordsOnly: true), isNotEmpty),
    ]) {
      test('search by $name', () async {
        final page = await within(
          'History search, $name',
          const Duration(milliseconds: 250),
          () async {
            await repository.countWorkoutsByMonth(query);
            return repository.searchWorkouts(query);
          },
        );
        expect(page, found);
      });
    }
  });

  test('the last sessions of a lift, in the workout', () async {
    final sessions = await within(
      'Last sessions',
      const Duration(milliseconds: 100),
      () => WorkoutRepository().getLastSessions(1),
    );
    expect(sessions, hasLength(3));
  });

  test('Analytics over the whole history', () async {
    final snapshot = await within(
      'Analytics',
      const Duration(seconds: 10),
      () => AnalyticsSnapshot.load(AnalyticsService(), weeklyGoal: 3),
    );
    expect(snapshot.workoutTotals, hasLength(_workouts));
    expect(snapshot.personalRecords, isNotEmpty);
  });

  test('the records page over five years', () async {
    final repository = WorkoutRepository();
    final totals = await within(
      'Records, first page and totals',
      const Duration(milliseconds: 250),
      () async {
        await repository.getRecentPersonalRecords(limit: 50);
        return roundTotals(
          await repository.getWorkoutWork(),
          inUnit: (kg) => kg,
        );
      },
    );
    expect(totals.map((total) => total.sets).nonNulls, contains(25000));
  });

  test('Key lifts over five years', () async {
    final report = await within(
      'Key lifts',
      const Duration(milliseconds: 250),
      () => AnalyticsService().keyLifts(),
    );
    expect(report.selectedExerciseIds, hasLength(maxKeyLifts));
    expect(
      report.comparisonsFor(KeyLiftPeriod.twelveMonths),
      hasLength(maxKeyLifts),
    );
  });

  test('the coach: every past workout in order', () async {
    final contexts = await within(
      'Coach, workout context',
      const Duration(seconds: 3),
      CoachService().contextHistory,
    );
    expect(contexts.past, isNotEmpty);
  });

  test('the Coach tab: a report for every lift', () async {
    final lifts = (await ExerciseRepository().getAllExercises())
        .where(CoachService.supports)
        .toList();
    var generation = 0;
    final reports = await within(
      'Coach tab, every lift',
      const Duration(seconds: 5),
      () {
        final service = CoachService()..generation = ++generation;
        return Future.wait([
          for (final lift in lifts)
            service.analyse(lift, unit: 'kg', defaultBarWeightKg: 20),
        ]);
      },
    );
    expect(reports.where((r) => r.history.isNotEmpty).length, greaterThan(5));
  });

  test('the PDF of everything', () async {
    final pdf = await within(
      'PDF, five years',
      const Duration(seconds: 60),
      () => PdfReportService.buildWorkoutHistoryReport(
        weightUnit: 'kg',
        body: const BodySettings(),
      ),
    );
    debugPrint('PDF size: ${pdf.length ~/ 1024} KB');
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('everything in a zip, and back', () async {
    final folder = Directory.systemTemp.createTempSync('long_zip');
    BackupService.rootStore = FolderStore(folder);
    addTearDown(() {
      BackupService.rootStore = const DownloadsBackupFileStore.root();
      folder.deleteSync(recursive: true);
    });
    await within(
      'Zip',
      const Duration(seconds: 10),
      () => BackupService.exportZipToDownloads('all.zip'),
    );
    final file = File(p.join(folder.path, 'all.zip'));
    debugPrint('Zip size: ${file.lengthSync() ~/ 1024} KB');
    final readable = await within(
      'Read the zip',
      const Duration(seconds: 5),
      () => BackupService.readBackupStream(file.openRead()),
    );
    expect(readable.summary.workouts, _workouts);
  });

  test('an encrypted backup, and back with the passphrase', () async {
    final folder = Directory.systemTemp.createTempSync('long_sealed');
    BackupService.rootStore = FolderStore(folder);
    BackupEncryption.vault = FakeKeyVault();
    addTearDown(() {
      BackupService.rootStore = const DownloadsBackupFileStore.root();
      BackupEncryption.vault = const AndroidKeyVault();
      SharedPreferences.setMockInitialValues({});
      folder.deleteSync(recursive: true);
    });
    await within(
      'The key, 600,000 rounds',
      const Duration(seconds: 15),
      () => BackupEncryption.turnOn('panca piana 2026'),
    );
    await within(
      'Encrypted export',
      const Duration(seconds: 8),
      () => BackupService.exportToDownloads('all.json'),
    );
    final file = File(p.join(folder.path, 'all.platelog'));
    debugPrint('Encrypted size: ${file.lengthSync() ~/ 1024} KB');
    final readable = await within(
      'Read the encrypted one',
      const Duration(seconds: 6),
      () => BackupService.readBackupStream(file.openRead()),
    );
    expect(readable.summary.workouts, _workouts);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('export, inspect, trial restore', () async {
    final json = await within(
      'Export',
      const Duration(seconds: 5),
      BackupService.exportAllAsJson,
    );
    final readable = await within(
      'Read and inspect',
      const Duration(seconds: 5),
      () async => BackupService.readBackup(json),
    );
    expect(readable.summary.workouts, _workouts);
    expect(readable.warnings, isEmpty);
    await within(
      'Trial restore',
      const Duration(seconds: 30),
      () => BackupService.trialRestore(readable.backup),
    );
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('the Body screen: opened, half a year of habits, the energy', () async {
    final body = BodyProvider();
    addTearDown(body.dispose);
    await within('Body screen', const Duration(seconds: 1), body.refresh);
    expect(body.weightTrend, hasLength(_days));
    final now = DateTime.now();
    await within('Half a year of habits', const Duration(seconds: 1), () async {
      await body.reachBack(addDays(now, -182));
      await body.refresh();
    });
    expect(body.habitsOn(addDays(now, -180)).isEmpty, isFalse);
    final estimate = await within(
      'Energy estimate',
      const Duration(milliseconds: 50),
      () async => energyHistory(
        eaten: body.dailyKcal,
        trend: body.weightTrend,
        prior: 2500,
        basal: 1700,
        monday: epochDay(startOfWeek(now)),
      ),
    );
    expect(estimate, isNotNull);
  });

  test('habits and food as spreadsheets', () async {
    final habits = await within(
      'Habits CSV',
      const Duration(seconds: 2),
      DatabaseHelper().exportHabitsAsCsv,
    );
    expect('\n'.allMatches(habits).length, 5 * _days + 1);
    final food = await within(
      'Food CSV',
      const Duration(seconds: 2),
      DatabaseHelper().exportFoodAsCsv,
    );
    expect('\n'.allMatches(food).length, 5 * _days + 1);
  });

  test('consistency check', () async {
    for (final full in [false, true]) {
      final report = await within(
        full ? 'Consistency, full integrity' : 'Consistency',
        const Duration(milliseconds: 500),
        () => DatabaseConsistency.check(db, fullIntegrityCheck: full),
      );
      expect(report.findings, isEmpty, reason: '$report');
    }
  });
}
