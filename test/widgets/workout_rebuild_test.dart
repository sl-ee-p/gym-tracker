// The workout screen stuttered while it scrolled and when a rest started
// (26 December 2026): cards were thrown away and built again each time they
// left the screen, and any change rebuilt all of them. Real SQLite.

import 'dart:io';

import 'package:flutter/widgets.dart' as widgets;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/home_screen.dart';
import 'package:gym_app/screens/progress_screen.dart';
import 'package:gym_app/screens/workout_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/exercise_sets_card.dart';
import 'package:gym_app/widgets/loading_indicator.dart';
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
  late UserProvider user;
  late ExerciseProvider exercises;
  late WorkoutProvider workouts;
  late ProgressProvider progress;
  late RestTimerController rest;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_workout_rebuild');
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

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
  }

  /// A workout of five exercises with three sets each, on [home].
  Future<List<int>> open(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    user = UserProvider();
    exercises = ExerciseProvider();
    workouts = WorkoutProvider();
    progress = ProgressProvider();
    rest = RestTimerController(alerts: _SilentAlerts());
    await tester.runAsync(() async {
      await user.initialize();
      await Future.wait([
        exercises.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
      await workouts.startWorkout();
      for (final exercise
          in exercises.exercises
              .where((e) => e.isWeightBased && e.isRepsBased)
              .take(5)) {
        await workouts.addExerciseToWorkout(exercise.id!);
        for (var i = 0; i < 3; i++) {
          await workouts.addSet(exerciseId: exercise.id!, weight: 60, reps: 8);
        }
      }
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
          ChangeNotifierProvider.value(value: rest),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
    await settle(tester);
    return workouts.getCurrentWorkoutExercises();
  }

  testWidgets('Home, under the workout, is not built with every set', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final past = await db.insert('workout_sessions', {
        'date': DateTime.now()
            .subtract(const Duration(days: 2))
            .toIso8601String(),
        'name': 'Before',
        'isCompleted': 1,
      });
      await db.insert('exercise_sets', {
        'workoutSessionId': past,
        'exerciseId': 1,
        'setNumber': 1,
        'weight': 60,
        'reps': 8,
        'timestamp': DateTime.now()
            .subtract(const Duration(days: 2))
            .toIso8601String(),
      });
    });
    final ids = await open(tester, const HomeScreen());
    final en = lookupAppLocalizations(const Locale('en'));
    expect(find.text('Before'), findsOneWidget);
    await tester.tap(find.text(en.commonContinueWorkout));
    await settle(tester);
    expect(find.byType(WorkoutScreen), findsOneWidget);
    final built = <String>[];
    widgets.debugOnRebuildDirtyWidget = (element, _) {
      element.visitAncestorElements((ancestor) {
        if (ancestor.widget is! DashboardTab) return true;
        built.add('${element.widget.runtimeType}');
        return false;
      });
    };
    try {
      await tester.runAsync(
        () => workouts.addSet(exerciseId: ids.first, weight: 65, reps: 8),
      );
      await settle(tester);
    } finally {
      widgets.debugOnRebuildDirtyWidget = null;
    }
    expect(built, isEmpty);

    // What it shows still gets there: another name, a finished workout.
    await tester.runAsync(
      () => workouts.updateWorkout(
        workouts.activeWorkout!.copyWith(name: 'Legs'),
      ),
    );
    await settle(tester);
    expect(find.text('Legs', skipOffstage: false), findsWidgets);
    await tester.runAsync(workouts.completeWorkout);
    await tester.runAsync(progress.loadHeatmapData);
    await settle(tester);
    expect(
      find.descendant(
        of: find.byType(DashboardTab, skipOffstage: false),
        matching: find.text('Legs', skipOffstage: false),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(
      find.text(en.commonStartWorkout, skipOffstage: false),
      findsWidgets,
    );
  });

  /// The names of the exercises whose card was built during [action].
  Future<List<String>> cardsBuilt(Future<void> Function() action) async {
    final built = <String>[];
    widgets.debugOnRebuildDirtyWidget = (element, _) {
      final widget = element.widget;
      if (widget is ExerciseSetsCard) built.add(widget.exercise.name);
    };
    try {
      await action();
    } finally {
      widgets.debugOnRebuildDirtyWidget = null;
    }
    return built;
  }

  final list = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );

  testWidgets('a card scrolled away is still there when it comes back', (
    tester,
  ) async {
    await open(tester, const WorkoutScreen());
    final form = tester.state(find.byType(SetInputForm));
    await tester.enterText(
      find
          .descendant(
            of: find.byType(SetInputForm),
            matching: find.byType(TextFormField),
          )
          .first,
      '72.5',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    Future<void> thereAndBack() async {
      final position = tester.state<ScrollableState>(list.first).position;
      // The list only knows its full length once it has been there.
      for (var i = 0; i < 4; i++) {
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();
      }
      expect(find.byType(SetInputForm), findsNothing);
      position.jumpTo(0);
      await settle(tester);
    }

    await thereAndBack();
    expect(tester.state(find.byType(SetInputForm)), same(form));
    expect(find.text('72.5'), findsOneWidget);
    // Once seen, no card is built a second time.
    expect(await cardsBuilt(thereAndBack), isEmpty);
  });

  testWidgets('logging a set builds its own card, not the others', (
    tester,
  ) async {
    final ids = await open(tester, const WorkoutScreen());
    await tester.runAsync(() => user.updateWeightUnit('kg'));
    final built = await cardsBuilt(() async {
      await tester.runAsync(
        () => workouts.addSet(exerciseId: ids.first, weight: 65, reps: 8),
      );
      await settle(tester);
    });
    expect(built.toSet(), {exercises.getExerciseById(ids.first)!.name});
    expect(find.text('65 kg'), findsOneWidget);
    // The header counts them all.
    expect(find.text('16 sets'), findsOneWidget);
  });

  testWidgets('the coach row of the open exercise hears of every set', (
    tester,
  ) async {
    final ids = await open(tester, const WorkoutScreen());
    final built = await cardsBuilt(() async {
      await tester.runAsync(
        () => workouts.addSet(exerciseId: ids[1], weight: 65, reps: 8),
      );
      await settle(tester);
    });
    // The first is selected: what is done elsewhere moves its next set.
    expect(built.toSet(), {
      for (final id in ids.take(2)) exercises.getExerciseById(id)!.name,
    });
  });

  testWidgets('the timer opens, starts and closes without the cards', (
    tester,
  ) async {
    await open(tester, const WorkoutScreen());
    final built = await cardsBuilt(() async {
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pump();
      expect(find.byType(FloatingActionButton), findsNothing);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump(const Duration(milliseconds: 100));
      expect(rest.isRunning, isTrue);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byIcon(Icons.pause), findsNothing);
      rest.stop();
      await tester.pump();
    });
    expect(built, isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('the workout stays put as a rest starts and ends', (
    tester,
  ) async {
    for (final scale in [1.0, 1.3]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, const WorkoutScreen());
      double top() => tester.getTopLeft(find.byType(ExerciseSetsCard).first).dy;
      final idle = top();
      rest.start(const Duration(seconds: 60), remember: false);
      await tester.pump();
      expect(top(), closeTo(idle, 0.01), reason: 'running at $scale');
      rest.adjust(const Duration(seconds: -60));
      await tester.pump();
      expect(rest.isCompleted, isTrue);
      expect(top(), closeTo(idle, 0.01), reason: 'done at $scale');
      rest.acknowledgeCompletion();
      await tester.pumpAndSettle();
      await tester.runAsync(() => workouts.cancelWorkout());
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Progress opens on its chart when it has been there before', (
    tester,
  ) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    final ids = await open(
      tester,
      ValueListenableBuilder(
        valueListenable: shown,
        builder: (_, on, _) => on ? const ProgressScreen() : const Scaffold(),
      ),
    );
    // Only finished workouts are charted.
    await tester.runAsync(() async {
      await workouts.completeWorkout();
      await user.updateLastProgressExercise(ids.first);
    });
    for (final on in [false, true, false]) {
      shown.value = on;
      await settle(tester);
    }
    shown.value = true;
    await tester.pump();
    // All of it at once: the rep maxes sit above the chart.
    expect(find.text('Rep maxes'), findsOneWidget);
    expect(find.byType(LoadingIndicator), findsNothing);
    expect(find.text('Select an exercise'), findsNothing);
    await settle(tester);
    expect(find.byType(LoadingIndicator), findsNothing);
  });
}
