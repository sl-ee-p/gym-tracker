// Undo on the set logged last (roadmap P4-M4): from the SnackBar and from the
// set's own row, everything the set moved goes back. The rest it started and
// its alarm, the coach's row, the superset's next exercise. Real SQLite, the
// providers wired as in main.dart.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/workout_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/coach/coach_suggestion_row.dart';
import 'package:gym_app/widgets/exercise_sets_card.dart';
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

/// Only the alarm matters here.
class _Alarm implements RestTimerScheduler {
  DateTime? at;

  @override
  Future<void> schedule(DateTime at) async => this.at = at;

  @override
  Future<void> cancel() async => at = null;

  @override
  Future<void> ensurePermissions() async {}

  @override
  Future<void> showOngoing({
    required bool running,
    required DateTime? endTime,
    required Duration remaining,
  }) async {}

  @override
  Future<void> hideOngoing() async {}

  @override
  Future<RestAlertProblem?> alertProblem() async => null;

  @override
  Future<void> solveAlertProblem(RestAlertProblem problem) async {}
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late WorkoutProvider workouts;
  late CoachProvider coach;
  late RestTimerController rest;
  late _Alarm alarm;
  late List<Exercise> lifts;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_undo_set');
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
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Taps a button of the message at the bottom once it has slid in. On a
  /// slow machine it can still be below the edge, where a tap hits nothing.
  Future<void> tapInMessage(WidgetTester tester, String label) async {
    final button = find.text(label);
    Offset? before;
    for (var i = 0; i < 100; i++) {
      final shown = button.hitTestable().evaluate().isNotEmpty;
      final at = shown ? tester.getCenter(button) : null;
      if (at != null && at == before) break;
      before = at;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.tap(button);
  }

  /// A workout of two lifts, each done six times before, on a 360 dp phone.
  Future<AppLocalizations> open(
    WidgetTester tester, {
    String language = 'en',
    bool superset = false,
    bool backfill = false,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final progress = ProgressProvider();
    workouts = WorkoutProvider();
    alarm = _Alarm();
    rest = RestTimerController(alerts: _SilentAlerts(), scheduler: alarm);
    await tester.runAsync(() async {
      await user.initialize();
      // Finishing would start one, still under way as the test ends.
      await user.updateAutoBackupEnabled(false);
      await exercises.initialize();
      lifts = exercises.exercises
          .where(
            (e) =>
                e.isWeightBased &&
                e.isRepsBased &&
                e.loadType == LoadType.external,
          )
          .take(2)
          .toList();
      for (var n = 1; n <= 6; n++) {
        final date = DateTime.now().subtract(Duration(days: 4 * n));
        final id = await db.insert('workout_sessions', {
          'date': date.toIso8601String(),
          'isCompleted': 1,
        });
        for (final lift in lifts) {
          for (var set = 1; set <= 3; set++) {
            await db.insert('exercise_sets', {
              'workoutSessionId': id,
              'exerciseId': lift.id,
              'setNumber': set,
              'weight': 60,
              'reps': 8,
              'timestamp': date.add(Duration(minutes: set)).toIso8601String(),
            });
          }
        }
      }
      await Future.wait([
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
      if (backfill) {
        await workouts.startBackfill(
          DateTime.now().subtract(const Duration(days: 2)),
        );
      } else {
        await workouts.startWorkout();
      }
      for (final lift in lifts) {
        await workouts.addExerciseToWorkout(lift.id!);
      }
      if (superset) {
        await workouts.groupExercises([for (final lift in lifts) lift.id!]);
      }
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProxyProvider3<
            UserProvider,
            WorkoutProvider,
            ExerciseProvider,
            CoachProvider
          >(
            create: (_) => coach = CoachProvider(),
            update: (_, user, workouts, exercises, coach) => coach!
              ..update(
                unit: user.weightUnit,
                defaultBarWeightKg: user.defaultBarWeightKg,
                backfillWorkoutId: workouts.isBackfill
                    ? workouts.activeWorkout?.id
                    : null,
                backfillStart: workouts.backfillStart,
                historyVersion: workouts.historyVersion,
                weighInVersion: user.weighInVersion,
                activeWorkoutId: workouts.activeWorkout?.id,
                activeSets: workouts.currentSets,
                exercises: exercises.exercises,
              ),
          ),
          ChangeNotifierProvider.value(value: rest),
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
          home: const WorkoutScreen(),
        ),
      ),
    );
    await settle(tester);
    return lookupAppLocalizations(Locale(language));
  }

  Future<void> log(WidgetTester tester, AppLocalizations l10n) async {
    Finder field(int at) => find
        .descendant(
          of: find.byType(SetInputForm),
          matching: find.byType(TextFormField),
        )
        .at(at);
    await tester.enterText(field(0), '60');
    await tester.enterText(field(1), '8');
    // The field being typed in is scrolled to first.
    await settle(tester);
    await tester.ensureVisible(find.widgetWithText(FilledButton, l10n.setAdd));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, l10n.setAdd));
    await settle(tester);
  }

  /// Opens the menu of the last set shown, or of the [first].
  Future<void> openRowMenu(
    WidgetTester tester,
    AppLocalizations l10n, {
    bool first = false,
  }) async {
    final menus = find.byTooltip(l10n.setsSetOptions);
    final menu = first ? menus.first : menus.last;
    await tester.ensureVisible(menu);
    await settle(tester);
    await tester.tap(menu);
    await settle(tester);
  }

  Future<void> undoFromRow(WidgetTester tester, AppLocalizations l10n) async {
    await openRowMenu(tester, l10n);
    await tester.tap(find.text(l10n.setsUndoSet));
    await settle(tester);
  }

  /// Every text of the coach's row.
  List<String?> coachRow(WidgetTester tester) => [
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: find.byType(CoachSuggestionRow),
        matching: find.byType(Text),
      ),
    ))
      text.data,
  ];

  for (final language in ['en', 'it']) {
    testWidgets('$language: the coach row is back to what it was before the '
        'set', (tester) async {
      final l10n = await open(tester, language: language);
      final first = coachRow(tester);
      expect(first, contains(l10n.coachRowTopSet));

      await log(tester, l10n);
      final second = coachRow(tester);
      expect(second, isNot(first));
      await log(tester, l10n);
      expect(coachRow(tester), isNot(second));
      expect(find.text(l10n.setStartRest), findsOneWidget);

      await tapInMessage(tester, l10n.backupsUndo);
      await settle(tester);
      expect(workouts.currentSets, hasLength(1));
      expect(coachRow(tester), second);

      // The set before isn't the last one logged: only the delete is left.
      await openRowMenu(tester, l10n);
      expect(find.text(l10n.setsUndoSet), findsNothing);
      expect(find.text(l10n.commonDelete), findsOneWidget);
      await tester.tap(find.text(l10n.commonEdit));
      await settle(tester);
      await tester.tap(find.text(l10n.commonCancel));
      await settle(tester);

      await log(tester, l10n);
      await undoFromRow(tester, l10n);
      expect(workouts.currentSets, hasLength(1));
      expect(coachRow(tester), second);
      expect(find.byType(SnackBar), findsNothing);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('the rest it started goes with it, alarm included', (
    tester,
  ) async {
    final l10n = await open(tester);
    await log(tester, l10n);
    rest.start(const Duration(seconds: 90));
    // The alarm is armed only while the app is in the background.
    rest.didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pump();
    expect(alarm.at, isNotNull);

    await undoFromRow(tester, l10n);

    expect(workouts.currentSets, isEmpty);
    expect(rest.isActive, isFalse);
    expect(alarm.at, isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('a rest that was already running goes on', (tester) async {
    final l10n = await open(tester);
    await log(tester, l10n);
    rest.start(const Duration(seconds: 90));
    await log(tester, l10n);
    // No rest on offer beside it while one is running.
    expect(find.text(l10n.setStartRest), findsNothing);
    await tapInMessage(tester, l10n.backupsUndo);
    await settle(tester);

    expect(workouts.currentSets, hasLength(1));
    expect(rest.isRunning, isTrue);
    rest.stop();
    await tester.pumpAndSettle();
  });

  testWidgets('in a superset the form goes back to its exercise', (
    tester,
  ) async {
    final l10n = await open(tester, language: 'it', superset: true);
    await log(tester, l10n);
    expect(find.text(l10n.setQuickRest), findsOneWidget);
    workouts.selectExercise(lifts.last.id!);
    await settle(tester);
    await tapInMessage(tester, l10n.backupsUndo);
    await settle(tester);

    expect(workouts.currentSets, isEmpty);
    expect(
      tester.widget<SetInputForm>(find.byType(SetInputForm)).exercise.id,
      lifts.first.id,
    );
    await tester.pumpAndSettle();
  });

  testWidgets('a set logged elsewhere takes the offer off the card before', (
    tester,
  ) async {
    final l10n = await open(tester);
    await log(tester, l10n);
    workouts.selectExercise(lifts.last.id!);
    await settle(tester);
    await tester.runAsync(
      () => workouts.addSet(exerciseId: lifts.last.id!, weight: 60, reps: 8),
    );
    await settle(tester);
    ExerciseSetsCard card(Exercise lift) => tester.widget(
      find.byWidgetPredicate(
        (w) => w is ExerciseSetsCard && w.exercise.id == lift.id,
        skipOffstage: false,
      ),
    );
    expect(card(lifts.first).undoableSetId, isNull);
    expect(card(lifts.last).undoableSetId, workouts.undoableSet!.id);
    await tester.pumpAndSettle();
  });

  testWidgets('a rating goes with the only set it could be about', (
    tester,
  ) async {
    final l10n = await open(tester);
    final workoutId = workouts.activeWorkout!.id!;
    final id = lifts.first.id!;
    Future<int> ratings() async =>
        (await tester.runAsync(() => db.query('coach_feedback')))!.length;
    await log(tester, l10n);
    await log(tester, l10n);
    await tester.runAsync(
      () => coach.rate(
        workoutId,
        id,
        coach.reportFor(lifts.first)!.suggestion!,
        CoachRating.tooHard,
      ),
    );
    await undoFromRow(tester, l10n);
    // It is about the first set, which is still there.
    expect(coach.ratingFor(workoutId, id), CoachRating.tooHard);
    expect(await ratings(), 1);

    await tester.runAsync(
      () => workouts.deleteSet(workouts.currentSets.single.id!),
    );
    await log(tester, l10n);
    await undoFromRow(tester, l10n);
    expect(coach.ratingFor(workoutId, id), isNull);
    expect(await ratings(), 0);
    await tester.pumpAndSettle();
  });

  for (final toWarmUp in [false, true]) {
    testWidgets(
        'so does a set ${toWarmUp ? 'turned into a warm-up' : 'deleted'}', (
      tester,
    ) async {
      final l10n = await open(tester);
      final workoutId = workouts.activeWorkout!.id!;
      final id = lifts.first.id!;
      await log(tester, l10n);
      await log(tester, l10n);
      await tester.runAsync(
        () => coach.rate(
          workoutId,
          id,
          coach.reportFor(lifts.first)!.suggestion!,
          CoachRating.tooHard,
        ),
      );
      Future<void> takeOne({required bool first}) async {
        await openRowMenu(tester, l10n, first: first);
        if (toWarmUp) {
          await tester.tap(find.text(l10n.commonEdit));
          await settle(tester);
          final warmUp = find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(l10n.setWarmup),
          );
          await tester.ensureVisible(warmUp);
          await tester.tap(warmUp);
          await settle(tester);
          await tester.tap(find.text(l10n.commonSave));
        } else {
          await tester.tap(find.text(l10n.commonDelete));
          await settle(tester);
          await tester.tap(find.widgetWithText(FilledButton, l10n.commonDelete));
        }
        await settle(tester);
      }

      await takeOne(first: false);
      expect(coach.ratingFor(workoutId, id), CoachRating.tooHard);
      await takeOne(first: true);
      expect(workouts.currentSets.where((s) => !s.isWarmup), isEmpty);
      expect(coach.ratingFor(workoutId, id), isNull);
      expect(
        await tester.runAsync(() => db.query('coach_feedback')),
        isEmpty,
      );
      await tester.pumpAndSettle();
    });
  }

  testWidgets('a workout logged after the fact has it too', (tester) async {
    final l10n = await open(tester, backfill: true);
    await log(tester, l10n);
    expect(find.text(l10n.setStartRest), findsNothing);
    await tapInMessage(tester, l10n.backupsUndo);
    await settle(tester);
    expect(workouts.currentSets, isEmpty);
    expect(workouts.isBackfill, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('finishing the workout takes the offer away', (tester) async {
    final l10n = await open(tester);
    await log(tester, l10n);
    await tester.tap(find.byTooltip(l10n.workoutOptions));
    await settle(tester);
    await tester.tap(find.text(l10n.workoutComplete));
    await settle(tester);
    expect(find.text(l10n.backupsUndo), findsOneWidget);
    await tester.tap(find.text(l10n.workoutCompleteConfirmButton));
    await settle(tester);
    expect(workouts.hasActiveWorkout, isFalse);
    expect(find.text(l10n.backupsUndo), findsNothing);
    await tester.pumpAndSettle();
  });
}
