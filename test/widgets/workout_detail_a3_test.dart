// Plan 13 A3: Workout Details shows supersets identically to WorkoutScreen,
// deletes past sets with Undo (offering to delete the workout on its last
// set), changes/adds duration (1m–24h, sets-span warning, date-end check),
// and refreshes open Progress charts on historyVersion.

import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/workout_session.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/progress/exercise_progress_tab.dart';
import 'package:gym_app/screens/workout_detail_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/superset_card.dart';
import 'package:material_ui/material_ui.dart';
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
  late List<Map<String, Object?>> exercises;
  final en = lookupAppLocalizations(const Locale('en'));
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_detail_a3');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    exercises = await db.query('exercises', orderBy: 'id', limit: 3);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    // Run a few extra rounds after [done] becomes true so follow-up SQLite
    // reads (e.g. reloadAfterHistoryEdit) finish before tearDown closes db.
    for (var i = 0, after = 0; i < 200 && after < 6; i++) {
      if (done()) after++;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<WorkoutSession> seedWorkout({
    DateTime? date,
    Duration? duration = const Duration(minutes: 50),
    int setCountPerExercise = 2,
    int exerciseCount = 1,
    bool superset = false,
    int minuteGapBetweenSets = 2,
  }) async {
    final start = date ?? DateTime(2026, 12, 1, 18);
    final session = WorkoutSession(
      date: start,
      isCompleted: true,
      duration: duration,
    );
    final id = await db.insert(
      'workout_sessions',
      session.toMap()..remove('id'),
    );
    var minute = 1;
    for (var e = 0; e < exerciseCount; e++) {
      final exId = exercises[e]['id'] as int;
      for (var s = 1; s <= setCountPerExercise; s++) {
        await db.insert('exercise_sets', {
          'workoutSessionId': id,
          'exerciseId': exId,
          'setNumber': s,
          'weight': 60.0 + e * 10 + s * 2.5,
          'reps': 8,
          'timestamp': start.add(Duration(minutes: minute)).toIso8601String(),
        });
        minute += minuteGapBetweenSets;
      }
    }
    if (superset && exerciseCount >= 2) {
      final anchor = exercises[0]['id'] as int;
      for (var e = 0; e < 2; e++) {
        await db.insert('workout_exercise_groups', {
          'workoutSessionId': id,
          'exerciseId': exercises[e]['id'],
          'groupId': anchor,
          'groupOrder': e,
        });
      }
    }
    await WorkoutRepository().recalculateAllPersonalRecords();
    return session.copyWith(id: id);
  }

  Future<WorkoutProvider> pumpDetail(
    WidgetTester tester,
    WorkoutSession workout, {
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final l10n = lookupAppLocalizations(locale);
    final user = UserProvider();
    final exerciseProvider = ExerciseProvider();
    final workouts = WorkoutProvider();
    final progress = ProgressProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await Future.wait([
        exerciseProvider.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exerciseProvider),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProvider.value(
            value: CoachProvider()
              ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: true),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => WorkoutDetailScreen(workout: workout),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(
      tester,
      () => find.byTooltip(l10n.detailOptions).evaluate().isNotEmpty,
    );
    return workouts;
  }

  Future<void> openWorkoutMenu(
    WidgetTester tester,
    AppLocalizations l10n,
    String item,
  ) async {
    await tester.tap(find.byTooltip(l10n.detailOptions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  for (final (locale, l10n) in [(const Locale('en'), en), (const Locale('it'), it)]) {
    testWidgets('${locale.languageCode}: supersets, delete set with Undo, and pressable buttons at 360dp', (
      tester,
    ) async {
      final workout = (await tester.runAsync(
        () => seedWorkout(
          exerciseCount: 3,
          setCountPerExercise: 1,
          superset: true,
        ),
      ))!;
      final workouts = await pumpDetail(tester, workout, locale: locale);

      // Superset renders inside SupersetCard with 1/2 and 2/2 badges; 3rd exercise is standalone.
      expect(find.byType(SupersetCard), findsOneWidget);
      expect(find.text(l10n.workoutSuperset), findsOneWidget);
      expect(find.text(l10n.setsSupersetPosition(1, 2)), findsOneWidget);
      expect(find.text(l10n.setsSupersetPosition(2, 2)), findsOneWidget);
      expectButtonsArePressable(tester, reason: 'detail with superset (${locale.languageCode})');

      final versionBefore = workouts.historyVersion;

      // Delete the only set of the first superset exercise -> dissolves superset.
      await tester.tap(find.byTooltip(l10n.setsSetOptions).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.commonDelete));
      await tester.pumpAndSettle();
      expect(find.text(l10n.setsDeleteTitle), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, l10n.commonDelete));
      await settle(
        tester,
        () => find.text(l10n.detailSetDeleted).evaluate().isNotEmpty,
      );

      expect(workouts.historyVersion, greaterThan(versionBefore));
      expect(find.byType(SupersetCard), findsNothing);
      expect(find.text(l10n.setsSupersetPosition(2, 2)), findsNothing);
      expect((await tester.runAsync(() => db.query('exercise_sets')))!, hasLength(2));
      expect((await tester.runAsync(() => db.query('workout_exercise_groups')))!, isEmpty);

      // Undo restores the set and the SupersetCard.
      await tester.tap(find.text(l10n.backupsUndo));
      await settle(
        tester,
        () => find.byType(SupersetCard).evaluate().isNotEmpty,
      );
      expect(find.text(l10n.setsSupersetPosition(1, 2)), findsOneWidget);
      expect(find.text(l10n.setsSupersetPosition(2, 2)), findsOneWidget);
      expect((await tester.runAsync(() => db.query('exercise_sets')))!, hasLength(3));
      expect((await tester.runAsync(() => db.query('workout_exercise_groups')))!, hasLength(2));
    });
  }

  testWidgets('deleting the last set offers deleting the workout instead', (
    tester,
  ) async {
    final workout = (await tester.runAsync(
      () => seedWorkout(exerciseCount: 1, setCountPerExercise: 1),
    ))!;
    final workouts = await pumpDetail(tester, workout, locale: const Locale('en'));

    // Open set menu -> Delete -> shows "Delete this workout?" dialog.
    await tester.tap(find.byTooltip(en.setsSetOptions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.commonDelete));
    await tester.pumpAndSettle();

    expect(find.text(en.detailDeleteLastSetTitle), findsOneWidget);
    expect(find.text(en.detailDeleteLastSetBody), findsOneWidget);

    // Cancel leaves the workout intact.
    await tester.tap(find.text(en.commonCancel));
    await tester.pumpAndSettle();
    expect(workouts.workoutHistory, hasLength(1));
    expect((await tester.runAsync(() => db.query('exercise_sets')))!, hasLength(1));

    // Confirming deletes the workout, pops the page, and offers Undo.
    await tester.tap(find.byTooltip(en.setsSetOptions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.commonDelete));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, en.detailDelete));
    await settle(
      tester,
      () => find.text(en.detailDeleted).evaluate().isNotEmpty,
    );
    expect(find.text('open'), findsOneWidget, reason: 'Detail screen popped');
    expect(workouts.workoutHistory, isEmpty);

    // Undo puts the workout and its set back.
    await tester.tap(find.text(en.backupsUndo));
    await settle(tester, () => workouts.workoutHistory.isNotEmpty);
    expect((await tester.runAsync(() => db.query('exercise_sets')))!, hasLength(1));
  });

  testWidgets('the date and the duration don’t touch', (tester) async {
    final workout = (await tester.runAsync(
      () => seedWorkout(duration: const Duration(minutes: 55)),
    ))!;
    await pumpDetail(tester, workout, locale: const Locale('it'));
    final date = tester.renderObject<RenderParagraph>(
      find.textContaining(RegExp(r', \d\d:\d\d$')),
    );
    final right = date.localToGlobal(
      Offset(date.getMaxIntrinsicWidth(double.infinity), 0),
    ).dx;
    expect(tester.getTopLeft(find.text('55 min')).dx, greaterThan(right + 8));
  });

  testWidgets('change duration: bounds 1m–24h, add where absent, warning when sets span longer', (
    tester,
  ) async {
    // Seed with duration = null and sets spanning 55 minutes (1..56 min after start).
    final workout = (await tester.runAsync(
      () => seedWorkout(
        duration: null,
        exerciseCount: 1,
        setCountPerExercise: 2,
        minuteGapBetweenSets: 55,
      ),
    ))!;
    final workouts = await pumpDetail(tester, workout, locale: const Locale('en'));

    // No duration shown initially.
    expect(find.text(en.setsColumnDuration), findsNothing);

    await openWorkoutMenu(tester, en, en.detailChangeDuration);
    expectButtonsArePressable(tester, reason: 'duration sheet (en)');

    Finder hoursField() => find.widgetWithText(TextField, en.detailDurationHours);
    Finder minutesField() => find.widgetWithText(TextField, en.detailDurationMinutes);
    FilledButton saveButton() =>
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, en.commonSave));

    // Empty initially -> Save disabled.
    expect(saveButton().onPressed, isNull);

    // 0h 0m -> out of range, Save disabled.
    await tester.enterText(hoursField(), '0');
    await tester.enterText(minutesField(), '0');
    await tester.pump();
    expect(find.text(en.detailDurationRangeError), findsOneWidget);
    expect(saveButton().onPressed, isNull);

    // 24h 1m -> over 24h, Save disabled.
    await tester.enterText(hoursField(), '24');
    await tester.enterText(minutesField(), '1');
    await tester.pump();
    expect(find.text(en.detailDurationRangeError), findsOneWidget);
    expect(saveButton().onPressed, isNull);

    // 25h 0m -> over 24h, Save disabled.
    await tester.enterText(hoursField(), '25');
    await tester.enterText(minutesField(), '0');
    await tester.pump();
    expect(find.text(en.detailDurationRangeError), findsOneWidget);
    expect(saveButton().onPressed, isNull);

    // 24h 0m -> valid upper bound, Save enabled.
    await tester.enterText(hoursField(), '24');
    await tester.enterText(minutesField(), '0');
    await tester.pump();
    expect(find.text(en.detailDurationRangeError), findsNothing);
    expect(saveButton().onPressed, isNotNull);

    // 0h 1m -> valid lower bound, warns because sets span 56m, but Save stays enabled!
    await tester.enterText(hoursField(), '0');
    await tester.enterText(minutesField(), '1');
    await tester.pump();
    expect(find.text(en.detailDurationShorterThanSets(en.durationMinutes(56))), findsOneWidget);
    expect(saveButton().onPressed, isNotNull);

    // Save 30m (still shorter than 56m sets span -> warns, does NOT refuse!).
    final versionBefore = workouts.historyVersion;
    await tester.enterText(hoursField(), '0');
    await tester.enterText(minutesField(), '30');
    await tester.pump();
    expect(find.text(en.detailDurationShorterThanSets(en.durationMinutes(56))), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, en.commonSave));
    await settle(tester, () => workouts.historyVersion > versionBefore);

    expect(find.text(en.durationMinutes(30)), findsOneWidget);
    final row = (await tester.runAsync(() => db.query('workout_sessions')))!.single;
    expect(row['duration'], 30);

    // Edit existing duration to 1h 45m -> no warning, saves cleanly.
    final versionBefore2 = workouts.historyVersion;
    await openWorkoutMenu(tester, en, en.detailChangeDuration);
    await tester.enterText(hoursField(), '1');
    await tester.enterText(minutesField(), '45');
    await tester.pump();
    expect(find.text(en.detailDurationShorterThanSets(en.durationMinutes(56))), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, en.commonSave));
    await settle(tester, () => workouts.historyVersion > versionBefore2);

    expect(find.text(en.durationHoursMinutes(1, 45)), findsOneWidget);
    final row2 = (await tester.runAsync(() => db.query('workout_sessions')))!.single;
    expect(row2['duration'], 105);
  });

  testWidgets('duration sheet refuses ending in the future and renders cleanly in Italian at 360dp (1.3x text)', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final recentStart = DateTime.now().subtract(const Duration(minutes: 40));
    final workout = (await tester.runAsync(
      () => seedWorkout(
        date: recentStart,
        duration: const Duration(minutes: 25),
        exerciseCount: 1,
        setCountPerExercise: 1,
      ),
    ))!;
    final workouts = await pumpDetail(tester, workout, locale: const Locale('it'));

    await openWorkoutMenu(tester, it, it.detailChangeDuration);
    expectButtonsArePressable(tester, reason: 'duration sheet (it)');

    final hoursField = find.widgetWithText(TextField, it.detailDurationHours);
    final minutesField = find.widgetWithText(TextField, it.detailDurationMinutes);
    FilledButton saveButton() =>
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, it.commonSave));

    // 2h on a workout started 40m ago ends in the future -> refused.
    await tester.enterText(hoursField, '2');
    await tester.enterText(minutesField, '0');
    await tester.pump();
    expect(find.text(it.detailDurationEndsInFuture), findsOneWidget);
    expect(saveButton().onPressed, isNull);

    // 30m fits before now -> allowed and saves.
    final versionBefore = workouts.historyVersion;
    await tester.enterText(hoursField, '0');
    await tester.enterText(minutesField, '30');
    await tester.pump();
    expect(find.text(it.detailDurationEndsInFuture), findsNothing);
    expect(saveButton().onPressed, isNotNull);
    await tester.tap(find.widgetWithText(FilledButton, it.commonSave));
    await settle(tester, () => workouts.historyVersion > versionBefore);
    expect(find.text(it.durationMinutes(30)), findsOneWidget);
  });

  testWidgets('lengthening duration moves workout end for Change date validation', (
    tester,
  ) async {
    final now = DateTime.now();
    // Pick a time of day 5 minutes before now (clamped to 00:00 if right after midnight)
    // on a workout 3 days ago, so moving it to today at that same time puts
    // start <= now, while start + 3h > now!
    final targetToday = now.hour == 0 && now.minute < 5
        ? DateTime(now.year, now.month, now.day, 0, 0)
        : DateTime(now.year, now.month, now.day, now.hour, now.minute)
            .subtract(const Duration(minutes: 5));
    final pastDate = DateTime(
      now.year,
      now.month,
      now.day - 3,
      targetToday.hour,
      targetToday.minute,
    );
    final workout = (await tester.runAsync(
      () => seedWorkout(
        date: pastDate,
        duration: const Duration(minutes: 20),
        exerciseCount: 1,
        setCountPerExercise: 1,
      ),
    ))!;
    final workouts = await pumpDetail(tester, workout, locale: const Locale('en'));

    // Lengthen duration to 3 hours.
    final versionBefore = workouts.historyVersion;
    await openWorkoutMenu(tester, en, en.detailChangeDuration);
    await tester.enterText(find.widgetWithText(TextField, en.detailDurationHours), '3');
    await tester.enterText(find.widgetWithText(TextField, en.detailDurationMinutes), '0');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, en.commonSave));
    await settle(tester, () => workouts.historyVersion > versionBefore);
    expect(find.text(en.durationHoursMinutes(3, 0)), findsOneWidget);

    // Now try moving the workout to today at targetToday's time -> rejected
    // because start + 3h ends in the future!
    await openWorkoutMenu(tester, en, en.detailChangeDate);
    // Date picker: switch to input or tap today's day number. Today is in the
    // same month when pastDate is 3 days ago, unless today is day 1..3; using
    // text input icon guarantees selecting today regardless of month boundary.
    await tester.tap(find.byIcon(Icons.edit_outlined).last);
    await tester.pumpAndSettle();
    final formattedToday =
        '${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}/${now.year}';
    await tester.enterText(find.byType(TextField).last, formattedToday);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    // Time picker keeps pastDate's hour & minute (= targetToday's time).
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text(en.detailDateEndsInFuture), findsOneWidget);
    final row = (await tester.runAsync(() => db.query('workout_sessions')))!.single;
    expect(DateTime.parse(row['date'] as String), pastDate);
  });

  testWidgets('set-deleted Undo SnackBar closes automatically', (tester) async {
    final workout = (await tester.runAsync(
      () => seedWorkout(exerciseCount: 1, setCountPerExercise: 2),
    ))!;
    await pumpDetail(tester, workout, locale: const Locale('en'));

    await tester.tap(find.byTooltip(en.setsSetOptions).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.commonDelete));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, en.commonDelete));
    await settle(
      tester,
      () => find.text(en.detailSetDeleted).evaluate().isNotEmpty,
    );
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(find.text(en.detailSetDeleted), findsNothing);
  });

  testWidgets('open ExerciseProgressTab reloads automatically when a past set is deleted and undone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final benchId = exercises.first['id'] as int;
    late int heavySetId;
    await tester.runAsync(() async {
      final w1 = await db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 1, 18).toIso8601String(),
        'isCompleted': 1,
      });
      await db.insert('exercise_sets', {
        'workoutSessionId': w1,
        'exerciseId': benchId,
        'setNumber': 1,
        'weight': 60.0,
        'reps': 8,
        'timestamp': DateTime(2026, 12, 1, 18, 1).toIso8601String(),
      });
      final w2 = await db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 5, 18).toIso8601String(),
        'isCompleted': 1,
      });
      heavySetId = await db.insert('exercise_sets', {
        'workoutSessionId': w2,
        'exerciseId': benchId,
        'setNumber': 1,
        'weight': 100.0,
        'reps': 8,
        'timestamp': DateTime(2026, 12, 5, 18, 1).toIso8601String(),
      });
      await db.insert('exercise_sets', {
        'workoutSessionId': w2,
        'exerciseId': benchId,
        'setNumber': 2,
        'weight': 70.0,
        'reps': 8,
        'timestamp': DateTime(2026, 12, 5, 18, 5).toIso8601String(),
      });
      await WorkoutRepository().recalculateAllPersonalRecords();
    });

    final user = UserProvider();
    final exerciseProvider = ExerciseProvider();
    final workouts = WorkoutProvider();
    final progress = ProgressProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await Future.wait([
        exerciseProvider.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: 'all'),
      ]);
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exerciseProvider),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProvider(
            create: (_) =>
                CoachProvider()..update(unit: 'kg', defaultBarWeightKg: 20),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ExerciseProgressTab(initialExerciseId: benchId)),
        ),
      ),
    );
    await settle(
      tester,
      () =>
          progress.exerciseProgressData.length == 2 &&
          progress.exerciseProgressData.last['maxWeight'] == 100.0,
    );
    expect(progress.exerciseProgressData.last['maxWeight'], 100.0);

    // Delete 100 kg set while chart stays open -> chart automatically reloads to 70 kg.
    final deleted = (await tester.runAsync(
      () => workouts.deleteSetFromHistory(heavySetId),
    ))!;
    await settle(
      tester,
      () => progress.exerciseProgressData.last['maxWeight'] == 70.0,
    );
    expect(progress.exerciseProgressData.last['maxWeight'], 70.0);

    // Undo -> chart automatically reloads back to 100 kg.
    await tester.runAsync(() => workouts.restoreDeletedPastSet(deleted));
    await settle(
      tester,
      () => progress.exerciseProgressData.last['maxWeight'] == 100.0,
    );
    expect(progress.exerciseProgressData.last['maxWeight'], 100.0);
  });
}
