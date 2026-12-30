// Deload weeks on the Progress tabs and the heatmap (P3-M5), English and
// Italian on a 360 dp phone: marked on the charts, no percentage against
// one, and said on the cards that leave them out.

import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/widgets.dart' as widgets;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/analytics.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/analytics/training_trend_card.dart';
import 'package:gym_app/screens/analytics/week_over_week_card.dart';
import 'package:gym_app/screens/analytics_tab.dart';
import 'package:gym_app/screens/progress/exercise_progress_tab.dart';
import 'package:gym_app/screens/workout_heatmap_screen.dart';
import 'package:gym_app/services/coach_review_store.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/utils/app_date.dart';
import 'package:gym_app/widgets/workout_heatmap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late int exerciseId;

  // Four past weeks, one session each on Monday; the last one light.
  final thisWeek = startOfWeek(DateTime.now());
  final lastWeek = addDays(thisWeek, -7);
  final deload = DeloadWindow(lastWeek, thisWeek);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_deload_ui');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    exerciseId = await db.insert('exercises', {
      'name': 'Test Press',
      'categoryId': 1,
      'muscleGroups': 'Chest',
    });
    for (var week = 4; week >= 1; week--) {
      final date = addDays(thisWeek, -7 * week).add(const Duration(hours: 18));
      final workout = await db.insert('workout_sessions', {
        'date': date.toIso8601String(),
        'name': 'Session',
        'isCompleted': 1,
      });
      for (var set = 1; set <= (week == 1 ? 1 : 3); set++) {
        await db.insert('exercise_sets', {
          'workoutSessionId': workout,
          'exerciseId': exerciseId,
          'setNumber': set,
          'weight': week == 1 ? 50.0 : 100.0 - week,
          'reps': 5,
          'timestamp': date.toIso8601String(),
        });
      }
    }
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  Widget app(Widget home, String locale) => MaterialApp(
    theme: AppTheme.light(),
    locale: Locale(locale),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) {
      AppLocale.update(Localizations.localeOf(context));
      return child!;
    },
    home: home,
  );

  void phone(WidgetTester tester, {double height = 780}) {
    tester.view.physicalSize = Size(1080, height * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  // Lets SQLite (another isolate) answer, then draws. One round per query in
  // a chain: the strength tab asks for half a dozen, one after the other.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// [home] on real providers; the returned coach knows [planned].
  Future<CoachProvider> pumpWithProviders(
    WidgetTester tester,
    Widget home,
    String locale, {
    List<DeloadWindow> planned = const [],
  }) async {
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final progress = ProgressProvider();
    final coach = CoachProvider()..update(unit: 'kg', defaultBarWeightKg: 20);
    await tester.runAsync(() async {
      for (final week in planned) {
        await CoachReviewStore().saveDeloadWeek(week);
      }
      await user.initialize();
      await exercises.initialize();
      await progress.initialize(savedDateRange: user.progressDateRange);
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProvider(create: (_) => WorkoutProvider()),
          ChangeNotifierProvider.value(value: coach),
        ],
        child: app(home, locale),
      ),
    );
    await settle(tester);
    return coach;
  }

  LineChartData chartIn(WidgetTester tester, Type parent) => tester
      .widget<LineChart>(
        find.descendant(
          of: find.byType(parent),
          matching: find.byType(LineChart),
        ),
      )
      .data;

  FlDotCirclePainter dotOf(LineChartBarData bar, int index) =>
      bar.dotData.getDotPainter(bar.spots[index], 0, bar, index)
          as FlDotCirclePainter;

  for (final locale in ['en', 'it']) {
    final l10n = lookupAppLocalizations(Locale(locale));

    testWidgets('[$locale] week over week against a deload week', (
      tester,
    ) async {
      phone(tester);
      const light = PeriodSummary(
        workouts: 2,
        sets: 12,
        volumeKg: 1250,
        reps: 60,
      );
      const normal = PeriodSummary(
        workouts: 3,
        sets: 40,
        volumeKg: 12500,
        reps: 280,
      );
      Future<void> pump(WeekComparison comparison) => tester.pumpWidget(
        app(
          Scaffold(
            body: WeekOverWeekCard(comparison: comparison, weightUnit: 'kg'),
          ),
          locale,
        ),
      );

      await pump(
        const WeekComparison(
          current: light,
          previous: normal,
          currentIsDeload: true,
        ),
      );
      expect(find.text(l10n.analyticsThisWeekIsDeload), findsOneWidget);
      expect(find.text(l10n.analyticsLastWeekValue('40')), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(find.byIcon(Icons.arrow_downward), findsNothing);

      await pump(
        const WeekComparison(
          current: normal,
          previous: light,
          previousIsDeload: true,
        ),
      );
      expect(find.text(l10n.analyticsLastWeekWasDeload), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(find.byIcon(Icons.arrow_upward), findsNothing);

      await pump(const WeekComparison(current: light, previous: normal));
      expect(find.text(l10n.analyticsVsLastWeek(70)), findsOneWidget);
      expect(find.byIcon(Icons.arrow_downward), findsNWidgets(4));
    });

    testWidgets('[$locale] the Analytics tab uses the coach\'s weeks', (
      tester,
    ) async {
      phone(tester, height: 3000);
      final coach = await pumpWithProviders(
        tester,
        const Scaffold(body: AnalyticsTab()),
        locale,
        planned: [deload],
      );

      expect(find.text(l10n.analyticsLastWeekWasDeload), findsOneWidget);
      expect(
        find.textContaining(l10n.analyticsDeloadLeftOut),
        findsNWidgets(2),
      );
      expect(find.text(l10n.coachDeloadWeekTitle), findsOneWidget);
      final trend = chartIn(tester, TrainingTrendCard).lineBarsData.single;
      expect(trend.spots, hasLength(4));
      final surface = AppTheme.light().colorScheme.surface;
      expect(
        [for (var i = 0; i < 4; i++) dotOf(trend, i).color == surface],
        [false, false, false, true],
      );

      // By month the points stay plain.
      await tester.tap(find.text(l10n.analyticsMonth));
      await tester.pump();
      expect(find.text(l10n.coachDeloadWeekTitle), findsNothing);
      await tester.tap(find.text(l10n.analyticsWeek));
      await tester.pump();

      // The week called off elsewhere: the open tab follows.
      await tester.runAsync(() => coach.endDeloadWeek(deload, now: lastWeek));
      await settle(tester);
      expect(find.text(l10n.analyticsLastWeekWasDeload), findsNothing);
      expect(find.textContaining(l10n.analyticsDeloadLeftOut), findsNothing);
      expect(find.text(l10n.coachDeloadWeekTitle), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('[$locale] a star reloads nothing, another muscle does', (
      tester,
    ) async {
      phone(tester, height: 3000);
      await pumpWithProviders(
        tester,
        const Scaffold(body: AnalyticsTab()),
        locale,
      );
      final exercises = tester
          .element(find.byType(AnalyticsTab))
          .read<ExerciseProvider>();
      Future<int> loads(Future<void> Function(Exercise) change) async {
        var loads = 0;
        widgets.debugOnRebuildDirtyWidget = (element, _) {
          if (element.widget is AnalyticsTab) loads++;
        };
        try {
          await tester.runAsync(
            () => change(exercises.getExerciseById(exerciseId)!),
          );
          await settle(tester);
        } finally {
          widgets.debugOnRebuildDirtyWidget = null;
        }
        return loads;
      }

      expect(
        await loads(
          (e) => exercises.updateExercise(e.copyWith(isFavorite: true)),
        ),
        0,
      );
      expect(
        await loads(
          (e) => exercises.updateExercise(e.copyWith(muscleGroups: ['Glutes'])),
        ),
        greaterThan(0),
      );
    });

    testWidgets('[$locale] the strength chart draws no drop', (tester) async {
      phone(tester, height: 2400);
      await pumpWithProviders(
        tester,
        Scaffold(body: ExerciseProgressTab(initialExerciseId: exerciseId)),
        locale,
        planned: [deload],
      );

      final data = chartIn(tester, ExerciseProgressTab);
      final [trend, points] = data.lineBarsData;
      expect([for (final s in trend.spots) s.x], [0, 1, 2]);
      expect(trend.dotData.show, isFalse);
      expect([for (final s in points.spots) s.x], [0, 1, 2, 3]);
      expect(points.spots.last.y, 50);
      expect(points.color, Colors.transparent);
      expect(find.text(l10n.coachDeloadWeekTitle), findsOneWidget);

      // Touched, a point answers once, and a light one says what it was.
      List<LineTooltipItem?> tooltip(int x) =>
          data.lineTouchData.touchTooltipData.getTooltipItems([
            for (final (i, bar) in data.lineBarsData.indexed)
              for (final spot in bar.spots)
                if (spot.x == x) LineBarSpot(bar, i, spot),
          ]);
      expect(tooltip(2).nonNulls, hasLength(1));
      expect(
        tooltip(2).nonNulls.single.text,
        isNot(contains(l10n.coachDeloadWeekTitle)),
      );
      expect(
        tooltip(3).nonNulls.single.text,
        contains(l10n.coachDeloadWeekTitle),
      );
      final chart = tester.getRect(find.byType(LineChart));
      await tester.tapAt(Offset(chart.right - 4, chart.center.dy));
      await tester.pump(const Duration(milliseconds: 300));

      // As bars: the light one paler, the same legend.
      await tester.tap(find.byIcon(Icons.bar_chart));
      await tester.pump(const Duration(milliseconds: 300));
      final bars = tester.widget<BarChart>(find.byType(BarChart)).data;
      final colors = [
        for (final group in bars.barGroups) group.barRods.single.color,
      ];
      expect(colors.take(3).toSet(), hasLength(1));
      expect(colors.last, isNot(colors.first));
      expect(find.text(l10n.coachDeloadWeekTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('[$locale] the heatmap explains its rings', (tester) async {
      phone(tester);
      await pumpWithProviders(
        tester,
        const WorkoutHeatmapScreen(),
        locale,
        planned: [deload],
      );
      expect(
        tester.widget<WorkoutHeatmap>(find.byType(WorkoutHeatmap)).deloadWeeks,
        [deload],
      );
      expect(find.text(l10n.coachDeloadWeekTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('without deload weeks the charts are as they were', (
    tester,
  ) async {
    phone(tester, height: 2400);
    await pumpWithProviders(
      tester,
      Scaffold(body: ExerciseProgressTab(initialExerciseId: exerciseId)),
      'en',
    );
    final bar = chartIn(tester, ExerciseProgressTab).lineBarsData.single;
    expect(bar.spots, hasLength(4));
    expect(bar.dotData.show, isTrue);
    expect(bar.belowBarData.show, isTrue);
    expect(find.text('Deload week'), findsNothing);
  });

  testWidgets('a lift trained only in deload weeks still draws', (
    tester,
  ) async {
    phone(tester, height: 2400);
    await pumpWithProviders(
      tester,
      Scaffold(body: ExerciseProgressTab(initialExerciseId: exerciseId)),
      'en',
      planned: [DeloadWindow(addDays(thisWeek, -28), thisWeek)],
    );
    final [trend, points] = chartIn(tester, ExerciseProgressTab).lineBarsData;
    expect(trend.spots, isEmpty);
    expect(points.spots, hasLength(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the coach switched off: no deload weeks anywhere', (
    tester,
  ) async {
    phone(tester, height: 3000);
    final coach = await pumpWithProviders(
      tester,
      const Scaffold(body: AnalyticsTab()),
      'en',
      planned: [deload],
    );
    expect(find.text('Deload week'), findsOneWidget);
    coach.update(unit: 'kg', defaultBarWeightKg: 20, enabled: false);
    await settle(tester);
    expect(find.text('Deload week'), findsNothing);
    expect(await coach.loadDeloadWeeks(), isEmpty);
  });

  testWidgets('a ring only where the week was light and in view', (
    tester,
  ) async {
    Future<void> pump(Set<DateTime> days, List<DeloadWindow> weeks) =>
        tester.pumpWidget(
          app(
            Scaffold(
              body: Column(
                children: [
                  WorkoutHeatmap(workoutDays: days, deloadWeeks: weeks),
                  HeatmapDeloadLegend(workoutDays: days, deloadWeeks: weeks),
                ],
              ),
            ),
            'en',
          ),
        );
    final legend = find.text('Deload week');

    await pump({lastWeek}, [deload]);
    expect(legend, findsOneWidget);
    await pump({addDays(lastWeek, -7)}, [deload]);
    expect(legend, findsNothing);
    final longAgo = addDays(thisWeek, -7 * 20);
    await pump({longAgo}, [DeloadWindow(longAgo, addDays(longAgo, 7))]);
    expect(legend, findsNothing);
  });
}
