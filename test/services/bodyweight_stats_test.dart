// Plan 5 B3: progress, rep maxes, records, analytics volume and the CSV for
// bodyweight and assisted lifts. Real SQLite through sqflite_common_ffi.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/load_format.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/services/analytics_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final day0 = DateTime(2026, 12, 1, 18);
  var minute = 0;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_bw_stats');
    db = await DatabaseHelper()
        .openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db'));
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<int> exercise(String name, LoadType type) => db.insert('exercises', {
    'name': name,
    'categoryId': 1,
    'muscleGroups': 'Back',
    'loadType': type.storedName,
  });

  Future<int> workout(int day) => db.insert('workout_sessions', {
    'date': day0.add(Duration(days: day)).toIso8601String(),
    'isCompleted': 1,
  });

  Future<int> set(int workoutId, int exerciseId, double? weight, int reps) {
    minute++;
    return db.insert('exercise_sets', {
      'workoutSessionId': workoutId,
      'exerciseId': exerciseId,
      'setNumber': minute,
      'weight': weight,
      'reps': reps,
      'timestamp': day0.add(Duration(minutes: minute)).toIso8601String(),
    });
  }

  test('progress: bodyweight on effective load, placeholder as none',
      () async {
    final id = await exercise('Pull-ups', LoadType.bodyweight);
    await db.insert('weight_entries', {
      'weight': 80.0,
      'date': day0.toIso8601String(),
    });
    final w = await workout(0);
    await set(w, id, 0.1, 10);
    await set(w, id, 5, 6);

    final progress = ProgressProvider();
    await progress.loadExerciseProgress(id);
    expect(progress.exerciseLoadType, LoadType.bodyweight);
    expect(progress.exerciseHasBodyWeight, isTrue);
    final day = progress.exerciseProgressData.single;
    expect(day['maxWeight'], 5);
    expect(day['totalVolume'], 80 * 10 + 85 * 6);
    expect(day['totalReps'], 16);
    expect(day['estimated1RM'], greaterThan(85));
  });

  // Seeded Crunches and Burpees: "No progress data", however many were done.
  test('progress: a lift logged by reps alone has its reps', () async {
    final id = await exercise('Crunches', LoadType.external);
    final a = await workout(0);
    await set(a, id, null, 20);
    await set(a, id, null, 15);
    final b = await workout(7);
    await set(b, id, null, 30);
    final progress = ProgressProvider();
    await progress.loadExerciseProgress(id);
    final data = progress.exerciseProgressData;
    expect([for (final d in data) d['totalReps']], [35, 30]);
    expect([for (final d in data) d['maxWeight']], [null, null]);
    expect([for (final d in data) d['estimated1RM']], [null, null]);
    expect(data.first['totalSets'], 2);
  });

  test('progress: assisted top is the least assistance; no body weight, '
      'no volume', () async {
    final id = await exercise('Assisted Dips', LoadType.assisted);
    final w = await workout(0);
    await set(w, id, 30, 8);
    await set(w, id, 25, 6);

    final progress = ProgressProvider();
    await progress.loadExerciseProgress(id);
    expect(progress.exerciseHasBodyWeight, isFalse);
    final day = progress.exerciseProgressData.single;
    expect(day['maxWeight'], 25);
    expect(day['totalVolume'], 0);
    expect(day['estimated1RM'], isNull);
  });

  test('rep maxes: least assistance for an assisted lift', () async {
    final id = await exercise('Assisted Dips', LoadType.assisted);
    final w = await workout(0);
    await set(w, id, 30, 10);
    await set(w, id, 20, 5);
    final maxes = await ProgressProvider().getRepMaxes(id, LoadType.assisted);
    final byReps = {for (final m in maxes) m.reps: m.weightKg};
    expect(byReps[5], 20);
    expect(byReps[8], 30);
    expect(byReps[10], 30);
  });

  test('records: less assistance is the better set, and a load type '
      'change redoes the flags', () async {
    final id = await exercise('Assisted Dips', LoadType.external);
    final w = await workout(0);
    await set(w, id, 30, 8);
    final less = await set(w, id, 25, 8);
    final repo = WorkoutRepository();
    // As external, 25 kg × 8 after 30 kg × 8 is no record.
    expect(await repo.recalculatePersonalRecords(id), isEmpty);
    final exercises = ExerciseRepository();
    await exercises.updateExercise(
      (await exercises.getExerciseById(id))!
          .copyWith(loadType: LoadType.assisted),
    );
    final flagged = await db.query('exercise_sets',
        where: 'isPersonalRecord = 1');
    expect([for (final r in flagged) r['id']], [less]);
    expect(await repo.isRepPersonalRecord(id, weight: 20, reps: 8), isTrue);
    expect(await repo.isRepPersonalRecord(id, weight: 35, reps: 8), isFalse);
  });

  test('analytics volume counts bodyweight and assisted lifts by sets',
      () async {
    final row = await exercise('Row', LoadType.external);
    final dips = await exercise('Assisted Dips', LoadType.assisted);
    final w = await workout(0);
    await set(w, row, 50, 10);
    await set(w, dips, 30, 8);
    final summary = await AnalyticsService()
        .periodSummary(day0, day0.add(const Duration(days: 1)));
    expect(summary.volumeKg, 500);
    expect(summary.sets, 2);
    final balance = await AnalyticsService().muscleGroupBalance();
    final back = balance.firstWhere((b) => b.muscleGroup == 'Back');
    expect(back.sets, 2);
    expect(back.volumeKg, 500);
  });

  test('the CSV export carries loadType', () async {
    final id = await exercise('Pull-ups', LoadType.bodyweight);
    await set(await workout(0), id, 0, 9);
    final csv = await DatabaseHelper().exportAllSetsAsCsv();
    final lines = csv.trim().split('\n');
    expect(lines.first.endsWith(',loadType,continuesSet'), isTrue);
    expect(lines.last.endsWith(',bodyweight,false'), isTrue);
  });

  test('formatLoad', () {
    final en = lookupAppLocalizations(const Locale('en'));
    String f(double kg, LoadType t) =>
        formatLoad(kg, unit: 'kg', type: t, l10n: en);
    expect(f(80, LoadType.external), '80 kg');
    expect(f(0.1, LoadType.bodyweight), 'BW');
    expect(f(10, LoadType.bodyweight), 'BW + 10 kg');
    expect(f(25, LoadType.assisted), 'BW − 25 kg');
    expect(f(0, LoadType.assisted), 'BW');
  });
}
