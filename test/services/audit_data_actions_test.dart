// Audit F2 (docs/plans/08-audit-2026-12.md): archived exercises stay out of
// new workouts (A2), Clear all data takes the coach's state with it and Undo
// brings it back (A4), a restore or a clear forgets the backfill mark, Undo
// knows how many workouts it would drop (A14), and the coach forgets its
// per-workout caches on reset (A12). Real SQLite.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/coach_review_store.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/db_snapshots.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/services/workout_template_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final helper = DatabaseHelper();
  late Directory tempDir;
  late List<int> exerciseIds;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_audit_f2');
    DbSnapshots.directoryOverride = () async =>
        Directory(p.join(tempDir.path, 'snapshots'));
    DatabaseHelper.setDatabaseForTesting(
      await helper.openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db')),
    );
    exerciseIds = [
      for (final row in await helper.query('exercises', orderBy: 'id'))
        row['id'] as int,
    ];
  });

  tearDown(() async {
    await (await helper.database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    tempDir.deleteSync(recursive: true);
  });

  Future<int> finishedWorkout(DateTime date, {int? exerciseId}) async {
    final id = await helper.insert('workout_sessions', {
      'date': date.toIso8601String(),
      'isCompleted': 1,
    });
    if (exerciseId != null) {
      await helper.insert('exercise_sets', {
        'workoutSessionId': id,
        'exerciseId': exerciseId,
        'setNumber': 1,
        'weight': 50,
        'reps': 5,
        'timestamp': date.toIso8601String(),
      });
    }
    return id;
  }

  group('archived exercises', () {
    test(
      'a template start leaves them out, and a restart does not add them',
      () async {
        final [a, b, c, ...] = exerciseIds;
        final templateId = await WorkoutTemplateRepository().insertTemplate(
          WorkoutTemplate(
            name: 'Push A',
            exerciseIds: [a, b, c],
            createdDate: DateTime(2026, 12, 1),
          ),
        );
        await finishedWorkout(DateTime(2026, 12, 1), exerciseId: b);
        expect(await ExerciseRepository().deleteOrArchive(b), isTrue);

        final provider = WorkoutProvider();
        await provider.startWorkoutFromTemplate(templateId);
        expect(provider.getCurrentWorkoutExercises(), [a, c]);

        final restarted = WorkoutProvider();
        await restarted.loadActiveWorkout();
        expect(restarted.getCurrentWorkoutExercises(), [a, c]);
      },
    );

    test('repeating a workout leaves them out', () async {
      final [a, b, ...] = exerciseIds;
      final source = await finishedWorkout(
        DateTime(2026, 12, 1),
        exerciseId: a,
      );
      await helper.insert('exercise_sets', {
        'workoutSessionId': source,
        'exerciseId': b,
        'setNumber': 1,
        'weight': 20,
        'reps': 10,
        'timestamp': DateTime(2026, 12, 1, 0, 5).toIso8601String(),
      });
      await ExerciseRepository().deleteOrArchive(b);

      final provider = WorkoutProvider();
      await provider.duplicateWorkout(source);
      expect(provider.getCurrentWorkoutExercises(), [a]);
    });
  });

  group('Clear all data', () {
    test('takes the coach state and the backfill mark; Undo brings the state '
        'back', () async {
      final store = CoachReviewStore();
      await store.dismiss(DateTime(2026, 12, 7), 'sessions');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(CoachReviewStore.blockKey, '{"start":"x"}');
      await prefs.setInt(WorkoutProvider.backfillKey, 3);
      final before = await BackupService.currentPrefs();
      expect(before, isNotEmpty);

      await BackupService.clearUndoable();
      expect(await BackupService.currentPrefs(), isEmpty);
      expect(prefs.getInt(WorkoutProvider.backfillKey), isNull);

      await BackupService.undo((await DbSnapshots.pendingUndo())!);
      expect(await BackupService.currentPrefs(), before);
    });

    test(
      'Undo counts the workouts logged since, backfilled ones too',
      () async {
        await finishedWorkout(DateTime(2026, 12, 1));
        await BackupService.clearUndoable();
        final change = (await DbSnapshots.pendingUndo())!;
        expect(await BackupService.workoutsLoggedSince(change), 0);

        await finishedWorkout(DateTime(2026, 12, 14));
        // Logged after the clear, dated before it.
        await finishedWorkout(DateTime(2026, 11, 2));
        await helper.insert('workout_sessions', {
          'date': DateTime(2026, 12, 15).toIso8601String(),
          'isCompleted': 0,
        });
        expect(await BackupService.workoutsLoggedSince(change), 2);
      },
    );
  });

  test('a restore forgets the backfill mark', () async {
    final backup = await BackupService.exportAll();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(WorkoutProvider.backfillKey, 1);
    await BackupService.restoreUndoable(backup);
    expect(prefs.getInt(WorkoutProvider.backfillKey), isNull);
  });

  test('the coach rereads review dismissals after a reset', () async {
    final week = DateTime(2026, 12, 7);
    final coach = CoachProvider()
      ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: true);
    Future<void> drain() async {
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    coach.reviewDismissed(week);
    await drain();
    expect(coach.reviewDismissed(week), isEmpty);

    // What a restore's "prefs" does underneath the provider.
    await CoachReviewStore().dismiss(week, 'sessions');
    expect(coach.reviewDismissed(week), isEmpty);

    coach.reset();
    coach.reviewDismissed(week);
    await drain();
    expect(coach.reviewDismissed(week), {'sessions'});
    coach.dispose();
  });
}
