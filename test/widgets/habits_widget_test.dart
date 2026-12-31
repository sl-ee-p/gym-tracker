// The habits widget for the home screen (plan 13, E2): what is on it, by the
// rules of Home's Body card, and that it fits a picture of a fixed size.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/food/macros.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/body_settings.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/models/habit_definition.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/body/habit_icon.dart';
import 'package:gym_app/widgets/body/macro_ring.dart';
import 'package:gym_app/widgets/habits_widget_sync.dart';
import 'package:gym_app/widgets/home_widget_habits_canvas.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the picture', () {
    HabitsGlance glance({String? score = '100', bool macros = true}) =>
        HabitsGlance(
          day: 'mer 30 set',
          score: score,
          scoreOf: 'su 100',
          habits: [
            for (final (habit, amount) in [
              (Habit.water, '12,5 bicch.'),
              (Habit.sleep, '10,5 h'),
              (Habit.steps, '125.200'),
            ])
              (
                habit: HabitDefinition.ofCore(habit),
                progress: .5,
                amount: amount,
              ),
          ],
          macros: macros
              ? (
                  progress: const {Macro.protein: .5},
                  isProteinOnly: false,
                  amount: '12.350 kcal',
                )
              : null,
        );

    // As HomeWidget.renderFlutterWidget lays it out: no theme and no app
    // above it, and loose constraints, so an overflow shows.
    Future<void> pump(
      WidgetTester tester,
      HabitsGlance glance,
      ThemeData theme,
    ) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: HomeWidgetHabitsCanvas(theme: theme, glance: glance),
        ),
      ),
    );

    testWidgets('fits, in both themes, and waits for nothing', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        for (final each in [
          glance(),
          glance(score: null),
          glance(macros: false),
          const HabitsGlance(day: 'mer 30 set', habits: []),
        ]) {
          // Off the tree first: the picture is always drawn from nothing.
          await tester.pumpWidget(const SizedBox());
          await pump(tester, each, theme);
          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(find.byType(HomeWidgetHabitsCanvas)),
            HomeWidgetHabitsCanvas.logicalSize,
          );
          expect(tester.hasRunningAnimations, isFalse);
          for (final text in tester.widgetList<Text>(find.byType(Text))) {
            expect(text.style?.fontFamily, isNull, reason: '${text.data}');
          }
        }
      }
    });

    testWidgets('no score and no macros leave no trace', (tester) async {
      await pump(tester, glance(score: null, macros: false), AppTheme.light());
      expect(find.text('su 100'), findsNothing);
      expect(find.byType(MacroRing), findsNothing);
      expect(find.byType(HabitIcon), findsNWidgets(3));
    });

    test('is drawn again only when something on it changed', () {
      expect(glance().identity, glance().identity);
      expect(glance().identity, isNot(glance(score: '99').identity));
      expect(glance().identity, isNot(glance(macros: false).identity));
    });
  });

  group('what is on it', () {
    late Directory tempDir;
    late Database db;
    late UserProvider user;
    late BodyProvider body;
    final calls = <MethodCall>[];

    const channel = MethodChannel('home_widget');

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return call.method == 'getInstalledWidgets' ? <Object>[] : true;
          });
      tempDir = Directory.systemTemp.createTempSync('gym_app_habits_widget');
      db = await DatabaseHelper().openDatabaseAt(
        p.join(tempDir.path, 'gym_tracker.db'),
      );
      DatabaseHelper.setDatabaseForTesting(db);
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      tempDir.deleteSync(recursive: true);
      AppLocale.reset();
    });

    Future<BuildContext> open(
      WidgetTester tester,
      BodySettings Function(BodySettings) settings, {
      String language = 'en',
      bool load = true,
    }) async {
      user = UserProvider();
      body = BodyProvider();
      final exercises = ExerciseProvider();
      final workouts = WorkoutProvider();
      await tester.runAsync(() async {
        await user.initialize();
        await user.updateBody(settings);
        await exercises.initialize();
        await workouts.initialize();
        if (!load) return;
        await body.refresh();
        await body.setHabit(HabitDefinition.ofCore(Habit.water), 5);
      });
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: user),
            ChangeNotifierProvider.value(value: exercises),
            ChangeNotifierProvider.value(value: workouts),
            ChangeNotifierProvider.value(value: body),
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
            home: const HabitsWidgetSync(child: Placeholder()),
          ),
        ),
      );
      await tester.pump();
      return tester.element(find.byType(Placeholder));
    }

    BodySettings adult(BodySettings body) =>
        body.copyWith(birthYear: () => 1990);

    testWidgets('an adult: habits, score and macros, dated', (tester) async {
      final context = await open(tester, adult);
      final glance = habitsGlanceOf(context);
      expect([for (final each in glance.habits) each.habit.core], Habit.values);
      expect(glance.habits.first.amount, '5 glasses');
      expect(glance.habits.first.progress, closeTo(5 / 8, .001));
      expect(glance.score, isNotNull);
      expect(glance.macros!.amount, '0 kcal');
      expect(glance.day, contains('${BodyProvider.now().day}'));
      expect(glance.day, isNot(contains('Today')));
      expect(glance.spoken, matches(r'\d of 100\.'));
      expect(glance.spoken, contains('Water: 5 glasses'));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('no kcal anywhere with calories hidden', (tester) async {
      final context = await open(
        tester,
        (body) => adult(body).copyWith(hideCalories: true),
        language: 'it',
      );
      final glance = habitsGlanceOf(context);
      expect(glance.macros!.isProteinOnly, isTrue);
      expect(glance.macros!.amount, '0 g');
      expect(glance.identity.toString(), isNot(contains('kcal')));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('no score when it is hidden', (tester) async {
      final context = await open(
        tester,
        (body) => adult(body).copyWith(hideDayScore: true),
      );
      final glance = habitsGlanceOf(context);
      expect(glance.score, isNull);
      expect(glance.spoken, isNot(matches(r'\d of 100\.')));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('under 18: no macros', (tester) async {
      final context = await open(
        tester,
        (body) => body.copyWith(birthYear: () => DateTime.now().year - 15),
      );
      final glance = habitsGlanceOf(context);
      expect(glance.macros, isNull);
      expect(glance.spoken, isNot(contains('protein')));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('with no such widget placed nothing is read for it', (
      tester,
    ) async {
      await open(tester, adult, load: false);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(HabitsWidgetSync.pause * 2);
      expect([for (final call in calls) call.method], ['getInstalledWidgets']);
      expect(body.isLoaded, isFalse);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
