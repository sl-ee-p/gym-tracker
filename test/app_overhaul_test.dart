import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/metrics/metrics.dart';
import 'package:gym_app/models/achievement.dart';
import 'package:gym_app/models/analytics.dart';
import 'package:gym_app/models/body_measurement.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/reminder_schedule.dart';
import 'package:gym_app/models/weight_entry.dart';
import 'package:gym_app/models/weight_goal.dart';
import 'package:gym_app/models/workout_session.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/analytics_service.dart';
import 'package:gym_app/services/backup_inspector.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/services/measurement_repository.dart';
import 'package:gym_app/services/weight_repository.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/utils/exercise_search.dart';
import 'package:gym_app/utils/length_format.dart';
import 'package:gym_app/utils/plate_calculator.dart';
import 'package:gym_app/utils/warmup_generator.dart';
import 'package:gym_app/utils/weight_format.dart';
import 'package:gym_app/widgets/chart_axis.dart';
import 'package:gym_app/widgets/hex_color_picker.dart';
import 'package:gym_app/widgets/workout_heatmap_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _RecordingScheduler implements RestTimerScheduler {
  int schedules = 0;
  int cancels = 0;
  int ongoingShows = 0;
  int ongoingHides = 0;

  @override
  Future<void> ensurePermissions() async {}

  @override
  Future<void> schedule(DateTime at) async => schedules++;

  @override
  Future<void> cancel() async => cancels++;

  @override
  Future<void> showOngoing({
    required bool running,
    required DateTime? endTime,
    required Duration remaining,
  }) async =>
      ongoingShows++;

  @override
  Future<void> hideOngoing() async => ongoingHides++;
}

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}

  @override
  Future<void> chime() async {}

  @override
  void dispose() {}
}

class _MemSettings implements RestTimerSettings {
  Duration stored = const Duration(seconds: 90);
  @override
  Duration read() => stored;
  @override
  Future<void> write(Duration duration) async => stored = duration;
  @override
  bool get soundEnabled => false;
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('Database & Repository integrity', () {
    late Directory tempDir;
    late Database db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = Directory.systemTemp.createTempSync('platelog_overhaul');
      db = await DatabaseHelper().openDatabaseAt(
        p.join(tempDir.path, 'gym_tracker.db'),
      );
      DatabaseHelper.setDatabaseForTesting(db);
    });

    tearDown(() async {
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      tempDir.deleteSync(recursive: true);
      AppLocale.reset();
    });

    test('clearAllData(reseedDefaults: true) maps exercise categoryIds to new AUTOINCREMENT ids', () async {
      await DatabaseHelper().clearAllData(reseedDefaults: true);
      await DatabaseHelper().clearAllData(reseedDefaults: true);

      final categories = await db.query('exercise_categories');
      final exercises = await db.query('exercises');
      final categoryIds = {
        for (final row in categories) (row['id'] as num).toInt(),
      };
      expect(categoryIds, hasLength(6));
      // AUTOINCREMENT advances past 1..6 on reseed.
      expect(categoryIds.every((id) => id > 6), isTrue);
      expect(exercises, isNotEmpty);
      for (final row in exercises) {
        expect(
          categoryIds.contains((row['categoryId'] as num).toInt()),
          isTrue,
          reason: 'Exercise ${row['name']} has dangling categoryId ${row['categoryId']}',
        );
      }

      final backup = await DatabaseHelper().exportAllTables();
      final inspection = BackupInspector.inspect(backup);
      expect(inspection.errors, isEmpty);
      expect(inspection.warnings, isEmpty);
    });

    test('validateBackup rejects schemaVersion <= 0 and non-String exportedAt safely', () {
      expect(
        () => DatabaseHelper.validateBackup({
          'format': DatabaseHelper.exportFormat,
          'schemaVersion': 0,
          'tables': <String, dynamic>{},
        }),
        throwsA(isA<BackupValidationError>()),
      );
      expect(
        () => DatabaseHelper.validateBackup({
          'format': DatabaseHelper.exportFormat,
          'schemaVersion': -1,
          'tables': <String, dynamic>{},
        }),
        throwsA(isA<BackupValidationError>()),
      );
      // Non-string exportedAt should not throw TypeError.
      final summary = DatabaseHelper.validateBackup({
        'format': DatabaseHelper.exportFormat,
        'schemaVersion': DatabaseHelper.schemaVersion,
        'exportedAt': 12345,
        'tables': <String, dynamic>{},
      });
      expect(summary.exportedAt, isNull);
    });

