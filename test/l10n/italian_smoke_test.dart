// C4's Italian smoke test: the real app (real providers on a real SQLite
// database with a few logged workouts) on a narrow phone in Italian, every
// tab and every Progress sub-tab. Italian runs longer than English, so this
// is where an overflow or a missed const would show; any exception fails.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/food/macros.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/food.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/customize_workout_screen.dart';
import 'package:gym_app/screens/backups_screen.dart';
import 'package:gym_app/screens/body/body_screen.dart';
import 'package:gym_app/screens/body/food_screen.dart';
import 'package:gym_app/screens/body/habits_screen.dart';
import 'package:gym_app/screens/body/macros_screen.dart';
import 'package:gym_app/screens/body/meal_edit_screen.dart';
import 'package:gym_app/screens/categories_screen.dart';
import 'package:gym_app/screens/exercise_form_screen.dart';
import 'package:gym_app/screens/home_screen.dart';
import 'package:gym_app/screens/settings/system_health_screen.dart';
import 'package:gym_app/screens/settings_screen.dart';
import 'package:gym_app/screens/templates_screen.dart';
import 'package:gym_app/screens/workout_heatmap_screen.dart';
import 'package:gym_app/screens/workout_history_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/body/body_assets.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/tappable.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_it_smoke');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);

    // Three weeks of a push day on the seeded library, so the cards with
    // data (charts, records, history) render, not only their empty states.
    final exercises = await db.query('exercises', limit: 3);
    final now = DateTime.now();
    for (var week = 3; week >= 1; week--) {
      final date = now.subtract(Duration(days: week * 7));
      final workoutId = await db.insert('workout_sessions', {
        'date': date.toIso8601String(),
        'duration': 55,
        'isCompleted': 1,
      });
      for (final e in exercises) {
        for (var set = 1; set <= 3; set++) {
          await db.insert('exercise_sets', {
            'workoutSessionId': workoutId,
            'exerciseId': e['id'],
            'setNumber': set,
            'weight': 60.0 + 2.5 * (3 - week),
            'reps': 9 - set,
            'timestamp': date.add(Duration(minutes: set * 3)).toIso8601String(),
          });
        }
      }
    }
    await db.insert('weight_entries', {
      'weight': 82.5,
      'date': now.subtract(const Duration(days: 2)).toIso8601String(),
    });
  });

  tearDown(() async {
    BodyAssets.reset();
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  // At the text size as it comes, and at the largest of Android's own slider.
  for (final textScale in const [1.0, 1.3]) {
  testWidgets('every tab in Italian on a 360 dp phone, text $textScale',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final user = UserProvider();
    final exercises = ExerciseProvider();
    final workouts = WorkoutProvider();
    final progress = ProgressProvider();
    final coach = CoachProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await Future.wait([
        exercises.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProvider(create: (_) => BodyProvider()),
          ChangeNotifierProvider.value(
            value: coach
              ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: true),
          ),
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
          home: const HomeScreen(),
        ),
      ),
    );
    final it = lookupAppLocalizations(const Locale('it'));

    // Lets real I/O (SQLite runs on another isolate) finish, then draws.
    Future<void> settle() async {
      final details = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = details.add;
      addTearDown(() => FlutterError.onError = previous);
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      FlutterError.onError = previous;
      // The details name the widget (creator chain) that overflowed.
      if (details.isNotEmpty) fail(details.map((d) => d.toString()).join("\n=====\n"));
    }

    // A page that still moves takes no tap from anyone.
    Future<void> pressable(String where) async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expectButtonsArePressable(tester, reason: where);
    }

    Future<void> openTab(String label) async {
      await tester.ensureVisible(find.text(label).last);
      // A row of tabs still sliding takes no tap.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(label).last);
      await settle();
      await pressable(label);
    }

    await settle();
    expect(find.text(it.navHome), findsWidgets);

    await openTab(it.navWorkout);
    expect(find.text(it.workoutNoneActive), findsOneWidget);
    // The active workout screen, then its exercise picker.
    await tester.tap(find.text(it.commonStartWorkout).last);
    await settle();
    expect(find.text(it.workoutAddExercise), findsWidgets);
    await tester.tap(find.text(it.workoutAddExercise).first);
    await settle();
    expect(find.text(it.pickerSearch), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await settle();

    await openTab(it.navExercises);
    expect(find.text(it.exercisesAdd), findsOneWidget);

    await openTab(it.navProgress);
    for (final tab in [
      it.progressTabAnalytics,
      it.progressTabBodyWeight,
      it.progressTabHistory,
      it.progressTabExercise,
    ]) {
      await openTab(tab);
      if (tab == it.progressTabHistory) {
        expect(find.byType(WorkoutHistoryScreen), findsOneWidget);
        expect(find.text(it.historyLogPast), findsOneWidget);
        // It has its own dates.
        expect(find.byTooltip(it.progressDateRange), findsNothing);
      } else {
        expect(find.byTooltip(it.progressDateRange), findsOneWidget);
      }
    }

    await openTab(it.coachTitle);
    await openTab(it.navHome);

    // System health, top to bottom (roadmap P2-M9).
    unawaited(
      Navigator.of(tester.element(find.byType(HomeScreen))).push(
        MaterialPageRoute<void>(builder: (_) => const SystemHealthScreen()),
      ),
    );
    // It reads its values one after the other, a round each.
    for (var i = 0; i < 5; i++) {
      await settle();
    }
    expect(find.text(it.healthTitle), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(it.healthCopy),
      300,
      scrollable: find
          .descendant(
            of: find.byType(SystemHealthScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await settle();

    // The pushed screens, each to its end.
    for (final (name, screen) in <(String, Widget)>[
      ('Settings', const SettingsScreen()),
      ('Workout settings', const CustomizeWorkoutScreen()),
      ('Body', const BodyScreen()),
      ('Macros', const MacrosScreen()),
      ('Food', FoodScreen(day: DateTime.now())),
      (
        'MealEdit',
        const MealEditScreen(
          meal: SavedMeal(
            id: 1,
            name: 'Colazione',
            items: [
              MealItem(
                catalogKey: 'oats',
                name: 'Avena',
                amount: 80,
                macros: Macros(kcal: 303, protein: 11, carbs: 45, fat: 5),
              ),
              MealItem(
                name: 'Barretta',
                macros: Macros(kcal: 200, protein: 20, carbs: 18, fat: 5),
              ),
            ],
          ),
        ),
      ),
      ('Habits', const HabitsScreen()),
      ('Templates', const TemplatesScreen()),
      ('Categories', const CategoriesScreen()),
      ('ExerciseForm', const ExerciseFormScreen()),
      ('Backups', const BackupsScreen()),
      ('Heatmap', const WorkoutHeatmapScreen()),
    ]) {
      unawaited(
        Navigator.of(tester.element(find.byType(HomeScreen, skipOffstage: false)))
            .push(MaterialPageRoute<void>(builder: (_) => screen)),
      );
      await settle();
      await settle();
      for (var i = 0; i < 8; i++) {
        await pressable('$name, $i screens down');
        final down = tester
            .stateList<ScrollableState>(
              find.descendant(
                of: find.byType(screen.runtimeType),
                matching: find.byType(Scrollable),
              ),
            )
            .where((s) => s.axisDirection == AxisDirection.down)
            .firstOrNull;
        if (down == null || down.position.extentAfter <= 0) break;
        down.position.jumpTo(
          math.min(down.position.pixels + 500, down.position.maxScrollExtent),
        );
        await settle();
      }
      Navigator.of(tester.element(find.byType(screen.runtimeType))).pop();
      await settle();
    }

    expect(AppLocale.current, const Locale('it'));
  });
  }
}

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}

  @override
  Future<void> chime() async {}

  @override
  void dispose() {}
}
