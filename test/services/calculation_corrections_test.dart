// Roadmap P2-M3: the calculation corrections, one group per fix, each from
// docs/CALCULATIONS.md's divergence list. Real SQLite through
// sqflite_common_ffi.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/metrics/metrics.dart';
import 'package:gym_app/models/analytics.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/user_profile.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/services/analytics_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/services/weight_repository.dart';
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
    tempDir = Directory.systemTemp.createTempSync('gym_app_corrections');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<int> exercise(
    String name, {
    LoadType type = LoadType.external,
    bool bothSides = false,
  }) => db.insert('exercises', {
    'name': name,
    'categoryId': 1,
    'muscleGroups': 'Legs',
    'loadType': type.storedName,
    'repsBothSides': bothSides ? 1 : 0,
  });

  Future<int> workout(int day) => db.insert('workout_sessions', {
    'date': day0.add(Duration(days: day)).toIso8601String(),
    'isCompleted': 1,
  });

  Future<int> set(
    int workoutId,
    int exerciseId,
    double weight,
    int reps, {
    bool warmup = false,
  }) {
    minute++;
    return db.insert('exercise_sets', {
      'workoutSessionId': workoutId,
      'exerciseId': exerciseId,
      'setNumber': minute,
      'weight': weight,
      'reps': reps,
      'isWarmup': warmup ? 1 : 0,
      'timestamp': day0.add(Duration(minutes: minute)).toIso8601String(),
    });
  }

  group('D6 both-sides lifts count reps per side', () {
    test(
      'Progress e1RM uses 8 a side for 16 logged, odd totals floor',
      () async {
        final id = await exercise('Lunges', bothSides: true);
        final w = await workout(0);
        await set(w, id, 40, 16);
        await set(w, id, 50, 11); // 5 a side
        final progress = ProgressProvider();
        await progress.loadExerciseProgress(id);
        final day = progress.exerciseProgressData.single;
        // Before: 16 and 11 total reps, so 11 was the only one under the cap.
        expect(day['estimated1RM'], closeTo(50 * (1 + 5 / 30), 1e-9));
        expect(day['totalReps'], 27); // the logged reps still sum as logged
      },
    );

    test('a normal lift is unchanged', () async {
      final id = await exercise('Squat');
      final w = await workout(0);
      await set(w, id, 100, 10);
      final progress = ProgressProvider();
      await progress.loadExerciseProgress(id);
      expect(
        progress.exerciseProgressData.single['estimated1RM'],
        closeTo(100 * (1 + 10 / 30), 1e-9),
      );
    });

    test('rep-range bands use reps per side', () async {
      final lunges = await exercise('Lunges', bothSides: true);
      final squat = await exercise('Squat');
      final w = await workout(0);
      await set(w, lunges, 40, 16); // 8 a side: hypertrophy, not endurance
      await set(w, lunges, 40, 9); // 4 a side: strength
      await set(w, squat, 100, 16); // endurance
      final bands = {
        for (final b in await AnalyticsService().repRangeBreakdown())
          b.band: b.sets,
      };
      expect(bands[RepRangeBand.strength], 1);
      expect(bands[RepRangeBand.hypertrophy], 1);
      expect(bands[RepRangeBand.endurance], 1);
    });
  });

  group('D2/D3/N6 set counts leave out warm-ups', () {
    test('Progress "N sets" counts working sets', () async {
      final id = await exercise('Squat');
      final w = await workout(0);
      await set(w, id, 60, 5, warmup: true);
      await set(w, id, 100, 5);
      await set(w, id, 100, 5);
      final progress = ProgressProvider();
      await progress.loadExerciseProgress(id);
      expect(progress.exerciseProgressData.single['totalSets'], 2);
    });

    test('Progress counts working sets on a bodyweight lift too', () async {
      final id = await exercise('Pull-ups', type: LoadType.bodyweight);
      final w = await workout(0);
      await set(w, id, 0.1, 5, warmup: true);
      await set(w, id, 5, 8);
      final progress = ProgressProvider();
      await progress.loadExerciseProgress(id);
      expect(progress.exerciseProgressData.single['totalSets'], 1);
    });

    test(
      'workouts CSV: working sets, then warm-ups and body-load sets',
      () async {
        final squat = await exercise('Squat');
        final pullups = await exercise('Pull-ups', type: LoadType.bodyweight);
        final w = await workout(0);
        await set(w, squat, 60, 5, warmup: true);
        await set(w, squat, 100, 5);
        await set(w, pullups, 0.1, 8);
        final lines = (await DatabaseHelper().exportWorkoutsAsCsv())
            .trim()
            .split('\n');
        expect(
          lines.first,
          'date,name,category,durationMinutes,exercises,sets,totalVolumeKg,'
          'notes,warmupSets,bodyLoadSets',
        );
        final cells = lines[1].split(',');
        expect(cells[5], '2'); // sets: working only
        expect(cells[6], '500.0'); // external volume
        expect(cells[8], '1'); // warm-ups
        expect(cells[9], '1'); // bodyweight/assisted working sets
      },
    );
  });

  group('D8 Progress falls back to the profile body weight', () {
    Future<void> profileWeight(double kg) async {
      final updated = await db.rawUpdate(
        'UPDATE user_profiles SET currentWeight = ?',
        [kg],
      );
      if (updated == 0) {
        await WeightRepository().insertUserProfile(
          UserProfile(name: 'Me', createdDate: day0, currentWeight: kg),
        );
      }
    }

    test('no weigh-in: effective load from the profile', () async {
      await profileWeight(70);
      final id = await exercise('Assisted Dips', type: LoadType.assisted);
      final w = await workout(0);
      await set(w, id, 20, 8);
      final progress = ProgressProvider();
      await progress.loadExerciseProgress(id);
      expect(progress.exerciseHasBodyWeight, isTrue);
      final day = progress.exerciseProgressData.single;
      expect(day['totalVolume'], 50 * 8);
      expect(day['estimated1RM'], closeTo(50 * (1 + 8 / 30), 1e-9));
    });

    test('a weigh-in still wins over the profile', () async {
      await profileWeight(70);
      await db.insert('weight_entries', {
        'weight': 80.0,
        'date': day0.toIso8601String(),
      });
      final id = await exercise('Pull-ups', type: LoadType.bodyweight);
      final w = await workout(0);
      await set(w, id, 0.1, 10);
      final progress = ProgressProvider();
      await progress.loadExerciseProgress(id);
      expect(progress.exerciseProgressData.single['totalVolume'], 80 * 10);
    });
  });

  group('D5 (P2-M4) a bodyweight placeholder is no added load in records', () {
    test('live check: 0.1 kg x 8 does not beat 0 kg x 8', () async {
      final id = await exercise('Pull-ups', type: LoadType.bodyweight);
      final w = await workout(0);
      await set(w, id, 0, 8);
      final repo = WorkoutRepository();
      expect(await repo.isRepPersonalRecord(id, weight: 0.1, reps: 8), isFalse);
      expect(await repo.isRepPersonalRecord(id, weight: 0.1, reps: 9), isTrue);
      expect(await repo.isRepPersonalRecord(id, weight: 2.5, reps: 8), isTrue);
    });

    test('live check: placeholders before do not hide a 0 kg record', () async {
      final id = await exercise('Pull-ups', type: LoadType.bodyweight);
      final w = await workout(0);
      await set(w, id, 0.1, 8);
      // Same as 0.1: not a record (it used to be: 0 < 0.1 lost).
      expect(
        await WorkoutRepository().isRepPersonalRecord(id, weight: 0, reps: 8),
        isFalse,
      );
    });

    test('replay agrees with the live check', () async {
      final id = await exercise('Pull-ups', type: LoadType.bodyweight);
      final w = await workout(0);
      await set(w, id, 0, 8);
      final placeholder = await set(w, id, 0.1, 8);
      final more = await set(w, id, 0.1, 9);
      final records = await WorkoutRepository().recalculatePersonalRecords(id);
      expect(records.contains(placeholder), isFalse);
      expect(records, contains(more));
    });

    test('assisted and external are unchanged', () async {
      final dips = await exercise('Assisted Dips', type: LoadType.assisted);
      final squat = await exercise('Squat');
      final w = await workout(0);
      await set(w, dips, 20, 8);
      await set(w, squat, 100, 5);
      final repo = WorkoutRepository();
      expect(await repo.isRepPersonalRecord(dips, weight: 15, reps: 8), isTrue);
      expect(
        await repo.isRepPersonalRecord(dips, weight: 25, reps: 8),
        isFalse,
      );
      expect(
        await repo.isRepPersonalRecord(squat, weight: 0.5, reps: 5),
        isFalse,
      );
      expect(
        await repo.isRepPersonalRecord(squat, weight: 100, reps: 6),
        isTrue,
      );
    });

    test('stored flags from the old rule are redone once at startup', () async {
      final id = await exercise('Pull-ups', type: LoadType.bodyweight);
      final w = await workout(0);
      await set(w, id, 0, 8);
      final stale = await set(w, id, 0.1, 8);
      // The old rule flagged it.
      await db.rawUpdate(
        'UPDATE exercise_sets SET isPersonalRecord = 1 WHERE id = ?',
        [stale],
      );
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await WorkoutRepository().ensureRecordRuleCurrent(prefs);
      Future<Object?> flag() async => (await db.rawQuery(
        'SELECT isPersonalRecord FROM exercise_sets WHERE id = ?',
        [stale],
      )).single['isPersonalRecord'];
      expect(await flag(), 0);
      expect(prefs.getInt('record_rule_version'), recordRuleVersion);

      // Done once: a later stale flag stays until the next rule change.
      await db.rawUpdate(
        'UPDATE exercise_sets SET isPersonalRecord = 1 WHERE id = ?',
        [stale],
      );
      await WorkoutRepository().ensureRecordRuleCurrent(prefs);
      expect(await flag(), 1);
    });
  });
}
