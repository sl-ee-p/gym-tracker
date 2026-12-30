// Plan 1 V2 items 1 and 2: on a 360 × 640 phone, the readiness check-in
// doesn't push the first set form off screen, and the end of the list can
// scroll clear of the floating Rest Timer button. Real SQLite, Italian.

import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/workout_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/coach/readiness_check_in_card.dart';
import 'package:gym_app/widgets/set_input_form.dart';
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

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_workout_layout');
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
    // A few rounds more: one per read still under way, or its lock timer
    // outlives the test.
    for (var i = 0, after = 0; i < 200 && after < 6; i++) {
      if (done()) after++;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Future<(WorkoutProvider, CoachProvider)> open(
    WidgetTester tester, {
    bool readiness = false,
    bool tab = false,
  }) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final workouts = WorkoutProvider();
    final progress = ProgressProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await user.updateReadinessPrompt(readiness);
      await user.updatePartialRepsEnabled(true);
      await Future.wait([
        exercises.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
      // Not on a bar, where the step is always the smallest pair of plates.
      final lift = exercises.exercises.firstWhere(
        (e) => e.isWeightBased && e.isRepsBased && !e.usesPlateCalculator,
      );
      // Done before, so the last session shows above the fields.
      final before = DateTime.now().subtract(const Duration(days: 3));
      final last = await db.insert('workout_sessions', {
        'date': before.toIso8601String(),
        'isCompleted': 1,
      });
      for (var n = 1; n <= 4; n++) {
        await db.insert('exercise_sets', {
          'workoutSessionId': last,
          'exerciseId': lift.id,
          'setNumber': n,
          // Ten apart: the step the coach learns.
          'weight': 72.5 + 10 * n,
          'reps': 12,
          'timestamp': before.toIso8601String(),
        });
      }
      await workouts.startWorkout();
      await workouts.addExerciseToWorkout(lift.id!);
    });
    final coach = CoachProvider()
      ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: true);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProvider.value(value: coach),
          ChangeNotifierProvider(
            create: (_) => RestTimerController(alerts: _SilentAlerts()),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('it'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            AppLocale.update(Localizations.localeOf(context));
            return child!;
          },
          // The shell's Scaffold around it, as on the Workout tab.
          home: tab
              ? const Scaffold(body: WorkoutScreen())
              : const WorkoutScreen(),
        ),
      ),
    );
    return (workouts, coach);
  }

  testWidgets('360 × 640: the set form shows under the check-in, and the '
      'list ends clear of the Rest Timer button', (tester) async {
    final (workouts, coach) = await open(tester, readiness: true);
    final form = find.byType(SetInputForm);
    // The check-in card shows once the coach has loaded the workout's
    // (missing) check-in.
    await settle(
      tester,
      () =>
          form.evaluate().isNotEmpty &&
          coach.readinessLoaded(workouts.activeWorkout!.id!),
    );
    expect(form, findsOneWidget);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(
      tester.getRect(form).top,
      lessThan(screen.height),
      reason: 'the set form starts on screen, above the check-in card',
    );
    final list = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text(it.readinessTitle),
      200,
      scrollable: list,
    );
    expect(find.text(it.readinessTitle), findsOneWidget);

    // Item 2: scrolled to the end, the last content clears the button.
    await tester.drag(list, const Offset(0, -3000));
    await tester.pumpAndSettle();
    final fab = tester.getRect(find.byType(FloatingActionButton));
    // The check-in card is the list's last item now.
    expect(
      tester.getRect(find.byType(ReadinessCheckInCard)).bottom,
      lessThanOrEqualTo(fab.top),
    );
  });

  for (final tab in [false, true]) {
    testWidgets('360 × 640: the Rest Timer button makes way for the keyboard'
        '${tab ? ' on the tab' : ''}', (tester) async {
      await open(tester, tab: tab);
      await settle(
        tester,
        () => find.byType(SetInputForm).evaluate().isNotEmpty,
      );
      expect(find.byType(FloatingActionButton), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 900);
      await tester.pumpAndSettle();
      expect(find.byType(FloatingActionButton), findsNothing);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.byType(FloatingActionButton), findsOneWidget);
      // What is still being read answers before the test ends: a query left
      // open fails it on a busy machine.
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump();
      }
    });
  }

  testWidgets('360 × 640: after every set the fields and Add Set are back on '
      'screen, clear of the Rest Timer button', (tester) async {
    final (workouts, _) = await open(tester);
    await settle(tester, () => find.byType(SetInputForm).evaluate().isNotEmpty);
    final add = find.widgetWithText(FilledButton, it.setAdd);
    final field = find.descendant(
      of: find.byType(SetInputForm),
      matching: find.byType(TextFormField),
    );
    await tester.scrollUntilVisible(
      add,
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    for (var n = 1; n <= 4; n++) {
      await tester.enterText(field.at(0), '60');
      await tester.enterText(field.at(1), '8');
      // The keyboard's key logs the set.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await settle(tester, () => workouts.currentSets.length == n);
      // The "Set added" message lifts the button while it shows.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      final fab = tester.getRect(find.byType(FloatingActionButton));
      expect(
        tester.getRect(add).bottom,
        lessThanOrEqualTo(fab.top),
        reason: 'set $n',
      );
      expect(tester.getRect(field.first).top, greaterThan(0));
      expect(find.text(it.lastSessionAgo(3)), findsOneWidget);
      expect(field.first.hitTestable(), findsOneWidget, reason: 'set $n');
      // The set just logged is what the next one counts from.
      expect(
        find.text(it.setSameAsLast('60 kg')).hitTestable(),
        findsOneWidget,
        reason: 'set $n',
      );
    }
  });

  testWidgets(
    '360 × 640: the form buttons stay on one line, the labels whole',
    (tester) async {
      await open(tester);
      await settle(
        tester,
        () => find.byType(SetInputForm).evaluate().isNotEmpty,
      );
      for (final label in [it.commonClear, it.setAdd]) {
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            matching: find.text(label, skipOffstage: false),
            skipOffstage: false,
          ),
        );
        final style = text.text.style!;
        expect(
          text.size.height,
          lessThan(2 * style.fontSize! * (style.height ?? 1.2)),
          reason: label,
        );
      }
      // Nor are the field labels cut off.
      for (final label in [
        it.setWeight,
        it.setsColumnReps,
        it.setPartialsShort,
      ]) {
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byType(TextFormField, skipOffstage: false),
            // The label's own paragraph, under its screen-reader text.
            matching: find.byWidgetPredicate(
              (w) => w is RichText && w.text.toPlainText() == label,
              skipOffstage: false,
            ),
            skipOffstage: false,
          ),
        );
        expect(
          text.size.width,
          greaterThanOrEqualTo(
            text.getMaxIntrinsicWidth(double.infinity) - 0.5,
          ),
          reason: label,
        );
      }
      // The steppers fit side by side, each button a full target.
      await settle(
        tester,
        () => find.text('±10 kg', skipOffstage: false).evaluate().isNotEmpty,
      );
      for (final tooltip in [
        it.setStepLess(it.setWeight, '10 kg'),
        it.setStepMore(it.setWeight, '10 kg'),
        it.setStepLess(it.setReps, it.setStepOneRep),
        it.setStepMore(it.setReps, it.setStepOneRep),
      ]) {
        final size = tester.getSize(
          find.ancestor(
            of: find.byTooltip(tooltip, skipOffstage: false),
            matching: find.byType(IconButton, skipOffstage: false),
          ),
        );
        expect(size.width, greaterThanOrEqualTo(48), reason: tooltip);
        expect(size.height, greaterThanOrEqualTo(48), reason: tooltip);
      }
      // At its full size, not shrunk to fit.
      final clear = find.text(it.commonClear, skipOffstage: false);
      expect(
        tester.getRect(clear).width,
        closeTo(tester.renderObject<RenderBox>(clear).size.width, 0.5),
      );
    },
  );
}
