// Wave 1 audit regression tests (B4, B5, B6, B8):
// - HabitEditor keeps non-water fractional targets when waterUnit is ml (B4)
// - WorkoutScreen post-set SnackBar rest actions survive navigation without
//   throwing on disposed ValueNotifier or deactivated BuildContext (B5)
// - Deleting a zero-set exercise from ExercisesScreen reloads WorkoutProvider
//   templates and active workout (B6)
// - TalkBack SemanticsAction.tap is exposed on controls wrapped in
//   Semantics(excludeSemantics: true) (B8)

import 'dart:async';
import 'dart:io';
import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/body_settings.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/habit_definition.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/body/habit_editor.dart';
import 'package:gym_app/screens/exercises_screen.dart';
import 'package:gym_app/screens/workout_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/body/body_scene.dart';
import 'package:gym_app/widgets/body/girth_callouts.dart';
import 'package:gym_app/widgets/body/stage_tile.dart';
import 'package:gym_app/widgets/coach/coach_suggestion_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}
  @override
  Future<void> chime() async {}
  @override
  void dispose() {}
}

class _NoopScheduler implements RestTimerScheduler {
  @override
  Future<void> schedule(DateTime at) async {}
  @override
  Future<void> cancel() async {}
  @override
  Future<void> ensurePermissions() async {}
  @override
  Future<void> showOngoing({
    required bool running,
    required DateTime? endTime,
    required Duration remaining,
  }) async {}
  @override
  Future<void> hideOngoing() async {}
  @override
  Future<RestAlertProblem?> alertProblem() async => null;
  @override
  Future<void> solveAlertProblem(RestAlertProblem problem) async {}
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final en = lookupAppLocalizations(const Locale('en'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_wave1_audit');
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

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      // With time passing: the coach pauses between lifts.
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('B4: HabitEditor keeps Sleep 7.5 h when water unit is ml',
      (tester) async {
    final user = UserProvider();
    final body = BodyProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await user.updateBody((b) => b.copyWith(waterUnit: WaterUnit.ml));
      await body.ensureLoaded();
    });

    final sleep = HabitDefinition.ofCore(Habit.sleep).copyWith(target: 7.5);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: body),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => editHabit(context, sleep),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('7.5'), findsOneWidget);
  });

  testWidgets('B5: post-set SnackBar actions do not throw after leaving '
      'WorkoutScreen', (tester) async {
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final workouts = WorkoutProvider();
    final progress = ProgressProvider();
    final rest = RestTimerController(
      alerts: _SilentAlerts(),
      scheduler: _NoopScheduler(),
    );
    addTearDown(rest.dispose);

    await tester.runAsync(() async {
      await user.initialize();
      await exercises.initialize();
      await workouts.initialize();
      await progress.initialize();
      final a = exercises.activeExercises[0].id!;
      final b = exercises.activeExercises[1].id!;
      await workouts.startWorkout();
      workouts.addExerciseToWorkout(a);
      workouts.addExerciseToWorkout(b);
      await workouts.groupExercises([a, b]);
    });

    final coach = CoachProvider();
    addTearDown(coach.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProvider.value(value: rest),
          ChangeNotifierProvider.value(value: coach),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const WorkoutScreen(),
                  ),
                ),
                child: const Text('Go'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();

    // Log set on first exercise in superset -> SnackBar offers the next one.
    final addButton = find.widgetWithText(FilledButton, en.setAdd);
    await tester.ensureVisible(addButton);
    await tester.enterText(
      find.ancestor(
        of: find.text(en.setWeight),
        matching: find.byType(TextField),
      ),
      '60',
    );
    await tester.enterText(
      find.ancestor(
        of: find.text(en.setReps),
        matching: find.byType(TextField),
      ),
      '8',
    );
    await tester.ensureVisible(addButton);
    await tester.tap(addButton);
    final second = exercises.activeExercises[1];
    final next = find.descendant(
      of: find.byType(SnackBar),
      matching: find.text(en.setNextExercise(second.name)),
    );
    await settle(tester, () => next.evaluate().isNotEmpty);

    // Pop WorkoutScreen while the SnackBar stays up, then tap it.
    Navigator.of(tester.element(find.byType(WorkoutScreen))).pop();
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(workouts.selectedExerciseId, second.id);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  });

  // Plan 13, A7: it did nothing.
  for (final covered in [false, true]) {
    testWidgets('the rest in the message starts from '
        '${covered ? 'a page above the workout' : 'another tab'}, and says so', (
      tester,
    ) async {
      final user = UserProvider();
      final exercises = ExerciseProvider();
      final workouts = WorkoutProvider();
      final rest = RestTimerController(
        alerts: _SilentAlerts(),
        scheduler: _NoopScheduler(),
      );
      addTearDown(rest.dispose);
      final coach = CoachProvider();
      addTearDown(coach.dispose);
      await tester.runAsync(() async {
        await user.initialize();
        await exercises.initialize();
        await workouts.initialize();
        await workouts.startWorkout();
        await workouts.addExerciseToWorkout(exercises.activeExercises[0].id!);
      });
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: user),
            ChangeNotifierProvider.value(value: exercises),
            ChangeNotifierProvider.value(value: workouts),
            ChangeNotifierProvider.value(value: rest),
            ChangeNotifierProvider.value(value: coach),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const WorkoutScreen(),
                    ),
                  ),
                  child: const Text('Go'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '60');
      await tester.enterText(fields.at(1), '8');
      final add = find.widgetWithText(FilledButton, en.setAdd);
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      final start = find.text(en.setStartRest);
      await settle(tester, () => start.evaluate().isNotEmpty);

      final navigator = Navigator.of(
        tester.element(find.byType(WorkoutScreen)),
      );
      if (covered) {
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(builder: (_) => const Scaffold()),
          ),
        );
      } else {
        navigator.pop();
      }
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(rest.isRunning, isTrue);
      expect(rest.totalDuration, rest.lastUsedDuration);
      expect(find.text(en.setRestStarted('01:30')), findsOneWidget);
      rest.stop();
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    });
  }

  testWidgets('B6: deleting a zero-set exercise reloads templates and active '
      'workout', (tester) async {
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final workouts = WorkoutProvider();
    late int customId;

    await tester.runAsync(() async {
      await user.initialize();
      await db.delete('exercises');
      final catId = (await db.query('exercise_categories')).first['id'] as int;
      customId = await ExerciseRepository().insertExercise(
        Exercise(name: 'Temp Lift', categoryId: catId),
      );
      await exercises.initialize();
      await workouts.initialize();
      await workouts.createTemplate(name: 'Day A', exerciseIds: [customId]);
      await workouts.startWorkout();
      workouts.addExerciseToWorkout(customId);
      await user.updateLastProgressExercise(customId);
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: workouts),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ExercisesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(en.exercisesOptions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.commonDelete));
    await settle(
      tester,
      () => find.byType(AlertDialog).evaluate().isNotEmpty,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(en.commonDelete),
      ),
    );
    await settle(
      tester,
      () =>
          workouts.getCurrentWorkoutExercises().isEmpty &&
          workouts.templates.single.exerciseIds.isEmpty &&
          user.lastProgressExerciseId == null,
    );

    expect(workouts.getCurrentWorkoutExercises(), isEmpty);
    expect(workouts.templates.single.exerciseIds, isEmpty);
    expect(user.lastProgressExerciseId, isNull);
  });

  testWidgets('B8: StageTile, GirthCallouts and CoachRatingRow expose '
      'SemanticsAction.tap for TalkBack', (tester) async {
    final handle = tester.ensureSemantics();
    try {

    final user = UserProvider();
    final coach = CoachProvider();
    addTearDown(coach.dispose);
    late Exercise bench;
    late int activeWorkoutId;

    await tester.runAsync(() async {
      await user.initialize();
      final row = (await db.query('exercises')).first;
      bench = Exercise.fromMap(row);
      for (var i = 0; i < 4; i++) {
        final date = DateTime(2026, 12, 1 + i * 3, 18);
        final wid = await db.insert('workout_sessions', {
          'date': date.toIso8601String(),
          'isCompleted': 1,
        });
        await db.insert('exercise_sets', {
          'workoutSessionId': wid,
          'exerciseId': bench.id,
          'setNumber': 1,
          'weight': 80.0,
          'reps': 8,
          'timestamp': date.toIso8601String(),
        });
      }
      activeWorkoutId = await db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 20, 18).toIso8601String(),
        'isCompleted': 0,
      });
      coach.update(
        enabled: true,
        goal: user.coachGoal,
        unit: user.weightUnit,
        defaultBarWeightKg: user.defaultBarWeightKg,
        historyVersion: 1,
        weighInVersion: 0,
        bodyWeightKg: 80,
      );
    });

    var tileTapped = false;
    var calloutTapped = false;
    final tapes = ValueNotifier<TapeEnds>({
      for (final (i, g) in BodyGirth.values.indexed)
        g: (Offset(120, 20.0 + i * 25), Offset(220, 20.0 + i * 25)),
    });
    addTearDown(tapes.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: coach),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  width: 110,
                  child: StageTile(
                    icon: const Icon(Icons.water_drop),
                    amount: '4',
                    unit: 'gl',
                    caption: 'Water',
                    isDone: false,
                    semanticLabel: 'Water',
                    semanticValue: '4 of 8',
                    onTap: () => tileTapped = true,
                    actions: const [],
                  ),
                ),
                SizedBox(
                  width: 340,
                  height: 220,
                  child: GirthCallouts(
                    tapes: tapes,
                    shape: BodyShape.resolve(
                      sex: BodySex.male,
                      heightCm: 178,
                      weightKg: 80,
                      girths: const {},
                    ),
                    lengthUnit: 'cm',
                    onEdit: (_) => calloutTapped = true,
                  ),
                ),
                CoachRatingRow(
                  exercise: bench,
                  workoutId: activeWorkoutId,
                  workingSetsLogged: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await settle(
      tester,
      () => find.text(en.coachRateRight).evaluate().isNotEmpty,
    );

    final tileFinder = find.semantics.byLabel('Water');
    expect(
      tileFinder.evaluate().single.getSemanticsData().hasAction(
        SemanticsAction.tap,
      ),
      isTrue,
    );
    tester.semantics.tap(tileFinder);
    expect(tileTapped, isTrue);

    final waistFinder = find.semantics.byLabel(RegExp('^Waist,'));
    expect(
      waistFinder.evaluate().single.getSemanticsData().hasAction(
        SemanticsAction.tap,
      ),
      isTrue,
    );
    tester.semantics.tap(waistFinder);
    expect(calloutTapped, isTrue);

    final rateFinder = find.semantics.byLabel(
      RegExp(RegExp.escape(en.coachRateRightInline)),
    );
    expect(
      rateFinder.evaluate().single.getSemanticsData().hasAction(
        SemanticsAction.tap,
      ),
      isTrue,
    );
    tester.semantics.tap(rateFinder);
    await settle(
      tester,
      () => coach.ratingFor(activeWorkoutId, bench.id!) != null,
    );
    expect(coach.ratingFor(activeWorkoutId, bench.id!), isNotNull);
    await tester.pump(const Duration(seconds: 10));
    } finally {
      handle.dispose();
    }
  });
}