    test('BackupInspector catches dangling exercises.categoryId', () async {
      final backup = await DatabaseHelper().exportAllTables();
      final exercises = (backup['tables'] as Map<String, dynamic>)['exercises'] as List;
      (exercises.first as Map<String, dynamic>)['categoryId'] = 9999;
      final inspection = BackupInspector.inspect(backup);
      expect(
        inspection.warnings.any(
          (i) => i.kind == BackupIssueKind.danglingReference && i.table == 'exercises',
        ),
        isTrue,
      );
    });

    test('getSetsByWorkouts chunks cleanly beyond 999 workout IDs', () async {
      final repo = WorkoutRepository();
      final exId = (await db.query('exercises', limit: 1)).first['id'] as int;
      final wId = await repo.insertWorkout(
        WorkoutSession(date: DateTime(2026, 6, 1), isCompleted: true),
      );
      await repo.insertSet(
        ExerciseSet(
          workoutSessionId: wId,
          exerciseId: exId,
          setNumber: 1,
          weight: 80,
          reps: 8,
          timestamp: DateTime(2026, 6, 1, 10, 0),
        ),
      );

      final ids = [wId, for (var i = 10000; i < 11200; i++) i];
      final sets = await repo.getSetsByWorkouts(ids);
      expect(sets, hasLength(1));
      expect(sets.single.workoutSessionId, wId);
    });

    test('PR detection ignores 0-rep sets and 0-weight external sets', () async {
      final repo = WorkoutRepository();
      final exId = (await db.query('exercises', limit: 1)).first['id'] as int;
      final wId = await repo.insertWorkout(
        WorkoutSession(date: DateTime(2026, 6, 1), isCompleted: true),
      );
      await repo.insertSet(
        ExerciseSet(
          workoutSessionId: wId,
          exerciseId: exId,
          setNumber: 1,
          weight: 100,
          reps: 5,
          timestamp: DateTime(2026, 6, 1, 10, 0),
        ),
      );

      expect(
        await repo.isRepPersonalRecord(exId, weight: 120, reps: 0),
        isFalse,
      );
      expect(
        await repo.isRepPersonalRecord(exId, weight: 0, reps: 20),
        isFalse,
      );

      final failedId = await repo.insertSet(
        ExerciseSet(
          workoutSessionId: wId,
          exerciseId: exId,
          setNumber: 2,
          weight: 120,
          reps: 0,
          timestamp: DateTime(2026, 6, 1, 10, 5),
        ),
      );
      final records = await repo.recalculatePersonalRecords(exId);
      expect(records.contains(failedId), isFalse);
    });

    test('deleteCategory nulls template and session categoryId; deleteOrArchive cleans template refs', () async {
      final exRepo = ExerciseRepository();
      final catId = await db.insert('exercise_categories', {
        'name': 'TempCat',
        'colorValue': 0xFF112233,
      });
      final exId = await exRepo.insertExercise(
        Exercise(name: 'Unused Ex', categoryId: catId),
      );
      final templateId = await db.insert('workout_templates', {
        'name': 'T1',
        'categoryId': catId,
        'exerciseIds': '$exId,1',
        'exerciseGroupIds': '$exId,$exId',
        'createdDate': DateTime(2026, 6, 1).toIso8601String(),
      });
      await db.insert('user_profiles', {
        'name': 'Test',
        'createdDate': DateTime(2026, 6, 1).toIso8601String(),
        'lastProgressExerciseId': exId,
      });

      final archived = await exRepo.deleteOrArchive(exId);
      expect(archived, isFalse);

      final tpl = WorkoutTemplate.fromMap(
        (await db.query('workout_templates', where: 'id = ?', whereArgs: [templateId])).single,
      );
      expect(tpl.exerciseIds, [1]);
      expect(tpl.exerciseGroupIds, [null]);

      final profile = (await db.query('user_profiles')).single;
      expect(profile['lastProgressExerciseId'], isNull);

      await exRepo.deleteCategory(catId);
      final tplAfterCat = (await db.query('workout_templates', where: 'id = ?', whereArgs: [templateId])).single;
      expect(tplAfterCat['categoryId'], isNull);
    });

