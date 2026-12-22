// What the providers keep in memory: how far the history list reaches, which
// changes count as history, supersets that change members, settings written
// at the same time, and chart loads that overtake each other. Real SQLite.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/services/weight_repository.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late int bench;
  late int row;
  late int squat;
  late int curl;

  Future<int> pastWorkout(DateTime date, int exercise, double weight) async {
    final id = await db.insert('workout_sessions', {
      'date': date.toIso8601String(),
      'isCompleted': 1,
      'duration': 50,
    });
    await db.insert('exercise_sets', {
      'workoutSessionId': id,
      'exerciseId': exercise,
      'setNumber': 1,
      'weight': weight,
      'reps': 8,
      'timestamp': date.add(const Duration(minutes: 5)).toIso8601String(),
    });
    return id;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_provider_state');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    final category = (await db.query('exercise_categories')).first['id'] as int;
    Future<int> exercise(String name) => ExerciseRepository().insertExercise(
      Exercise(name: name, categoryId: category),
    );
    bench = await exercise('Zz Bench');
    row = await exercise('Zz Row');
    squat = await exercise('Zz Squat');
    curl = await exercise('Zz Curl');
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  group('history', () {
    test('stays at the newest twenty after finishing and deleting', () async {
      for (var i = 0; i < 25; i++) {
        await pastWorkout(DateTime(2026, 10, 1 + i, 18), bench, 50);
      }
      final provider = WorkoutProvider();
      await provider.initialize();
      expect(provider.workoutHistory, hasLength(20));

      await provider.startWorkout();
      await provider.addSet(exerciseId: bench, weight: 60, reps: 8);
      await provider.completeWorkout();
      expect(provider.workoutHistory, hasLength(20));

      await WorkoutRepository().deleteWorkout(
        provider.workoutHistory.first.id!,
      );
      await provider.loadWorkoutHistory();
      expect(provider.workoutHistory, hasLength(20));
    });

    test(
      'its version moves with finished workouts, not with the active one',
      () async {
        final old = await pastWorkout(DateTime(2026, 10, 1, 18), bench, 50);
        final provider = WorkoutProvider();
        await provider.initialize();
        var version = provider.historyVersion;

        await provider.startWorkout();
        final set = await provider.addSet(
          exerciseId: bench,
          weight: 60,
          reps: 8,
        );
        await provider.updateSet(set.copyWith(reps: 9));
        await provider.deleteSet(set.id!);
        expect(provider.historyVersion, version);

        final sets = await provider.getWorkoutSets(old);
        await provider.updateSet(sets.single.copyWith(reps: 10));
        expect(provider.historyVersion, greaterThan(version));
        version = provider.historyVersion;

        await provider.addSet(exerciseId: bench, weight: 60, reps: 8);
        await provider.completeWorkout();
        expect(provider.historyVersion, greaterThan(version));
      },
    );
  });

  group('logging after the fact', () {
    test('is still that when finishing fails', () async {
      final provider = WorkoutProvider();
      await provider.startBackfill(DateTime(2026, 10, 5, 18));
      await provider.addSet(exerciseId: bench, weight: 60, reps: 8);
      await db.execute(
        'CREATE TRIGGER no_finish BEFORE UPDATE ON '
        "workout_sessions BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );

      await expectLater(provider.completeWorkout(), throwsA(anything));
      expect(provider.isBackfill, isTrue);
      expect(provider.activeWorkout, isNotNull);

      final reloaded = WorkoutProvider();
      await reloaded.loadActiveWorkout();
      expect(reloaded.isBackfill, isTrue);
    });

    test('is known by the first time the workout shows', () async {
      final provider = WorkoutProvider();
      final seen = <bool>[];
      provider.addListener(() {
        if (provider.activeWorkout != null) seen.add(provider.isBackfill);
      });
      await provider.startBackfill(DateTime(2026, 10, 5, 18));
      expect(seen, isNotEmpty);
      expect(seen, everyElement(isTrue));
    });

    test('gives the records back when cancelled', () async {
      final later = await pastWorkout(DateTime(2026, 10, 1, 18), bench, 50);
      await pastWorkout(DateTime(2026, 10, 10, 18), bench, 55);
      final provider = WorkoutProvider();
      await provider.startBackfill(DateTime(2026, 10, 5, 18));
      await provider.addSet(exerciseId: bench, weight: 90, reps: 8);
      Future<List<Object?>> records() async => [
        for (final r in await db.query(
          'exercise_sets',
          where: 'workoutSessionId != ?',
          whereArgs: [later],
        ))
          r['isPersonalRecord'],
      ];
      expect(await records(), containsAll([0, 1]));

      final version = provider.historyVersion;
      await provider.cancelWorkout();
      expect(await records(), [1]);
      expect(provider.isBackfill, isFalse);
      expect(provider.historyVersion, greaterThan(version));
    });
  });

  group('supersets', () {
    late WorkoutProvider provider;
    setUp(() async {
      provider = WorkoutProvider();
      await provider.startWorkout();
      for (final id in [bench, row, squat, curl]) {
        await provider.addExerciseToWorkout(id);
      }
    });

    test('an exercise listed twice is one member', () async {
      await expectLater(
        provider.groupExercises([bench, bench]),
        throwsArgumentError,
      );
      await provider.groupExercises([bench, row, bench]);
      expect(provider.groupMembersFor(bench), [bench, row]);
    });

    test('taking a member leaves the old group proper', () async {
      await provider.groupExercises([bench, row, squat]);
      await provider.groupExercises([curl, bench]);
      expect(provider.groupMembersFor(bench), [curl, bench]);
      expect(provider.groupMembersFor(row), [
        row,
        squat,
      ], reason: 'the anchor left, the other two are still together');
    });

    test('taking one of two dissolves the pair', () async {
      await provider.groupExercises([bench, row]);
      await provider.groupExercises([row, curl]);
      expect(provider.groupMembersFor(bench), isNull);
      expect(provider.groupMembersFor(row), [row, curl]);
    });
  });

  test('settings changed at the same time are all kept', () async {
    final user = UserProvider();
    await user.loadUserProfile();
    await Future.wait([
      user.updateUserName('Sam'),
      user.updateWeightUnit('lbs'),
      user.updateRestTimerDuration(const Duration(seconds: 120)),
      user.updateCurrentWeight(80),
      user.updateTargetWeight(75),
    ]);
    final stored = (await WeightRepository().getUserProfile())!;
    expect(stored.name, 'Sam');
    expect(stored.weightUnit, 'lbs');
    expect(stored.restTimerSeconds, 120);
    expect(stored.targetWeight, 75);
    expect(
      stored.targetWeightStart,
      80,
      reason: 'the goal starts from the weight saved just before it',
    );
    expect(user.userProfile!.name, 'Sam');
  });

  test('the exercise picked last is the one charted', () async {
    // Far more to read for the first, so that it finishes after the second.
    for (var i = 0; i < 300; i++) {
      await pastWorkout(
        DateTime(2025, 1, 1, 18).add(Duration(days: i)),
        bench,
        50,
      );
    }
    await pastWorkout(DateTime(2026, 10, 1, 18), row, 70);
    final progress = ProgressProvider();
    final loadingWith = <int>[];
    progress.addListener(() {
      if (!progress.isExerciseLoading) {
        loadingWith.add(progress.exerciseProgressData.length);
      }
    });
    await Future.wait([
      progress.loadExerciseProgress(bench),
      progress.loadExerciseProgress(row),
    ]);
    expect(progress.selectedExerciseId, row);
    expect(progress.exerciseProgressData.single['maxWeight'], 70);
    expect(
      loadingWith,
      everyElement(1),
      reason: 'the first load never showed under the second selection',
    );
  });

  test('a 30-day range starts at midnight', () {
    final progress = ProgressProvider()..setLast30Days();
    final now = DateTime.now();
    expect(progress.startDate, DateTime(now.year, now.month, now.day - 30));
  });
}
