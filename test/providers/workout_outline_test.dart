// Plan 13 A0: the running workout's own exercise list survives a restart,
// reconciles with DB sets/archival/merges, falls back when no outline fits,
// stays through Undo of a merge or a coach reset, and is cleared on finish,
// cancel, restore, clear and undoing those two. Real SQLite.

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/active_outline_store.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/data_journal.dart';
import 'package:gym_app/services/data_reload.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/db_snapshots.dart';
import 'package:gym_app/services/exercise_repository.dart';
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
  late String dbPath;
  late Database db;
  late List<int> ids;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_outline');
    DbSnapshots.directoryOverride = () async =>
        Directory(p.join(tempDir.path, 'snapshots'));
    dbPath = p.join(tempDir.path, 'gym_tracker.db');
    db = await helper.openDatabaseAt(dbPath);
    DatabaseHelper.setDatabaseForTesting(db);
    ids = [
      for (final row in await db.query('exercises', orderBy: 'id'))
        row['id'] as int,
    ];
  });

  tearDown(() async {
    BackupService.changeFaultForTesting = null;
    await (await helper.database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    tempDir.deleteSync(recursive: true);
  });

  Future<String?> rawOutline() async => (await SharedPreferences.getInstance())
      .getString(ActiveOutlineStore.prefsKey);

  Future<int> insertSet({
    required int workoutId,
    required int exerciseId,
    required DateTime timestamp,
    int setNumber = 1,
    double weight = 60,
    int reps = 8,
  }) => db.insert('exercise_sets', {
    'workoutSessionId': workoutId,
    'exerciseId': exerciseId,
    'setNumber': setNumber,
    'weight': weight,
    'reps': reps,
    'timestamp': timestamp.toIso8601String(),
  });

  group('restart survival', () {
    test('keeps added exercises with 0 sets in their exact order', () async {
      final [a, b, c, d, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout(workoutName: 'Upper');
      await provider.addExerciseToWorkout(c);
      await provider.addExerciseToWorkout(a);
      await provider.addExerciseToWorkout(d);
      await provider.addExerciseToWorkout(b);
      // Only one exercise has a set, logged out of list order.
      await provider.addSet(exerciseId: b, weight: 40, reps: 10);

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [c, a, d, b]);
    });

    test('keeps a reordered outline across restart even with sets logged '
        'in a different order', () async {
      final [a, b, c, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      final workout = provider.activeWorkout!;
      final base = workout.date;
      await insertSet(
        workoutId: workout.id!,
        exerciseId: a,
        timestamp: base.add(const Duration(minutes: 1)),
      );
      await insertSet(
        workoutId: workout.id!,
        exerciseId: b,
        timestamp: base.add(const Duration(minutes: 5)),
      );
      await insertSet(
        workoutId: workout.id!,
        exerciseId: c,
        timestamp: base.add(const Duration(minutes: 10)),
      );
      // Saved outline has custom order [c, a, b].
      await ActiveOutlineStore().write(
        ActiveOutline(
          workoutId: workout.id!,
          workoutDate: workout.date,
          exerciseIds: [c, a, b],
        ),
      );

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [c, a, b]);
    });

    test('a removed template exercise stays removed after restart', () async {
      final [a, b, c, ...] = ids;
      final templateId = await WorkoutTemplateRepository().insertTemplate(
        WorkoutTemplate(
          name: 'Push A',
          exerciseIds: [a, b, c],
          createdDate: DateTime(2026, 12, 1),
        ),
      );

      final provider = WorkoutProvider();
      await provider.startWorkoutFromTemplate(templateId);
      await provider.removeExerciseFromWorkout(b);
      expect(provider.getCurrentWorkoutExercises(), [a, c]);

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [a, c]);

      // Removing every template exercise leaves an empty list on restart.
      await restarted.removeExerciseFromWorkout(a);
      await restarted.removeExerciseFromWorkout(c);
      final restartedEmpty = WorkoutProvider();
      await restartedEmpty.loadActiveWorkout();
      expect(restartedEmpty.getCurrentWorkoutExercises(), isEmpty);
    });

    test('keeps supersets, their reordered position, and ungroup across '
        'restart', () async {
      final [a, b, c, d, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addExerciseToWorkout(a);
      await provider.addExerciseToWorkout(b);
      await provider.addExerciseToWorkout(c);
      await provider.addExerciseToWorkout(d);
      // Grouping [c, a] moves [c, a] to index 0 (earliest member).
      await provider.groupExercises([c, a]);
      expect(provider.getCurrentWorkoutExercises(), [c, a, b, d]);

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [c, a, b, d]);
      expect(restarted.groupedWorkoutRows(), [
        [c, a],
        [b],
        [d],
      ]);
      expect(restarted.groupMembersFor(c), [c, a]);

      await restarted.ungroupExercise(c);
      final afterUngroup = WorkoutProvider();
      await afterUngroup.loadActiveWorkout();
      expect(afterUngroup.getCurrentWorkoutExercises(), [c, a, b, d]);
      expect(afterUngroup.groupMembersFor(c), isNull);
    });

    test('keeps a backfill workout list and mode across restart', () async {
      final [a, b, c, ...] = ids;
      final start = DateTime(2026, 12, 10, 18, 30);
      final provider = WorkoutProvider();
      await provider.startBackfill(start);
      await provider.addExerciseToWorkout(c);
      await provider.addExerciseToWorkout(a);
      await provider.addExerciseToWorkout(b);
      await provider.addSet(exerciseId: a, weight: 80, reps: 5);

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.isBackfill, isTrue);
      expect(restarted.backfillStart, start);
      expect(restarted.getCurrentWorkoutExercises(), [c, a, b]);

      await restarted.completeWorkout(duration: const Duration(minutes: 45));
      expect(await rawOutline(), isNull);
      expect(
        (await SharedPreferences.getInstance()).getInt(
          WorkoutProvider.backfillKey,
        ),
        isNull,
      );
    });

    test('repeat workout and undoLastSet keep zero-set exercises across '
        'restart', () async {
      final [a, b, c, ...] = ids;
      final source = await db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 1, 18).toIso8601String(),
        'isCompleted': 1,
      });
      await insertSet(
        workoutId: source,
        exerciseId: c,
        timestamp: DateTime(2026, 12, 1, 18, 1),
      );
      await insertSet(
        workoutId: source,
        exerciseId: a,
        timestamp: DateTime(2026, 12, 1, 18, 5),
      );

      final provider = WorkoutProvider();
      await provider.duplicateWorkout(source);
      expect(provider.getCurrentWorkoutExercises(), [c, a]);

      // All exercises have 0 sets; restart keeps exact repeated order.
      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [c, a]);

      // Log a set on a newly added exercise, then undo it (back to 0 sets).
      final set = await restarted.addSet(exerciseId: b, weight: 40, reps: 10);
      expect(await restarted.undoLastSet(set.id!), isTrue);
      final afterUndo = WorkoutProvider();
      await afterUndo.loadActiveWorkout();
      expect(afterUndo.getCurrentWorkoutExercises(), [c, a, b]);
    });
  });

  group('reconciliation and fallback', () {
    test('drops archived or deleted exercises without sets, keeps those with '
        'sets', () async {
      final [a, b, c, d, ...] = ids;
      // Give c a past set so deleteOrArchive archives it instead of deleting.
      final past = await db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 1, 18).toIso8601String(),
        'isCompleted': 1,
      });
      await insertSet(
        workoutId: past,
        exerciseId: c,
        timestamp: DateTime(2026, 12, 1, 18, 5),
      );

      final provider = WorkoutProvider();
      await provider.startWorkout();
      for (final id in [a, b, c, d]) {
        await provider.addExerciseToWorkout(id);
      }
      await provider.addSet(exerciseId: b, weight: 60, reps: 8);

      // Archive b (has sets in active workout), archive c (0 sets in active
      // workout), delete d (0 sets anywhere).
      final repo = ExerciseRepository();
      expect(await repo.deleteOrArchive(b), isTrue);
      expect(await repo.deleteOrArchive(c), isTrue);
      expect(await repo.deleteOrArchive(d), isFalse);

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [a, b]);
    });

    test('inserts sets missing from a stale outline at their chronological '
        'place by earliest set timestamp', () async {
      final [a, b, c, e0, e1, e2, e3, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      final workout = provider.activeWorkout!;
      final base = workout.date;

      // Stale outline only knows about [a, b, c].
      await ActiveOutlineStore().write(
        ActiveOutline(
          workoutId: workout.id!,
          workoutDate: workout.date,
          exerciseIds: [a, b, c],
        ),
      );

      // a has two sets (earliest is +5 min, later is +25 min); b is at +20 min;
      // c has 0 sets. Four exercises were logged before the app was killed:
      // e0 (+1 min, before a), e1 (+10 min, between a and b),
      // e2 (+12 min, between e1 and b), e3 (+30 min, after all logged).
      await insertSet(
        workoutId: workout.id!,
        exerciseId: a,
        timestamp: base.add(const Duration(minutes: 5)),
        setNumber: 1,
      );
      await insertSet(
        workoutId: workout.id!,
        exerciseId: a,
        timestamp: base.add(const Duration(minutes: 25)),
        setNumber: 2,
      );
      await insertSet(
        workoutId: workout.id!,
        exerciseId: b,
        timestamp: base.add(const Duration(minutes: 20)),
      );
      await insertSet(
        workoutId: workout.id!,
        exerciseId: e0,
        timestamp: base.add(const Duration(minutes: 1)),
      );
      await insertSet(
        workoutId: workout.id!,
        exerciseId: e2,
        timestamp: base.add(const Duration(minutes: 12)),
      );
      await insertSet(
        workoutId: workout.id!,
        exerciseId: e1,
        timestamp: base.add(const Duration(minutes: 10)),
      );
      await insertSet(
        workoutId: workout.id!,
        exerciseId: e3,
        timestamp: base.add(const Duration(minutes: 30)),
      );

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [e0, a, e1, e2, b, c, e3]);
    });

    test('falls back to today rules when outline has same id but different '
        'date (restored DB)', () async {
      final [a, b, c, d, ...] = ids;
      final templateId = await WorkoutTemplateRepository().insertTemplate(
        WorkoutTemplate(
          name: 'Legs',
          exerciseIds: [a, b],
          createdDate: DateTime(2026, 12, 1),
        ),
      );
      final workoutId = await db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 20, 18).toIso8601String(),
        'isCompleted': 0,
        'templateId': templateId,
      });

      // Stale outline for the same id but a different workout date.
      await ActiveOutlineStore().write(
        ActiveOutline(
          workoutId: workoutId,
          workoutDate: DateTime(2026, 12, 30, 18),
          exerciseIds: [d, c],
        ),
      );

      final provider = WorkoutProvider();
      await provider.loadActiveWorkout();
      expect(provider.getCurrentWorkoutExercises(), [a, b]);
      expect(await rawOutline(), isNull);
    });

    test('falls back cleanly on corrupted outline JSON', () async {
      final [a, b, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addSet(exerciseId: b, weight: 50, reps: 8);
      await provider.addSet(exerciseId: a, weight: 50, reps: 8);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(ActiveOutlineStore.prefsKey, '{broken json');

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [b, a]);
    });
  });

  group('exercise merge during an active workout', () {
    late int source;
    late int target;

    setUp(() async {
      final category =
          (await db.query('exercise_categories', limit: 1)).single['id'] as int;
      final repo = ExerciseRepository();
      source = await repo.insertExercise(
        Exercise(name: 'Lat Pulley Dup', categoryId: category),
      );
      target = await repo.insertExercise(
        Exercise(name: 'Lat Pulldown Main', categoryId: category),
      );
    });

    test('replaces source with target in place even with 0 sets', () async {
      final [a, b, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addExerciseToWorkout(a);
      await provider.addExerciseToWorkout(source);
      await provider.addExerciseToWorkout(b);

      await BackupService.mergeUndoable(source, target);
      await provider.loadActiveWorkout();

      expect(provider.getCurrentWorkoutExercises(), [a, target, b]);

      // Survives a full restart too.
      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [a, target, b]);
    });

    test(
      'keeps source slot when source has sets and target is absent',
      () async {
        final [a, b, ...] = ids;
        final provider = WorkoutProvider();
        await provider.startWorkout();
        await provider.addExerciseToWorkout(a);
        await provider.addExerciseToWorkout(source);
        await provider.addExerciseToWorkout(b);
        await provider.addSet(exerciseId: source, weight: 60, reps: 8);

        await BackupService.mergeUndoable(source, target);
        await provider.loadActiveWorkout();

        expect(provider.getCurrentWorkoutExercises(), [a, target, b]);
        expect(provider.getSetsForExercise(target), hasLength(1));
      },
    );

    test(
      'does not duplicate target when target is already in the list',
      () async {
        final [a, b, ...] = ids;
        final provider = WorkoutProvider();
        await provider.startWorkout();
        await provider.addExerciseToWorkout(a);
        await provider.addExerciseToWorkout(target);
        await provider.addExerciseToWorkout(b);
        await provider.addExerciseToWorkout(source);

        await BackupService.mergeUndoable(source, target);
        await provider.loadActiveWorkout();
        expect(provider.getCurrentWorkoutExercises(), [a, target, b]);

        // And when source came before target in the outline.
        await provider.cancelWorkout();
        final category =
            (await db.query('exercise_categories', limit: 1)).single['id']
                as int;
        final source2 = await ExerciseRepository().insertExercise(
          Exercise(name: 'Lat Pulley Dup 2', categoryId: category),
        );
        await provider.startWorkout();
        await provider.addExerciseToWorkout(a);
        await provider.addExerciseToWorkout(source2);
        await provider.addExerciseToWorkout(b);
        await provider.addExerciseToWorkout(target);

        await BackupService.mergeUndoable(source2, target);
        await provider.loadActiveWorkout();
        expect(provider.getCurrentWorkoutExercises(), [a, b, target]);
      },
    );

    test(
      'merge interrupted by kill and resumed keeps the updated outline',
      () async {
        final [a, b, ...] = ids;
        final provider = WorkoutProvider();
        await provider.startWorkout();
        await provider.addExerciseToWorkout(a);
        await provider.addExerciseToWorkout(source);
        await provider.addExerciseToWorkout(b);

        BackupService.changeFaultForTesting = (stage) async {
          if (stage == ChangeStage.prefsApplied) throw const SimulatedKill();
        };
        await expectLater(
          BackupService.mergeUndoable(source, target),
          throwsA(isA<SimulatedKill>()),
        );
        BackupService.changeFaultForTesting = null;

        await (await helper.database).close();
        DatabaseHelper.setDatabaseForTesting(
          await helper.openWithSafetyNet(dbPath),
        );
        await BackupService.resumeInterrupted();

        final restarted = WorkoutProvider();
        await restarted.loadActiveWorkout();
        expect(restarted.getCurrentWorkoutExercises(), [a, target, b]);
      },
    );

    test('merging a grouped source into a standalone target keeps the superset '
        'contiguous without duplicating target', () async {
      final [a, c, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addExerciseToWorkout(a);
      await provider.addExerciseToWorkout(source);
      await provider.addExerciseToWorkout(c);
      await provider.addExerciseToWorkout(target);
      await provider.groupExercises([source, c]);
      expect(provider.getCurrentWorkoutExercises(), [a, source, c, target]);

      await BackupService.mergeUndoable(source, target);
      await provider.loadActiveWorkout();
      expect(provider.getCurrentWorkoutExercises(), [a, target, c]);
      expect(provider.groupMembersFor(target), [target, c]);
    });

    test('failed merge rolled back at undoCompleted does not keep post-merge '
        'outline', () async {
      final [a, b, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addExerciseToWorkout(a);
      await provider.addExerciseToWorkout(source);
      await provider.addExerciseToWorkout(b);
      await provider.addSet(exerciseId: source, weight: 60, reps: 8);

      BackupService.changeFaultForTesting = (stage) async {
        if (stage == ChangeStage.undoCompleted) {
          throw const FileSystemException('disk full');
        }
      };
      await expectLater(
        BackupService.mergeUndoable(source, target),
        throwsA(isA<FileSystemException>()),
      );
      BackupService.changeFaultForTesting = null;

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.getCurrentWorkoutExercises(), [a, source, b]);
    });
  });

  // Through the reload the app does, which forgets the list in memory.
  group('Undo during an active workout', () {
    late WorkoutProvider provider;
    late int source;
    late int target;

    Future<void> reload() => reloadAllData(
      userProvider: UserProvider(),
      exerciseProvider: ExerciseProvider(),
      workoutProvider: provider,
      progressProvider: ProgressProvider(),
    );

    Future<void> undo() async {
      await BackupService.undo((await DbSnapshots.pendingUndo())!);
      await reload();
    }

    setUp(() async {
      final category =
          (await db.query('exercise_categories', limit: 1)).single['id'] as int;
      final repo = ExerciseRepository();
      source = await repo.insertExercise(
        Exercise(name: 'Lat Pulley Dup', categoryId: category),
      );
      target = await repo.insertExercise(
        Exercise(name: 'Lat Pulldown Main', categoryId: category),
      );
      provider = WorkoutProvider();
      await provider.startWorkout();
    });

    test('of a coach reset keeps the exercises without sets', () async {
      final [a, b, c, ...] = ids;
      for (final id in [a, b, c]) {
        await provider.addExerciseToWorkout(id);
      }
      await provider.addSet(exerciseId: b, weight: 60, reps: 8);

      await BackupService.resetCoachUndoable();
      await reload();
      expect(provider.getCurrentWorkoutExercises(), [a, b, c]);
      await undo();
      expect(provider.getCurrentWorkoutExercises(), [a, b, c]);
    });

    test('of a merge of two others keeps the exercises without sets', () async {
      final [a, b, c, ...] = ids;
      for (final id in [a, b, c]) {
        await provider.addExerciseToWorkout(id);
      }
      await provider.addSet(exerciseId: b, weight: 60, reps: 8);

      await BackupService.mergeUndoable(source, target);
      await reload();
      await undo();
      expect(provider.getCurrentWorkoutExercises(), [a, b, c]);
    });

    for (final (what, listed) in [
      ('the merged exercise', (int a, int s, int t) => [a, s]),
      ('both exercises', (int a, int s, int t) => [s, a, t]),
    ]) {
      test('of a merge puts $what back in place', () async {
        final before = listed(ids.first, source, target);
        for (final id in before) {
          await provider.addExerciseToWorkout(id);
        }

        await BackupService.mergeUndoable(source, target);
        await reload();
        expect(provider.getCurrentWorkoutExercises(), [ids.first, target]);
        await undo();
        expect(provider.getCurrentWorkoutExercises(), before);
      });
    }

    for (final operation in ['restore', 'clear', 'merge', 'undo of a merge']) {
      test('a $operation that fails at the end leaves the list', () async {
        final [a, b, ...] = ids;
        for (final id in [a, target, b]) {
          await provider.addExerciseToWorkout(id);
        }
        final backup = await BackupService.exportAll();
        if (operation == 'undo of a merge') {
          await BackupService.mergeUndoable(source, target);
        }
        final before = await rawOutline();

        BackupService.changeFaultForTesting = (stage) async {
          if (stage == ChangeStage.undoCompleted) {
            throw const FileSystemException('disk full');
          }
        };
        await expectLater(switch (operation) {
          'restore' => BackupService.restoreUndoable(backup),
          'clear' => BackupService.clearUndoable(),
          'merge' => BackupService.mergeUndoable(target, source),
          _ => BackupService.undo((await DbSnapshots.pendingUndo())!),
        }, throwsA(isA<FileSystemException>()));
        BackupService.changeFaultForTesting = null;

        expect(await rawOutline(), before);
        await reload();
        expect(provider.getCurrentWorkoutExercises(), [a, target, b]);
      });
    }

    test('of a merge keeps an exercise added since', () async {
      final [a, b, ...] = ids;
      await provider.addExerciseToWorkout(a);
      await provider.addExerciseToWorkout(source);
      await provider.addSet(exerciseId: source, weight: 60, reps: 8);

      await BackupService.mergeUndoable(source, target);
      await reload();
      await provider.addExerciseToWorkout(b);
      await undo();
      expect(
        provider.getCurrentWorkoutExercises(),
        containsAll(<int>[a, b, source]),
      );
    });

    test('a restore of the same workout reads its list again', () async {
      final [a, b, ...] = ids;
      await provider.addSet(exerciseId: a, weight: 60, reps: 8);
      final backup = await BackupService.exportAll();
      await provider.addExerciseToWorkout(b);

      await BackupService.restoreUndoable(backup);
      await reload();
      expect(provider.getCurrentWorkoutExercises(), [a]);
    });

    test('merge and Undo of merge update and restore swappedFrom keys and '
        'values cleanly', () async {
      final [a, b, ...] = ids;
      final category =
          (await db.query('exercise_categories', limit: 1)).single['id'] as int;
      final repo = ExerciseRepository();
      final alt = await repo.insertExercise(
        Exercise(name: 'Alt Press', categoryId: category),
      );
      final templateId = await WorkoutTemplateRepository().insertTemplate(
        WorkoutTemplate(
          name: 'Push Plan',
          exerciseIds: [source, a],
          setCounts: [4, 3],
          createdDate: DateTime(2026, 12, 1),
        ),
      );

      await provider.cancelWorkout();
      await provider.loadTemplates();
      await provider.startWorkoutFromTemplate(templateId);

      // 1. Merge hits swappedFrom VALUE: template had `source` (4 sets),
      // swapped out for `alt` -> swappedFrom = {alt: source}. Merging
      // `source -> target` updates both the template and swappedFrom to
      // {alt: target}, and Undo restores {alt: source}.
      await provider.swapExercise(source, alt);
      expect(provider.swappedFrom, {alt: source});
      expect(provider.plannedSetsFor(alt), 4);

      await BackupService.mergeUndoable(source, target);
      await reload();
      expect(provider.getCurrentWorkoutExercises(), [alt, a]);
      expect(provider.swappedFrom, {alt: target});
      expect(provider.plannedSetsFor(alt), 4);

      await undo();
      expect(provider.getCurrentWorkoutExercises(), [alt, a]);
      expect(provider.swappedFrom, {alt: source});
      expect(provider.plannedSetsFor(alt), 4);

      // 2. Merge hits swappedFrom VALUE collapsing to identity: merge
      // `source -> alt` clears swappedFrom, template now has `alt` directly,
      // and Undo restores {alt: source}.
      await BackupService.mergeUndoable(source, alt);
      await reload();
      expect(provider.getCurrentWorkoutExercises(), [alt, a]);
      expect(provider.swappedFrom, isEmpty);
      expect(provider.plannedSetsFor(alt), 4);

      await undo();
      expect(provider.getCurrentWorkoutExercises(), [alt, a]);
      expect(provider.swappedFrom, {alt: source});
      expect(provider.plannedSetsFor(alt), 4);

      // 3. Merge hits swappedFrom KEY: swap `a -> source` (swappedFrom has
      // {alt: source, source: a} -- use fresh workout so source is key only).
      await provider.cancelWorkout();
      final template2Id = await WorkoutTemplateRepository().insertTemplate(
        WorkoutTemplate(
          name: 'Pull Plan',
          exerciseIds: [b, a],
          setCounts: [5, 3],
          createdDate: DateTime(2026, 12, 1),
        ),
      );
      await provider.loadTemplates();
      await provider.startWorkoutFromTemplate(template2Id);
      await provider.swapExercise(b, source);
      expect(provider.swappedFrom, {source: b});
      expect(provider.plannedSetsFor(source), 5);

      await BackupService.mergeUndoable(source, target);
      await reload();
      expect(provider.getCurrentWorkoutExercises(), [target, a]);
      expect(provider.swappedFrom, {target: b});
      expect(provider.plannedSetsFor(target), 5);

      await undo();
      expect(provider.getCurrentWorkoutExercises(), [source, a]);
      expect(provider.swappedFrom, {source: b});
      expect(provider.plannedSetsFor(source), 5);
    });
  });

  group('clearing the outline', () {
    test(
      'cleared on finish, and kept if finish fails in the database',
      () async {
        final [a, ...] = ids;
        final provider = WorkoutProvider();
        await provider.startWorkout();
        await provider.addExerciseToWorkout(a);
        expect(await rawOutline(), isNotNull);

        await db.execute(
          'CREATE TRIGGER fail_finish BEFORE UPDATE ON workout_sessions '
          "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
        );
        await expectLater(provider.completeWorkout(), throwsA(anything));
        expect(await rawOutline(), isNotNull);

        await db.execute('DROP TRIGGER fail_finish');
        await provider.completeWorkout();
        expect(await rawOutline(), isNull);
      },
    );

    test('cleared on cancel', () async {
      final [a, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addExerciseToWorkout(a);
      expect(await rawOutline(), isNotNull);

      await provider.cancelWorkout();
      expect(await rawOutline(), isNull);
    });

    test(
      'cleared on restore, clear and undo; trialRestore leaves it alone',
      () async {
        final [a, b, ...] = ids;
        final provider = WorkoutProvider();
        await provider.startWorkout();
        await provider.addExerciseToWorkout(a);
        final backup = await BackupService.exportAll();

        // Trial restore must never touch the live outline.
        await BackupService.trialRestore(backup);
        expect(await rawOutline(), isNotNull);

        // Bare restore clears it.
        await BackupService.restore(backup);
        expect(await rawOutline(), isNull);

        // Undoable restore clears it.
        await provider.addExerciseToWorkout(b);
        expect(await rawOutline(), isNotNull);
        await BackupService.restoreUndoable(backup);
        expect(await rawOutline(), isNull);

        // Undo of restore clears any outline written meanwhile.
        await ActiveOutlineStore().write(
          ActiveOutline(
            workoutId: 99,
            workoutDate: DateTime(2026, 12, 31),
            exerciseIds: [a],
          ),
        );
        await BackupService.undo((await DbSnapshots.pendingUndo())!);
        expect(await rawOutline(), isNull);

        // Clear clears it, and Undo of clear clears any outline too.
        provider.forgetInMemoryActive();
        await provider.loadActiveWorkout();
        await provider.addExerciseToWorkout(b);
        expect(await rawOutline(), isNotNull);
        await BackupService.clearUndoable();
        expect(await rawOutline(), isNull);

        await ActiveOutlineStore().write(
          ActiveOutline(
            workoutId: 99,
            workoutDate: DateTime(2026, 12, 31),
            exerciseIds: [a],
          ),
        );
        await BackupService.undo((await DbSnapshots.pendingUndo())!);
        expect(await rawOutline(), isNull);
      },
    );

    test('forgetInMemoryActive prevents leaking pre-restore exercises when '
        'id and date match', () async {
      final [a, b, c, ...] = ids;
      final provider = WorkoutProvider();
      await provider.startWorkout();
      await provider.addSet(exerciseId: a, weight: 60, reps: 8);
      final backup = await BackupService.exportAll();

      // Add b and c after the backup was taken.
      await provider.addExerciseToWorkout(b);
      await provider.addExerciseToWorkout(c);
      expect(provider.getCurrentWorkoutExercises(), [a, b, c]);

      await BackupService.restoreUndoable(backup);
      provider.forgetInMemoryActive();
      await provider.loadActiveWorkout();
      expect(provider.getCurrentWorkoutExercises(), [a]);
    });
  });

  group('write batching and serialisation in WorkoutProvider', () {
    test(
      'startWorkoutFromTemplate writes the outline once for the whole list',
      () async {
        final [a, b, c, d, ...] = ids;
        final templateId = await WorkoutTemplateRepository().insertTemplate(
          WorkoutTemplate(
            name: 'Full',
            exerciseIds: [a, b, c, d],
            exerciseGroupIds: [a, a, c, c],
            createdDate: DateTime(2026, 12, 1),
          ),
        );

        String? stored;
        var writes = 0;
        final store = ActiveOutlineStore(
          readRaw: () async => stored,
          writeRaw: (value) async {
            writes++;
            stored = value;
          },
        );

        final provider = WorkoutProvider(outlineStore: store);
        await provider.startWorkoutFromTemplate(templateId);

        expect(writes, 1);
        expect((await store.read())!.exerciseIds, [a, b, c, d]);
      },
    );

    test('rapid unawaited list edits never overlap and latest wins', () async {
      final [a, b, c, d, ...] = ids;
      String? stored;
      var inFlight = 0;
      var maxInFlight = 0;
      final gates = <Completer<void>>[];
      final store = ActiveOutlineStore(
        readRaw: () async => stored,
        writeRaw: (value) async {
          inFlight++;
          if (inFlight > maxInFlight) maxInFlight = inFlight;
          final gate = Completer<void>();
          gates.add(gate);
          try {
            await gate.future;
            stored = value;
          } finally {
            inFlight--;
          }
        },
      );

      final provider = WorkoutProvider(outlineStore: store);
      final start = provider.startWorkout();
      // Let startWorkout's insert finish and hit the outline write gate.
      while (gates.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      gates[0].complete();
      await start;

      // Rapidly fire three adds and one remove without awaiting between them.
      final ops = [
        provider.addExerciseToWorkout(a),
        provider.addExerciseToWorkout(b),
        provider.addExerciseToWorkout(c),
        provider.addExerciseToWorkout(d),
        provider.removeExerciseFromWorkout(b),
      ];
      // Drain every queued gate in turn.
      var index = 1;
      while (index < gates.length) {
        gates[index++].complete();
        await Future<void>.delayed(Duration.zero);
      }
      await Future.wait(ops);

      expect(maxInFlight, 1);
      expect((await store.read())!.exerciseIds, [a, c, d]);
    });
  });
}
