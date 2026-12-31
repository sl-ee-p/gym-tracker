// Plan 13 A2: WorkoutProvider.reorderRows and reorderGroupMembers.
// Real SQLite: verifies groups stay together across any row reorder, inner
// groupOrder rewrites in one SQLite transaction (all-or-nothing on error),
// single-_batch notification & outline write, swappedFrom preservation, and
// restart survival via ActiveOutlineStore.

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
    tempDir = Directory.systemTemp.createTempSync('gym_app_reorder');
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

  group('reorderRows', () {
    test('keeps supersets whole across any drag, batches outline save, '
        'preserves swappedFrom, and survives restart', () async {
      final [a, b, c, d, e, f, g, ...] = ids;
      final templateId = await WorkoutTemplateRepository().insertTemplate(
        WorkoutTemplate(
          name: 'Full Body',
          exerciseIds: [a, b, c, d, e, f],
          exerciseGroupIds: [null, b, b, null, e, e],
          setCounts: [4, 3, 3, 2, 3, 3],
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
      // Also test swappedFrom survives reorderRows.
      await provider.swapExercise(d, g);

      // Initial rows: [[a], [b, c], [g], [e, f]]
      expect(provider.groupedWorkoutRows(), [
        [a],
        [b, c],
        [g],
        [e, f],
      ]);

      var notifications = 0;
      provider.addListener(() => notifications++);
      outlineWrites = 0;

      // Move superset [b, c] from index 1 to index 3 (end).
      await provider.reorderRows(1, 3);
      expect(notifications, 1, reason: 'single _batch notification');
      expect(outlineWrites, 1, reason: 'single outline write');
      expect(provider.groupedWorkoutRows(), [
        [a],
        [g],
        [e, f],
        [b, c],
      ]);
      expect(provider.getCurrentWorkoutExercises(), [a, g, e, f, b, c]);
      expect(provider.swappedFrom, {g: d});
      expect(provider.plannedSetsFor(g), 2);

      // Move standalone [g] past [e, f] and [b, c] to index 3, then move
      // superset [e, f] to index 0.
      await provider.reorderRows(1, 3);
      expect(provider.groupedWorkoutRows(), [
        [a],
        [e, f],
        [b, c],
        [g],
      ]);
      await provider.reorderRows(1, 0);
      expect(provider.groupedWorkoutRows(), [
        [e, f],
        [a],
        [b, c],
        [g],
      ]);
      expect(provider.getCurrentWorkoutExercises(), [e, f, a, b, c, g]);

      // Survives full restart via ActiveOutlineStore.
      final restarted = WorkoutProvider(outlineStore: store);
      await restarted.loadTemplates();
      await restarted.loadActiveWorkout();
      expect(restarted.groupedWorkoutRows(), [
        [e, f],
        [a],
        [b, c],
        [g],
      ]);
      expect(restarted.getCurrentWorkoutExercises(), [e, f, a, b, c, g]);
      expect(restarted.swappedFrom, {g: d});
      expect(restarted.plannedSetsFor(g), 2);
    });

    test(
      'ignores invalid indices, no-op moves, and inactive workouts',
      () async {
        final [a, b, ...] = ids;
        final provider = WorkoutProvider();
        await provider.reorderRows(0, 1);
        expect(provider.getCurrentWorkoutExercises(), isEmpty);

        await provider.startWorkout();
        await provider.addExerciseToWorkout(a);
        await provider.addExerciseToWorkout(b);

        var notifications = 0;
        provider.addListener(() => notifications++);
        await provider.reorderRows(0, 0);
        await provider.reorderRows(-1, 1);
        await provider.reorderRows(0, 2);
        expect(notifications, 0);
        expect(provider.getCurrentWorkoutExercises(), [a, b]);
      },
    );
  });

  group('reorderGroupMembers', () {
    test('rewrites groupOrder in one transaction, updates isLastInGroup and '
        'outline in one batch, and survives restart', () async {
      final [x, a, b, c, y, ...] = ids;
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
      await provider.startWorkout();
      await provider.addExerciseToWorkout(x);
      await provider.groupExercises([a, b, c]);
      await provider.addExerciseToWorkout(y);
      final workoutId = provider.activeWorkout!.id!;

      expect(provider.isLastInGroup(c), isTrue);
      expect(provider.isLastInGroup(b), isFalse);

      var notifications = 0;
      provider.addListener(() => notifications++);
      outlineWrites = 0;

      // Move c (index 2) to front (index 0) -> [c, a, b].
      await provider.reorderGroupMembers(a, 2, 0);
      expect(notifications, 1, reason: 'single _batch notification');
      expect(outlineWrites, 1, reason: 'single outline write');
      expect(provider.groupMembersFor(a), [c, a, b]);
      expect(provider.groupedWorkoutRows(), [
        [x],
        [c, a, b],
        [y],
      ]);
      expect(provider.getCurrentWorkoutExercises(), [x, c, a, b, y]);
      expect(provider.isLastInGroup(b), isTrue);
      expect(provider.isLastInGroup(c), isFalse);
      expect(await dbGroups(workoutId), [
        (exerciseId: c, groupId: a, groupOrder: 0),
        (exerciseId: a, groupId: a, groupOrder: 1),
        (exerciseId: b, groupId: a, groupOrder: 2),
      ]);

      // Move c (index 0) to middle (index 1) -> [a, c, b].
      await provider.reorderGroupMembers(c, 0, 1);
      expect(provider.groupMembersFor(b), [a, c, b]);
      expect(provider.getCurrentWorkoutExercises(), [x, a, c, b, y]);
      expect(await dbGroups(workoutId), [
        (exerciseId: a, groupId: a, groupOrder: 0),
        (exerciseId: c, groupId: a, groupOrder: 1),
        (exerciseId: b, groupId: a, groupOrder: 2),
      ]);

      // Survives restart cleanly.
      final restarted = WorkoutProvider(outlineStore: store);
      await restarted.loadActiveWorkout();
      expect(restarted.groupedWorkoutRows(), [
        [x],
        [a, c, b],
        [y],
      ]);
      expect(restarted.getCurrentWorkoutExercises(), [x, a, c, b, y]);
      expect(restarted.isLastInGroup(b), isTrue);
    });

    test('shows the new order at once, before the database has it', () async {
      final [a, b, c, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.groupExercises([a, b, c]);
      final workoutId = provider.activeWorkout!.id!;

      final shown = <List<int>>[];
      provider.addListener(
        () => shown.add(provider.getCurrentWorkoutExercises()),
      );
      // A list draws the frame after a drop without waiting for a write: with
      // the old order still there, the row would jump back and then forward.
      final saving = provider.reorderGroupMembers(a, 2, 0);
      expect(shown, [
        [c, a, b],
      ]);
      expect(provider.groupMembersFor(a), [c, a, b]);

      // A second drop before the first is stored: the last one counts.
      final again = provider.reorderGroupMembers(a, 0, 2);
      await Future.wait([saving, again]);
      expect(provider.groupMembersFor(a), [a, b, c]);
      expect(await dbGroups(workoutId), [
        (exerciseId: a, groupId: a, groupOrder: 0),
        (exerciseId: b, groupId: a, groupOrder: 1),
        (exerciseId: c, groupId: a, groupOrder: 2),
      ]);
    });

    test('rolls back atomically in SQLite and leaves memory untouched on '
        'mid-transaction failure', () async {
      final [a, b, c, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.groupExercises([a, b, c]);
      final workoutId = provider.activeWorkout!.id!;

      // Abort when updating the second row (groupOrder = 1) inside the txn.
      await db.execute(
        'CREATE TRIGGER fail_second_order '
        'BEFORE UPDATE ON workout_exercise_groups '
        'WHEN NEW.groupOrder = 1 '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );

      await expectLater(
        provider.reorderGroupMembers(a, 2, 0),
        throwsA(anything),
      );
      await db.execute('DROP TRIGGER fail_second_order');

      // Both DB and in-memory state stay completely unchanged.
      expect(provider.groupMembersFor(a), [a, b, c]);
      expect(provider.getCurrentWorkoutExercises(), [a, b, c]);
      expect(await dbGroups(workoutId), [
        (exerciseId: a, groupId: a, groupOrder: 0),
        (exerciseId: b, groupId: a, groupOrder: 1),
        (exerciseId: c, groupId: a, groupOrder: 2),
      ]);
    });

    test('a drop that fails to store leaves a newer one alone', () async {
      final [a, b, c, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.groupExercises([a, b, c]);
      final workoutId = provider.activeWorkout!.id!;
      await db.execute(
        'CREATE TRIGGER fail_c_first '
        'BEFORE UPDATE ON workout_exercise_groups '
        'WHEN NEW.groupOrder = 0 AND NEW.exerciseId = $c '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );

      final failing = provider.reorderGroupMembers(a, 2, 0); // [c, a, b]
      final newer = provider.reorderGroupMembers(a, 0, 1); // [a, c, b]
      await expectLater(failing, throwsA(anything));
      await newer;

      expect(provider.groupMembersFor(a), [a, c, b]);
      expect(
        [for (final g in await dbGroups(workoutId)) g.exerciseId],
        [a, c, b],
      );
    });

    test('ignores standalone exercises and invalid indices', () async {
      final [a, b, c, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addExerciseToWorkout(a);
      await provider.groupExercises([b, c]);

      var notifications = 0;
      provider.addListener(() => notifications++);
      await provider.reorderGroupMembers(a, 0, 1);
      await provider.reorderGroupMembers(b, 0, 0);
      await provider.reorderGroupMembers(b, -1, 1);
      await provider.reorderGroupMembers(b, 0, 5);
      expect(notifications, 0);
      expect(provider.groupMembersFor(b), [b, c]);
    });
  });
}
