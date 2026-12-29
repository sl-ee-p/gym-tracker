// Analytics and deload weeks (P3-M5), on real SQLite: a training history
// with one light week in it. The balance and the rep ranges leave that week
// out, the week-over-week comparison knows it for what it is, and the weekly
// goal still counts it.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/models/analytics.dart';
import 'package:gym_app/services/analytics_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/utils/app_date.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final service = AnalyticsService();

  // Mondays: two normal weeks, the deload week, and the week after it.
  final weeks = [
    DateTime(2026, 11, 2),
    DateTime(2026, 11, 9),
    DateTime(2026, 11, 16),
    DateTime(2026, 11, 23),
  ];
  final deload = DeloadWindow(weeks[2], weeks[3]);

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_analytics_deload');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);

    final chest = await db.insert('exercises', {
      'name': 'Press',
      'categoryId': 1,
      'muscleGroups': 'Chest',
    });
    final back = await db.insert('exercises', {
      'name': 'Row',
      'categoryId': 1,
      'muscleGroups': 'Back',
    });
    for (final (i, monday) in weeks.indexed) {
      final light = i == 2;
      // Normal: 4 sets of 5 for each. Deload: 2 sets of 15, chest only.
      for (final day in [0, 3]) {
        final date = DateTime(monday.year, monday.month, monday.day + day, 18);
        final workout = await db.insert('workout_sessions', {
          'date': date.toIso8601String(),
          'name': 'Session',
          'isCompleted': 1,
        });
        for (final exercise in light ? [chest] : [chest, back]) {
          for (var set = 1; set <= (light ? 2 : 4); set++) {
            await db.insert('exercise_sets', {
              'workoutSessionId': workout,
              'exerciseId': exercise,
              'setNumber': set,
              'weight': light ? 50.0 : 100.0,
              'reps': light ? 15 : 5,
              'isWarmup': 0,
              'isPersonalRecord': 0,
              'timestamp': date.toIso8601String(),
            });
          }
        }
      }
    }
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  Map<String, int> setsOf(List<MuscleGroupBalance> balance) => {
    for (final b in balance) b.muscleGroup: b.sets,
  };

  test('the muscle balance leaves the deload week out', () async {
    expect(setsOf(await service.muscleGroupBalance()), {
      'Chest': 28,
      'Back': 24,
    });
    final balance = await service.muscleGroupBalance(deloadWeeks: [deload]);
    expect(setsOf(balance), {'Chest': 24, 'Back': 24});
    expect(balance.every((b) => b.ratioToAverage == 1), isTrue);
  });

  test('the rep ranges leave the deload week out', () async {
    Future<List<int>> sets(List<DeloadWindow> deloadWeeks) async => [
      for (final band in await service.repRangeBreakdown(
        deloadWeeks: deloadWeeks,
      ))
        band.sets,
    ];
    expect(await sets(const []), [48, 0, 4]);
    expect(await sets([deload]), [48, 0, 0]);
  });

  test('a window is left out by its days, not by calendar weeks', () async {
    // Thursday to Thursday: the second session of one week, the first of
    // the next.
    final midweek = DeloadWindow(DateTime(2026, 11, 5), DateTime(2026, 11, 12));
    expect(setsOf(await service.muscleGroupBalance(deloadWeeks: [midweek])), {
      'Chest': 20,
      'Back': 16,
    });
    // Ended on the day it started: nothing to leave out.
    final calledOff = DeloadWindow(weeks[0], weeks[0]);
    expect(setsOf(await service.muscleGroupBalance(deloadWeeks: [calledOff])), {
      'Chest': 28,
      'Back': 24,
    });
  });

  test('week over week knows which week was the deload', () async {
    Future<WeekComparison> at(DateTime now) =>
        service.weekOverWeek(now: now, deloadWeeks: [deload]);

    final during = await at(DateTime(2026, 11, 20));
    expect((during.currentIsDeload, during.previousIsDeload), (true, false));
    expect(during.acrossDeload, isTrue);
    expect((during.current.sets, during.previous.sets), (4, 16));

    final after = await at(DateTime(2026, 11, 27));
    expect((after.currentIsDeload, after.previousIsDeload), (false, true));
    expect(after.acrossDeload, isTrue);

    final before = await at(DateTime(2026, 11, 13));
    expect(before.acrossDeload, isFalse);
    expect(before.percentChange((s) => s.sets), 0);
  });

  test('two deload weeks in a row compare as usual', () async {
    final two = await service.weekOverWeek(
      now: DateTime(2026, 11, 27),
      deloadWeeks: [DeloadWindow(weeks[2], DateTime(2026, 11, 30))],
    );
    expect(two.currentIsDeload && two.previousIsDeload, isTrue);
    expect(two.acrossDeload, isFalse);
  });

  test('the snapshot: adherence and totals keep the deload week', () async {
    final snapshot = await AnalyticsSnapshot.load(
      service,
      startDate: weeks.first,
      endDate: DateTime(2026, 11, 30),
      weeklyGoal: 2,
      deloadWeeks: [deload],
    );
    expect(snapshot.workoutTotals, hasLength(8));
    final adherence = {
      for (final week in snapshot.weeklyAdherence) week.weekStart: week,
    };
    expect(adherence[weeks[2]]!.metGoal, isTrue);
    expect(setsOf(snapshot.muscleGroupBalance), {'Chest': 24, 'Back': 24});
    expect(snapshot.repRangeBreakdown.last.sets, 0);
    expect(snapshot.deloadShare, DeloadShare.some);
  });

  test('a range of deload weeks only says so', () async {
    Future<DeloadShare> share(List<DeloadWindow> deloadWeeks) async =>
        DeloadShare.of(
          // Monday to Sunday: both days are part of the range.
          await service.workoutTotals(
            startDate: weeks[2],
            endDate: addDays(weeks[3], -1),
          ),
          deloadWeeks,
        );
    expect(await share([deload]), DeloadShare.all);
    expect(await share(const []), DeloadShare.none);
  });

  test('a week is a deload week from four of its days on', () {
    DeloadWindow days(int from, int to) =>
        DeloadWindow(DateTime(2026, 11, from), DateTime(2026, 11, to));
    final monday = weeks[2];
    expect(isDeloadWeek(monday, [days(16, 23)]), isTrue);
    expect(isDeloadWeek(monday, [days(16, 20)]), isTrue);
    expect(isDeloadWeek(monday, [days(16, 19)]), isFalse);
    // Thursday to Thursday takes the first week, not the second.
    expect(isDeloadWeek(monday, [days(19, 26)]), isTrue);
    expect(isDeloadWeek(weeks[3], [days(19, 26)]), isFalse);
    expect(isDeloadWeek(monday, const []), isFalse);
  });
}
