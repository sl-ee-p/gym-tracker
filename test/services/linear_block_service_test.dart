// A linear block through the real service and database (docs/COACH.md § 20):
// which lifts follow it, and that the weeks it makes light aren't taken for a
// deload week across lifts.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/training_block.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final start = DateTime(2026, 7, 6); // a Monday
  final block = LinearBlock.of(TrainingBlock(start, 5, linear: true));
  late Directory dir;
  late Database db;
  late List<Exercise> lifts;

  DateTime day(int n) => DateTime(start.year, start.month, start.day + n, 18);

  Future<void> workout(int n, Map<int, (double, int)> sets) async {
    final id = await db.insert('workout_sessions', {
      'date': day(n).toIso8601String(),
      'isCompleted': 1,
    });
    for (final MapEntry(key: i, value: (kg, reps)) in sets.entries) {
      for (var k = 0; k < 2; k++) {
        await db.insert('exercise_sets', {
          'workoutSessionId': id,
          'exerciseId': lifts[i].id,
          'setNumber': k + 1,
          'weight': kg,
          'reps': reps,
          'timestamp': day(n).toIso8601String(),
        });
      }
    }
  }

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('gym_app_linear');
    db = await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'x.db'));
    DatabaseHelper.setDatabaseForTesting(db);
    lifts = [
      for (final e in await ExerciseRepository().getAllExercises())
        if (CoachService.supports(e) && !e.usesPlateCalculator) e,
    ].take(8).toList();
    // Seven lifts three times a week for five weeks; the eighth only once.
    for (var n = -35; n < 0; n++) {
      if (!const [0, 2, 4].contains(n % 7)) continue;
      await workout(n, {
        for (var i = 0; i < 7; i++)
          // The seventh misses a workout: it has the fewest sessions.
          if (i < 6 || n > -33) i: (60, 8),
        if (n == -35) 7: (60, 8),
      });
    }
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<CoachReport> plan(
    CoachService service,
    int lift,
    int n, {
    DateTime? asOf,
  }) async => (await service.analyse(
    lifts[lift],
    unit: 'kg',
    defaultBarWeightKg: 20,
    now: day(n),
    asOf: asOf,
  )).report;

  test(
    'the six main lifts of the weeks before it follow it, to its end',
    () async {
      final service = CoachService()..linearBlocks = [block];
      Future<List<int>> followers(int n) async => [
        for (var i = 0; i < 8; i++)
          if ((await plan(service, i, n)).range.blockWeek) i,
      ];
      expect(await followers(0), [0, 1, 2, 3, 4, 5]);
      // Whatever is trained meanwhile.
      for (var n = 0; n < 7; n++) {
        await workout(n, {6: (60, 8), 7: (60, 8)});
      }
      expect(await followers(7), [0, 1, 2, 3, 4, 5]);
    },
  );

  test('a workout logged after the fact gets the week it was in', () async {
    final service = CoachService()..linearBlocks = [block];
    await workout(0, {0: (55, 10)});
    await workout(7, {0: (60, 8)});
    final then = await plan(service, 0, 30, asOf: day(8));
    expect(then.suggestion!.reasons.first.sessions, 2);
    final before = await plan(service, 0, 30, asOf: day(-1));
    expect(before.range.blockWeek, isFalse);
  });

  test(
    'its light week is no deload week, without it known it would be',
    () async {
      for (final n in [0, 2, 4]) {
        await workout(n, {for (var i = 0; i < 6; i++) i: (52.5, 11)});
      }
      expect(await CoachService().detectedDeloadWeeks(), isNotEmpty);
      final service = CoachService()..linearBlocks = [block];
      expect(await service.detectedDeloadWeeks(), isEmpty);
    },
  );

  test('pull-ups with nothing added go on as they are', () async {
    await db.update(
      'exercises',
      {'loadType': 'bodyweight'},
      where: 'id IN (?, ?)',
      whereArgs: [lifts[0].id, lifts[1].id],
    );
    await db.update(
      'exercise_sets',
      {'weight': 0},
      where: 'exerciseId = ?',
      whereArgs: [lifts[0].id],
    );
    await db.update(
      'exercise_sets',
      {'weight': 10},
      where: 'exerciseId = ?',
      whereArgs: [lifts[1].id],
    );
    lifts = [
      for (final e in lifts)
        (await ExerciseRepository().getExerciseById(e.id!))!,
    ];
    final service = CoachService()
      ..profileBodyWeightKg = 80
      ..linearBlocks = [block];
    expect((await plan(service, 0, 0)).range.blockWeek, isFalse);
    final belt = await plan(service, 1, 0);
    expect(belt.range.blockWeek, isTrue);
    expect(belt.suggestion!.weight, lessThan(10));
  });
}