    test('repositories reject NaN, Infinity, negative values, and body fat > 100', () async {
      final wRepo = WorkoutRepository();
      final wtRepo = WeightRepository();
      final mRepo = MeasurementRepository();

      await expectLater(
        wRepo.insertSet(ExerciseSet(
          workoutSessionId: 1,
          exerciseId: 1,
          setNumber: 1,
          weight: double.infinity,
          reps: 5,
          timestamp: DateTime(2026, 6, 1),
        )),
        throwsArgumentError,
      );
      await expectLater(
        wtRepo.insertWeightEntry(WeightEntry(weight: double.nan, date: DateTime(2026, 6, 1))),
        throwsArgumentError,
      );
      await expectLater(
        mRepo.insertMeasurement(BodyMeasurement(
          type: MeasurementType.bodyFat,
          value: 150,
          date: DateTime(2026, 6, 1),
        )),
        throwsArgumentError,
      );
    });

    test('exportAllSetsAsCsv excludes incomplete workouts', () async {
      final repo = WorkoutRepository();
      final exId = (await db.query('exercises', limit: 1)).first['id'] as int;
      final activeId = await repo.insertWorkout(
        WorkoutSession(date: DateTime(2026, 6, 2), isCompleted: false),
      );
      await repo.insertSet(
        ExerciseSet(
          workoutSessionId: activeId,
          exerciseId: exId,
          setNumber: 1,
          weight: 99,
          reps: 5,
          timestamp: DateTime(2026, 6, 2, 10, 0),
        ),
      );

      final csv = await DatabaseHelper().exportAllSetsAsCsv();
      final lines = csv.trim().split('\n');
      expect(lines, hasLength(1), reason: 'Header only; incomplete session excluded');
    });

    test('AnalyticsService omits 0-volume bodyweight-only rows and merges case variants', () async {
      final repo = WorkoutRepository();
      final catId = (await db.query('exercise_categories', limit: 1)).first['id'] as int;
      final bwId = await db.insert('exercises', {
        'name': 'Push-ups Test',
        'categoryId': catId,
        'muscleGroups': 'Chest',
        'loadType': 'bodyweight',
      });
      final extA = await db.insert('exercises', {
        'name': 'Bench A',
        'categoryId': catId,
        'muscleGroups': 'chest',
        'loadType': 'external',
      });
      final extB = await db.insert('exercises', {
        'name': 'Bench B',
        'categoryId': catId,
        'muscleGroups': 'Chest',
        'loadType': 'external',
      });

      final w1 = await repo.insertWorkout(
        WorkoutSession(date: DateTime(2026, 5, 4), isCompleted: true),
      );
      await repo.insertSet(ExerciseSet(
        workoutSessionId: w1,
        exerciseId: bwId,
        setNumber: 1,
        weight: 0,
        reps: 15,
        timestamp: DateTime(2026, 5, 4, 10),
      ));

      final analytics = AnalyticsService();
      expect(await analytics.categoryVolume(), isEmpty);
      expect(await analytics.muscleGroupVolume(), isEmpty);

      final w2 = await repo.insertWorkout(
        WorkoutSession(date: DateTime(2026, 5, 11), isCompleted: true),
      );
      await repo.insertSet(ExerciseSet(
        workoutSessionId: w2,
        exerciseId: extA,
        setNumber: 1,
        weight: 100,
        reps: 5,
        timestamp: DateTime(2026, 5, 11, 10),
      ));
      await repo.insertSet(ExerciseSet(
        workoutSessionId: w2,
        exerciseId: extB,
        setNumber: 1,
        weight: 100,
        reps: 5,
        timestamp: DateTime(2026, 5, 11, 10, 5),
      ));

      final weeks = await analytics.muscleGroupVolume();
      expect(weeks, hasLength(1));
      expect(weeks.single.volumeByGroup.keys, hasLength(1));
      expect(weeks.single.volumeByGroup.values.single, 1000.0);
    });

