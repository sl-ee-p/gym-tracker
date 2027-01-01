// The Body screen on a narrow phone: every tab with real data, in both
// languages, with semantics on, so an overflow or a node a screen reader
// can't use fails here.

import 'dart:async';
import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/crypto/sealed_file.dart';
import 'package:gym_app/body/body_math.dart';
import 'package:gym_app/body/photo_measure.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/body/muscle_recovery.dart';
import 'package:gym_app/food/food_catalog.dart';
import 'package:gym_app/food/macros.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/l10n_format.dart';
import 'package:gym_app/models/body_measurement.dart';
import 'package:gym_app/models/body_settings.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/models/food.dart';
import 'package:gym_app/models/habit_definition.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/body/balance_card.dart';
import 'package:gym_app/screens/body/body_labels.dart';
import 'package:gym_app/screens/body/body_screen.dart';
import 'package:gym_app/screens/body/girths_card.dart';
import 'package:gym_app/screens/body/habits_screen.dart';
import 'package:gym_app/screens/body/macros_screen.dart';
import 'package:gym_app/screens/body/muscle_sheet.dart';
import 'package:gym_app/screens/body/panel_chart.dart';
import 'package:gym_app/screens/body/photo_editor_screen.dart';
import 'package:gym_app/screens/body/progress_panel.dart';
import 'package:gym_app/screens/body/shape_edit.dart';
import 'package:gym_app/screens/body/shape_panel.dart';
import 'package:gym_app/screens/body/today_panel.dart';
import 'package:gym_app/screens/body/weight_note.dart';
import 'package:gym_app/services/backup_encryption.dart';
import 'package:gym_app/services/body_photo_store.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/export_service.dart';
import 'package:gym_app/services/photo_archive.dart';
import 'package:gym_app/services/habit_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/utils/app_date.dart';
import 'package:gym_app/utils/body_regions.dart';
import 'package:gym_app/widgets/body/body_assets.dart';
import 'package:gym_app/widgets/body/body_home_card.dart';
import 'package:gym_app/widgets/body/body_scene.dart';
import 'package:gym_app/widgets/body/body_state.dart';
import 'package:gym_app/widgets/body/macro_tile.dart';
import 'package:gym_app/widgets/body/stage_tile.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/tappable.dart';

