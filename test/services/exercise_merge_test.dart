// Plan 2 S4: merging two exercises moves one history into the other in one
// transaction. Real SQLite through sqflite_common_ffi.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final repo = ExerciseRepository();
  late int pulldown; // the target, "Lat Pulldown"
  late int pulley; // the duplicate, "Lat Pulley"
  late int curl;

  Future<int> workout(int day) => db.insert('workout_sessions', {
    'date': DateTime(2026, 12, day, 18).toIso8601String(),
    'isCompleted': 1,
  });

  Future<int> set(
    int workoutId,
    int exerciseId,
    int minute, {
    double weight = 60,
    int reps = 8,
    int setNumber = 1,
  }) => db.insert('exercise_sets', {
    'workoutSessionId': workoutId,
    'exerciseId': exerciseId,
    'setNumber': setNumber,
    'weight': weight,
    'reps': reps,
    'timestamp': DateTime(2026, 12, 1, 18, minute).toIso8601String(),
  });

  Future<List<Map<String, Object?>>> setsOf(int exerciseId) => db.query(
    'exercise_sets',
    where: 'exerciseId = ?',
    whereArgs: [exerciseId],
    orderBy: 'timestamp, id',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_merge_test');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    final category = (await db.query('exercise_categories')).first['id'] as int;
    pulldown = await repo.insertExercise(
      Exercise(name: 'Lat Pulldown', categoryId: category),
    );
    pulley = await repo.insertExercise(
      Exercise(name: 'Lat Pulley', categoryId: category),
    );
    curl = await repo.insertExercise(
      Exercise(name: 'Curl', categoryId: category),
    );
  });

  tearDown(() async {
    ExerciseRepository.mergeFaultForTesting = null;
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test(
    'sets move, a shared workout is renumbered, records recomputed',
    () async {
      final w1 = await workout(1);
      final w2 = await workout(2);
      await set(w1, pulldown, 1, weight: 60, reps: 8);
      await set(w2, pulley, 10, weight: 65, reps: 6, setNumber: 1);
      await set(w2, pulldown, 5, weight: 60, reps: 8, setNumber: 1);
      await set(w2, pulley, 15, weight: 65, reps: 7, setNumber: 2);
      // A stale flag the old split history earned.
      await db.update('exercise_sets', {'isPersonalRecord': 1});

      final counts = await repo.mergeCounts(pulley);
      expect(counts.sets, 2);
      final moved = await BackupService.mergeUndoable(pulley, pulldown);
      expect(moved.sets, 2);

      expect(await repo.getExerciseById(pulley), isNull);
      final sets = await setsOf(pulldown);
      expect(sets, hasLength(4));
      expect(await setsOf(pulley), isEmpty);
      final inW2 = [
        for (final s in sets)
          if (s['workoutSessionId'] == w2) s['setNumber'],
      ];
      expect(inW2, [1, 2, 3], reason: 'one exercise now: 60×8, 65×6, 65×7');
      // The live rep rule over the one history: 60×8 (first, never a record),
      // 60×8 (ties), 65×6 (heavier), 65×7 (more reps at 65).
      expect([for (final s in sets) s['isPersonalRecord']], [0, 0, 1, 1]);
    },
  );

  test('a workout with only the duplicate keeps its numbers', () async {
    final w1 = await workout(1);
    final w2 = await workout(2);
    await set(w1, pulley, 1, setNumber: 2);
    await set(w1, pulley, 2, setNumber: 3);
    await set(w2, pulldown, 3);
    await set(w2, pulley, 4);
    await repo.mergeExercises(pulley, pulldown);
    expect(
      [for (final s in await setsOf(pulldown)) s['setNumber']],
      [2, 3, 1, 2],
    );
  });

  test(
    'templates: replaced in place, or dropped when the target is there',
    () async {
      final both = await db.insert(
        'workout_templates',
        WorkoutTemplate(
          name: 'Pull',
          exerciseIds: [pulldown, pulley, curl],
          exerciseGroupIds: [null, pulley, pulley],
          setCounts: [3, 2, 4],
          createdDate: DateTime(2026, 12, 1),
        ).toMap()..remove('id'),
      );
      final only = await db.insert(
        'workout_templates',
        WorkoutTemplate(
          name: 'Back',
          exerciseIds: [curl, pulley],
          exerciseGroupIds: [pulley, pulley],
          setCounts: [null, 3],
          createdDate: DateTime(2026, 12, 1),
        ).toMap()..remove('id'),
      );
      expect((await repo.mergeCounts(pulley)).templates, 2);
      await repo.mergeExercises(pulley, pulldown);

      Future<WorkoutTemplate> read(int id) async => WorkoutTemplate.fromMap(
        (await db.query(
          'workout_templates',
          where: 'id = ?',
          whereArgs: [id],
        )).single,
      );
      final a = await read(both);
      expect(a.exerciseIds, [pulldown, curl]);
      expect(a.setCounts, [3, 4]);
      expect(a.exerciseGroupIds, [null, null], reason: 'curl is left alone');
      final b = await read(only);
      expect(b.exerciseIds, [curl, pulldown]);
      expect(b.exerciseGroupIds, [pulldown, pulldown], reason: 'superset kept');
      expect(b.setCounts, [null, 3]);
    },
  );

  test(
    'groups and ratings: the target wins where a workout has both',
    () async {
      final shared = await workout(1);
      final alone = await workout(2);
      Future<void> group(int w, int exercise, int anchor, int order) =>
          db.insert('workout_exercise_groups', {
            'workoutSessionId': w,
            'exerciseId': exercise,
            'groupId': anchor,
            'groupOrder': order,
          });
      Future<void> rate(int w, int exercise, int rating) =>
          db.insert('coach_feedback', {
            'workoutSessionId': w,
            'exerciseId': exercise,
            'date': DateTime(2026, 12, 1).toIso8601String(),
            'action': 'hold',
            'weightKg': 60.0,
            'repsMin': 6,
            'repsMax': 8,
            'rating': rating,
          });
      await group(shared, pulldown, pulldown, 0);
      await group(shared, pulley, pulldown, 1);
      await group(alone, pulley, pulley, 0);
      await group(alone, curl, pulley, 1);
      await rate(shared, pulldown, 0);
      await rate(shared, pulley, 1);
      await rate(alone, pulley, -1);

      final moved = await repo.mergeExercises(pulley, pulldown);
      expect(moved.ratings, 1);

      final groups = await db.query(
        'workout_exercise_groups',
        orderBy: 'workoutSessionId, groupOrder',
      );
      expect(
        [for (final g in groups) (g['exerciseId'], g['groupId'])],
        [(pulldown, pulldown), (curl, pulldown)],
        reason: 'the superset of the two is one exercise now: no superset',
      );
      final ratings = await db.query(
        'coach_feedback',
        orderBy: 'workoutSessionId',
      );
      expect(
        [for (final r in ratings) (r['exerciseId'], r['rating'])],
        [(pulldown, 0), (pulldown, -1)],
      );
    },
  );

  test('the exercise the Progress tab was on follows the merge', () async {
    await db.insert('user_profiles', {
      'name': 'Owner',
      'createdDate': DateTime(2026, 12, 1).toIso8601String(),
      'lastProgressExerciseId': pulley,
    });
    await repo.mergeExercises(pulley, pulldown);
    final profile = (await db.query('user_profiles')).single;
    expect(profile['lastProgressExerciseId'], pulldown);
  });

  test("the lifter's own rest and reps are the target's", () async {
    await db.update(
      'exercises',
      {'restSeconds': 60, 'repMin': 12, 'repMax': 15, 'targetRpe': 9.0},
      where: 'id = ?',
      whereArgs: [pulley],
    );
    await db.update(
      'exercises',
      {'restSeconds': 180},
      where: 'id = ?',
      whereArgs: [pulldown],
    );
    await repo.mergeExercises(pulley, pulldown);
    final kept = (await repo.getExerciseById(pulldown))!;
    expect(kept.restSeconds, 180);
    expect(kept.ownReps, isNull);
    expect(kept.targetRpe, isNull);
  });

  test('a failure halfway changes nothing', () async {
    final w = await workout(1);
    await set(w, pulley, 1);
    ExerciseRepository.mergeFaultForTesting = () async =>
        throw StateError('disk full');
    await expectLater(
      repo.mergeExercises(pulley, pulldown),
      throwsA(isA<StateError>()),
    );
    expect(await setsOf(pulley), hasLength(1));
    expect(await repo.getExerciseById(pulley), isNotNull);
  });

  test('refuses to merge an exercise into itself', () async {
    expect(() => repo.mergeExercises(curl, curl), throwsArgumentError);
  });
}
