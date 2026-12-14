// Plan 3 H3: logging a workout after the fact. Its sets land on the chosen
// day in order, records follow the date order, the mode survives a restart,
// Finish takes the duration given, and the coach plans from the history
// before that date only. Real SQLite.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/coach_service.dart';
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
  late Exercise bench;

  Future<int> pastWorkout(DateTime date, double weight, int reps) async {
    final id = await db.insert('workout_sessions', {
      'date': date.toIso8601String(),
      'isCompleted': 1,
      'duration': 50,
    });
    await db.insert('exercise_sets', {
      'workoutSessionId': id,
      'exerciseId': bench.id,
      'setNumber': 1,
      'weight': weight,
      'reps': reps,
      'timestamp': date.add(const Duration(minutes: 5)).toIso8601String(),
    });
    return id;
  }

  Future<Map<String, Object?>> setRow(int id) async => (await db.query(
    'exercise_sets',
    where: 'id = ?',
    whereArgs: [id],
  )).single;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_backfill');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    final category = (await db.query('exercise_categories')).first['id'] as int;
    final repo = ExerciseRepository();
    bench = (await repo.getExerciseById(
      await repo.insertExercise(
        Exercise(name: 'Bench Test', categoryId: category),
      ),
    ))!;
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test('sets land on the chosen day, in order, records by date', () async {
    // 80×8 on the 1st, then 85×8 on the 10th. The backfilled 90×8 on the 5th
    // is a record, and the 85×8 after it no longer is.
    await pastWorkout(DateTime(2026, 12, 1, 18), 80, 8);
    await pastWorkout(DateTime(2026, 12, 10, 18), 85, 8);
    final later =
        (await db.query('exercise_sets', orderBy: 'id')).last['id'] as int;
    await db.update(
      'exercise_sets',
      {'isPersonalRecord': 1},
      where: 'id = ?',
      whereArgs: [later],
    );

    final provider = WorkoutProvider();
    final start = DateTime(2026, 12, 5, 7, 30);
    await provider.startBackfill(start);
    expect(provider.isBackfill, isTrue);
    expect(provider.activeWorkout!.date, start);

    final first = await provider.addSet(
      exerciseId: bench.id!,
      weight: 90,
      reps: 8,
    );
    final second = await provider.addSet(
      exerciseId: bench.id!,
      weight: 90,
      reps: 9,
    );
    expect(first.timestamp, DateTime(2026, 12, 5, 7, 31));
    expect(second.timestamp, DateTime(2026, 12, 5, 7, 33));
    expect(first.isPersonalRecord, isTrue);
    expect(second.isPersonalRecord, isTrue);
    expect((await setRow(later))['isPersonalRecord'], 0);

    await provider.completeWorkout(duration: const Duration(minutes: 45));
    expect(provider.isBackfill, isFalse);
    final row = (await db.query(
      'workout_sessions',
      where: 'id = ?',
      whereArgs: [first.workoutSessionId],
    )).single;
    expect(row['isCompleted'], 1);
    expect(row['duration'], 45);
    expect(row['date'], start.toIso8601String());
    expect(
      (await SharedPreferences.getInstance()).getInt(
        WorkoutProvider.backfillKey,
      ),
      isNull,
    );
  });

  test(
    'a backfill is still one after a restart; a live workout is not',
    () async {
      final provider = WorkoutProvider();
      await provider.startBackfill(DateTime(2026, 12, 5, 18));
      await provider.addSet(exerciseId: bench.id!, weight: 60, reps: 8);

      final restarted = WorkoutProvider();
      await restarted.loadActiveWorkout();
      expect(restarted.isBackfill, isTrue);
      expect(restarted.backfillStart, DateTime(2026, 12, 5, 18));
      final next = await restarted.addSet(
        exerciseId: bench.id!,
        weight: 60,
        reps: 8,
      );
      expect(next.timestamp, DateTime(2026, 12, 5, 18, 3));

      await restarted.cancelWorkout();
      final live = WorkoutProvider();
      await live.startWorkout();
      final again = WorkoutProvider();
      await again.loadActiveWorkout();
      expect(again.isBackfill, isFalse);
    },
  );

  test('the coach plans from the history before that date only', () async {
    await pastWorkout(DateTime(2026, 11, 1, 18), 60, 8);
    await pastWorkout(DateTime(2026, 11, 8, 18), 62.5, 8);
    await pastWorkout(DateTime(2026, 12, 10, 18), 100, 8);
    final service = CoachService();
    final now = await service.analyse(
      bench,
      unit: 'kg',
      defaultBarWeightKg: 20,
      now: DateTime(2026, 12, 14),
    );
    final then = await service.analyse(
      bench,
      unit: 'kg',
      defaultBarWeightKg: 20,
      asOf: DateTime(2026, 11, 20, 18),
    );
    expect(now.history, hasLength(3));
    expect(then.history, hasLength(2));
    expect(then.history.last.sets.single.weightKg, 62.5);
  });
}