    test('WorkoutProvider superset steal and anchor ungroup keep groups clean', () async {
      final wp = WorkoutProvider();
      await wp.startWorkout();
      await wp.addExerciseToWorkout(1);
      await wp.addExerciseToWorkout(2);
      await wp.addExerciseToWorkout(3);
      await wp.addExerciseToWorkout(4);

      // Group [1, 2] and [3, 4].
      await wp.groupExercises([1, 2]);
      await wp.groupExercises([3, 4]);
      // Stealing 3 into [1, 2, 3] must dissolve 4 (no orphan 1-member group).
      await wp.groupExercises([1, 2, 3]);
      expect(wp.groupMembersFor(4), isNull);
      expect(wp.groupMembersFor(1), [1, 2, 3]);

      // Ungrouping anchor 1 from [1, 2, 3] must re-anchor [2, 3] on 2.
      await wp.ungroupExercise(1);
      expect(wp.groupMembersFor(1), isNull);
      expect(wp.groupMembersFor(2), [2, 3]);

      // Re-grouping 1 with 4 must NOT collide with [2, 3].
      await wp.groupExercises([1, 4]);
      expect(wp.groupMembersFor(1), [1, 4]);
      expect(wp.groupMembersFor(2), [2, 3]);
    });

    test('UserProvider serializes concurrent updates without lost updates', () async {
      final user = UserProvider();
      await user.initialize();
      await Future.wait([
        user.updateUserName('Alex'),
        user.updateWeightUnit('lbs'),
        user.updateWeeklyWorkoutGoal(5),
        user.updateRpeEnabled(true),
      ]);
      expect(user.userName, 'Alex');
      expect(user.weightUnit, 'lbs');
      expect(user.weeklyWorkoutGoal, 5);
      expect(user.rpeEnabled, isTrue);
    });
  });

  group('Pure math, search, formatting, theme & chart fixes', () {
    test('PlateDefaults.displayBarWeight maps 20 kg Olympic bar to 45 lbs', () {
      expect(PlateDefaults.displayBarWeight(20.0, 'lbs'), 45.0);
      expect(PlateDefaults.displayBarWeight(20.0, 'kg'), 20.0);
      expect(PlateDefaults.displayBarWeight(15.0, 'lbs'), closeTo(33.0693, 1e-3));
    });

    test('PlateCalculator and generateWarmups guard non-finite and <= 0 inputs', () {
      final b = PlateCalculator.calculate(
        targetWeight: double.nan,
        barWeight: -5,
        availablePlates: PlateDefaults.platesKg,
      );
      expect(b.achievedWeight, 0);
      expect(
        generateWarmups(workingWeight: 0, barWeight: 20, unit: 'kg', usesPlates: true),
        isEmpty,
      );
      final noBar = generateWarmups(
        workingWeight: 100,
        barWeight: 0,
        unit: 'kg',
        usesPlates: true,
      );
      expect(noBar.every((s) => s.weight > 0), isTrue);
    });

    test('ExerciseSearch avoids 1-letter T-Bar Row false positives and handles Unicode/empty', () {
      final list = [
        Exercise(id: 1, name: 'T-Bar Row', categoryId: 2, muscleGroups: ['Back']),
        Exercise(id: 2, name: 'Squat', categoryId: 3, muscleGroups: ['Quadriceps']),
        Exercise(id: 3, name: 'Développé couché', categoryId: 1, muscleGroups: ['Chest']),
      ];
      expect(ExerciseSearch.search('squat', list).map((e) => e.name), ['Squat']);
      expect(ExerciseSearch.search('développé', list).map((e) => e.name), ['Développé couché']);
      expect(ExerciseSearch.score('', list.first), isNull);
      expect(ExerciseSearch.score('---', list.first), isNull);
    });

    test('formatDecimal, parsers, WeightGoalProgress, WeightEntry, durations, WeeklyAdherence', () {
      expect(formatDecimal(-0.004), '0');
      expect(formatDecimal(double.nan), '0');
      expect(parseWeightToKg('NaN', unit: 'kg'), isNull);
      expect(parseWeightToKg('Infinity', unit: 'kg'), isNull);
      expect(parseLengthToCm('NaN', lengthUnit: 'cm'), isNull);

      final goal = WeightGoalProgress.compute(
        targetKg: 80.0,
        startKg: 85.0,
        currentKg: 80.0005,
      );
      expect(goal.reached, isTrue);

      final entry = WeightEntry(weight: 100.0, date: DateTime(2026, 6, 1));
      expect(entry.getFormattedWeight('lbs'), contains('220.46 lbs'));

      final negSession = WorkoutSession(
        date: DateTime(2026, 6, 1),
        duration: const Duration(minutes: -5),
      );
      expect(negSession.formattedDuration, '0m');

      final negSet = ExerciseSet(
        workoutSessionId: 1,
        exerciseId: 1,
        setNumber: 1,
        duration: const Duration(seconds: -10),
        timestamp: DateTime(2026, 6, 1),
      );
      expect(negSet.formattedDuration, '0:00');

      expect(
        WeeklyAdherence(weekStart: DateTime(2026, 6, 1), workouts: 0, goal: 0).metGoal,
        isFalse,
      );
      expect(estimateOneRepMax(0, 5), isNull);
      expect(estimateOneRepMax(-10, 5), isNull);
      expect(estimateOneRepMax(double.nan, 5), isNull);
    });

    test('ReminderSchedule.nextOccurrence handles UTC vs local wall-clock safely', () {
      const schedule = ReminderSchedule(days: {DateTime.monday}, minutesOfDay: 18 * 60);
      final utcNow = DateTime.utc(2026, 6, 1, 17, 30); // Monday 17:30 UTC
      final next = schedule.nextOccurrence(utcNow, DateTime.monday);
      expect(next, DateTime(2026, 6, 1, 18, 0));
    });

    test('RestTimerController resume at paused 00:00 completes; duplicate background skips extra sync', () {
      final scheduler = _RecordingScheduler();
      final controller = RestTimerController(
        settings: _MemSettings(),
        scheduler: scheduler,
        alerts: _SilentAlerts(),
        now: () => DateTime(2026, 6, 1, 10, 0),
      );
      addTearDown(controller.dispose);

      controller.start(const Duration(seconds: 30));
      controller.pause();
      controller.adjust(const Duration(seconds: -60));
      expect(controller.phase, RestTimerPhase.paused);
      expect(controller.remaining, Duration.zero);

      controller.resume();
      expect(controller.phase, RestTimerPhase.completed);

      controller.start(const Duration(seconds: 60));
      final showsBefore = scheduler.ongoingShows;
      controller.didChangeAppLifecycleState(AppLifecycleState.hidden);
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(scheduler.ongoingShows, showsBefore + 1);
    });

    test('computeNiceAxis keeps non-negative flat series >= 0 and shouldShowChartXLabel avoids collisions', () {
      expect(computeNiceAxis([0.0]).minY, greaterThanOrEqualTo(0));
      expect(computeNiceAxis([0.5]).minY, greaterThanOrEqualTo(0));
      // 11 points, step 3: regular ticks at 0, 3, 6, 9; boundary at 10.
      // Index 9 sits 1 away from boundary 10 and should be suppressed.
      expect(shouldShowChartXLabel(9, 11, 3), isFalse);
      expect(shouldShowChartXLabel(10, 11, 3), isTrue);
    });

    test('parseHexColor forces opaque alpha and AppTheme custom highlight keeps readable contrast', () {
      final parsed = parseHexColor('#00FF0000');
      expect(parsed?.toARGB32(), 0xFFFF0000);

      final light = AppTheme.light(highlight: Colors.white);
      // Seeded secondary must not equal raw white on light scheme.
      expect(light.colorScheme.secondary, isNot(Colors.white));
    });

    testWidgets('AchievementRow formats bodyweight and assisted PRs with formatLoad', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(
              children: [
                AchievementRow(
                  achievement: Achievement(
                    kind: AchievementKind.personalRecord,
                    title: 'Pull-ups',
                    date: DateTime.now(),
                    weightKg: 0,
                    reps: 12,
                    loadType: LoadType.bodyweight,
                  ),
                  weightUnit: 'kg',
                ),
                AchievementRow(
                  achievement: Achievement(
                    kind: AchievementKind.personalRecord,
                    title: 'Assisted Dips',
                    date: DateTime.now(),
                    weightKg: 20,
                    reps: 8,
                    loadType: LoadType.assisted,
                  ),
                  weightUnit: 'kg',
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.textContaining('BW × 12'), findsOneWidget);
      expect(find.textContaining('BW − 20 kg × 8'), findsOneWidget);
    });
  });
}
