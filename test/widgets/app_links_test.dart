// Links into the app (plan 13, E1): the shortcuts on its icon and the
// home-screen widget. Android's side is played by a channel that keeps a link
// until it is asked for, as MainActivity.kt does.

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/body/body_screen.dart';
import 'package:gym_app/screens/body/food_screen.dart';
import 'package:gym_app/screens/home_screen.dart';
import 'package:gym_app/screens/weight_tracking_screen.dart';
import 'package:gym_app/screens/workout_heatmap_screen.dart';
import 'package:gym_app/screens/workout_screen.dart';
import 'package:gym_app/services/app_links.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/body/body_assets.dart';
import 'package:gym_app/widgets/start_workout.dart';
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

  const channel = MethodChannel('com.slp.platelog/links');

  late Directory tempDir;
  late Database db;
  late WorkoutProvider workouts;
  String? waiting;
  Object? shortcuts;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    waiting = null;
    shortcuts = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'take':
              final link = waiting;
              waiting = null;
              return link;
            case 'shortcuts':
              shortcuts = call.arguments;
          }
          return null;
        });
    tempDir = Directory.systemTemp.createTempSync('gym_app_links');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    BodyAssets.reset();
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await db.rawQuery('SELECT 1');
      });
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> open(WidgetTester tester, {int birthYear = 1990}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final progress = ProgressProvider();
    workouts = WorkoutProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await user.updateBody((body) => body.copyWith(birthYear: () => birthYear));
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
          ChangeNotifierProvider(create: (_) => CoachProvider()),
          ChangeNotifierProvider(
            create: (_) => RestTimerController(alerts: _SilentAlerts()),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          navigatorObservers: [OpenPages.instance],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomeScreen(),
        ),
      ),
    );
    await settle(tester);
  }

  /// A tap on a shortcut or a widget while the app runs.
  Future<void> arrive(WidgetTester tester, String link) async {
    waiting = 'gymtracker://$link';
    unawaited(
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('arrived')),
        (_) {},
      ),
    );
    await settle(tester);
  }

  int tab(WidgetTester tester) => tester
      .widget<NavigationBar>(find.byType(NavigationBar, skipOffstage: false))
      .selectedIndex;

  NavigatorState navigator(WidgetTester tester) => Navigator.of(
    tester.element(find.byType(HomeScreen, skipOffstage: false)),
  );

  test('only the app\'s own addresses name a page', () {
    expect(AppLink.parse('gymtracker://heatmap'), AppLink.heatmap);
    expect(AppLink.parse('gymtracker://workout'), AppLink.workout);
    for (final other in [
      null,
      '',
      'heatmap',
      'https://workout',
      'gymtracker://settings',
      '::not an address::',
    ]) {
      expect(AppLink.parse(other), isNull, reason: '$other');
    }
  });

  for (final (link, page) in [
    ('weight', WeightTrackingScreen),
    ('food', FoodScreen),
    ('body', BodyScreen),
    ('heatmap', WorkoutHeatmapScreen),
  ]) {
    testWidgets('$link: as the app starts and while it runs, once each', (
      tester,
    ) async {
      waiting = 'gymtracker://$link';
      await open(tester);
      expect(find.byType(page), findsOneWidget);
      expect(waiting, isNull);

      // The same again, on the page itself: not a second one over it.
      await arrive(tester, link);
      navigator(tester).pop();
      await settle(tester);
      expect(find.byType(page), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);

      await arrive(tester, link);
      expect(find.byType(page), findsOneWidget);
      navigator(tester).pop();
      await settle(tester);
    });
  }

  testWidgets('no link and one that means nothing open Home', (tester) async {
    await open(tester);
    expect(tab(tester), 0);
    await arrive(tester, 'settings');
    expect(navigator(tester).canPop(), isFalse);
    expect(tab(tester), 0);
  });

  testWidgets('the workout: its tab, and none is started', (tester) async {
    await open(tester);
    await arrive(tester, 'workout');
    expect(tab(tester), 1);
    expect(navigator(tester).canPop(), isFalse);
    expect(workouts.hasActiveWorkout, isFalse);
  });

  testWidgets('the workout over another page, and not twice', (tester) async {
    await open(tester);
    await arrive(tester, 'weight');
    await arrive(tester, 'workout');
    expect(find.byType(WorkoutScreen), findsOneWidget);
    await arrive(tester, 'workout');
    navigator(tester).pop();
    await settle(tester);
    expect(find.byType(WeightTrackingScreen), findsOneWidget);
    navigator(tester).pop();
    await settle(tester);
  });

  testWidgets('a workout opened by hand is the same page, a dialog over it '
      'stays', (tester) async {
    await open(tester);
    unawaited(navigator(tester).push(workoutPage()));
    await settle(tester);
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(WorkoutScreen)),
        builder: (_) => const AlertDialog(title: Text('half typed')),
      ),
    );
    await settle(tester);
    await arrive(tester, 'workout');
    expect(find.text('half typed'), findsOneWidget);
    navigator(tester).pop();
    await settle(tester);
    expect(find.byType(WorkoutScreen), findsOneWidget);
    navigator(tester).pop();
    await settle(tester);
    expect(find.byType(WorkoutScreen), findsNothing);
  });

  testWidgets('under 18 the food shortcut opens the Body screen', (
    tester,
  ) async {
    waiting = 'gymtracker://food';
    await open(tester, birthYear: DateTime.now().year - 15);
    expect(find.byType(FoodScreen), findsNothing);
    expect(find.byType(BodyScreen), findsOneWidget);
    navigator(tester).pop();
    await settle(tester);
  });

  test(
    'the shortcuts are in the app\'s language, without food under 18',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final it = lookupAppLocalizations(const Locale('it'));
      await AppLinks.publishShortcuts(it, food: true);
      expect(shortcuts, [
        {'link': 'workout', 'label': it.navWorkout},
        {'link': 'weight', 'label': it.homeLogWeight},
        {'link': 'food', 'label': it.shortcutFood},
        {'link': 'body', 'label': it.bodyTitle},
      ]);
      await AppLinks.publishShortcuts(it, food: false);
      expect(
        [for (final each in shortcuts! as List) (each as Map)['link']],
        ['workout', 'weight', 'body'],
      );
    },
  );
}
