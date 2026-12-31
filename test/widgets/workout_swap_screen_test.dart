// Plan 13 A1: widget tests for swapping an exercise on WorkoutScreen in EN and
// IT at 360 dp (text scales 1.0 and 1.3), verifying similarity ordering in
// ExercisePickerSheet, exclusions (already in workout, swapped itself,
// archived), search fallback, superset & planned-sets preservation, SnackBar
// Undo, disabled menu item when sets exist, and expectButtonsArePressable.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/workout_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/services/workout_template_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/exercise_picker_sheet.dart';
import 'package:gym_app/widgets/exercise_sets_card.dart';
import 'package:gym_app/widgets/set_input_form.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/tappable.dart';

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}

  @override
  Future<void> chime() async {}

  @override
  void dispose() {}
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late ExerciseProvider exercises;
  late WorkoutProvider workouts;
  late Exercise bench;
  late Exercise pullUps;
  late Exercise squat;
  late Exercise dbPress;
  late Exercise inclineBench;
  late Exercise archivedChest;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_swap_ui');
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

  /// The answer comes after everything asked before it. A fixed time alone
  /// was too short on a CI machine with a slow disk.
  Future<void> databaseAnswers() async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await db.rawQuery('SELECT 1');
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(databaseAnswers);
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> tapInMessage(WidgetTester tester, String label) async {
    final button = find.text(label);
    Offset? before;
    for (var i = 0; i < 100; i++) {
      final shown = button.hitTestable().evaluate().isNotEmpty;
      final at = shown ? tester.getCenter(button) : null;
      if (at != null && at == before) break;
      before = at;
      await tester.runAsync(databaseAnswers);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.tap(button);
  }

  Future<AppLocalizations> open(
    WidgetTester tester, {
    required String language,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final user = UserProvider();
    exercises = ExerciseProvider();
    workouts = WorkoutProvider();
    final progress = ProgressProvider();
    final rest = RestTimerController(alerts: _SilentAlerts());

    await tester.runAsync(() async {
      await user.initialize();
      await user.updateAutoBackupEnabled(false);
      await exercises.initialize();

      bench = exercises.exercises.firstWhere((e) => e.name == 'Bench Press');
      pullUps = exercises.exercises.firstWhere((e) => e.name == 'Pull-ups');
      squat = exercises.exercises.firstWhere((e) => e.name == 'Squat');
      dbPress =
          exercises.exercises.firstWhere((e) => e.name == 'Dumbbell Press');
      inclineBench = exercises.exercises
          .firstWhere((e) => e.name == 'Incline Bench Press');

      // Favourite Push-ups so it beats equal-similarity non-favourite chest
      // presses in the similarity picker.
      final pushUps =
          exercises.exercises.firstWhere((e) => e.name == 'Push-ups');
      await exercises.setFavorite(pushUps.id!, true);

      // Add an archived chest exercise to verify archived lifts are excluded.
      final created = await exercises.addExercise(
        Exercise(
          name: 'Archived Chest Press',
          categoryId: bench.categoryId,
          muscleGroups: ['Chest', 'Triceps'],
        ),
      );
      final pastId = await db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 1, 18).toIso8601String(),
        'isCompleted': 1,
      });
      await db.insert('exercise_sets', {
        'workoutSessionId': pastId,
        'exerciseId': created.id,
        'setNumber': 1,
        'weight': 50,
        'reps': 8,
        'timestamp': DateTime(2026, 12, 1, 18, 5).toIso8601String(),
      });
      await exercises.deleteOrArchive(created.id!);
      archivedChest = exercises.getExerciseById(created.id!)!;

      final templateId = await WorkoutTemplateRepository().insertTemplate(
        WorkoutTemplate(
          name: 'Push / Pull',
          exerciseIds: [bench.id!, pullUps.id!, squat.id!],
          exerciseGroupIds: [bench.id!, bench.id!, null],
          setCounts: [4, 3, 5],
          createdDate: DateTime(2026, 12, 1),
        ),
      );

      await Future.wait([
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
      await workouts.startWorkoutFromTemplate(templateId);
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProxyProvider3<
            UserProvider,
            WorkoutProvider,
            ExerciseProvider,
            CoachProvider
          >(
            create: (_) => CoachProvider(),
            update: (_, user, workouts, exercises, coach) => coach!
              ..update(
                unit: user.weightUnit,
                defaultBarWeightKg: user.defaultBarWeightKg,
                historyVersion: workouts.historyVersion,
                weighInVersion: user.weighInVersion,
                activeWorkoutId: workouts.activeWorkout?.id,
                activeSets: workouts.currentSets,
                exercises: exercises.exercises,
              ),
          ),
          ChangeNotifierProvider.value(value: rest),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            AppLocale.update(Localizations.localeOf(context));
            return child!;
          },
          home: const WorkoutScreen(),
        ),
      ),
    );
    await settle(tester);
    return lookupAppLocalizations(Locale(language));
  }

  for (final language in ['en', 'it']) {
    for (final textScale in [1.0, 1.3]) {
      testWidgets(
        '$language at 360dp (scale $textScale): swap in superset, search '
        'fallback, Undo, and disabled state once sets exist',
        (tester) async {
          final l10n = await open(
            tester,
            language: language,
            textScale: textScale,
          );
          expectButtonsArePressable(tester, reason: '$language initial');

          // Open Bench Press's exercise menu (first card, 0 sets).
          await tester.tap(find.byTooltip(l10n.setsExerciseOptions).first);
          await settle(tester);
          expect(find.text(l10n.setsSwapFor), findsOneWidget);
          expect(find.text(l10n.setsSwapHasSets), findsNothing);
          expectButtonsArePressable(tester, reason: '$language menu open');

          // Tap "Swap for…" -> opens ExercisePickerSheet ranked by similarity.
          await tester.tap(find.text(l10n.setsSwapFor));
          await settle(tester);

          expect(find.byType(ExercisePickerSheet), findsOneWidget);
          expect(find.text(l10n.workoutSwapTitle(bench.name)), findsOneWidget);
          expect(find.text(l10n.pickerSimilarFirst), findsOneWidget);
          expectButtonsArePressable(tester, reason: '$language picker open');

          // Collect visible tile titles in picker order.
          List<String> pickerTitles() => [
            for (final tile in tester.widgetList<ListTile>(
              find.descendant(
                of: find.byType(ExercisePickerSheet),
                matching: find.byType(ListTile),
              ),
            ))
              ((tile.title! as Text).data)!,
          ];

          final initialTitles = pickerTitles();
          // Favourite chest press comes first, followed by equal-similarity
          // chest presses alphabetically; exercises already in the workout,
          // the swapped exercise itself, and archived exercises are absent.
          expect(initialTitles.first, 'Push-ups');
          expect(
            initialTitles.take(3).toList(),
            ['Push-ups', dbPress.name, inclineBench.name],
          );
          expect(initialTitles, isNot(contains(bench.name)));
          expect(initialTitles, isNot(contains(pullUps.name)));
          expect(initialTitles, isNot(contains(squat.name)));
          expect(initialTitles, isNot(contains(archivedChest.name)));

          // Typing a search query falls back to standard search order.
          await tester.enterText(
            find.descendant(
              of: find.byType(ExercisePickerSheet),
              matching: find.byType(TextField),
            ),
            'calf',
          );
          await settle(tester);
          expect(find.text(l10n.pickerSimilarFirst), findsNothing);
          expect(pickerTitles(), ['Calf Raises']);

          // Clearing search returns to similarity ranking.
          await tester.enterText(
            find.descendant(
              of: find.byType(ExercisePickerSheet),
              matching: find.byType(TextField),
            ),
            '',
          );
          await settle(tester);
          expect(find.text(l10n.pickerSimilarFirst), findsOneWidget);
          expect(pickerTitles().first, 'Push-ups');

          // Pick Dumbbell Press to replace Bench Press.
          await tester.tap(
            find.descendant(
              of: find.byType(ExercisePickerSheet),
              matching: find.text(dbPress.name),
            ),
          );
          await settle(tester);

          // Bench Press is gone; Dumbbell Press took its exact place inside
          // the superset, kept the planned sets (0 of 4), and is selected.
          expect(find.byType(ExercisePickerSheet), findsNothing);
          expect(workouts.getCurrentWorkoutExercises(), [
            dbPress.id!,
            pullUps.id!,
            squat.id!,
          ]);
          expect(workouts.groupMembersFor(dbPress.id!), [
            dbPress.id!,
            pullUps.id!,
          ]);
          expect(workouts.plannedSetsFor(dbPress.id!), 4);
          expect(
            tester.widget<SetInputForm>(find.byType(SetInputForm)).exercise.id,
            dbPress.id,
          );
          expect(
            find.descendant(
              of: find.byType(ExerciseSetsCard).first,
              matching: find.text(dbPress.name),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byType(ExerciseSetsCard).first,
              matching: find.text(l10n.setsPlannedProgress(0, 4)),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byType(ExerciseSetsCard).first,
              matching: find.text(l10n.setsSupersetPosition(1, 2)),
            ),
            findsOneWidget,
          );

          // SnackBar offers Undo.
          expect(
            find.text(l10n.workoutSwapped(bench.name, dbPress.name)),
            findsOneWidget,
          );
          await tapInMessage(tester, l10n.backupsUndo);
          await settle(tester);

          // Undo restored Bench Press as the superset anchor with 0 of 4 sets.
          expect(workouts.getCurrentWorkoutExercises(), [
            bench.id!,
            pullUps.id!,
            squat.id!,
          ]);
          expect(workouts.groupMembersFor(bench.id!), [
            bench.id!,
            pullUps.id!,
          ]);
          final groupsAfterUndo = await tester.runAsync(
            () => WorkoutRepository()
                .getWorkoutExerciseGroups(workouts.activeWorkout!.id!),
          );
          expect(
            groupsAfterUndo!.map((g) => (g.exerciseId, g.groupId, g.groupOrder)),
            [(bench.id!, bench.id!, 0), (pullUps.id!, bench.id!, 1)],
          );

          // Once a set is logged, "Swap for…" stays visible but disabled with
          // an explanation subtitle.
          await tester.runAsync(
            () => workouts.addSet(exerciseId: bench.id!, weight: 60, reps: 8),
          );
          await settle(tester);

          await tester.tap(find.byTooltip(l10n.setsExerciseOptions).first);
          await settle(tester);
          expect(find.text(l10n.setsSwapFor), findsOneWidget);
          expect(find.text(l10n.setsSwapHasSets), findsOneWidget);

          final swapButton = tester.widget<MenuItemButton>(
            find.ancestor(
              of: find.text(l10n.setsSwapFor),
              matching: find.byType(MenuItemButton),
            ),
          );
          expect(swapButton.onPressed, isNull);
          expectButtonsArePressable(
            tester,
            reason: '$language disabled swap menu',
          );
          await tester.pumpAndSettle();
        },
      );
    }
  }
}
