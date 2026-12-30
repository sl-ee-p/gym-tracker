// Wave 2 audit regression tests (B11, B12, B13, B17, B18, B21, B22, B27,
// B33, B35, B36).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_math.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/body/muscle_recovery.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/confidence.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/body_settings.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/habit_definition.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/services/habit_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/set_input_form.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_wave2_audit');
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

  test('B11: ExerciseProvider.initialize resets category, search and archived',
      () async {
    final provider = ExerciseProvider();
    await provider.initialize();
    provider.setSelectedCategory(provider.categories.first.id);
    provider.setSearchQuery('bench');
    provider.setShowArchived(true);

    await provider.initialize();
    expect(provider.selectedCategoryId, isNull);
    expect(provider.searchQuery, isEmpty);
    expect(provider.showArchived, isFalse);
  });

  test('B12: archived zero-set grouped exercise does not resurrect on reload',
      () async {
    final exercises = ExerciseProvider();
    final workouts = WorkoutProvider();
    await exercises.initialize();
    await workouts.initialize();

    final a = exercises.activeExercises[0].id!;
    final b = exercises.activeExercises[1].id!;
    // Give B one historical completed set so deleteOrArchive archives it.
    final pastId = await db.insert('workout_sessions', {
      'date': DateTime(2026, 12, 1, 18).toIso8601String(),
      'isCompleted': 1,
    });
    await db.insert('exercise_sets', {
      'workoutSessionId': pastId,
      'exerciseId': b,
      'setNumber': 1,
      'weight': 50.0,
      'reps': 8,
      'timestamp': DateTime(2026, 12, 1, 18).toIso8601String(),
    });

    await workouts.startWorkout();
    workouts.addExerciseToWorkout(a);
    workouts.addExerciseToWorkout(b);
    await workouts.groupExercises([a, b]);
    await ExerciseRepository().deleteOrArchive(b);

    await workouts.loadActiveWorkout();
    expect(workouts.getCurrentWorkoutExercises(), [a]);
    expect(workouts.groupMembersFor(a), isNull);
  });

  testWidgets('B13: SetInputForm Same as last chip uses formatLoad',
      (tester) async {
    final user = UserProvider();
    await tester.runAsync(user.initialize);
    final pullUps = Exercise(
      id: 1,
      name: 'Pull-ups',
      categoryId: 1,
      loadType: LoadType.bodyweight,
    );
    final assisted = Exercise(
      id: 2,
      name: 'Assisted Dip',
      categoryId: 1,
      loadType: LoadType.assisted,
    );
    final en = lookupAppLocalizations(const Locale('en'));

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: user,
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  SetInputForm(
                    exercise: pullUps,
                    lastSet: ExerciseSet(
                      workoutSessionId: 1,
                      exerciseId: 1,
                      setNumber: 1,
                      weight: 0,
                      reps: 10,
                      timestamp: DateTime(2026, 12, 30, 12),
                    ),
                    onSetAdded: (_, _, _, _, _, _, _) {},
                  ),
                  SetInputForm(
                    exercise: assisted,
                    lastSet: ExerciseSet(
                      workoutSessionId: 1,
                      exerciseId: 2,
                      setNumber: 1,
                      weight: 25,
                      reps: 8,
                      timestamp: DateTime(2026, 12, 30, 12),
                    ),
                    onSetAdded: (_, _, _, _, _, _, _) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(en.setSameAsLast('BW')), findsOneWidget);
    expect(find.text(en.setSameAsLast('BW − 25 kg')), findsOneWidget);
  });

  test('B17: EnergyNeeds.targetFor never recommends below basal rate', () {
    // 30yo male, 180 cm, 80 kg: basal ~1780 kcal.
    for (final goal in ForecastGoal.values) {
      final kcal = EnergyNeeds.targetFor(
        1600,
        sex: BodySex.male,
        basal: 1780,
        goal: goal,
        bmi: 20.5,
      );
      expect(kcal, greaterThanOrEqualTo(1780), reason: 'goal=$goal');
    }
  });

  test('B21: MuscleRecovery.lastWorked ignores future timestamps', () {
    final now = DateTime(2026, 12, 30, 12);
    final work = [
      (at: DateTime(2026, 12, 29, 12), sets: {BodyRegion.chest: 6.0}),
      (at: DateTime(2026, 12, 30, 15), sets: {BodyRegion.chest: 4.0}),
    ];
    expect(
      MuscleRecovery.lastWorked(BodyRegion.chest, work, now: now),
      DateTime(2026, 12, 29, 12),
    );
  });

  test('B22: pure BW welcomeBack omits untaken percent cut and never adds '
      'external load on light lifters returning from a break', () {
    final engine = ProgressionEngine();
    final sessions = [
      for (var i = 0; i < 4; i++)
        CoachExposure(
          date: DateTime(2026, 11, 1 + i * 3, 18),
          sets: [
            CoachSet(weightKg: 0, reps: 10),
            CoachSet(weightKg: 0, reps: 10),
          ],
        ),
    ];
    final bodyLoad = BodyLoad.of(
      LoadType.bodyweight,
      bodyWeightKg: 40,
      history: sessions,
      unit: 'kg',
      config: engine.config,
    )!;
    final raw = engine.analyze(
      bodyLoad.historyToEngine(sessions),
      now: DateTime(2026, 11, 30, 18),
      unit: 'kg',
      equipment: bodyLoad.equipment,
    );
    final logged = bodyLoad.reportToLogged(raw);
    expect(logged.suggestion!.action, CoachAction.repeat);
    expect(logged.suggestion!.weightKg, 0);
    for (final reason in logged.suggestion!.reasons) {
      if (reason.code == CoachReasonCode.welcomeBack) {
        expect(reason.percent, isNull);
      }
    }
  });

  test('B27: Italian and English plural rules resolve cleanly for singular 1',
      () {
    final it = lookupAppLocalizations(const Locale('it'));
    final en = lookupAppLocalizations(const Locale('en'));
    expect(it.habitThisWeek(1, 6), '1 giorno su 6 questa settimana');
    expect(it.habitDaysOf7(1), '1 giorno su 7');
    expect(it.habitLastDays(1, 1, 100), '1 dell’ultimo giorno (100%)');
    expect(it.coachBaselineBody(1, 3), startsWith('1 sessione registrata su 3'));
    expect(en.habitThisWeek(0, 1), '0 of 1 day this week');
    expect(en.habitLastDays(1, 1, 100), '1 of the last 1 day (100%)');
    expect(en.bodyCardSets(0, 1), '0 of 1 set');
  });

  test('B33a: ConfidenceModel catches bodyWeightOld for future weigh-ins on '
      'backfill', () {
    final engine = ProgressionEngine();
    final sessions = [
      for (var i = 0; i < 4; i++)
        CoachExposure(
          date: DateTime(2026, 10, 1 + i * 3, 18),
          sets: [CoachSet(weightKg: 80, reps: 8)],
        ),
    ];
    final now = DateTime(2026, 10, 15, 18);
    final report = engine.analyze(sessions, now: now, unit: 'kg');
    final confidence = const ConfidenceModel().of(
      report,
      topSets: engine.topSets(sessions),
      now: now,
      bodyWeight: (date: DateTime(2026, 12, 20, 18)),
    );
    expect(
      confidence.reasons.any((r) => r.code == ConfidenceReasonCode.bodyWeightOld),
      isTrue,
    );
  });

  test('B35a & B35c: HabitRepository preserves id on key conflict and '
      'BodySettings rejects non-positive macro targets', () async {
    final repo = HabitRepository();
    final creatine = HabitDefinition.ofPreset(
      HabitPreset.creatine,
      sortOrder: 5,
    );
    await repo.saveDefinitions([creatine]);
    final first = (await repo.getDefinitions()).single;
    await repo.saveLog((day: '2026-12-20', habitId: first.id!, value: 1));

    // Re-saving with id == null and same key must keep the same row id.
    await repo.saveDefinitions([creatine.copyWith(cue: () => 'After lunch')]);
    final second = (await repo.getDefinitions()).single;
    expect(second.id, first.id);
    expect(second.cue, 'After lunch');
    expect((await repo.getLogsSince('2026-12-01')).single.habitId, first.id);

    // Non-positive kcal/protein targets fall back to null instead of NaN.
    expect(
      BodySettings.fromMap({'kcalGoal': 0, 'proteinGoal': 150, 'fatGoal': 60})
          .macroTargets,
      isNull,
    );
    expect(
      BodySettings.fromMap({'kcalGoal': 2000, 'proteinGoal': 0, 'fatGoal': 60})
          .macroTargets,
      isNull,
    );
  });

  test('B36a: BodyShape equality includes bodyFatSource', () {
    final est = BodyShape.resolve(
      sex: BodySex.male,
      heightCm: 178,
      weightKg: 80,
      girths: const {},
    );
    final withMeasuredWaist = BodyShape.resolve(
      sex: BodySex.male,
      heightCm: 178,
      weightKg: 80,
      girths: {BodyGirth.waist: est[BodyGirth.waist]},
    );
    expect(withMeasuredWaist.bodyFatSource, isNot(est.bodyFatSource));
    expect(withMeasuredWaist == est, isFalse);
  });
}
