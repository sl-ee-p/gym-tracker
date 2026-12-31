// Plan 13 A1: WorkoutProvider.swapExercise and undoSwapExercise.
// Real SQLite: verifies standalone swaps, superset swaps (anchor, middle,
// last), chained swaps preserving original template planned sets across
// restarts, single-batch notifications/writes, and guard refusals.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/active_outline_store.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/services/workout_template_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final helper = DatabaseHelper();
  late Directory tempDir;
  late Database db;
  late List<int> ids;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_swap');
    db = await helper.openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db'));
    DatabaseHelper.setDatabaseForTesting(db);
    ids = [
      for (final row in await db.query('exercises', orderBy: 'id'))
        row['id'] as int,
    ];
  });

  tearDown(() async {
    await (await helper.database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    tempDir.deleteSync(recursive: true);
  });

  group('standalone swap and undo', () {
    test('replaces at exact index, moves selection, writes outline in one '
        'batch, and leaves template untouched', () async {
      final [a, b, c, d, ...] = ids;
      final templateRepo = WorkoutTemplateRepository();
      final templateId = await templateRepo.insertTemplate(
        WorkoutTemplate(
          name: 'Push A',
          exerciseIds: [a, b, c],
          setCounts: [4, 3, 2],
          createdDate: DateTime(2026, 12, 1),
        ),
      );

      var outlineWrites = 0;
      String? storedRaw;
      final store = ActiveOutlineStore(
        readRaw: () async => storedRaw,
        writeRaw: (value) async {
          outlineWrites++;
          storedRaw = value;
        },
      );

      final provider = WorkoutProvider(outlineStore: store);
      await provider.loadTemplates();
      await provider.startWorkoutFromTemplate(templateId);
      provider.selectExercise(a);

      var notifications = 0;
      provider.addListener(() => notifications++);
      outlineWrites = 0;

      final swap = await provider.swapExercise(b, d);
      expect(swap, isNotNull);
      expect(notifications, 1, reason: 'single _batch notification');
      expect(outlineWrites, 1, reason: 'single outline write');
      expect(provider.getCurrentWorkoutExercises(), [a, d, c]);
      expect(provider.selectedExerciseId, d);
      expect(provider.swappedFrom, {d: b});
      expect(provider.plannedSetsFor(d), 3);
      expect(provider.plannedSetsFor(a), 4);
      expect(provider.plannedSetsFor(c), 2);

      // The template itself is never mutated.
      final storedTemplate = (await templateRepo.getTemplateById(templateId))!;
      expect(storedTemplate.exerciseIds, [a, b, c]);
      expect(storedTemplate.setCounts, [4, 3, 2]);

      // Outline persists swappedFrom and survives restart.
      final restarted = WorkoutProvider(outlineStore: store);
      await restarted.loadTemplates();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [a, d, c]);
      expect(restarted.swappedFrom, {d: b});
      expect(restarted.plannedSetsFor(d), 3);

      // Undo restores b, prior selection (a), empty swappedFrom, and outline.
      notifications = 0;
      outlineWrites = 0;
      expect(await provider.undoSwapExercise(swap!), isTrue);
      expect(notifications, 1);
      expect(outlineWrites, 1);
      expect(provider.getCurrentWorkoutExercises(), [a, b, c]);
      expect(provider.selectedExerciseId, a);
      expect(provider.swappedFrom, isEmpty);
      expect(provider.plannedSetsFor(b), 3);
      expect((await store.read())!.swappedFrom, isEmpty);
      expect((await store.read())!.exerciseIds, [a, b, c]);

      // Second undo is a safe no-op.
      expect(await provider.undoSwapExercise(swap), isFalse);
    });

    test('chained swaps A -> B -> C and back to A preserve original template '
        'planned sets and step back cleanly on Undo', () async {
      final [a, b, c, d, ...] = ids;
      final templateId = await WorkoutTemplateRepository().insertTemplate(
        WorkoutTemplate(
          name: 'Upper',
          exerciseIds: [a, d],
          setCounts: [5, 3],
          createdDate: DateTime(2026, 12, 1),
        ),
      );

      final provider = WorkoutProvider();
      await provider.loadTemplates();
      await provider.startWorkoutFromTemplate(templateId);

      // A -> B
      final swap1 = (await provider.swapExercise(a, b))!;
      expect(provider.swappedFrom, {b: a});
      expect(provider.plannedSetsFor(b), 5);

      // B -> C (chained: keeps origin A, not B)
      final swap2 = (await provider.swapExercise(b, c))!;
      expect(provider.getCurrentWorkoutExercises(), [c, d]);
      expect(provider.swappedFrom, {c: a});
      expect(provider.plannedSetsFor(c), 5);

      // Survives restart after chained swap.
      final restarted = WorkoutProvider();
      await restarted.loadTemplates();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [c, d]);
      expect(restarted.swappedFrom, {c: a});
      expect(restarted.plannedSetsFor(c), 5);

      // C -> A (chained back to original: clears identity entry)
      final swap3 = (await provider.swapExercise(c, a))!;
      expect(provider.swappedFrom, isEmpty);
      expect(provider.plannedSetsFor(a), 5);

      // Undo C -> A restores C with origin A.
      expect(await provider.undoSwapExercise(swap3), isTrue);
      expect(provider.getCurrentWorkoutExercises(), [c, d]);
      expect(provider.swappedFrom, {c: a});
      expect(provider.plannedSetsFor(c), 5);

      // Undo B -> C restores B with origin A.
      expect(await provider.undoSwapExercise(swap2), isTrue);
      expect(provider.getCurrentWorkoutExercises(), [b, d]);
      expect(provider.swappedFrom, {b: a});
      expect(provider.plannedSetsFor(b), 5);

      // Undo A -> B restores A with empty swappedFrom.
      expect(await provider.undoSwapExercise(swap1), isTrue);
      expect(provider.getCurrentWorkoutExercises(), [a, d]);
      expect(provider.swappedFrom, isEmpty);
      expect(provider.plannedSetsFor(a), 5);
    });

    test('removing a swapped-in exercise clears its swappedFrom entry',
        () async {
      final [a, b, c, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addExerciseToWorkout(a);
      await provider.addExerciseToWorkout(b);
      await provider.swapExercise(a, c);
      expect(provider.swappedFrom, {c: a});

      await provider.removeExerciseFromWorkout(c);
      expect(provider.swappedFrom, isEmpty);
      expect((await ActiveOutlineStore().read())!.swappedFrom, isEmpty);
    });
  });

  group('superset swaps (anchor, middle, last)', () {
    Future<List<({int exerciseId, int groupId, int groupOrder})>> dbGroups(
      int workoutId,
    ) async {
      final rows = await WorkoutRepository().getWorkoutExerciseGroups(workoutId);
      return [
        for (final g in rows)
          (
            exerciseId: g.exerciseId,
            groupId: g.groupId,
            groupOrder: g.groupOrder,
          ),
      ];
    }

    test('swapping the group anchor re-anchors the group in DB and memory, '
        'survives restart, and Undo restores original anchor', () async {
      final [a, b, c, d, e, f, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addExerciseToWorkout(e);
      await provider.addExerciseToWorkout(a);
      await provider.addExerciseToWorkout(b);
      await provider.addExerciseToWorkout(c);
      await provider.groupExercises([a, b, c]);
      final workoutId = provider.activeWorkout!.id!;

      expect(provider.groupedWorkoutRows(), [
        [e],
        [a, b, c],
      ]);

      final swap = (await provider.swapExercise(a, d))!;
      expect(provider.getCurrentWorkoutExercises(), [e, d, b, c]);
      expect(provider.groupedWorkoutRows(), [
        [e],
        [d, b, c],
      ]);
      expect(provider.groupMembersFor(d), [d, b, c]);
      expect(provider.groupMembersFor(a), isNull);
      expect(provider.selectedExerciseId, d);
      expect(await dbGroups(workoutId), [
        (exerciseId: d, groupId: d, groupOrder: 0),
        (exerciseId: b, groupId: d, groupOrder: 1),
        (exerciseId: c, groupId: d, groupOrder: 2),
      ]);

      // Survives restart with the new anchor.
      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.groupedWorkoutRows(), [
        [e],
        [d, b, c],
      ]);
      expect(restarted.groupMembersFor(d), [d, b, c]);

      // Old anchor can later form a new group without colliding with [d, b, c].
      await restarted.addExerciseToWorkout(a);
      await restarted.addExerciseToWorkout(f);
      await restarted.groupExercises([a, f]);
      expect(restarted.groupMembersFor(d), [d, b, c]);
      expect(restarted.groupMembersFor(a), [a, f]);

      // Undo on original state restores anchor a in DB and memory.
      await restarted.removeExerciseFromWorkout(a);
      await restarted.removeExerciseFromWorkout(f);
      expect(await restarted.undoSwapExercise(swap), isTrue);
      expect(restarted.groupedWorkoutRows(), [
        [e],
        [a, b, c],
      ]);
      expect(await dbGroups(workoutId), [
        (exerciseId: a, groupId: a, groupOrder: 0),
        (exerciseId: b, groupId: a, groupOrder: 1),
        (exerciseId: c, groupId: a, groupOrder: 2),
      ]);
    });

    test('swapping the middle member keeps anchor and exact order', () async {
      final [a, b, c, d, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.groupExercises([a, b, c]);
      final workoutId = provider.activeWorkout!.id!;

      final swap = (await provider.swapExercise(b, d))!;
      expect(provider.getCurrentWorkoutExercises(), [a, d, c]);
      expect(provider.groupMembersFor(d), [a, d, c]);
      expect(provider.isLastInGroup(d), isFalse);
      expect(provider.isLastInGroup(c), isTrue);
      expect(await dbGroups(workoutId), [
        (exerciseId: a, groupId: a, groupOrder: 0),
        (exerciseId: d, groupId: a, groupOrder: 1),
        (exerciseId: c, groupId: a, groupOrder: 2),
      ]);

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.groupedWorkoutRows(), [
        [a, d, c],
      ]);

      expect(await provider.undoSwapExercise(swap), isTrue);
      expect(provider.groupedWorkoutRows(), [
        [a, b, c],
      ]);
      expect(await dbGroups(workoutId), [
        (exerciseId: a, groupId: a, groupOrder: 0),
        (exerciseId: b, groupId: a, groupOrder: 1),
        (exerciseId: c, groupId: a, groupOrder: 2),
      ]);
    });

    test('swapping the last member keeps anchor and last-in-group flag',
        () async {
      final [a, b, c, d, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.groupExercises([a, b, c]);
      final workoutId = provider.activeWorkout!.id!;

      final swap = (await provider.swapExercise(c, d))!;
      expect(provider.getCurrentWorkoutExercises(), [a, b, d]);
      expect(provider.groupMembersFor(d), [a, b, d]);
      expect(provider.isLastInGroup(d), isTrue);
      expect(provider.isLastInGroup(b), isFalse);
      expect(await dbGroups(workoutId), [
        (exerciseId: a, groupId: a, groupOrder: 0),
        (exerciseId: b, groupId: a, groupOrder: 1),
        (exerciseId: d, groupId: a, groupOrder: 2),
      ]);

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.groupedWorkoutRows(), [
        [a, b, d],
      ]);

      expect(await provider.undoSwapExercise(swap), isTrue);
      expect(provider.groupedWorkoutRows(), [
        [a, b, c],
      ]);
      expect(await dbGroups(workoutId), [
        (exerciseId: a, groupId: a, groupOrder: 0),
        (exerciseId: b, groupId: a, groupOrder: 1),
        (exerciseId: c, groupId: a, groupOrder: 2),
      ]);
    });
  });

  group('guards and refusals', () {
    test('refuses swap when sets exist (working or warm-up)', () async {
      final [a, b, c, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addExerciseToWorkout(a);
      await provider.addExerciseToWorkout(b);

      await provider.addSet(exerciseId: a, weight: 60, reps: 8);
      expect(await provider.swapExercise(a, c), isNull);
      expect(provider.getCurrentWorkoutExercises(), [a, b]);

      await provider.addSet(
        exerciseId: b,
        weight: 40,
        reps: 10,
        isWarmup: true,
      );
      expect(await provider.swapExercise(b, c), isNull);
      expect(provider.getCurrentWorkoutExercises(), [a, b]);
    });

    test('refuses invalid swaps and blocks undo once sets are logged or '
        'workout changes', () async {
      final [a, b, c, ...] = ids;
      final provider = WorkoutProvider();

      // No active workout.
      expect(await provider.swapExercise(a, b), isNull);

      await provider.startWorkout();
      await provider.addExerciseToWorkout(a);
      await provider.addExerciseToWorkout(b);

      // Same id, missing oldId, or newId already in workout.
      expect(await provider.swapExercise(a, a), isNull);
      expect(await provider.swapExercise(c, b), isNull);
      expect(await provider.swapExercise(a, b), isNull);

      // Valid swap, then log a set on the new exercise -> Undo refused.
      final swap = (await provider.swapExercise(a, c))!;
      await provider.addSet(exerciseId: c, weight: 50, reps: 10);
      expect(await provider.undoSwapExercise(swap), isFalse);
      expect(provider.getCurrentWorkoutExercises(), [c, b]);

      // Delete that set so c has 0 sets again, finish workout -> Undo refused.
      await provider.deleteSet(provider.currentSets.single.id!);
      await provider.cancelWorkout();
      expect(await provider.undoSwapExercise(swap), isFalse);
    });
  });
}
