// Plan 15: a set that completes the one before it (100 kg × 3 of a planned 6,
// then 80 kg × 3). The two are one set in every count of sets; the kilos and
// the reps of both count; and it never ends up completing another set than
// the one it was logged for.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/workout_title.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/analytics_service.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/utils/template_from_workout.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

ExerciseSet _set(
  int number, {
  bool warmup = false,
  bool part = false,
  int reps = 3,
}) => ExerciseSet(
  id: number,
  workoutSessionId: 1,
  exerciseId: 1,
  setNumber: number,
  weight: 100,
  reps: reps,
  timestamp: DateTime(2026),
  isWarmup: warmup,
  continuesSet: part,
);

void main() {
  group('in a list', () {
    test('each set comes with what completes it', () {
      final sets = [
        _set(1, warmup: true),
        _set(2),
        _set(3, part: true),
        _set(4, part: true),
        _set(5),
      ];
      expect(
        [
          for (final parts in sets.joined) [for (final s in parts) s.id],
        ],
        [
          [1],
          [2, 3, 4],
          [5],
        ],
      );
    });

    test('a warm-up in between does not come in between', () {
      final sets = [_set(1), _set(2, warmup: true), _set(3, part: true)];
      expect([for (final s in sets.joined.first) s.id], [1, 3]);
      expect(sets.numberOf(sets[2]), 1);
    });

    test('one with nothing to complete stands alone', () {
      final sets = [_set(1, warmup: true), _set(2, part: true)];
      expect(sets.joined, hasLength(2));
    });

    test('the numbers go on as if they were one row', () {
      final sets = [
        _set(1),
        _set(2, part: true),
        _set(3, part: true),
        _set(4),
        _set(5, part: true),
        _set(6),
      ];
      expect([for (final s in sets) sets.numberOf(s)], [1, 1, 1, 2, 2, 3]);
    });
  });

  group('stored', () {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    late Directory tempDir;
    late Database db;
    late WorkoutProvider workouts;
    late Exercise lift;
    final repository = WorkoutRepository();

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = Directory.systemTemp.createTempSync('gym_app_joined');
      db = await DatabaseHelper().openDatabaseAt(
        p.join(tempDir.path, 'gym_tracker.db'),
      );
      DatabaseHelper.setDatabaseForTesting(db);
      lift = (await ExerciseRepository().getAllExercises()).firstWhere(
        (e) =>
            e.isWeightBased &&
            e.isRepsBased &&
            !e.isTimeBased &&
            e.loadType == LoadType.external &&
            !e.repsBothSides &&
            e.muscleGroups.isNotEmpty,
      );
      workouts = WorkoutProvider();
      await workouts.initialize();
      await workouts.startWorkout();
    });

    tearDown(() async {
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      tempDir.deleteSync(recursive: true);
    });

    Future<ExerciseSet> add(
      double kg,
      int reps, {
      bool part = false,
      bool warmup = false,
    }) => workouts.addSet(
      exerciseId: lift.id!,
      weight: kg,
      reps: reps,
      continuesSet: part,
      isWarmup: warmup,
    );

    /// "100x3 +80x3 90x6": what is in the database, in order.
    Future<String> stored() async => [
      for (final row in await db.query('exercise_sets', orderBy: 'setNumber'))
        '${row['isWarmup'] == 1 ? 'W' : ''}'
            '${row['continuesSet'] == 1 ? '+' : ''}'
            '${(row['weight'] as num).round()}x${row['reps']}',
    ].join(' ');
    String shown() => [
      for (final set in workouts.getSetsForExercise(lift.id!))
        '${set.isWarmup ? 'W' : ''}${set.continuesSet ? '+' : ''}'
            '${set.weight!.round()}x${set.reps}',
    ].join(' ');

    Future<void> expectSets(String sets) async {
      expect(await stored(), sets);
      expect(shown(), sets);
    }

    test('it needs a working set before it, and is no warm-up', () async {
      await add(40, 8, part: true);
      await add(60, 5, warmup: true, part: true);
      await expectSets('40x8 W60x5');
      await db.delete('exercise_sets');
      await workouts.initialize();
      await add(60, 5, warmup: true);
      await add(40, 8, part: true);
      await expectSets('W60x5 40x8');
    });

    test('one set in every count; its kilos and reps in every sum', () async {
      await add(60, 5, warmup: true);
      await add(100, 3);
      await add(80, 3, part: true);
      await add(90, 6);
      const volume = 100.0 * 3 + 80 * 3 + 90 * 6;
      final workoutId = workouts.activeWorkout!.id!;
      final sets = workouts.getSetsForExercise(lift.id!);
      await workouts.completeWorkout();

      final analytics = AnalyticsService();
      final day = DateTime.now();
      final period = await analytics.periodSummary(
        day.subtract(const Duration(days: 1)),
        day.add(const Duration(days: 1)),
      );
      expect((period.sets, period.reps, period.volumeKg), (2, 12, volume));
      final total = (await analytics.workoutTotals()).single;
      expect((total.sets, total.reps, total.volumeKg), (2, 12, volume));
      for (final muscle in await analytics.muscleGroupBalance()) {
        expect(muscle.sets, 2, reason: muscle.muscleGroup);
        expect(muscle.volumeKg, volume, reason: muscle.muscleGroup);
      }
      final bands = await analytics.repRangeBreakdown();
      expect(bands.fold(0, (n, band) => n + band.sets), 2);
      expect(bands.fold(0.0, (kg, band) => kg + band.volumeKg), volume);

      final work = (await repository.getWorkoutWork()).single;
      expect((work.sets, work.volumeKg), (2, volume));
      final trained = (await repository.getTrainedSessionsSince(DateTime(2000)))
          .single;
      expect(trained.workingSets, {lift.id!: 2});
      expect(await repository.getWorkingSetOrder(), hasLength(2));

      final progress = ProgressProvider();
      await progress.loadExerciseProgress(lift.id!);
      final point = progress.exerciseProgressData.single;
      expect(
        (point['totalSets'], point['totalReps'], point['totalVolume']),
        (2, 12, volume),
      );

      expect(workingSetsOf(sets), {lift.id!: 2});
      final draft = templateDraftFromWorkout(
        sets: sets,
        groups: const [],
        categoryOfExercise: {lift.id!: lift.categoryId},
      );
      expect(draft.setCounts, [2]);

      final csv = (await DatabaseHelper().exportWorkoutsAsCsv())
          .trim()
          .split('\n')
          .last
          .split(',');
      expect(csv[5], '2');
      final rows = (await DatabaseHelper().exportAllSetsAsCsv()).trim().split(
        '\n',
      );
      expect(rows.first, endsWith(',loadType,continuesSet'));
      expect(
        [for (final row in rows.skip(1)) row.split(',').last],
        ['false', 'false', 'true', 'false'],
      );

      // The coach judges the set that was failed: with 80 × 3 as its second
      // set, or as three more reps, it would read a session that wasn't.
      final history = CoachService.exposuresFromRows(
        await repository.getCoachWorkingSets(),
      );
      expect(history.single.sets.join(' '), '100.0x3 90.0x6');
      expect(
        CoachService.exposuresFromRows(
          await repository.getExerciseProgressData(lift.id!),
        ).single.sets.join(' '),
        '100.0x3 90.0x6',
      );

      // Shown with its set, last time.
      final last = (await repository.getLastSessions(lift.id!)).single;
      expect(last.sets.joined, hasLength(2));
      expect(workoutId, isNotNull);
    });

    test('a record is a record, whatever it completes', () async {
      await add(100, 3);
      expect((await add(80, 3, part: true)).isPersonalRecord, isFalse);
      expect((await add(60, 15, part: true)).isPersonalRecord, isTrue);
    });

    test('what completed a deleted set is a set of its own', () async {
      await add(110, 5);
      final failed = await add(100, 3);
      await add(80, 3, part: true);
      await add(60, 4, part: true);
      await add(90, 6);
      await workouts.deleteSet(failed.id!);
      // Not one more part of the 110 kg, which was done whole.
      await expectSets('110x5 80x3 +60x4 90x6');
    });

    test('deleting a part leaves the others where they are', () async {
      await add(100, 3);
      final part = await add(80, 3, part: true);
      await add(60, 4, part: true);
      await workouts.deleteSet(part.id!);
      await expectSets('100x3 +60x4');
    });

    test('Undo takes back the part alone', () async {
      await add(100, 3);
      final part = await add(80, 3, part: true);
      expect(await workouts.undoLastSet(part.id!), isTrue);
      await expectSets('100x3');
    });

    test('a set that becomes a warm-up completes nothing', () async {
      await add(110, 5);
      final failed = await add(100, 3);
      await add(80, 3, part: true);
      await workouts.updateSet(failed.copyWith(isWarmup: true));
      await expectSets('110x5 W100x3 80x3');
    });

    test('a changed weight leaves what completes the set alone', () async {
      final failed = await add(100, 3);
      await add(80, 3, part: true);
      await workouts.updateSet(failed.copyWith(weight: 102.5));
      await expectSets('103x3 +80x3');
    });

    test('in a finished workout: deleted, and Undo row for row', () async {
      await add(110, 5);
      final failed = await add(100, 3);
      await add(80, 3, part: true);
      await add(90, 6);
      await workouts.completeWorkout();
      final before = await db.query('exercise_sets', orderBy: 'id');

      final deleted = await workouts.deleteSetFromHistory(failed.id!);
      expect(await stored(), '110x5 80x3 90x6');
      await workouts.restoreDeletedPastSet(deleted);
      expect(await db.query('exercise_sets', orderBy: 'id'), before);

      // Without a promotion there is nothing to put back.
      final last = before.last['id'] as int;
      await workouts.restoreDeletedPastSet(
        await workouts.deleteSetFromHistory(last),
      );
      expect(await db.query('exercise_sets', orderBy: 'id'), before);
    });

    test('a backup carries it, and one from before has none', () async {
      await add(100, 3);
      await add(80, 3, part: true);
      await workouts.completeWorkout();
      final backup = await BackupService.exportAll();
      await db.delete('exercise_sets');
      await BackupService.restore(backup);
      expect(await stored(), '100x3 +80x3');

      final older = {...backup, 'schemaVersion': 20};
      final tables = {...older['tables'] as Map<String, dynamic>};
      tables['exercise_sets'] = [
        for (final row in tables['exercise_sets'] as List)
          {...row as Map<String, dynamic>}..remove('continuesSet'),
      ];
      older['tables'] = tables;
      await BackupService.restore(older);
      expect(await stored(), '100x3 80x3');
    });
  });
}
