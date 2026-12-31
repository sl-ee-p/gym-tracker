// Guards the "exercises reorder alphabetically after closing the app" bug.
//
// WorkoutRepository.getSetsByWorkout orders by "exerciseId, setNumber" for
// query-plan reasons unrelated to display — that is ascending exercise
// library id, not the order exercises were added to this workout.
// loadActiveWorkout used to rebuild its exercise list straight from that
// query's row order, so every restart silently reshuffled the current
// workout. Runs against real SQLite through sqflite_common_ffi, the same way
// the repository and migration tests do.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_template_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_provider_test');
    db = await DatabaseHelper()
        .openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db'));
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test(
      'loadActiveWorkout keeps exercises in first-logged order, not '
      'ascending exercise id', () async {
    final provider = WorkoutProvider();
    await provider.startWorkout(workoutName: 'Push Day');

    // Deliberately out of ascending-id order: exercise 30 is logged first,
    // then 10, then 20 — ascending-id order would read 10, 20, 30.
    await provider.addSet(exerciseId: 30, weight: 100, reps: 5);
    await provider.addSet(exerciseId: 10, weight: 50, reps: 8);
    await provider.addSet(exerciseId: 20, weight: 20, reps: 12);

    expect(provider.getCurrentWorkoutExercises(), [30, 10, 20]);

    // Simulate an app restart: a fresh provider, rehydrated from the DB.
    final reloaded = WorkoutProvider();
    await reloaded.loadActiveWorkout();

    expect(reloaded.getCurrentWorkoutExercises(), [30, 10, 20]);
  });

  // Plan 13, A7.
  test('the most ever logged of a lift: no warm-ups, today included, not the '
      'set asked about', () async {
    final provider = WorkoutProvider();
    expect(await provider.mostLoggedOf(1), (weight: null, reps: null));
    await provider.startWorkout(workoutName: 'Before');
    await provider.addSet(exerciseId: 1, weight: 90, reps: 12);
    await provider.addSet(exerciseId: 2, weight: 200, reps: 30);
    await provider.completeWorkout();
    await provider.startWorkout(workoutName: 'Today');
    await provider.addSet(exerciseId: 1, weight: 300, reps: 40, isWarmup: true);
    final last = await provider.addSet(exerciseId: 1, weight: 100, reps: 5);
    expect(await provider.mostLoggedOf(1), (weight: 100.0, reps: 12));
    expect(
      await provider.mostLoggedOf(1, except: last.id),
      (weight: 90.0, reps: 12),
    );
  });

  group('personal records', () {
    test('addSet flags more reps at the same weight as a new best', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout(workoutName: 'Push Day');

      final first = await provider.addSet(exerciseId: 1, weight: 100, reps: 5);
      final moreReps =
          await provider.addSet(exerciseId: 1, weight: 100, reps: 8);
      final repeat = await provider.addSet(exerciseId: 1, weight: 100, reps: 8);

      expect(first.isPersonalRecord, isFalse);
      expect(moreReps.isPersonalRecord, isTrue);
      expect(repeat.isPersonalRecord, isFalse);
    });

    test('partial reps are stored but never make a set a record', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout(workoutName: 'Push Day');

      await provider.addSet(exerciseId: 1, weight: 100, reps: 8);
      final withPartials = await provider.addSet(
          exerciseId: 1, weight: 100, reps: 8, partialReps: 4);

      expect(withPartials.partialReps, 4);
      expect(withPartials.isPersonalRecord, isFalse);
      expect(withPartials.volume, 800);
    });

    test('updateSet re-resolves the edited set and the ones after it',
        () async {
      final provider = WorkoutProvider();
      await provider.startWorkout(workoutName: 'Push Day');

      final first = await provider.addSet(exerciseId: 1, weight: 100, reps: 5);
      final second = await provider.addSet(exerciseId: 1, weight: 105, reps: 5);
      expect(second.isPersonalRecord, isTrue);

      // Raising the first set to 110 means the 105 no longer beats anything.
      final edited = await provider.updateSet(first.copyWith(weight: 110));

      expect(edited.isPersonalRecord, isFalse,
          reason: 'still the first set, so still nothing to beat');
      final sets = provider.getSetsForExercise(1);
      expect(sets.map((s) => s.weight), [110, 105]);
      expect(sets.map((s) => s.isPersonalRecord), [false, false]);

      // And it was persisted, not just patched in memory.
      final reloaded = WorkoutProvider();
      await reloaded.loadActiveWorkout();
      expect(reloaded.getSetsForExercise(1).map((s) => s.weight), [110, 105]);
    });
  });

  // Roadmap P4-M4.
  group('undoLastSet', () {
    Future<List<Map<String, Object?>>> stored() => db.query(
          'exercise_sets',
          orderBy: 'id',
        );

    test('leaves the sets and their records as they were before it', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addSet(exerciseId: 1, weight: 100, reps: 5);
      await provider.addSet(exerciseId: 1, weight: 105, reps: 5);
      final before = await stored();
      final shown = provider.currentSets.map((s) => s.toMap()).toList();

      final record =
          await provider.addSet(exerciseId: 1, weight: 110, reps: 5);
      expect(record.isPersonalRecord, isTrue);
      expect(provider.undoableSet?.id, record.id);
      expect(await provider.undoLastSet(record.id!), isTrue);

      expect(await stored(), before);
      expect(provider.currentSets.map((s) => s.toMap()), shown);
      // The record counts as never lifted.
      final again = await provider.addSet(exerciseId: 1, weight: 107.5, reps: 5);
      expect(again.isPersonalRecord, isTrue);
      expect(again.setNumber, 3);
    });

    test('takes back one set, and only the last', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout();
      final first = await provider.addSet(exerciseId: 1, weight: 100, reps: 5);
      final last = await provider.addSet(exerciseId: 2, weight: 50, reps: 5);

      expect(await provider.undoLastSet(first.id!), isFalse);
      // Two taps at once.
      expect(
        await Future.wait([
          provider.undoLastSet(last.id!),
          provider.undoLastSet(last.id!),
        ]),
        [true, false],
      );
      expect(provider.undoableSet, isNull);
      expect(await provider.undoLastSet(first.id!), isFalse);
      expect((await stored()).single['id'], first.id);
    });

    test('goes back to its exercise in a superset', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.groupExercises([10, 20]);
      provider.selectExercise(10);
      final set = await provider.addSet(exerciseId: 10, weight: 60, reps: 8);
      provider.selectExercise(20);
      var notified = 0;
      provider.addListener(() => notified++);

      await provider.undoLastSet(set.id!);

      expect(provider.selectedExerciseId, 10);
      expect(provider.groupMembersFor(10), [10, 20]);
      expect(notified, 1);
    });

    test('is over with a delete, a restart, and the workout', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout();
      final deleted = await provider.addSet(exerciseId: 1, weight: 60, reps: 8);
      await provider.deleteSet(deleted.id!);
      expect(provider.undoableSet, isNull);
      expect(await provider.undoLastSet(deleted.id!), isFalse);

      final set = await provider.addSet(exerciseId: 1, weight: 60, reps: 8);
      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.currentSets.single.id, set.id);
      expect(restarted.undoableSet, isNull);
      // Another database may have come in under the running app.
      await provider.loadActiveWorkout();
      expect(provider.undoableSet, isNull);

      final last = await provider.addSet(exerciseId: 1, weight: 60, reps: 8);
      await provider.completeWorkout();
      expect(await provider.undoLastSet(last.id!), isFalse);
      expect(await stored(), hasLength(2));
    });

    test('an edited set can still be taken back', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout();
      final set = await provider.addSet(exerciseId: 1, weight: 60, reps: 8);
      await provider.updateSet(set.copyWith(reps: 9));
      expect(provider.undoableSet?.reps, 9);
      expect(await provider.undoLastSet(set.id!), isTrue);
      expect(await stored(), isEmpty);
    });
  });

  group('exercise groups (supersets/circuits)', () {
    test(
        'a grouped exercise with zero logged sets survives loadActiveWorkout',
        () async {
      final provider = WorkoutProvider();
      await provider.startWorkout(workoutName: 'Push Day');

      // Group two exercises, but only ever log a set for one of them — the
      // other has no footprint in exercise_sets at all.
      await provider.groupExercises([10, 20]);
      await provider.addSet(exerciseId: 10, weight: 50, reps: 8);

      expect(provider.getCurrentWorkoutExercises(), containsAll([10, 20]));

      // Simulate an app restart: a fresh provider, rehydrated from the DB.
      final reloaded = WorkoutProvider();
      await reloaded.loadActiveWorkout();

      final ids = reloaded.getCurrentWorkoutExercises();
      expect(ids, containsAll([10, 20]),
          reason: 'the zero-set member must not vanish on reload');
      final firstAt = ids.indexOf(10);
      final secondAt = ids.indexOf(20);
      expect((firstAt - secondAt).abs(), 1,
          reason: 'the group must stay contiguous after reload');

      expect(reloaded.isLastInGroup(10), isFalse);
      expect(reloaded.isLastInGroup(20), isTrue);
      expect(reloaded.groupMembersFor(10), [10, 20]);
    });

    // Plan 13, A4.
    test('after a set comes the next one of the group, round to the first; '
        'the last set is known after a restart too', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout(workoutName: 'Push Day');
      await provider.groupExercises([30, 10, 20]);
      await provider.addExerciseToWorkout(40);
      expect(
        [for (final id in [30, 10, 20, 40]) provider.nextInGroup(id)],
        [10, 20, 30, null],
      );

      expect(provider.lastLoggedExerciseId, isNull);
      await provider.addSet(exerciseId: 30, weight: 100, reps: 5);
      await provider.addSet(exerciseId: 10, weight: 50, reps: 8);
      expect(provider.lastLoggedExerciseId, 10);
      // Read back exercise by exercise, 30 last.
      final reloaded = WorkoutProvider();
      await reloaded.loadActiveWorkout();
      expect(reloaded.lastLoggedExerciseId, 10);
    });

    test('ungroupExercise dissolves a two-member group entirely', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout(workoutName: 'Push Day');
      await provider.groupExercises([1, 2]);

      expect(provider.isLastInGroup(1), isFalse);
      expect(provider.groupMembersFor(2), [1, 2]);

      await provider.ungroupExercise(1);

      expect(provider.groupMembersFor(1), isNull);
      expect(provider.groupMembersFor(2), isNull,
          reason: 'a superset of one member left behind is not meaningful');
      expect(provider.isLastInGroup(1), isTrue);
      expect(provider.isLastInGroup(2), isTrue);
    });

    test(
        'startWorkoutFromTemplate carries over template grouping, dropping a '
        'group to standalone when a member no longer exists', () async {
      // A default category already exists (seeded on first open) — reuse it
      // rather than inserting a duplicate 'Push' name, which the table's
      // UNIQUE constraint on name would reject.
      final categoryId = (await db.query('exercise_categories', limit: 1))
          .single['id'] as int;
      Future<int> insertExercise(String name) => db.insert('exercises', {
            'name': name,
            'categoryId': categoryId,
            'isWeightBased': 1,
            'isTimeBased': 0,
            'isRepsBased': 1,
          });

      final benchId = await insertExercise('Bench Press');
      final flyId = await insertExercise('Chest Fly');
      final curlId = await insertExercise('Bicep Curl');
      final rowId = await insertExercise('Cable Row');

      final template = WorkoutTemplate(
        name: 'Push/Pull',
        exerciseIds: [benchId, flyId, curlId, rowId],
        // bench+fly form one group; curl+row form another.
        exerciseGroupIds: [benchId, benchId, curlId, curlId],
        createdDate: DateTime(2026, 1, 1),
      );
      final templateId =
          await WorkoutTemplateRepository().insertTemplate(template);

      // curlId no longer exists in the exercise library — the same
      // dangling-id situation duplicateWorkout already defends against.
      await db.delete('exercises', where: 'id = ?', whereArgs: [curlId]);

      final provider = WorkoutProvider();
      await provider.startWorkoutFromTemplate(templateId);

      final ids = provider.getCurrentWorkoutExercises();
      expect(ids, containsAll([benchId, flyId, rowId]));
      expect(ids, isNot(contains(curlId)));

      // bench+fly survive as a group...
      expect(provider.groupMembersFor(benchId), containsAll([benchId, flyId]));
      expect(provider.isLastInGroup(flyId), isTrue);

      // ...but curl+row's group is down to a single valid member (rowId),
      // so it goes standalone rather than a "superset of one".
      expect(provider.groupMembersFor(rowId), isNull);
      expect(provider.isLastInGroup(rowId), isTrue);
    });
  });
}
