// Plan 13 A6 (roadmap P4-M6): KeyLiftsCard UI in EN & IT on a 360 dp phone
// (1.0x and 1.3x text scale), units (kg/lbs), formatLoad (BW/assisted),
// locked periods with unlock dates, pin sheet + reset to auto, row navigation
// to ExerciseProgressTab, and expectButtonsArePressable.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/l10n_format.dart';
import 'package:gym_app/l10n/load_format.dart';
import 'package:gym_app/metrics/key_lifts.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/analytics/key_lifts_card.dart';
import 'package:gym_app/screens/analytics/week_over_week_card.dart';
import 'package:gym_app/screens/progress_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/key_lifts_store.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/utils/app_date.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/tappable.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  tearDown(AppLocale.reset);

  /// The card keeps each value on one line.
  String unbroken(String value) => value.replaceAll(' ', '\u00a0');

  KeyLiftsReport sampleReport() {
    final now = DateTime(2026, 12, 31, 12);
    // First workout 3 Jun 2026: 3m and 6m unlocked; 12m locked until 3 Jun 2027.
    final first = DateTime(2026, 6, 3, 18);
    const bench = KeyLiftExercise(id: 1, name: 'Bench Press');
    const lateral = KeyLiftExercise(id: 2, name: 'Lateral Raises');
    const pullups = KeyLiftExercise(
      id: 3,
      name: 'Pull-ups',
      loadType: LoadType.bodyweight,
    );
    const dips = KeyLiftExercise(
      id: 4,
      name: 'Assisted Dips',
      loadType: LoadType.assisted,
    );
    const splitSquat = KeyLiftExercise(
      id: 5,
      name: 'Bulgarian Split Squat',
      repsBothSides: true,
    );
    const curl = KeyLiftExercise(id: 6, name: 'Bicep Curls');

    KeyLiftSession s(int id, DateTime date, double? w, int r) => KeyLiftSession(
      workoutId: id,
      date: date,
      sets: [KeyLiftSet(weightKg: w, reps: r)],
    );

    return computeKeyLifts(
      firstWorkoutDate: first,
      now: now,
      exercises: const {
        1: bench,
        2: lateral,
        3: pullups,
        4: dips,
        5: splitSquat,
        6: curl,
      },
      pinnedIds: const [1, 2, 3, 4, 5, 6],
      sessionsByExercise: {
        1: [
          s(1, DateTime(2026, 9, 15), 95, 8),
          s(2, DateTime(2026, 9, 25), 100, 8),
          s(3, DateTime(2026, 12, 18), 105, 8),
          s(4, DateTime(2026, 12, 28), 110, 8),
        ],
        2: [
          s(11, DateTime(2026, 9, 15), 10, 15),
          s(12, DateTime(2026, 9, 25), 10, 16),
          s(13, DateTime(2026, 12, 18), 10, 17),
          s(14, DateTime(2026, 12, 28), 10, 19),
        ],
        3: [
          s(21, DateTime(2026, 9, 15), 0.1, 8),
          s(22, DateTime(2026, 9, 25), 0.0, 10),
          s(23, DateTime(2026, 12, 18), 10, 6),
          s(24, DateTime(2026, 12, 28), 10, 8),
        ],
        4: [
          s(31, DateTime(2026, 9, 15), 35, 8),
          s(32, DateTime(2026, 9, 25), 30, 8),
          s(33, DateTime(2026, 12, 18), 25, 8),
          s(34, DateTime(2026, 12, 28), 20, 8),
        ],
        5: [
          s(41, DateTime(2026, 9, 15), 40, 16),
          s(42, DateTime(2026, 9, 25), 40, 18),
          s(43, DateTime(2026, 12, 18), 45, 18),
          s(44, DateTime(2026, 12, 28), 45, 20),
        ],
        // Only 1 session in "then" -> Not enough then.
        6: [
          s(51, DateTime(2026, 9, 25), 15, 10),
          s(52, DateTime(2026, 12, 18), 17.5, 10),
          s(53, DateTime(2026, 12, 28), 17.5, 12),
        ],
      },
    );
  }

  for (final locale in const ['en', 'it']) {
    for (final textScale in const [1.0, 1.3]) {
      testWidgets(
        '[$locale, scale $textScale] renders all lift kinds at 360 dp without overflow and buttons are pressable',
        (tester) async {
          tester.view.physicalSize = const Size(1080, 2340);
          tester.view.devicePixelRatio = 3;
          tester.platformDispatcher.textScaleFactorTestValue = textScale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          final errors = <FlutterErrorDetails>[];
          final previousOnError = FlutterError.onError;
          FlutterError.onError = errors.add;
          addTearDown(() => FlutterError.onError = previousOnError);

          int? openedId;
          final report = sampleReport();

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              locale: Locale(locale),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) {
                AppLocale.update(Localizations.localeOf(context));
                return child!;
              },
              home: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    KeyLiftsCard(
                      report: report,
                      weightUnit: 'kg',
                      pinnedIds: const [1, 2, 3, 4, 5, 6],
                      onOpenExercise: (id) => openedId = id,
                      onSavePins: (_) async {},
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final l10n = lookupAppLocalizations(Locale(locale));
          expect(find.text(l10n.analyticsKeyLifts), findsOneWidget);
          // 12 months is greyed out with its exact unlock date.
          expect(
            find.textContaining(
              l10n.analyticsKeyLiftsOpensOn(
                12,
                L10nFormat.dayMonthYear(DateTime(2027, 6, 3)),
              ),
            ),
            findsOneWidget,
          );
          final twelveChip = tester.widget<ChoiceChip>(
            find.widgetWithText(
              ChoiceChip,
              l10n.analyticsKeyLiftsPeriodMonths(12),
            ),
          );
          expect(twelveChip.onSelected, isNull);

          // External, >12 reps (no e1RM on Lateral Raises), BW via formatLoad,
          // assisted via formatLoad (less assist = UP), both-sides (/side),
          // and Not enough then.
          expect(find.text('Bench Press'), findsOneWidget);
          expect(find.text('Lateral Raises'), findsOneWidget);
          expect(
            find.textContaining(
              unbroken(formatLoad(10, unit: 'kg', type: LoadType.bodyweight, l10n: l10n)),
            ),
            findsOneWidget,
          );
          expect(
            find.textContaining(
              unbroken(formatLoad(20, unit: 'kg', type: LoadType.assisted, l10n: l10n)),
            ),
            findsOneWidget,
          );
          expect(
            find.textContaining(l10n.analyticsKeyLiftsLessAssist('10 kg')),
            findsOneWidget,
          );
          expect(
            find.textContaining(l10n.analyticsKeyLiftsRepsPerSide(10)),
            findsWidgets,
          );
          expect(find.text(l10n.analyticsKeyLiftsNotEnoughThen), findsOneWidget);

          expectButtonsArePressable(tester, reason: '$locale @ $textScale');

          // Switching to 6 months works immediately (tap while chips are on screen).
          await tester.tap(find.text(l10n.analyticsKeyLiftsPeriodMonths(6)));
          await tester.pump();

          // Tapping a row fires onOpenExercise.
          await tester.ensureVisible(find.text('Bench Press'));
          await tester.pump();
          await tester.tap(find.text('Bench Press'));
          await tester.pump();
          expect(openedId, 1);

          expect(errors, isEmpty, reason: errors.map((e) => '$e').join('\n'));
        },
      );
    }
  }

  testWidgets('respects lbs display unit', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          AppLocale.update(Localizations.localeOf(context));
          return child!;
        },
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              KeyLiftsCard(
                report: sampleReport(),
                weightUnit: 'lbs',
                pinnedIds: const [1, 2, 3, 4, 5, 6],
                onOpenExercise: (_) {},
                onSavePins: (_) async {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('lbs'), findsWidgets);
    expect(find.textContaining(' kg'), findsNothing);
    expectButtonsArePressable(tester, reason: 'lbs unit');
  });

  testWidgets('a jump shows its figures without calling them better or worse', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final now = DateTime(2026, 12, 31, 12);
    const pullups = KeyLiftExercise(
      id: 1,
      name: 'Pull-ups',
      loadType: LoadType.bodyweight,
    );
    final report = computeKeyLifts(
      firstWorkoutDate: DateTime(2026, 1, 1),
      now: now,
      exercises: const {1: pullups},
      pinnedIds: const [1],
      sessionsByExercise: {
        1: [
          KeyLiftSession(
            workoutId: 1,
            date: DateTime(2026, 9, 15),
            sets: const [KeyLiftSet(weightKg: 20, reps: 8)],
          ),
          KeyLiftSession(
            workoutId: 2,
            date: DateTime(2026, 9, 25),
            sets: const [KeyLiftSet(weightKg: 15, reps: 8)],
          ),
          KeyLiftSession(
            workoutId: 3,
            date: DateTime(2026, 12, 18),
            sets: const [KeyLiftSet(weightKg: 0, reps: 8)],
          ),
          KeyLiftSession(
            workoutId: 4,
            date: DateTime(2026, 12, 28),
            sets: const [KeyLiftSet(weightKg: 5, reps: 8)],
          ),
        ],
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('it'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          AppLocale.update(Localizations.localeOf(context));
          return child!;
        },
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              KeyLiftsCard(
                report: report,
                weightUnit: 'kg',
                pinnedIds: const [1],
                onOpenExercise: (_) {},
                onSavePins: (_) async {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = lookupAppLocalizations(const Locale('it'));
    expect(find.text(l10n.analyticsKeyLiftsJumped), findsOneWidget);
    final arrow = tester.widget<Icon>(find.byIcon(Icons.arrow_downward));
    final scheme = Theme.of(tester.element(find.byType(KeyLiftsCard)))
        .colorScheme;
    expect(arrow.color, scheme.onSurfaceVariant);
    expect(find.text(l10n.analyticsKeyLiftsWeightDeltaDown('15 kg')), findsOneWidget);
    expectButtonsArePressable(tester, reason: 'jump IT');
  });

  testWidgets(
    'AnalyticsTab places KeyLiftsCard on top, pin sheet saves & resets, tapping row opens Exercise tab',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final tempDir = Directory.systemTemp.createTempSync('gym_app_kl_ui');
      late Database db;
      late int firstExId;
      late String firstExName;
      late int secondExId;
      late String secondExName;

      await tester.runAsync(() async {
        db = await DatabaseHelper().openDatabaseAt(
          p.join(tempDir.path, 'gym_tracker.db'),
        );
        DatabaseHelper.setDatabaseForTesting(db);

        final now = DateTime.now();
        final exercises = await db.query('exercises', orderBy: 'id', limit: 3);
        firstExId = exercises[0]['id'] as int;
        firstExName = exercises[0]['name'] as String;
        secondExId = exercises[1]['id'] as int;
        secondExName = exercises[1]['name'] as String;

        // Seed 4 months of history: 2 sessions 3 months ago + 2 recent sessions.
        final thenAnchor = addCalendarMonths(startOfDay(now), -3);
        final dates = [
          addDays(startOfDay(now), -130),
          addDays(thenAnchor, -10),
          addDays(thenAnchor, -2),
          addDays(startOfDay(now), -10),
          addDays(startOfDay(now), -2),
        ];
        for (final (i, day) in dates.indexed) {
          final wId = await db.insert('workout_sessions', {
            'date': DateTime(day.year, day.month, day.day, 18)
                .toIso8601String(),
            'isCompleted': 1,
          });
          for (final ex in exercises) {
            await db.insert('exercise_sets', {
              'workoutSessionId': wId,
              'exerciseId': ex['id'],
              'setNumber': 1,
              'weight': 60.0 + i * 2.5,
              'reps': 8,
              'isWarmup': 0,
              'timestamp': DateTime(day.year, day.month, day.day, 18, 5)
                  .toIso8601String(),
            });
          }
        }
      });
      addTearDown(() async {
        DatabaseHelper.setDatabaseForTesting(null);
        await db.close();
        tempDir.deleteSync(recursive: true);
      });

      final user = UserProvider();
      final exerciseProvider = ExerciseProvider();
      final workouts = WorkoutProvider();
      final progress = ProgressProvider();
      final coach = CoachProvider()
        ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: true);

      await tester.runAsync(() async {
        await user.initialize();
        await Future.wait([
          exerciseProvider.initialize(),
          workouts.initialize(),
          progress.initialize(savedDateRange: user.progressDateRange),
        ]);
      });

      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 80));
        }
      }

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: user),
            ChangeNotifierProvider.value(value: exerciseProvider),
            ChangeNotifierProvider.value(value: workouts),
            ChangeNotifierProvider.value(value: progress),
            ChangeNotifierProvider.value(value: coach),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) {
              AppLocale.update(Localizations.localeOf(context));
              return child!;
            },
            home: const ProgressScreen(),
          ),
        ),
      );
      await settle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      // Open Analytics tab.
      await tester.tap(find.text(l10n.progressTabAnalytics));
      await settle();

      // KeyLiftsCard is at the top of Analytics (above WeekOverWeekCard).
      final keyLiftsTop = tester.getTopLeft(find.byType(KeyLiftsCard)).dy;
      final wowTop = tester.getTopLeft(find.byType(WeekOverWeekCard)).dy;
      expect(keyLiftsTop, lessThan(wowTop));
      expectButtonsArePressable(tester, reason: 'Analytics with KeyLiftsCard');

      // Open the pin sheet, search for secondExName, pin it, and save.
      await tester.tap(find.byTooltip(l10n.analyticsKeyLiftsChoose));
      await settle();
      expectButtonsArePressable(tester, reason: 'Key Lifts pin sheet');

      await tester.enterText(find.byType(TextField), secondExName);
      await tester.pump();
      await tester.tap(find.widgetWithText(CheckboxListTile, secondExName));
      await tester.pump();
      await tester.tap(find.text(l10n.commonSave));
      await settle();

      expect(await tester.runAsync(() => KeyLiftsStore().pinnedIds()), [
        secondExId,
      ]);
      expect(find.text(l10n.analyticsKeyLiftsSubtitlePinned), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(KeyLiftsCard),
          matching: find.text(secondExName),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(KeyLiftsCard),
          matching: find.text(firstExName),
        ),
        findsNothing,
      );

      // Reset to auto via "Use auto".
      await tester.tap(find.byTooltip(l10n.analyticsKeyLiftsChoose));
      await settle();
      await tester.tap(find.text(l10n.analyticsKeyLiftsUseAuto));
      await settle();

      expect(await tester.runAsync(() => KeyLiftsStore().pinnedIds()), isEmpty);
      expect(find.text(l10n.analyticsKeyLiftsSubtitleAuto), findsOneWidget);

      // Tapping a row in KeyLiftsCard switches to Exercise tab on that lift.
      await tester.tap(
        find.descendant(
          of: find.byType(KeyLiftsCard),
          matching: find.text(secondExName),
        ),
      );
      await settle();
      expect(progress.loadedExerciseId, secondExId);
      expect(user.lastProgressExerciseId, secondExId);
      expect(firstExId, isNot(secondExId));
    },
  );
}
