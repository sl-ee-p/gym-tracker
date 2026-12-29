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
import 'package:gym_app/services/analytics_service.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/services/database_consistency.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../tool/synthetic_history.dart';

const _workouts = 1300;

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
  return backup;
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

  test('the coach: every past workout in order', () async {
    final contexts = await within(
      'Coach, workout context',
      const Duration(seconds: 3),
      CoachService().contextHistory,
    );
    expect(contexts.past, isNotEmpty);
  });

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
