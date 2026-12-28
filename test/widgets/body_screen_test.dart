// The Body screen on a narrow phone: every tab with real data, in both
// languages, with semantics on, so an overflow or a node a screen reader
// can't use fails here.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/photo_measure.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/body_settings.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/body/body_screen.dart';
import 'package:gym_app/services/body_photo_store.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/habit_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/utils/body_regions.dart';
import 'package:gym_app/widgets/body/body_assets.dart';
import 'package:gym_app/widgets/body/body_home_card.dart';
import 'package:gym_app/widgets/body/body_scene.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late Database db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('body_screen');
    BodyPhotoStore.directoryOverride = () async =>
        Directory(p.join(dir.path, 'photos'));
    db = await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db'));
    DatabaseHelper.setDatabaseForTesting(db);

    final now = DateTime.now();
    final exercises = await db.query('exercises', limit: 4);
    for (var days = 24; days >= 2; days -= 3) {
      final date = now.subtract(Duration(days: days)).toIso8601String();
      final workout = await db.insert('workout_sessions', {
        'date': date,
        'duration': 50,
        'isCompleted': 1,
      });
      for (final exercise in exercises) {
        await db.insert('exercise_sets', {
          'workoutSessionId': workout,
          'exerciseId': exercise['id'],
          'setNumber': 1,
          'weight': 60.0,
          'reps': 8,
          'timestamp': date,
        });
      }
    }
    for (final (type, cm) in [('waist', 84.0), ('chest', 103.0)]) {
      await db.insert('body_measurements', {
        'type': type,
        'value': cm,
        'date': now.toIso8601String(),
      });
    }

    final picture = File(p.join(dir.path, 'in.jpg'))
      ..writeAsBytesSync(img.encodeJpg(img.Image(width: 300, height: 400)));
    final store = BodyPhotoStore();
    for (final (view, daysAgo) in [
      (PhotoView.front, 60),
      (PhotoView.front, 1),
      (PhotoView.side, 1),
    ]) {
      await store.add(
        picture.path,
        view,
        at: now.subtract(Duration(days: daysAgo)),
      );
    }
  });

  tearDown(() async {
    BodyAssets.reset();
    BodyPhotoStore.directoryOverride = null;
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    dir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  /// Real files and databases answer on other isolates: waits, then draws.
  Future<void> settle(WidgetTester tester, {int rounds = 6}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 60 && !ready(); i++) {
      await settle(tester, rounds: 2);
    }
    expect(ready(), isTrue);
  }

  Future<AppLocalizations> open(
    WidgetTester tester,
    String language, {
    Widget page = const BodyScreen(),
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final user = UserProvider(), exercises = ExerciseProvider();
    final workouts = WorkoutProvider(), body = BodyProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await user.updateCurrentWeight(78);
      await user.updateBody(
        (b) => b.copyWith(
          sex: BodySex.male,
          birthYear: () => 1990,
          heightCm: () => 179,
          goal: BodyGoal.muscle,
          trainingDays: 3,
        ),
      );
      await exercises.initialize();
      await workouts.initialize();
      await body.refresh();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: body),
          ChangeNotifierProvider(create: (_) => ProgressProvider()),
          ChangeNotifierProvider(create: (_) => CoachProvider()),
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
          // Without the light that sweeps a new figure and its breathing.
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              devicePixelRatio: 3,
              disableAnimations: true,
            ),
            child: page,
          ),
        ),
      ),
    );
    await settle(tester);
    return lookupAppLocalizations(Locale(language));
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(Tab, label));
    await settle(tester);
  }

  for (final language in ['en', 'it']) {
    testWidgets('every tab, top to bottom, in $language', (tester) async {
      final l10n = await open(tester, language);
      expect(find.text(l10n.bodyTitle), findsOneWidget);
      for (final tab in [
        l10n.bodyTabToday,
        l10n.bodyTabShape,
        l10n.bodyTabPhotos,
        l10n.bodyTabPlan,
        l10n.bodyTabProgress,
      ]) {
        await openTab(tester, tab);
        for (var i = 0; i < 6; i++) {
          expect(tester.takeException(), isNull, reason: tab);
          await tester.drag(find.byType(ListView).first, const Offset(0, -500));
          await settle(tester, rounds: 1);
        }
        expect(tester.takeException(), isNull, reason: tab);
      }
    });
  }

  testWidgets('the Home card fills its width, figure left and words right', (
    tester,
  ) async {
    for (final language in ['en', 'it']) {
      final l10n = await open(
        tester,
        language,
        page: const Scaffold(body: Column(children: [BodyHomeCard()])),
      );
      expect(tester.takeException(), isNull);
      final card = tester.getRect(find.byType(BodyHomeCard));
      expect(card.width, 360);
      expect(
        tester.getTopLeft(find.text(l10n.bodyTitle)).dx,
        greaterThan(card.width * .45),
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the before and after says where its divider goes', (
    tester,
  ) async {
    final l10n = await open(tester, 'en');
    await openTab(tester, l10n.bodyTabPhotos);
    final slider = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.slider == true,
    );
    final hint = find.text(l10n.bodyPhotoCompareHint, skipOffstage: false);
    await waitFor(tester, () => hint.evaluate().isNotEmpty);
    await tester.ensureVisible(hint);
    await settle(tester);
    expect(tester.takeException(), isNull);
    final node = tester.getSemantics(slider);
    expect(
      (node.value, node.increasedValue, node.decreasedValue),
      ('50%', '60%', '40%'),
    );
  });

  testWidgets('a glass of water is counted and kept', (tester) async {
    final l10n = await open(tester, 'en');
    final body = tester.element(find.byType(BodyScene)).read<BodyProvider>();
    expect(body.today[Habit.water], 0);
    await tester.tap(find.byTooltip(l10n.bodyHabitMore(l10n.bodyHabitWater)));
    await settle(tester);
    expect(body.today[Habit.water], 1);
    final saved = await tester.runAsync(
      () => HabitRepository().getDay(DailyHabits.keyOf(DateTime.now())),
    );
    expect(saved?[Habit.water], 1);
  });

  testWidgets('a tap on the figure opens the muscle under it', (tester) async {
    final l10n = await open(tester, 'en');
    final shape = tester.widget<BodyScene>(find.byType(BodyScene)).shape;
    await waitFor(tester, () => BodyAssets.ifReady(shape) != null);
    await settle(tester);
    final scene = tester.getRect(find.byType(BodyScene));
    // The chest: a fifth down the figure, just beside the breastbone.
    await tester.tapAt(scene.topCenter + Offset(-18, scene.height * .33));
    await settle(tester);
    expect(find.text(BodyRegion.chest.role(l10n)), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
  });
}
