// Roadmap P1-M5 (audit I1): repeating a workout keeps its supersets and the
// template it was started from, for exercises still in the library. Real
// SQLite.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/database_helper.dart';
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
  late List<int> ids;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_repeat');
    DatabaseHelper.setDatabaseForTesting(
      await helper.openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db')),
    );
    ids = [
      for (final row in await helper.query('exercises', orderBy: 'id'))
        row['id'] as int,
    ];
  });

  tearDown(() async {
    await (await helper.database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    tempDir.deleteSync(recursive: true);
  });

  /// A finished workout with one set of each of [exercises], in order, and
  /// [groups] (each list in group order) as its supersets.
  Future<int> logged(
    List<int> exercises, {
    List<List<int>> groups = const [],
    int? templateId,
  }) async {
    final date = DateTime(2026, 12, 1, 18);
    final id = await helper.insert('workout_sessions', {
      'date': date.toIso8601String(),
      'isCompleted': 1,
      'templateId': ?templateId,
    });
    for (var i = 0; i < exercises.length; i++) {
      await helper.insert('exercise_sets', {
        'workoutSessionId': id,
        'exerciseId': exercises[i],
        'setNumber': 1,
        'weight': 50,
        'reps': 8,
        'timestamp': date.add(Duration(minutes: i)).toIso8601String(),
      });
    }
    for (final group in groups) {
      for (var i = 0; i < group.length; i++) {
        await helper.insert('workout_exercise_groups', {
          'workoutSessionId': id,
          'exerciseId': group[i],
          'groupId': group.first,
          'groupOrder': i,
        });
      }
    }
    return id;
  }

  test('a superset workout repeats with its groups', () async {
    final [a, b, c, d, ...] = ids;
    final source = await logged(
      [a, b, c, d],
      groups: [
        [a, b],
        [c, d],
      ],
    );
    final provider = WorkoutProvider();
    await provider.duplicateWorkout(source);
    expect(provider.getCurrentWorkoutExercises(), [a, b, c, d]);
    expect(provider.groupMembersFor(a), [a, b]);
    expect(provider.groupMembersFor(d), [c, d]);

    // Stored, so a restart keeps them too.
    final restarted = WorkoutProvider();
    await restarted.loadActiveWorkout();
    expect(restarted.groupMembersFor(b), [a, b]);
  });

  test('an archived member is skipped, and its pair goes standalone', () async {
    final [a, b, c, d, ...] = ids;
    final source = await logged(
      [a, b, c, d],
      groups: [
        [a, b, c],
        [d, ids[4]],
      ],
    );
    await logged([ids[4]]);
    await ExerciseRepository().deleteOrArchive(b);
    await ExerciseRepository().deleteOrArchive(ids[4]);

    final provider = WorkoutProvider();
    await provider.duplicateWorkout(source);
    expect(provider.getCurrentWorkoutExercises(), [a, c, d]);
    expect(provider.groupMembersFor(a), [a, c]);
    expect(provider.groupMembersFor(d), isNull);
  });

  test('the template comes along: planned sets and rotation follow', () async {
    final [a, b, ...] = ids;
    final templateId = await WorkoutTemplateRepository().insertTemplate(
      WorkoutTemplate(
        name: 'Push A',
        exerciseIds: [a, b],
        setCounts: [3, 2],
        createdDate: DateTime(2026, 11, 1),
      ),
    );
    final source = await logged([a, b], templateId: templateId);

    final provider = WorkoutProvider();
    await provider.loadTemplates();
    await provider.duplicateWorkout(source);
    expect(provider.activeWorkout?.templateId, templateId);
    expect(provider.plannedSetsFor(a), 3);

    // The Coach tab's rotation reads the stored templateId.
    final row = await helper.query(
      'workout_sessions',
      where: 'id = ?',
      whereArgs: [provider.activeWorkout!.id],
    );
    expect(row.single['templateId'], templateId);
  });

  test('a template deleted since is not carried', () async {
    final [a, ...] = ids;
    final source = await logged([a], templateId: 999);
    final provider = WorkoutProvider();
    await provider.duplicateWorkout(source);
    expect(provider.activeWorkout?.templateId, isNull);
  });
}
