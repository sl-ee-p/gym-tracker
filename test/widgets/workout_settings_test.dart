// Plan 14, M1: the page that sets the workout screen, and that each setting
// does what it says. What the screen is with the defaults is held by the
// other workout tests.

import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/feature_settings.dart';
import 'package:gym_app/models/user_profile.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/customize_workout_screen.dart';
import 'package:gym_app/screens/workout_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/last_session_line.dart';
import 'package:gym_app/widgets/rest_timer_widget.dart';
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

class _Workouts extends WorkoutProvider {
  int asked = 0;

  @override
  Future<({double? weight, int? reps})> mostLoggedOf(
    int exerciseId, {
    int? except,
  }) async {
    asked++;
    return (weight: 50.0, reps: 10);
  }
}

typedef _Logged = ({double? kg, int? reps, String? notes, bool warmup});

ExerciseSet _set(double? weight, int? reps, {int number = 1}) => ExerciseSet(
  id: number,
  workoutSessionId: 1,
  exerciseId: 1,
  setNumber: number,
  weight: weight,
  reps: reps,
  timestamp: DateTime(2026),
);

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final it = lookupAppLocalizations(const Locale('it'));
  late UserProvider user;
  late _Workouts workouts;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    user = UserProvider();
    workouts = _Workouts();
  });
  tearDown(AppLocale.reset);

  Future<void> show(
    WidgetTester tester,
    Widget home, {
    String language = 'en',
    String unit = 'kg',
    FeatureSettings settings = const FeatureSettings(),
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    user.setProfileForTesting(
      UserProfile(name: 'Sam', createdDate: DateTime(2026), weightUnit: unit),
      settings: settings,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider<WorkoutProvider>.value(value: workouts),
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
          home: home,
        ),
      ),
    );
    await tester.pump();
  }

  group('the page', () {
    Future<void> scrollTo(WidgetTester tester, Finder finder) async {
      await tester.scrollUntilVisible(finder, 200);
      await tester.pumpAndSettle();
    }

    Future<void> choose(WidgetTester tester, String title, String to) async {
      await scrollTo(tester, find.text(title));
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(RadioListTile<int>, to));
      await tester.pumpAndSettle();
    }

    testWidgets('a choice applies, and shows under its name', (tester) async {
      final handle = tester.ensureSemantics();
      await show(tester, const CustomizeWorkoutScreen(), language: 'it');
      expect(find.byTooltip(it.commonReset), findsNothing);
      expectButtonsArePressable(tester);

      await choose(tester, it.settingWeightStep, '1,25 kg');
      expect(user.settings(WorkoutSettings.weightStepKg), 1.25);
      expect(find.text('1,25 kg'), findsOneWidget);
      // Back to none, which is a choice too.
      await choose(tester, it.settingWeightStep, it.settingAutomatic);
      expect(user.settings(WorkoutSettings.weightStepKg), isNull);

      await choose(tester, it.settingRepsStep, '2 rip.');
      // Reset has come in beside the title, which is still whole.
      expect(find.byTooltip(it.commonReset), findsOneWidget);
      final title = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text(it.customiseWorkoutTitle),
        ),
      );
      expect(title.didExceedMaxLines, isFalse);
      expect(
        title.size.width,
        greaterThanOrEqualTo(title.getMaxIntrinsicWidth(double.infinity) - .5),
      );
      expect(user.settings(WorkoutSettings.repsStep), 2);
      await choose(tester, it.settingLastTime, it.settingLastTimeLine);
      expect(user.settings(WorkoutSettings.lastTime), LastTimeView.line);
      await choose(tester, it.settingCopyLast, it.settingCopyBoth);
      expect(user.settings(WorkoutSettings.copyLast), CopyLast.weightAndReps);
      await choose(tester, it.setNoteChip, it.settingNoteOpen);
      expect(user.settings(WorkoutSettings.note), NoteField.open);
      handle.dispose();
    });

    testWidgets('Cancel changes nothing', (tester) async {
      await show(tester, const CustomizeWorkoutScreen());
      await tester.tap(find.text(en.settingStepButtons));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.commonCancel));
      await tester.pumpAndSettle();
      expect(user.settings.isDefault(WorkoutSettings.all), isTrue);
    });

    testWidgets('the steps show only while their buttons do', (tester) async {
      await show(tester, const CustomizeWorkoutScreen());
      for (final (buttons, weight, reps) in [
        (en.settingStepWeight, true, false),
        (en.settingStepReps, false, true),
        (en.commonOff, false, false),
        (en.settingStepBoth, true, true),
      ]) {
        await choose(tester, en.settingStepButtons, buttons);
        expect(
          find.text(en.settingWeightStep),
          weight ? findsOneWidget : findsNothing,
          reason: buttons,
        );
        expect(
          find.text(en.settingRepsStep),
          reps ? findsOneWidget : findsNothing,
          reason: buttons,
        );
      }
    });

    testWidgets('the coach’s parts show only while they do something', (
      tester,
    ) async {
      await show(tester, const CustomizeWorkoutScreen());
      final parts = find.text(en.settingCoachPlates);
      final question = find.text(en.settingCoachRating);
      await scrollTo(tester, find.text(en.customiseWorkoutCoachBody));
      // The row is a row for a screen reader, not the whole card.
      expect(
        tester.getSemantics(find.text(en.settingCoachRow)).rect.height,
        lessThan(100),
      );
      // Not read as part of the card's first row.
      expect(
        tester
            .getSemantics(find.text(en.customiseWorkoutCoachBody))
            .getSemanticsData()
            .label,
        en.customiseWorkoutCoachBody,
      );
      expect(parts, findsOneWidget);
      expect(question, findsOneWidget);
      for (final (row, hasParts, hasQuestion) in [
        (en.settingCoachRowTarget, false, true),
        (en.commonOff, false, false),
        (en.settingCoachRowAll, true, true),
      ]) {
        await tester.ensureVisible(find.text(en.settingCoachRow));
        await tester.pumpAndSettle();
        await tester.tap(find.text(en.settingCoachRow));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(RadioListTile<int>, row));
        await tester.pumpAndSettle();
        expect(parts, hasParts ? findsOneWidget : findsNothing, reason: row);
        expect(
          question,
          hasQuestion ? findsOneWidget : findsNothing,
          reason: row,
        );
      }

      user.setProfileForTesting(
        UserProfile(
          name: 'Sam',
          createdDate: DateTime(2026),
          coachEnabled: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(en.settingCoachRow), findsNothing);
      expect(question, findsNothing);
      expect(find.text(en.customiseWorkoutCoachBody), findsOneWidget);
    });

    testWidgets('pounds have steps of their own', (tester) async {
      await show(tester, const CustomizeWorkoutScreen(), unit: 'lbs');
      await choose(tester, en.settingWeightStep, '10 lbs');
      expect(user.settings(WorkoutSettings.weightStepLbs), 10);
      expect(user.settings(WorkoutSettings.weightStepKg), isNull);
    });

    testWidgets('every switch turns its own setting, and Reset all of them', (
      tester,
    ) async {
      await show(tester, const CustomizeWorkoutScreen());
      for (final (title, setting) in [
        (en.settingWarmupButton, WorkoutSettings.warmupButton),
        (en.settingContinues, WorkoutSettings.continuesSet),
        (en.settingPlateCalculator, WorkoutSettings.plateCalculator),
        (en.settingOddSet, WorkoutSettings.oddSetQuestion),
        (en.settingCoachPlates, WorkoutSettings.coachPlates),
        (en.settingCoachReason, WorkoutSettings.coachReason),
        (en.settingCoachWarmup, WorkoutSettings.coachWarmup),
        (en.settingCoachRest, WorkoutSettings.coachRest),
        (en.settingCoachRating, WorkoutSettings.coachRating),
        (en.settingDeloadOffer, WorkoutSettings.deloadOffer),
        (en.settingCounts, WorkoutSettings.counts),
        (en.settingMuscles, WorkoutSettings.muscles),
        (en.settingRestButton, WorkoutSettings.restButton),
        (en.settingSupersetButton, WorkoutSettings.supersetButton),
      ]) {
        await scrollTo(tester, find.text(title));
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
        expect(user.settings(setting), isFalse, reason: title);
      }
      await tester.tap(find.byTooltip(en.commonReset));
      await tester.pumpAndSettle();
      expect(user.settings.isDefault(WorkoutSettings.all), isTrue);
      expect(find.byTooltip(en.commonReset), findsNothing);
    });
  });

  group('the set form', () {
    final bench = Exercise(
      id: 1,
      name: 'Bench Press',
      categoryId: 1,
      usesPlateCalculator: true,
    );
    late List<_Logged> logged;
    setUp(() => logged = []);

    Future<void> form(
      WidgetTester tester,
      FeatureSettings settings, {
      Exercise? lift,
      ExerciseSet? last,
      String unit = 'kg',
    }) => show(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: SetInputForm(
            exercise: lift ?? bench,
            lastSet: last ?? _set(80, 8),
            // What the coach learned for the lift.
            weightStep: (_, _) => 7.5,
            onSetAdded: (kg, reps, _, notes, warmup, _, _, _) =>
                logged.add((kg: kg, reps: reps, notes: notes, warmup: warmup)),
          ),
        ),
      ),
      settings: settings,
      unit: unit,
    );

    FeatureSettings only<T>(Setting<T> setting, T value) =>
        const FeatureSettings().withValue(setting, value);

    String text(WidgetTester tester, int field) => tester
        .widget<TextFormField>(find.byType(TextFormField).at(field))
        .controller!
        .text;

    testWidgets('the step buttons: one alone stays under its field', (
      tester,
    ) async {
      await form(tester, const FeatureSettings());
      expect(find.text('±7.5 kg'), findsOneWidget);
      expect(find.text('±1 rep'), findsOneWidget);

      await form(tester, only(WorkoutSettings.stepButtons, StepButtons.weight));
      expect(find.text('±7.5 kg'), findsOneWidget);
      expect(find.text('±1 rep'), findsNothing);
      expect(
        tester.getCenter(find.text('±7.5 kg')).dx,
        closeTo(tester.getCenter(find.byType(TextFormField).at(0)).dx, 1),
      );

      await form(tester, only(WorkoutSettings.stepButtons, StepButtons.reps));
      expect(find.text('±7.5 kg'), findsNothing);
      expect(
        tester.getCenter(find.text('±1 rep')).dx,
        closeTo(tester.getCenter(find.byType(TextFormField).at(1)).dx, 1),
      );

      await form(tester, only(WorkoutSettings.stepButtons, StepButtons.off));
      expect(find.byIcon(Icons.remove), findsNothing);
    });

    testWidgets('a step of one’s own wins over the learned one', (
      tester,
    ) async {
      await form(
        tester,
        only(
          WorkoutSettings.weightStepKg,
          1.25,
        ).withValue(WorkoutSettings.repsStep, 5),
      );
      await tester.tap(find.byTooltip(en.setStepMore('Weight', '1.25 kg')));
      await tester.tap(find.byTooltip(en.setStepLess('Reps', '5 reps')));
      await tester.pump();
      expect(text(tester, 0), '81.25');
      expect(text(tester, 1), '3');
      // Five fewer isn't a set any more.
      expect(
        tester
            .widget<IconButton>(
              find.ancestor(
                of: find.byTooltip(en.setStepLess('Reps', '5 reps')),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed,
        isNull,
      );
      // The step in kilograms says nothing about pounds.
      await form(tester, only(WorkoutSettings.weightStepKg, 1.25), unit: 'lbs');
      expect(find.text('±7.5 lbs'), findsOneWidget);
    });

    testWidgets('“Same as last”: weight, both, nothing', (tester) async {
      await form(tester, const FeatureSettings());
      await tester.tap(find.text('Same as last: 80 kg'));
      await tester.pump();
      expect((text(tester, 0), text(tester, 1)), ('80', ''));

      await form(
        tester,
        only(WorkoutSettings.copyLast, CopyLast.weightAndReps),
      );
      await tester.tap(find.text('Same as last: 80 kg × 8'));
      await tester.pump();
      expect((text(tester, 0), text(tester, 1)), ('80', '8'));

      // With no weight to copy, the reps are worth a button.
      await form(
        tester,
        only(WorkoutSettings.copyLast, CopyLast.weightAndReps),
        lift: Exercise(
          id: 2,
          name: 'Crunch',
          categoryId: 1,
          isWeightBased: false,
        ),
        last: _set(null, 20),
      );
      expect(find.text('Same as last: 20 reps'), findsOneWidget);

      await form(tester, only(WorkoutSettings.copyLast, CopyLast.off));
      expect(find.textContaining('Same as last'), findsNothing);
    });

    Future<void> log(WidgetTester tester) async {
      await tester.enterText(find.byType(TextFormField).at(0), '60');
      await tester.enterText(find.byType(TextFormField).at(1), '8');
      await tester.tap(find.widgetWithText(FilledButton, en.setAdd));
      await tester.pumpAndSettle();
    }

    testWidgets('the note: always open, or not at all', (tester) async {
      await form(tester, only(WorkoutSettings.note, NoteField.open));
      final note = find.widgetWithText(TextFormField, en.setNotesOptional);
      expect(find.text(en.setNoteChip), findsNothing);
      await tester.enterText(note, 'slow');
      await log(tester);
      expect(logged.single.notes, 'slow');
      // Still there for the next set, empty.
      expect(note, findsOneWidget);
      expect(text(tester, 2), '');

      // Typed, then turned off: a note nobody sees isn't saved.
      await tester.enterText(note, 'unseen');
      await user.changeSetting(WorkoutSettings.note, NoteField.off);
      await tester.pumpAndSettle();
      expect(note, findsNothing);
      expect(find.text(en.setNoteChip), findsNothing);
      await log(tester);
      expect(logged.last.notes, isNull);
    });

    testWidgets('without its button a set is no warm-up', (tester) async {
      await form(tester, const FeatureSettings());
      await tester.tap(find.text(en.setWarmup));
      await tester.pump();
      await user.changeSetting(WorkoutSettings.warmupButton, false);
      await tester.pumpAndSettle();
      expect(find.text(en.setWarmup), findsNothing);
      await log(tester);
      expect(logged.single.warmup, isFalse);
    });

    testWidgets('the plate calculator’s button', (tester) async {
      await form(tester, const FeatureSettings());
      expect(find.byTooltip(en.plateCalculatorTitle), findsOneWidget);
      await form(tester, only(WorkoutSettings.plateCalculator, false));
      expect(find.byTooltip(en.plateCalculatorTitle), findsNothing);
    });

    testWidgets('“Is that right?”', (tester) async {
      Future<void> logMuch() async {
        await tester.enterText(find.byType(TextFormField).at(0), '600');
        await tester.enterText(find.byType(TextFormField).at(1), '8');
        await tester.tap(find.widgetWithText(FilledButton, en.setAdd));
        await tester.pumpAndSettle();
      }

      await form(tester, only(WorkoutSettings.oddSetQuestion, false));
      await logMuch();
      expect(logged.single.kg, 600);
      expect(workouts.asked, 0);

      await form(tester, const FeatureSettings());
      await logMuch();
      expect(find.text(en.oddSetTitle), findsOneWidget);
      expect(logged, hasLength(1));
    });

    testWidgets('last time: every set, one line, nothing', (tester) async {
      final now = DateTime.now();
      Future<void> line(LastTimeView view, {int next = 2}) => show(
        tester,
        Scaffold(
          body: LastSessionLine(
            exercise: bench,
            sessions: [
              (
                date: DateTime(now.year, now.month, now.day - 3, 18),
                sets: [_set(60, 8), _set(57.5, 7, number: 2)],
              ),
            ],
            nextSet: next,
            onUse: (_) {},
          ),
        ),
        settings: only(WorkoutSettings.lastTime, view),
      );
      await line(LastTimeView.sets);
      expect(find.byType(ActionChip), findsNWidgets(2));

      // The one that matches the next set; after them all, the last.
      for (final next in [2, 5]) {
        await line(LastTimeView.line, next: next);
        expect(find.byType(ActionChip), findsNothing);
        expect(find.text(en.lastSessionAgo(3)), findsOneWidget);
        expect(find.text('57.5 kg × 7'), findsOneWidget);
        expect(find.text('60 kg × 8'), findsNothing);
      }
      // All of them are still a tap away.
      await tester.tap(find.text(en.lastSessionAgo(3)));
      await tester.pumpAndSettle();
      expect(find.text('60 kg × 8'), findsOneWidget);

      await line(LastTimeView.off);
      expect(find.text(en.lastSessionAgo(3)), findsNothing);
    });
  });

  group('the screen', () {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    late Directory tempDir;
    late Database db;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('gym_app_workout_settings');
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

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    testWidgets('what is taken off it is in its menu, and comes back', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final exercises = ExerciseProvider();
      final running = WorkoutProvider();
      late Exercise lift;
      await tester.runAsync(() async {
        await user.initialize();
        await Future.wait([exercises.initialize(), running.initialize()]);
        lift = exercises.exercises.firstWhere(
          (e) => e.isWeightBased && e.isRepsBased && e.muscleGroups.length == 1,
        );
        await running.startWorkout();
        await running.addExerciseToWorkout(lift.id!);
      });
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: user),
            ChangeNotifierProvider.value(value: exercises),
            ChangeNotifierProvider.value(value: running),
            ChangeNotifierProvider(create: (_) => ProgressProvider()),
            ChangeNotifierProvider(
              create: (_) => CoachProvider()
                ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: false),
            ),
            ChangeNotifierProvider(
              create: (_) => RestTimerController(alerts: _SilentAlerts()),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const WorkoutScreen(),
          ),
        ),
      );
      await settle(tester);

      final counts = find.text(en.workoutExerciseCount(1));
      final muscles = find.text(lift.muscleGroups.single);
      final superset = find.byTooltip(en.workoutAddSupersetTooltip);
      final rest = find.byType(FloatingActionButton);
      for (final each in [counts, muscles, superset, rest]) {
        expect(each, findsOneWidget);
      }

      Future<void> openMenu() async {
        await tester.tap(find.byTooltip(en.workoutOptions));
        await tester.pumpAndSettle();
      }

      await openMenu();
      expect(
        find.widgetWithText(MenuItemButton, en.restTimerTitle),
        findsNothing,
      );
      expect(
        find.widgetWithText(MenuItemButton, en.workoutAddSuperset),
        findsNothing,
      );
      await tester.tap(find.text(en.customiseWorkoutMenu));
      await tester.pumpAndSettle();
      expect(find.byType(CustomizeWorkoutScreen), findsOneWidget);

      await tester.runAsync(() async {
        for (final setting in [
          WorkoutSettings.counts,
          WorkoutSettings.muscles,
          WorkoutSettings.supersetButton,
          WorkoutSettings.restButton,
        ]) {
          await user.changeSetting(setting, false);
        }
      });
      await tester.pageBack();
      await settle(tester);
      for (final each in [counts, muscles, superset, rest]) {
        expect(each, findsNothing);
      }

      await openMenu();
      expect(
        find.widgetWithText(MenuItemButton, en.workoutAddSuperset),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(MenuItemButton, en.restTimerTitle));
      await tester.pumpAndSettle();
      expect(find.byType(RestTimerWidget), findsOneWidget);

      await tester.runAsync(() => user.resetSettings(WorkoutSettings.all));
      await settle(tester);
      for (final each in [counts, muscles, superset]) {
        expect(each, findsOneWidget);
      }

      // Plan 15, from the form to the counts: 100 kg × 3, completed with 80.
      Future<void> log(String kg, String reps) async {
        final add = find.widgetWithText(FilledButton, en.setAdd);
        await tester.ensureVisible(add);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField).at(0), kg);
        await tester.enterText(find.byType(TextFormField).at(1), reps);
        await tester.ensureVisible(add);
        await tester.pumpAndSettle();
        await tester.tap(add);
        await settle(tester);
      }

      // The timer's sheet is still over the form.
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(RestTimerWidget), findsNothing);
      await log('100', '3');
      expect(find.text(en.setSameAsLast('100 kg')), findsOneWidget);
      final completes = find.widgetWithText(FilterChip, en.setContinues);
      await tester.ensureVisible(completes);
      await tester.pumpAndSettle();
      await tester.tap(completes);
      await log('80', '3');
      expect(
        [for (final set in running.currentSets) set.continuesSet],
        [false, true],
      );
      expect(find.text(en.workoutSetCount(1)), findsWidgets);
      expect(find.text(en.workoutSetCount(2)), findsNothing);
      // The next set is a whole one again, and starts from the 100 kg.
      expect(find.text(en.setSameAsLast('100 kg')), findsOneWidget);
    });
  });
}