BodyState stateOfHeader(WidgetTester tester) =>
    tester.widget<TodayHeader>(find.byType(TodayHeader)).state;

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

  /// Five weeks of losing half a kilo a week, and what the tape said.
  Future<void> logBody() async {
    final now = DateTime.now();
    for (var days = 35; days >= 1; days -= 2) {
      await db.insert('weight_entries', {
        // A kilo of water every other time.
        'weight': 80.0 - (35 - days) / 14 + (days % 4 == 1 ? 1 : 0),
        'date': now.subtract(Duration(days: days)).toIso8601String(),
      });
    }
    for (final (type, cm, days) in [
      ('waist', 88.0, 30),
      ('leftArm', 36.0, 30),
      ('rightArm', 36.0, 30),
      ('neck', 38.0, 3),
      ('hips', 96.0, 3),
      ('leftArm', 36.0, 3),
      ('rightArm', 36.9, 3),
      ('leftThigh', 57.0, 40),
      ('rightThigh', 58.0, 3),
    ]) {
      await db.insert('body_measurements', {
        'type': type,
        'value': cm,
        'date': now.subtract(Duration(days: days)).toIso8601String(),
      });
    }
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(Tab, label));
    await settle(tester);
  }

  for (final language in ['en', 'it']) {
    testWidgets('every tab, top to bottom, in $language', (tester) async {
      await tester.runAsync(logBody);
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
        if (tab == l10n.bodyTabPhotos) {
          final mine = find.text(l10n.bodyPhotoMine, skipOffstage: false);
          await waitFor(tester, () => mine.evaluate().isNotEmpty);
        }
        for (var i = 0; i < 6; i++) {
          expect(tester.takeException(), isNull, reason: tab);
          for (var wait = 0; wait < 5; wait++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expectButtonsArePressable(tester, reason: tab);
          // Down the margin: the photos' divider takes a drag for itself.
          await tester.dragFrom(const Offset(4, 700), const Offset(0, -500));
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

  testWidgets('from Home a habit opens on its own, the card the figure', (
    tester,
  ) async {
    final l10n = await open(
      tester,
      'en',
      page: const Scaffold(body: Column(children: [BodyHomeCard()])),
    );
    await tester.tap(find.bySemanticsLabel(l10n.bodyHabitWater));
    await settle(tester);
    expect(find.byType(BodyScreen), findsNothing);
    await tester.tap(find.byTooltip(l10n.bodyHabitMore(l10n.bodyHabitWater)));
    await settle(tester);
    final body = tester.element(find.byType(BodyHomeCard)).read<BodyProvider>();
    expect(body.today[Habit.water], 1);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel(l10n.macroTitle));
    await settle(tester);
    expect(find.byType(MacrosScreen), findsOneWidget);
    Navigator.of(tester.element(find.byType(MacrosScreen))).pop();
    await settle(tester);
    await tester.tap(find.text(l10n.bodyTitle));
    await settle(tester);
    expect(find.byType(BodyScreen), findsOneWidget);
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

  testWidgets('a screen reader tells the two points of a photo apart', (
    tester,
  ) async {
    final store = BodyPhotoStore();
    final photo = (await tester.runAsync(store.load))!.first;
    await open(
      tester,
      'it',
      page: PhotoEditorScreen(
        photo: photo,
        store: store,
        heightCm: 179,
        lengthUnit: 'cm',
      ),
    );
    final read = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        node.label,
    ];
    expect(
      read,
      containsAllInOrder(['Petto, bordo sinistro', 'Petto, bordo destro']),
    );
    expect(read.toSet().length, read.length, reason: '$read');
  });

  testWidgets('progress goes by the trend, not by two weigh-ins', (
    tester,
  ) async {
    await tester.runAsync(logBody);
    final l10n = await open(tester, 'en');
    await openTab(tester, l10n.bodyTabProgress);
    // The first weigh-in was a kilo low and the last a kilo high: apart they
    // are 1.4 kg.
    final state = tester
        .widget<ProgressPanel>(find.byType(ProgressPanel))
        .state;
    expect(state.weeklyKg, closeTo(-.5, .12));
    final body = tester.element(find.byType(BodyScene)).read<BodyProvider>();
    final trend = body.weightTrend;
    expect(trend.last.kg - trend.first.kg, closeTo(-2.4, .35));
    expect(
      find.textContaining(
        l10n.bodyProgressSince(
          formatChange(trend.last.kg - trend.first.kg, 'kg'),
          '',
        ),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    // Losing on a plan to gain: told what suits the goal, no more.
    expect(
      find.text(
        l10n.bodyPaceZone(l10n.bodyGoalMuscle, '+0.25', '+0.5'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
  });

  testWidgets('left and right are compared when measured together', (
    tester,
  ) async {
    await tester.runAsync(logBody);
    final l10n = await open(tester, 'en');
    await openTab(tester, l10n.bodyTabShape);
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await settle(tester);
    expect(
      find.text(
        l10n.bodySides('36', '36.9', 'cm', '+2.5'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    // The thighs were measured five weeks apart.
    final body = tester.element(find.byType(ShapePanel)).read<BodyProvider>();
    expect(sidesOf(body, BodyGirth.thigh), isNull);
  });

  testWidgets('photos go into an encrypted archive, never under 18', (
    tester,
  ) async {
    BackupEncryption.rounds = 10;
    final made = <String>[];
    PhotoArchive.save = ({required fileName, required file}) async {
      made.add(fileName);
      await file.copy(p.join(dir.path, 'made'));
      return 'Downloads/PlateLog/$fileName';
    };
    PhotoArchive.readBack = (_, check) => check(File(p.join(dir.path, 'made')));
    addTearDown(() {
      BackupEncryption.rounds = SealKey.defaultRounds;
      PhotoArchive.save = ExportService.exportFileToDownloads;
      PhotoArchive.readBack = ExportService.withDownloaded<bool>;
    });
    final l10n = await open(tester, 'it');
    await openTab(tester, l10n.bodyTabPhotos);
    final make = find.text(l10n.photoArchiveMake, skipOffstage: false);
    await waitFor(tester, () => make.evaluate().isNotEmpty);
    await tester.ensureVisible(make);
    await settle(tester);
    expect(find.text(l10n.photoArchiveBring), findsOneWidget);
    await tester.tap(make);
    await settle(tester);
    expect(tester.takeException(), isNull);
    for (var i = 0; i < 2; i++) {
      await tester.enterText(find.byType(TextField).at(i), 'panca piana 2026');
    }
    await tester.tap(find.text(l10n.passphraseEncrypt));
    final done = find.textContaining('platelog_photos_');
    await waitFor(tester, () => done.evaluate().isNotEmpty);
    expect(made.single, endsWith('.platelog'));
    expect(
      SealedHeader.isStartOf(
        File(p.join(dir.path, 'made')).readAsBytesSync(),
      ),
      isTrue,
    );
    await tester.tap(find.text(l10n.commonOk));
    await settle(tester);

    final user = tester.element(find.byType(BodyScreen)).read<UserProvider>();
    await tester.runAsync(
      () => user.updateBody(
        (b) => b.copyWith(birthYear: () => DateTime.now().year - 16),
      ),
    );
    await settle(tester);
    expect(
      find.text(l10n.photoArchiveTitle, skipOffstage: false),
      findsNothing,
    );
  });

  testWidgets('no fat, lean mass or pace under 18', (tester) async {
    await tester.runAsync(logBody);
    final l10n = await open(tester, 'en');
    await openTab(tester, l10n.bodyTabShape);
    final lean = find.text(l10n.bodyLeanMass, skipOffstage: false);
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await settle(tester);
    expect(lean, findsOneWidget);
    final user = tester.element(find.byType(ShapePanel)).read<UserProvider>();
    await tester.runAsync(
      () => user.updateBody(
        (b) => b.copyWith(birthYear: () => DateTime.now().year - 16),
      ),
    );
    await settle(tester);
    expect(lean, findsNothing);
    await openTab(tester, l10n.bodyTabProgress);
    expect(find.textContaining('a week (', skipOffstage: false), findsNothing);
    expect(find.text(l10n.bodyLeanChoice, skipOffstage: false), findsNothing);
  });

  testWidgets('under 18 no figure previews losing fat', (tester) async {
    await tester.runAsync(logBody);
    final l10n = await open(tester, 'en');
    final user = tester.element(find.byType(BodyScene)).read<UserProvider>();
    Future<BodyState> aged(
      int years, {
      BodyGoal goal = BodyGoal.leaner,
    }) async {
      await tester.runAsync(
        () => user.updateBody(
          (b) => b.copyWith(
            goal: goal,
            birthYear: () => DateTime.now().year - years,
          ),
        ),
      );
      await settle(tester);
      return stateOfHeader(tester);
    }

    double loss(BodyState state) =>
        state.shape[BodyGirth.waist] - state.inTwelveWeeks[BodyGirth.waist];
    final keeping = loss(await aged(16, goal: BodyGoal.health));
    expect(loss(await aged(30)), greaterThan(keeping + 1));
    expect(loss(await aged(16)), keeping);
    await openTab(tester, l10n.bodyTabShape);
    final ahead = find.text(l10n.bodyIn12Weeks, skipOffstage: false);
    expect(ahead, findsNothing);
    await tester.runAsync(
      () => user.updateBody((b) => b.copyWith(birthYear: () => 1990)),
    );
    await settle(tester);
    expect(ahead, findsOneWidget);
  });

  testWidgets('"already lean" talks of calories only to who sees them', (
    tester,
  ) async {
    final l10n = await open(tester, 'en');
    final user = tester.element(find.byType(BodyScene)).read<UserProvider>();
    await tester.runAsync(() async {
      await user.updateCurrentWeight(64);
      await user.updateBody((b) => b.copyWith(goal: BodyGoal.leaner));
    });
    await openTab(tester, l10n.bodyTabPlan);
    final note = find.text(l10n.bodyGoalLeanEnough, skipOffstage: false);
    expect(note, findsOneWidget);
    await tester.runAsync(
      () => user.updateBody((b) => b.copyWith(hideCalories: true)),
    );
    await settle(tester);
    expect(note, findsNothing);
  });

  testWidgets('patterns look at half a year, not at the loaded weeks', (
    tester,
  ) async {
    // Eight workouts lately, twelve before that: too few in twelve weeks.
    await tester.runAsync(() async {
      final now = DateTime.now();
      final lift = (await db.query('exercises', limit: 1)).single['id'];
      for (var i = 0; i < 14; i++) {
        final date = now.subtract(Duration(days: 170 - 5 * i));
        final workout = await db.insert('workout_sessions', {
          'date': date.toIso8601String(),
          'isCompleted': 1,
        });
        await db.insert('exercise_sets', {
          'workoutSessionId': workout,
          'exerciseId': lift,
          'setNumber': 1,
          'weight': i.isOdd ? 90.0 : 100.0,
          'reps': 8,
          'timestamp': date.toIso8601String(),
        });
        await db.insert('daily_habits', {
          'day': DailyHabits.keyOf(date),
          'sleep': i.isOdd ? 6.0 : 8.0,
        });
      }
    });
    final l10n = await open(tester, 'en');
    await openTab(tester, l10n.bodyTabProgress);
    await tester.scrollUntilVisible(
      find.text(l10n.patternsTitle),
      400,
      scrollable: find.byType(Scrollable).at(1),
    );
    expect(find.textContaining(l10n.patternSleepGood), findsOneWidget);
  });

  for (final language in ['en', 'it']) {
    testWidgets('any two photos are compared, with what changed between, in '
        '$language', (tester) async {
      await tester.runAsync(() async {
        await logBody();
        final picture = File(p.join(dir.path, 'in.jpg'));
        await BodyPhotoStore().add(
          picture.path,
          PhotoView.front,
          at: DateTime.now().subtract(const Duration(days: 29)),
        );
      });
      final l10n = await open(tester, language);
      await openTab(tester, l10n.bodyTabPhotos);
      final before = find.text(l10n.bodyPhotoBefore, skipOffstage: false);
      await waitFor(tester, () => before.evaluate().isNotEmpty);
      await tester.ensureVisible(before);
      await settle(tester);
      expect(tester.takeException(), isNull);
      // The first is from before there was a weigh-in.
      expect(find.text(l10n.bodyPhotoWeeks(8)), findsOneWidget);
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await settle(tester);
      final date = L10nFormat.dayMonthYear(
        DateTime.now().subtract(const Duration(days: 29)),
      );
      await tester.tap(find.text(date).last);
      await settle(tester);
      expect(tester.takeException(), isNull);
      final change = find.textContaining('${l10n.bodyPhotoWeeks(4)} · −');
      expect(change, findsOneWidget);
      expect(
        tester.widget<Text>(change).data,
        contains(l10n.bodyPhotoWaist('−4 cm')),
      );
    });

    testWidgets('the figure shows what still has to recover, in $language', (
      tester,
    ) async {
      final l10n = await open(tester, language);
      final recovery = find.bySemanticsLabel(l10n.recoveryTitle);
      expect(recovery, findsOneWidget);
      await tester.tap(recovery);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text(l10n.recoveryLegend), findsOneWidget);
      final state = stateOfHeader(tester);
      // One set of a few lifts, three days ago and before.
      final chest = state.fatigue(BodyRegion.chest);
      expect(chest, inExclusiveRange(0, .25));
      expect(
        tester.widget<BodyScene>(find.byType(BodyScene)).heat,
        state.heat(null),
      );
      // A recovered muscle isn't red.
      for (final region in BodyRegion.values) {
        final left = state.fatigue(region);
        expect(
          state.heat(null)[region.index],
          RecoveryStage.of(left) == RecoveryStage.recovered ? 0 : left,
        );
      }
      expect(state.heat(null)[BodyRegion.chest.index], 0);
      showMuscleSheet(tester.element(find.byType(BodyScene)), BodyRegion.chest);
      await settle(tester);
      expect(find.textContaining(l10n.recoveryDone), findsOneWidget);
      expect(find.textContaining('72'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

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

  group('habits', () {
    BodyProvider bodyOf(WidgetTester tester) => tester
        .element(find.byType(BodyScene, skipOffstage: false))
        .read<BodyProvider>();
    HabitDefinition of(WidgetTester tester, Object key) => bodyOf(tester)
        .allHabitDefinitions
        .firstWhere((h) => h.core == key || h.preset == key || h.name == key);
    Future<void> tapText(WidgetTester tester, String text) async {
      final target = find.text(text).last;
      await tester.ensureVisible(target);
      await settle(tester, rounds: 2);
      await tester.tap(target);
      await settle(tester);
    }

    Future<void> openManage(WidgetTester tester, AppLocalizations l10n) async {
      final manage = find.byTooltip(l10n.habitsManage, skipOffstage: false);
      await tester.scrollUntilVisible(
        manage,
        300,
        scrollable: find.byType(Scrollable).at(1),
      );
      await settle(tester, rounds: 2);
      await tester.tap(manage);
      await settle(tester);
      expect(find.byType(HabitsScreen), findsOneWidget);
    }

    for (final language in ['en', 'it']) {
      testWidgets('yesterday’s sleep is filled in, in $language', (
        tester,
      ) async {
        final l10n = await open(tester, language);
        await tester.tap(find.text(l10n.bodyHabitSleep));
        await settle(tester);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip(l10n.habitDayBefore).last);
        await settle(tester);
        await tester.enterText(find.byType(TextField), '7,5');
        await settle(tester);
        final body = bodyOf(tester);
        final yesterday = addDays(DateTime.now(), -1);
        expect(body.habitsOn(yesterday)[Habit.sleep], 7.5);
        expect(body.today[Habit.sleep], 0);
        // More than a day has: cut off, and the field says so.
        await tester.enterText(find.byType(TextField), '99');
        await settle(tester);
        expect(body.habitsOn(yesterday)[Habit.sleep], 24);
        expect(find.widgetWithText(TextField, '24'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('one of one’s own is made, ticked and taken off, in '
          '$language', (tester) async {
        final l10n = await open(tester, language);
        await openManage(tester, l10n);
        expect(tester.takeException(), isNull);
        await tapText(tester, l10n.habitCreatine);
        await waitFor(
          tester,
          () => bodyOf(tester).habits.any((h) => h.key == 'creatine'),
        );
        await tapText(tester, l10n.habitNew);
        expect(tester.takeException(), isNull);
        await tapText(tester, l10n.commonSave);
        expect(find.text(l10n.foodNameMissing), findsOneWidget);
        await tester.enterText(find.byType(TextFormField).first, 'Reading');
        await tapText(tester, l10n.habitKindCount);
        expect(tester.takeException(), isNull);
        // Name, target, unit.
        await tester.enterText(find.byType(TextFormField).at(1), '20');
        await tester.enterText(find.byType(TextFormField).at(2), 'p.');
        await tapText(tester, l10n.commonSave);
        await waitFor(
          tester,
          () => bodyOf(tester).habits.any((h) => h.name == 'Reading'),
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
        final reading = of(tester, 'Reading');
        expect((reading.target, reading.unit), (20, 'p.'));

        Navigator.of(tester.element(find.byType(HabitsScreen))).pop();
        await settle(tester);
        final tick = find.byTooltip(l10n.habitToggle(l10n.habitCreatine));
        await tester.ensureVisible(tick);
        await settle(tester, rounds: 2);
        await tester.tap(tick);
        await settle(tester);
        expect(tester.takeException(), isNull);
        final body = bodyOf(tester);
        final creatine = of(tester, HabitPreset.creatine);
        expect(body.valueOn(creatine, DateTime.now()), 1);

        // Opened from its row, then its settings, then off the list.
        await tapText(tester, l10n.habitCreatine);
        await tester.tap(find.byTooltip(l10n.habitSettings));
        await settle(tester);
        await tapText(tester, l10n.habitRemove);
        await waitFor(
          tester,
          () => of(tester, HabitPreset.creatine).isArchived,
        );
        expect(tester.takeException(), isNull);
      });
    }

    for (final language in ['en', 'it']) {
      testWidgets('weeks of habits, and what they went with, in $language', (
        tester,
      ) async {
        await tester.runAsync(() async {
          final now = DateTime.now();
          final lift = (await db.query('exercises', limit: 1)).single['id'];
          for (var i = 0; i < 20; i++) {
            final date = now.subtract(Duration(days: 70 - 2 * i));
            final workout = await db.insert('workout_sessions', {
              'date': date.toIso8601String(),
              'isCompleted': 1,
            });
            final poor = i.isOdd;
            await db.insert('exercise_sets', {
              'workoutSessionId': workout,
              'exerciseId': lift,
              'setNumber': 1,
              'weight': poor ? 90.0 : 100.0,
              'reps': 8,
              'timestamp': date.toIso8601String(),
            });
            await db.insert('daily_habits', {
              'day': DailyHabits.keyOf(date),
              'sleep': poor ? 6.0 : 8.0,
            });
          }
          for (var i = 1; i <= 5; i++) {
            await db.insert('daily_habits', {
              'day': DailyHabits.keyOf(addDays(now, -i)),
              'sleep': i < 3 ? 6.0 : 8.0,
              'water': 7.0,
              'energy': 4,
            });
          }
        });
        final l10n = await open(tester, language);
        final body = bodyOf(tester);
        await openTab(tester, l10n.bodyTabProgress);
        Future<void> reveal(Finder finder) async {
          await tester.scrollUntilVisible(
            finder,
            400,
            scrollable: find.byType(Scrollable).at(1),
          );
          await settle(tester, rounds: 3);
          expect(tester.takeException(), isNull);
        }

        await reveal(find.text(l10n.bodyFiveWeeks));
        for (final glow in [l10n.habitsTitle, l10n.macroProtein]) {
          await tapText(tester, glow);
        }
        final sleep = find.widgetWithText(ChoiceChip, l10n.bodyHabitSleep);
        await Scrollable.ensureVisible(tester.element(sleep), alignment: .3);
        await settle(tester, rounds: 2);
        await tester.tap(sleep);
        await settle(tester, rounds: 2);
        expect(
          find.text(l10n.bodyFiveWeeksHabits, skipOffstage: false),
          findsOneWidget,
        );

        await reveal(find.text(l10n.sleepWearing(2)));
        expect(find.text(l10n.sleepShortNights(2, 5)), findsOneWidget);
        await tapText(tester, l10n.bodyRange6Months);
        expect(body.hasDiaryOf(addDays(DateTime.now(), -180)), isTrue);
        expect(tester.takeException(), isNull);

        await reveal(find.text(l10n.patternsTitle));
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await settle(tester, rounds: 3);
        expect(tester.takeException(), isNull);
        expect(find.text(l10n.patternClear), findsOneWidget);
        expect(find.textContaining(l10n.patternSleepGood), findsOneWidget);
        // Not a word about what wasn't logged.
        expect(find.text(l10n.patternProtein), findsNothing);
      });
    }

    testWidgets('water in litres is the same water', (tester) async {
      final l10n = await open(tester, 'it');
      final more = find.byTooltip(l10n.bodyHabitMore(l10n.bodyHabitWater));
      await tester.tap(more);
      await tester.tap(more);
      await settle(tester);
      await tester.tap(find.text(l10n.bodyHabitWater));
      await settle(tester);
      await tester.tap(find.byTooltip(l10n.habitSettings));
      await settle(tester);
      await tapText(tester, l10n.waterLitres);
      expect(find.widgetWithText(TextFormField, '2'), findsOneWidget);
      // 78 kg: 2,184 ml.
      await tapText(tester, l10n.habitSuggested('2,2 l'));
      expect(find.widgetWithText(TextFormField, '2,2'), findsOneWidget);
      await tapText(tester, l10n.commonSave);
      await waitFor(tester, () => of(tester, Habit.water).target == 8.8);
      await settle(tester);
      expect(bodyOf(tester).today[Habit.water], 2);
      expect(find.widgetWithText(TextField, '0,5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the score says what it is made of, or isn’t there', (
      tester,
    ) async {
      final l10n = await open(tester, 'en');
      final score = find.text(l10n.bodyScoreOf);
      await tester.tap(score);
      await settle(tester);
      expect(find.text(l10n.scoreHabitsEach), findsOneWidget);
      expect(find.text(l10n.habitThisWeek(0, 6)), findsNWidgets(3));
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(20, 40));
      await settle(tester);
      await tester.runAsync(
        () => tester
            .element(find.byType(BodyScene))
            .read<UserProvider>()
            .updateBody((b) => b.copyWith(hideDayScore: true)),
      );
      await settle(tester);
      expect(score, findsNothing);
      // Nor as light on the edge of the figure's plate.
      expect(
        tester.widget<BodyScene>(find.byType(BodyScene)).score,
        isNull,
      );
    });

    testWidgets('a day off costs nothing once the week’s goal is reached', (
      tester,
    ) async {
      final l10n = await open(tester, 'en');
      final body = bodyOf(tester);
      final now = DateTime.now();
      // As many days as this week has had.
      final gone = now.weekday - 1;
      await tester.runAsync(() async {
        for (var i = 1; i <= gone; i++) {
          await body.setHabit(
            of(tester, Habit.steps),
            9000,
            day: addDays(now, -i),
          );
        }
        await body.saveHabit(
          of(tester, Habit.steps).copyWith(weeklyTarget: gone == 0 ? 1 : gone),
        );
      });
      await settle(tester);
      final state = stateOfHeader(tester);
      final steps = of(tester, Habit.steps);
      expect(state.habitThisWeek(steps), gone);
      expect(state.habitProgress(steps), 0);
      expect(state.habitCredit(steps), gone == 0 ? 0 : 1);
      expect(l10n.scoreWeekDone, isNotEmpty);
    });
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

  /// An open workout begun [ago], with [sets] working sets of one exercise
  /// done at [setsAgo], or as it began.
  Future<void> openWorkout(
    WidgetTester tester,
    Duration ago, {
    int sets = 2,
    Duration? setsAgo,
  }) => tester.runAsync(() async {
    final now = DateTime.now();
    final exercise = (await db.query('exercises', limit: 1)).single['id'];
    final workout = await db.insert('workout_sessions', {
      'date': now.subtract(ago).toIso8601String(),
      'duration': 0,
      'isCompleted': 0,
    });
    for (var i = 1; i <= sets; i++) {
      await db.insert('exercise_sets', {
        'workoutSessionId': workout,
        'exerciseId': exercise,
        'setNumber': i,
        'weight': 60.0,
        'reps': 8,
        'timestamp': now.subtract(setsAgo ?? ago).toIso8601String(),
      });
    }
  });

  BodyState stateOf(WidgetTester tester) =>
      tester.widget<TodayHeader>(find.byType(TodayHeader)).state;

  testWidgets('a workout left open for days is not today’s', (tester) async {
    await openWorkout(tester, const Duration(days: 40));
    await open(tester, 'en');
    final state = stateOf(tester);
    expect(state.workout!.isRunning, isTrue);
    expect(state.isRestDay, isFalse, reason: 'it says there is one running');
    expect(state.workout!.performed, 0);
    expect(
      state.setsIn(GlowPeriod.today).values.every((n) => n.total == 0),
      isTrue,
    );
  });

  testWidgets('a set done today in an old open workout counts', (tester) async {
    await openWorkout(
      tester,
      const Duration(days: 40),
      sets: 1,
      setsAgo: Duration.zero,
    );
    await open(tester, 'en');
    expect(stateOf(tester).workout!.performed, 1);
  });

  testWidgets('a workout across midnight counts whole', (tester) async {
    await openWorkout(tester, const Duration(hours: 2));
    BodyProvider.clock = () => DateTime.now().add(const Duration(hours: 1));
    addTearDown(() => BodyProvider.clock = DateTime.now);
    await open(tester, 'en');
    expect(stateOf(tester).workout!.performed, 2);
  });

  testWidgets('sets past the plan are counted, not cut to it', (tester) async {
    await openWorkout(tester, const Duration(minutes: 20), sets: 6);
    final l10n = await open(tester, 'en');
    final workout = stateOf(tester).workout!;
    expect(workout.planned, lessThan(6));
    expect(workout.count(l10n, l10n.bodySetsOf), l10n.bodySetsDone(6));
    expect(find.textContaining(l10n.bodySetsDone(6)), findsWidgets);
  });

  testWidgets('active weeks go on past twelve', (tester) async {
    await tester.runAsync(() async {
      for (var week = 0; week < 20; week++) {
        await db.insert('workout_sessions', {
          'date': DateTime.now()
              .subtract(Duration(days: week * 7 + 1))
              .toIso8601String(),
          'duration': 50,
          'isCompleted': 1,
        });
      }
    });
    await open(tester, 'en');
    expect(stateOf(tester).activeWeeks, 20);
  });

  testWidgets('no calories in the year of the 18th birthday', (tester) async {
    await open(tester, 'en');
    expect(stateOf(tester).energy, isNotNull);
    final user = tester.element(find.byType(BodyScene)).read<UserProvider>();
    await tester.runAsync(
      () => user.updateBody(
        (b) => b.copyWith(birthYear: () => DateTime.now().year - 18),
      ),
    );
    await settle(tester);
    expect(stateOf(tester).isComplete, isTrue);
    expect(stateOf(tester).energy, isNull);
  });

  for (final (region, offered) in [
    (BodyRegion.chest, true),
    (BodyRegion.traps, false),
  ]) {
    testWidgets('priority on ${region.name}: $offered', (tester) async {
      final l10n = await open(tester, 'en');
      showMuscleSheet(tester.element(find.byType(BodyScene)), region);
      await settle(tester);
      expect(find.text(region.role(l10n)), findsOneWidget);
      expect(
        find.text(l10n.bodyMusclePriority),
        offered ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('a girth saved untouched in inches is no new measurement', (
    tester,
  ) async {
    final l10n = await open(tester, 'en');
    final context = tester.element(find.byType(BodyScene));
    final body = context.read<BodyProvider>();
    await tester.runAsync(
      () => context.read<UserProvider>().updateWeightUnit('lbs'),
    );
    await settle(tester);

    Future<void> save(String? typed) async {
      unawaited(
        editGirth(
          tester.element(find.byType(BodyScene)),
          stateOf(tester),
          BodyGirth.waist,
        ),
      );
      await settle(tester);
      if (typed != null) await tester.enterText(find.byType(TextField), typed);
      await tester.tap(find.text(l10n.commonSave));
      await settle(tester);
    }

    // 81.5 cm shows as 32.09 in, which is 81.509 cm.
    await tester.runAsync(
      () => body.logMeasurement(MeasurementType.waist, 81.5),
    );
    await settle(tester);
    await save(null);
    expect(body.latest(MeasurementType.waist)!.value, 81.5);
    await save('32.1');
    await waitFor(
      tester,
      () =>
          (body.latest(MeasurementType.waist)!.value - 32.1 * 2.54).abs() <
          .001,
    );
  });

  testWidgets('a weight saved untouched in pounds is the same one', (
    tester,
  ) async {
    final l10n = await open(tester, 'en');
    final context = tester.element(find.byType(BodyScene));
    final body = context.read<BodyProvider>();
    final user = context.read<UserProvider>();
    await tester.runAsync(() async {
      await user.updateWeightUnit('lbs');
      await user.updateCurrentWeight(80.3);
    });
    await settle(tester);
    var saved = false;
    unawaited(
      editWeight(context, stateOf(tester)).whenComplete(() => saved = true),
    );
    await settle(tester);
    await tester.tap(find.text(l10n.commonSave));
    await waitFor(tester, () => saved);
    expect(user.currentWeight, 80.3);
    expect(body.weighIns.last.weight, 80.3);
  });

  testWidgets('saving the plan can move the weekly goal', (tester) async {
    final l10n = await open(tester, 'it');
    final user = tester.element(find.byType(BodyScene)).read<UserProvider>();
    await tester.runAsync(
      () => user.updateBody((b) => b.copyWith(trainingDays: 5)),
    );
    expect(user.weeklyWorkoutGoal, 3);
    await openTab(tester, l10n.bodyTabPlan);

    Future<void> save({required bool move}) async {
      final button = find.text(l10n.bodySavePlan, skipOffstage: false);
      await tester.scrollUntilVisible(
        button,
        400,
        scrollable: find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await settle(tester);
      await tester.tap(button);
      await settle(tester);
      final box = find.text(l10n.bodySavePlanGoal(5, 3));
      expect(box, findsOneWidget);
      expect(tester.takeException(), isNull);
      if (!move) await tester.tap(box);
      await settle(tester);
      await tester.tap(find.text(l10n.commonSave));
      await settle(tester, rounds: 20);
    }

    await save(move: false);
    expect(user.weeklyWorkoutGoal, 3);
    await save(move: true);
    expect(user.weeklyWorkoutGoal, 5);
  });

  group('macros', () {
    BodyProvider bodyOf(WidgetTester tester) => tester
        .element(find.byType(BodyScene, skipOffstage: false))
        .read<BodyProvider>();
    Macros today(WidgetTester tester) =>
        bodyOf(tester).macrosOn(DateTime.now());

    /// Waits for what was tapped to be written and read back.
    Future<void> reaches(WidgetTester tester, double kcal, {DateTime? on}) =>
        waitFor(tester, () {
          final eaten = bodyOf(tester).macrosOn(on ?? DateTime.now());
          return (eaten.kcal - kcal).abs() < .01;
        });

    Future<void> tapText(WidgetTester tester, String text) async {
      await tester.tap(find.text(text).last);
      await settle(tester);
    }

    /// The form's fields: name, kcal, protein, carbs, fat.
    Future<void> type(WidgetTester tester, Map<int, String> texts) async {
      final fields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextFormField),
      );
      for (final MapEntry(key: at, value: text) in texts.entries) {
        await tester.enterText(fields.at(at), text);
      }
      await tester.pump();
    }

    testWidgets('four squares of one size, three under 18', (tester) async {
      final l10n = await open(tester, 'it');
      final tiles = find.byType(StageTile);
      expect(tiles, findsNWidgets(4));
      expect({
        for (final tile in tiles.evaluate()) tile.size!.height,
      }, hasLength(1));
      expect(find.text(l10n.macroTileProtein('0')), findsOneWidget);
      final user = tester.element(find.byType(BodyScene)).read<UserProvider>();
      await tester.runAsync(
        () => user.updateBody(
          (b) => b.copyWith(birthYear: () => DateTime.now().year - 16),
        ),
      );
      await settle(tester);
      expect(tiles, findsNWidgets(3));
      expect(find.byType(MacroTile), findsNothing);
    });

    for (final language in ['en', 'it']) {
      testWidgets('the plus logs a food, and it counts, in $language', (
        tester,
      ) async {
        final l10n = await open(tester, language);
        final before = stateOf(tester).score.points;
        await tester.tap(find.byTooltip(l10n.macroAdd));
        await settle(tester);
        await tester.enterText(
          find.byType(TextField),
          language == 'it' ? 'petto pollo' : 'chicken breast',
        );
        await settle(tester);
        expect(tester.takeException(), isNull);

        // At once: 150 g.
        final chicken = foodLabel(l10n, 'chickenBreastRaw', '');
        await tester.tap(find.bySemanticsLabel(l10n.foodAddThis(chicken)));
        await settle(tester);
        await reaches(tester, 180);

        // After asking: 200 g, then a step of 10.
        await tapText(tester, chicken);
        await type(tester, {0: '200'});
        await tester.tap(find.byTooltip(l10n.foodMore));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tapText(tester, l10n.commonAdd);
        await reaches(tester, 432);

        await tapText(tester, l10n.commonDone);
        final state = stateOf(tester);
        expect(state.eaten.protein, closeTo(81, .01));
        expect(state.score.points, greaterThan(before));
        expect(find.text(l10n.macroTileProtein('81')), findsOneWidget);
      });
    }

    testWidgets('under the food list the figure’s page is left alone, and is '
        'up to date when it shows again', (tester) async {
      final l10n = await open(tester, 'en');
      final before = stateOf(tester);
      await tester.tap(find.byTooltip(l10n.macroAdd));
      await settle(tester);
      final chicken = foodLabel(l10n, 'chickenBreastRaw', '');
      await tester.tap(find.bySemanticsLabel(l10n.foodAddThis(chicken)));
      await reaches(tester, 180);
      await settle(tester);
      final header = find.byType(TodayHeader, skipOffstage: false);
      expect(
        identical(tester.widget<TodayHeader>(header).state, before),
        isTrue,
      );
      await tapText(tester, l10n.commonDone);
      expect(stateOf(tester).eaten.kcal, 180);
    });

    testWidgets('an entry is changed, deleted and brought back', (
      tester,
    ) async {
      final l10n = await open(tester, 'it');
      await tester.runAsync(
        () => bodyOf(tester).saveEntry(
          FoodEntry.of(
            foodCatalog.firstWhere((food) => food.key == 'egg'),
            100,
            day: DailyHabits.keyOf(DateTime.now()),
            name: 'Uovo',
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.byType(MacroTile));
      await settle(tester);
      // The middle of the square is its ring and number.
      expect(find.byType(MacrosScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      final egg = foodLabel(l10n, 'egg', '');
      await tapText(tester, egg);
      await type(tester, {0: '150'});
      await tapText(tester, l10n.commonSave);
      await reaches(tester, 214.5);

      await tapText(tester, egg);
      await tapText(tester, l10n.commonDelete);
      await reaches(tester, 0);
      expect(find.text(l10n.macroEmpty), findsOneWidget);
      // The bar with Undo slides in.
      await settle(tester);
      await tapText(tester, l10n.backupsUndo);
      await reaches(tester, 214.5);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a food of one’s own is kept, and asks how much', (
      tester,
    ) async {
      final l10n = await open(tester, 'it');
      await tester.tap(find.byTooltip(l10n.macroAdd));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'Skyr');
      await settle(tester);
      expect(find.text(l10n.foodNoMatch), findsOneWidget);
      await tapText(tester, l10n.foodNew);

      // The name is there already; 120 g can't be in 100 g.
      await type(tester, {2: '60', 3: '60', 4: '0'});
      await tapText(tester, l10n.commonSave);
      expect(find.text(l10n.foodTooMuch), findsOneWidget);
      await type(tester, {2: '11', 3: '4', 4: '0,2'});
      await settle(tester);
      expect(find.text(l10n.foodKcalFromMacros('62')), findsOneWidget);
      await tapText(tester, l10n.commonSave);
      await waitFor(tester, () => bodyOf(tester).foods.isNotEmpty);
      expect(bodyOf(tester).foods.single.per.kcal, closeTo(61.8, .01));
      await settle(tester);

      await type(tester, {0: '200'});
      await tapText(tester, l10n.commonAdd);
      await reaches(tester, 123.6);
      expect(today(tester).protein, closeTo(22, .01));
      // Back without the keyboard, which would cover the day's bar.
      expect(tester.testTextInput.isVisible, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('only numbers: the kcal alone will do', (tester) async {
      final l10n = await open(tester, 'en');
      await tester.tap(find.byTooltip(l10n.macroAdd));
      await settle(tester);
      await tapText(tester, l10n.foodNumbers);
      await tapText(tester, l10n.commonSave);
      expect(find.text(l10n.measureInvalid), findsOneWidget);
      await type(tester, {1: '900'});
      await tapText(tester, l10n.commonSave);
      await reaches(tester, 900);
      expect(today(tester).protein, 0);
    });

    for (final language in ['en', 'it']) {
      testWidgets('a meal is saved, logged twice over, and a day copied, in '
          '$language', (tester) async {
        final l10n = await open(tester, language);
        final now = DateTime.now();
        final before = DailyHabits.keyOf(addDays(now, -1));
        await tester.runAsync(
          () => bodyOf(tester).addEntries([
            for (final key in ['oats', 'milkWhole'])
              FoodEntry.of(
                foodCatalog.firstWhere((food) => food.key == key),
                100,
                day: before,
                name: key,
                slot: MealSlot.breakfast,
              ),
          ]),
        );
        await settle(tester);
        final once = bodyOf(tester).macrosOn(addDays(now, -1)).kcal;
        await tester.tap(find.byType(MacroTile));
        await settle(tester);
        expect(tester.takeException(), isNull);

        // An empty day offers the one before.
        final same = find.text(l10n.mealCopyDay);
        await tester.ensureVisible(same);
        await settle(tester, rounds: 2);
        await tester.tap(same);
        await reaches(tester, once);
        await settle(tester);
        expect(find.text(l10n.mealBreakfast), findsOneWidget);
        expect(tester.takeException(), isNull);

        final save = find.byTooltip(l10n.mealSave);
        await tester.ensureVisible(save);
        await settle(tester, rounds: 2);
        await tester.tap(save);
        await settle(tester);
        await tester.enterText(find.byType(TextFormField), 'Porridge');
        await tapText(tester, l10n.commonSave);
        await waitFor(tester, () => bodyOf(tester).meals.isNotEmpty);
        await settle(tester);

        final add = find.byTooltip(l10n.mealAddTo(l10n.mealBreakfast));
        await tester.ensureVisible(add);
        await settle(tester, rounds: 2);
        await tester.tap(add);
        await settle(tester);
        expect(find.text(l10n.mealsSaved), findsOneWidget);
        await tapText(tester, l10n.mealSnacks);
        await tapText(tester, 'Porridge');
        await tapText(tester, '2 ×');
        expect(tester.takeException(), isNull);
        await tapText(tester, l10n.commonAdd);
        await reaches(tester, once * 3);
        final slots = {
          for (final entry in bodyOf(tester).eatenOn(now)) entry.slot,
        };
        expect(slots, {MealSlot.breakfast, MealSlot.snacks});
        expect(tester.takeException(), isNull);
      });

      testWidgets('protein and fibre only: no kcal anywhere, in $language', (
        tester,
      ) async {
        final l10n = await open(tester, language);
        await tester.runAsync(() async {
          await bodyOf(tester).saveEntry(
            FoodEntry.of(
              foodCatalog.firstWhere((food) => food.key == 'oats'),
              100,
              day: DailyHabits.keyOf(DateTime.now()),
              name: 'Oats',
              slot: MealSlot.lunch,
            ),
          );
          await tester
              .element(find.byType(BodyScene))
              .read<UserProvider>()
              .updateBody((b) => b.copyWith(hideCalories: true));
        });
        await settle(tester);
        final kcal = find.textContaining('kcal');
        expect(kcal, findsNothing);
        await tester.tap(find.byType(MacroTile));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(kcal, findsNothing);
        expect(find.text(l10n.macroFiber), findsOneWidget);
        await tester.tap(find.byTooltip(l10n.macroTargets));
        await settle(tester);
        expect(kcal, findsNothing);
        // Not the 140 g that is there: saved as it is, it stays worked out.
        expect(find.widgetWithText(TextFormField, '140'), findsOneWidget);
        await type(tester, {0: '145'});
        await tapText(tester, l10n.commonSave);
        final user = tester
            .element(find.byType(MacrosScreen))
            .read<UserProvider>();
        await waitFor(tester, () => user.body.macroTargets?.protein == 145);
        await settle(tester);

        await tapText(tester, l10n.macroAdd);
        expect(find.textContaining('kcal'), findsNothing);
        await tapText(tester, l10n.foodNumbers);
        expect(kcal, findsNothing);
        await type(tester, {1: '30', 2: '10', 3: '5', 4: '4'});
        await tapText(tester, l10n.commonSave);
        // 379, and 4 x 30 + 4 x 10 + 9 x 5 + 2 x 4.
        await reaches(tester, 379 + 213);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the protein alone changes no hidden number it needn’t', (
      tester,
    ) async {
      final l10n = await open(tester, 'en');
      final user = tester.element(find.byType(BodyScene)).read<UserProvider>();
      await tester.runAsync(
        () => user.updateBody(
          (b) => b.copyWith(
            macroTargets: () =>
                const MacroTargets(kcal: 2300, protein: 150, fat: 100),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.byType(MacroTile));
      await settle(tester);
      await tester.tap(find.byTooltip(l10n.macroTargets));
      await settle(tester);
      // The energy is cleared, then hidden: the field is gone, not the target.
      await type(tester, {0: '', 1: '160'});
      await tapText(tester, l10n.macroQuiet);
      await tapText(tester, l10n.commonSave);
      (int, int, int)? own() => switch (user.body.macroTargets) {
        final targets? => (targets.kcal, targets.protein, targets.fat),
        null => null,
      };
      await waitFor(tester, () => own()?.$2 == 160);
      expect(own(), (2300, 160, 100));
      await settle(tester);

      // More protein than the hidden energy has room for: it makes room, and
      // says nothing of fields that aren't there.
      await tester.tap(find.byTooltip(l10n.macroTargets));
      await settle(tester);
      await type(tester, {0: '400'});
      await tapText(tester, l10n.commonSave);
      await waitFor(tester, () => own()?.$2 == 400);
      expect(own(), (2500, 400, 100));
      expect(find.text(l10n.macroTargetsTooMuch), findsNothing);
    });

    for (final language in ['en', 'it']) {
      testWidgets('the logs say what is used; the target waits for a yes, in '
          '$language', (tester) async {
        // Eight weeks on 2,200 kcal, 0.7 kg down in each: 2,970 are used, not the
        // 2,600 of the formula.
        final monday = startOfWeek(DateTime.now());
        await tester.runAsync(() async {
          for (var i = 56; i >= 1; i--) {
            final day = addDays(monday, -i);
            await db.insert('weight_entries', {
              'weight': 80 - (56 - i) * .1,
              'date': day.add(const Duration(hours: 7)).toIso8601String(),
            });
            await db.insert('food_entries', {
              'day': DailyHabits.keyOf(day),
              'name': 'All of it',
              'kcal': 2200,
              'protein': 150,
              'carbs': 200,
              'fat': 80,
            });
          }
        });
        final l10n = await open(tester, language);
        final state = stateOf(tester);
        expect(state.energyEstimate!.maintenance, closeTo(2970, 5));
        // 8% more, for muscle.
        final better = state.betterKcal!;
        expect(better, 3200);
        expect(state.settings.macroTargets, isNull);

        final user = tester
            .element(find.byType(BodyScene))
            .read<UserProvider>();
        await openTab(tester, l10n.bodyTabPlan);
        final use = find.byType(FilledButton, skipOffstage: false).last;
        await tester.scrollUntilVisible(
          find.text(l10n.energyTitle, skipOffstage: false),
          600,
          scrollable: find.byType(Scrollable).at(1),
        );
        await tester.drag(find.byType(ListView).first, const Offset(0, -500));
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text(l10n.energyNote), findsOneWidget);
        await tester.tap(use);
        await waitFor(tester, () => user.body.macroTargets?.kcal == 3200);
        await settle(tester);
        await tapText(tester, l10n.backupsUndo);
        await waitFor(tester, () => user.body.macroTargets == null);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('with too little logged it says what is missing; not asked, '
        'it says nothing', (tester) async {
      final l10n = await open(tester, 'it');
      await tester.runAsync(logBody);
      await tester.runAsync(() => bodyOf(tester).refresh());
      expect(stateOf(tester).energyEstimate, isNull);
      await tester.tap(find.byType(MacroTile));
      await settle(tester);
      final title = find.text(l10n.energyTitle, skipOffstage: false);
      expect(title, findsOneWidget);
      expect(find.text(l10n.bodySetsOf(0, 10)), findsOneWidget);
      expect(find.text(l10n.bodySetsOf(4, 4)), findsOneWidget);
      expect(tester.takeException(), isNull);
      final user = tester.element(title).read<UserProvider>();
      for (final change in <BodySettings Function(BodySettings)>[
        (b) => b.copyWith(adaptiveEnergy: false),
        (b) => b.copyWith(adaptiveEnergy: true, hideCalories: true),
        (b) => b.copyWith(
          hideCalories: false,
          birthYear: () => DateTime.now().year - 16,
        ),
      ]) {
        await tester.runAsync(() => user.updateBody(change));
        await settle(tester, rounds: 2);
        expect(title, findsNothing);
      }
    });

    /// A day of 2,300 kcal and the weight that morning, [ago] days ago.
    Future<void> logDay(int ago, {bool weighed = true}) async {
      final day = addDays(startOfDay(DateTime.now()), -ago);
      if (weighed) {
        await db.insert('weight_entries', {
          'weight': 80.0,
          'date': day.add(const Duration(hours: 7)).toIso8601String(),
        });
      }
      await db.insert('food_entries', {
        'day': DailyHabits.keyOf(day),
        'name': 'All of it',
        'kcal': 2300,
        'protein': 150,
        'carbs': 200,
        'fat': 80,
      });
    }

    testWidgets('all counted but no figure yet: it says why', (tester) async {
      // Twelve days of food, but the weigh-ins are of this week only.
      await tester.runAsync(() async {
        for (var ago = 12; ago >= 1; ago--) {
          await logDay(ago, weighed: ago <= 4);
        }
      });
      final l10n = await open(tester, 'it');
      final progress = stateOf(tester).energySoFar!;
      expect((progress.foodDays, progress.isEnough), (12, false));
      expect(progress.weighIns, greaterThanOrEqualTo(4));
      await tester.tap(find.byType(MacroTile));
      await settle(tester);
      expect(
        find.text(l10n.energySpan(14 - progress.span), skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.text(l10n.energyOnMonday, skipOffstage: false),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('an estimate from weeks ago says which weeks', (tester) async {
      // Eight weeks logged, then nothing for the last three.
      final monday = startOfWeek(DateTime.now());
      final last = daysBetween(monday, DateTime.now()) + 21;
      await tester.runAsync(() async {
        for (var ago = last + 56; ago > last; ago--) {
          await logDay(ago);
        }
      });
      final l10n = await open(tester, 'it');
      final estimate = stateOf(tester).energyEstimate!;
      expect(estimate.until, lessThan(epochDay(monday)));
      final until = addDays(monday, estimate.until - 1 - epochDay(monday));
      await tester.tap(find.byType(MacroTile));
      await settle(tester);
      expect(
        find.textContaining(
          'fino al ${L10nFormat.monthDay(until)} ',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      expect(l10n.energyWhyUntil('x', 10, '1', '2'), contains('fino al x '));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the carbs follow the workouts when asked to', (tester) async {
      final l10n = await open(tester, 'en');
      final base = stateOf(tester).macroTargets!;
      await tester.runAsync(
        () => tester
            .element(find.byType(BodyScene))
            .read<UserProvider>()
            .updateBody((b) => b.copyWith(macroCycling: true)),
      );
      await settle(tester);
      final state = stateOf(tester);
      final now = DateTime.now();
      // The seeded workouts are three days apart, the last three days ago.
      final trained = state.macroTargetsOn(addDays(now, -3))!;
      final rest = state.macroTargetsOn(now)!;
      expect(trained.kcal, greaterThan(base.kcal));
      expect(rest.kcal, lessThan(base.kcal));
      expect(rest.kcal, greaterThanOrEqualTo(state.leastKcal));
      expect((trained.protein, trained.fat), (base.protein, base.fat));
      await tester.tap(find.byType(MacroTile));
      await settle(tester);
      expect(
        find.textContaining(l10n.macroCycleRest('').split('.').first),
        findsOneWidget,
      );
    });

    // Plan 13, A7.
    testWidgets('Save with nothing changed leaves the targets worked out', (
      tester,
    ) async {
      final l10n = await open(tester, 'en');
      final suggested = stateOf(tester).macroTargets!;
      await tester.tap(find.byType(MacroTile));
      await settle(tester);
      for (final typed in [
        <int, String>{},
        // Changed and put back.
        {0: '2222', 1: '${suggested.protein}'},
      ]) {
        await tester.tap(find.byTooltip(l10n.macroTargets));
        await settle(tester);
        await type(tester, typed);
        if (typed.isNotEmpty) await type(tester, {0: '${suggested.kcal}'});
        await tapText(tester, l10n.commonSave);
        await settle(tester);
        expect(find.text(l10n.macroTargetsHint), findsNothing);
        expect(
          find.text(l10n.macroTargetsOwn, skipOffstage: false),
          findsNothing,
        );
      }
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await settle(tester);
      expect(stateOf(tester).settings.macroTargets, isNull);
    });

    testWidgets('own targets are used everywhere, and given back', (
      tester,
    ) async {
      final l10n = await open(tester, 'it');
      final suggested = stateOf(tester).macroTargets!;
      await tester.tap(find.byType(MacroTile));
      await settle(tester);
      await tester.tap(find.byTooltip(l10n.macroTargets));
      await settle(tester);
      // More protein and fat than energy.
      await type(tester, {0: '1500', 1: '200', 2: '100'});
      await tapText(tester, l10n.commonSave);
      expect(find.text(l10n.macroTargetsTooMuch), findsOneWidget);
      await type(tester, {0: '2300', 1: '150', 2: '70'});
      expect(find.text(l10n.macroTargetsCarbs('268')), findsOneWidget);
      await tapText(tester, l10n.commonSave);
      final left = find.text(l10n.macroLeft('2.300'));
      await waitFor(tester, () => left.evaluate().isNotEmpty);
      expect(find.text(l10n.macroOf('0', '268')), findsOneWidget);
      expect(tester.takeException(), isNull);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await settle(tester);
      expect(stateOf(tester).proteinTarget, 150);
      await openTab(tester, l10n.bodyTabPlan);
      expect(
        find.text(l10n.macroTargetsKcal, skipOffstage: false),
        findsOneWidget,
      );
      await openTab(tester, l10n.bodyTabToday);

      await tester.tap(find.byType(MacroTile));
      await settle(tester);
      await tester.tap(find.byTooltip(l10n.macroTargets));
      await settle(tester);
      await tapText(tester, l10n.macroTargetsSuggested);
      final own = find.text(l10n.macroTargetsOwn, skipOffstage: false);
      await waitFor(tester, () => own.evaluate().isEmpty);
      navigator.pop();
      await settle(tester);
      expect(stateOf(tester).macroTargets!.kcal, suggested.kcal);
      expect(stateOf(tester).settings.macroTargets, isNull);
    });

    testWidgets('a day before can be picked and filled in', (tester) async {
      final l10n = await open(tester, 'en');
      await tester.tap(find.byType(MacroTile));
      await settle(tester);
      final back = find.byTooltip(l10n.macroWeekBefore);
      await tester.ensureVisible(back);
      await settle(tester);
      await tester.tap(back);
      await settle(tester);
      final now = DateTime.now();
      final sunday = addDays(startOfWeek(now), -1);
      final label = dayLabel(l10n, sunday);
      expect(find.text(label, skipOffstage: false), findsOneWidget);
      await tester.ensureVisible(find.text(l10n.macroAdd));
      await settle(tester);
      await tapText(tester, l10n.macroAdd);
      final beef = find.bySemanticsLabel(
        l10n.foodAddThis(foodLabel(l10n, 'chickenBreastRaw', '')),
      );
      await tester.tap(beef);
      await settle(tester);
      await reaches(tester, 180, on: sunday);
      expect(today(tester).kcal, 0);
    });
  });

  // Plan 13, release C.
  for (final language in ['en', 'it']) {
    testWidgets('the energy over time, with a gap where little was logged, in '
        '$language', (tester) async {
      final monday = startOfWeek(DateTime.now());
      await tester.runAsync(() async {
        for (var i = 170; i >= 1; i--) {
          final day = addDays(monday, -i);
          await db.insert('weight_entries', {
            'weight': 80.0,
            'date': day.add(const Duration(hours: 7)).toIso8601String(),
          });
          if (i > 60 && i <= 110) continue;
          await db.insert('food_entries', {
            'day': DailyHabits.keyOf(day),
            'name': 'All of it',
            'kcal': 2400,
            'protein': 150,
            'carbs': 200,
            'fat': 80,
          });
        }
      });
      final l10n = await open(tester, language, page: const MacrosScreen());
      final title = find.text(l10n.energyOverTime, skipOffstage: false);
      await tester.ensureVisible(title);
      await settle(tester);
      expect(tester.takeException(), isNull);
      final chart = tester.widget<PanelChart>(find.byType(PanelChart));
      expect(chart.series.map((each) => each.name), [
        l10n.energyLineUsed,
        l10n.energyLineEaten,
      ]);
      final points = chart.series.first.points;
      expect(points.last.day, epochDay(monday));
      final drawn = tester
          .widget<LineChart>(find.byType(LineChart))
          .data
          .lineBarsData
          .first
          .spots;
      expect(drawn.where((spot) => spot.isNull()), hasLength(1));
      expect(drawn, hasLength(points.length + 1));

      final user = tester.element(title).read<UserProvider>();
      await tester.runAsync(
        () => user.updateBody((b) => b.copyWith(hideCalories: true)),
      );
      await settle(tester, rounds: 2);
      expect(title, findsNothing);
    });

    testWidgets('the weight against the waist, and not under 18, in '
        '$language', (tester) async {
      await tester.runAsync(() async {
        await db.delete('body_measurements');
        final now = DateTime.now();
        for (final (cm, days) in [(90.0, 70), (86.0, 1)]) {
          for (final type in ['waist', 'chest']) {
            await db.insert('body_measurements', {
              'type': type,
              'value': cm,
              'date': now.subtract(Duration(days: days)).toIso8601String(),
            });
          }
        }
        for (var days = 71; days >= 1; days -= 5) {
          await db.insert('weight_entries', {
            'weight': 78.0,
            'date': now.subtract(Duration(days: days)).toIso8601String(),
          });
        }
      });
      final l10n = await open(tester, language);
      await openTab(tester, l10n.bodyTabProgress);
      final line = find.text(
        l10n.weightWaist(10, l10n.changeSteady('0 kg'), '−4 cm'),
        skipOffstage: false,
      );
      final meaning = find.text(l10n.weightWaistRecomp, skipOffstage: false);
      expect(line, findsOneWidget);
      expect(meaning, findsOneWidget);
      // About the waist only.
      final chest = find.descendant(
        of: find.byType(GirthsCard),
        matching: find.text(l10n.measureChest),
      );
      await tester.ensureVisible(chest);
      await settle(tester);
      await tester.tap(chest);
      await settle(tester);
      expect(line, findsNothing);
      final waist = find.descendant(
        of: find.byType(GirthsCard),
        matching: find.text(l10n.measureWaist),
      );
      await tester.tap(waist);
      await settle(tester);
      expect(line, findsOneWidget);
      expect(tester.takeException(), isNull);
      final user = tester.element(waist).read<UserProvider>();
      await tester.runAsync(
        () => user.updateBody(
          (b) => b.copyWith(birthYear: () => DateTime.now().year - 16),
        ),
      );
      await settle(tester);
      expect(line, findsNothing);
      expect(meaning, findsNothing);
    });

    testWidgets('the meals with enough protein, kcal hidden or not, in '
        '$language', (tester) async {
      Future<void> eat(double protein, String? slot) => db.insert(
        'food_entries',
        {
          'day': DailyHabits.keyOf(DateTime.now()),
          'name': 'Food',
          'kcal': 300,
          'protein': protein,
          'carbs': 0,
          'fat': 0,
          'mealSlot': slot,
        },
      );
      await tester.runAsync(() async {
        await eat(20, 'lunch');
        await eat(15, 'lunch');
        await eat(10, 'dinner');
      });
      final l10n = await open(tester, language, page: const MacrosScreen());
      final one = find.text(l10n.proteinMeals(1, 30), skipOffstage: false);
      expect(one, findsOneWidget);
      final partial = find.text(
        l10n.proteinMealsPartial,
        skipOffstage: false,
      );
      expect(partial, findsNothing);
      final element = tester.element(find.byType(MacrosScreen));
      final user = element.read<UserProvider>();
      final body = element.read<BodyProvider>();
      await tester.runAsync(() async {
        await user.updateBody((b) => b.copyWith(hideCalories: true));
        await eat(80, null);
        await body.refresh();
      });
      await settle(tester);
      expect(one, findsOneWidget);
      expect(partial, findsOneWidget);
      expect(tester.takeException(), isNull);
      // Nothing about a day that falls short.
      await tester.runAsync(() async {
        await db.delete('food_entries');
        await eat(10, 'lunch');
        await body.refresh();
      });
      await settle(tester);
      expect(find.textContaining('30 g', skipOffstage: false), findsNothing);
    });

    testWidgets('sleep on training days and rest days, in $language', (
      tester,
    ) async {
      // The workouts of the set-up: every third day, eight in all.
      await tester.runAsync(() async {
        final now = DateTime.now();
        for (var days = 40; days >= 1; days--) {
          final trained = days >= 3 && days <= 24 && days % 3 == 0;
          await db.insert('daily_habits', {
            'day': DailyHabits.keyOf(addDays(now, -days)),
            'sleep': trained ? 7.6 : 7.1,
          });
        }
      });
      final l10n = await open(tester, language);
      await openTab(tester, l10n.bodyTabProgress);
      final title = find.text(l10n.habitTrainingTitle, skipOffstage: false);
      await waitFor(tester, () => title.evaluate().isNotEmpty);
      final separator = language == 'it' ? ',' : '.';
      expect(
        find.text(
          l10n.habitTrainingSplit(
            l10n.bodyHabitSleep,
            '7${separator}6 h',
            '7${separator}1 h',
          ),
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('opposite muscles: a tap goes up to the one with fewer, in '
        '$language', (tester) async {
      final l10n = await open(tester, language);
      await openTab(tester, l10n.bodyTabProgress);
      final card = find.byType(BalanceCard, skipOffstage: false);
      expect(card, findsOneWidget);
      expect(find.text(l10n.balanceTitle, skipOffstage: false), findsOneWidget);
      final quads = find.text(l10n.regionHamstrings, skipOffstage: false).last;
      await tester.ensureVisible(quads);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expectButtonsArePressable(tester);
      final list = tester.widget<ListView>(find.byType(ListView).first);
      expect(list.controller!.offset, greaterThan(0));
      await tester.tap(quads);
      await settle(tester);
      expect(list.controller!.offset, 0);
      expect(find.byType(BottomSheet), findsNothing);
    });
  }

  testWidgets('no sets in a month: no card of opposite muscles', (
    tester,
  ) async {
    await tester.runAsync(() => db.delete('exercise_sets'));
    final l10n = await open(tester, 'en');
    await openTab(tester, l10n.bodyTabProgress);
    expect(find.text(l10n.balanceTitle, skipOffstage: false), findsNothing);
  });

  testWidgets('the photo before: in the corner, over this one, away', (
    tester,
  ) async {
    final photos = (await tester.runAsync(() => BodyPhotoStore().load()))!;
    final fronts = photos.where((p) => p.view == PhotoView.front).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    Widget editor(BodyPhoto? previous) => PhotoEditorScreen(
      photo: fronts.first,
      previous: previous,
      store: BodyPhotoStore(),
      heightCm: 179,
      lengthUnit: 'cm',
    );
    final l10n = await open(tester, 'it', page: editor(fronts.last));
    final before = find.bySemanticsLabel(
      RegExp('^${l10n.bodyPhotoPrevious}\n'),
    );
    Finder ghost() => find.byWidgetPredicate(
      (w) => w is Image && w.opacity?.value == .3,
    );
    expect(ghost(), findsNothing);
    expect(before, findsOneWidget);

    await tester.tap(find.byTooltip(l10n.bodyPhotoGhostCorner));
    await settle(tester);
    expect(ghost(), findsOneWidget);
    // The points of the two are the same here: one lies on the other.
    final picture = find.byType(Image).first;
    expect(
      tester.getRect(ghost()).width,
      closeTo(tester.getRect(picture).width, .01),
    );
    final top = tester.getRect(ghost()).top;

    // Away while a point is held; then on the new head.
    final head = find.bySemanticsLabel(l10n.bodyPointHead);
    final drag = await tester.startGesture(tester.getCenter(head));
    await tester.pump();
    await drag.moveBy(const Offset(0, 40));
    await tester.pump();
    expect(ghost(), findsNothing);
    await drag.up();
    await settle(tester);
    expect(tester.getRect(ghost()).top, greaterThan(top + 10));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip(l10n.bodyPhotoGhostOver));
    await settle(tester);
    expect(ghost(), findsNothing);
    expect(before, findsNothing);
    await tester.tap(find.byTooltip(l10n.bodyPhotoGhostOff));
    await settle(tester);
    expect(before, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await open(tester, 'it', page: editor(null));
    expect(find.byTooltip(l10n.bodyPhotoGhostCorner), findsNothing);
    expect(ghost(), findsNothing);
  });
}
