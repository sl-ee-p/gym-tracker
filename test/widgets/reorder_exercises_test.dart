// Plan 13 A2: widget tests for reordering exercises in TemplateEditorScreen
// and ReorderExercisesSheet (from WorkoutScreen), verifying:
// - supersets move whole and members reorder inside a superset (drag + Save)
// - exerciseIds, exerciseGroupIds, and setCounts stay in exact lockstep
// - NextWorkoutCard's targets follow a template's new order (COACH.md § 19)
// - active workout reorder sheet updates provider/DB/outline without touching
//   kept-alive cards or SetInputForm text state
// - CustomSemanticsAction ("Move up" / "Move down" in EN, "Sposta in alto" /
//   "Sposta in basso" in IT) works on outer rows and inner superset members
// - 360 dp in EN & IT at 1.0x and 1.3x + expectButtonsArePressable

import 'dart:io';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/workout_context.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/template_editor_screen.dart';
import 'package:gym_app/screens/workout_screen.dart';
import 'package:gym_app/services/active_outline_store.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/services/workout_template_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/coach/next_workout_card.dart';
import 'package:gym_app/widgets/reorder_exercises_sheet.dart';
import 'package:gym_app/widgets/set_input_form.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/tappable.dart';

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}

  @override
  Future<void> chime() async {}

  @override
  void dispose() {}
}

/// Deterministic coach service for NextWorkoutCard order-sensitivity testing
/// (same setup as test/widgets/workout_context_test.dart).
class _OrderSensitiveCoachService extends CoachService {
  _OrderSensitiveCoachService({required this.firstId, required this.secondId});

  final int firstId;
  final int secondId;

  final List<CoachExposure> _history = [
    for (final (i, kg) in [85.0, 87.5, 90.0].indexed)
      CoachExposure(
        date: DateTime.now().subtract(Duration(days: 21 - 7 * i)),
        sets: [
          CoachSet(weightKg: kg, reps: 8),
          CoachSet(weightKg: kg, reps: 7),
        ],
        workoutSessionId: i + 1,
      ),
  ];

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async => CoachAnalysis(
    report: const ProgressionEngine().analyze(
      _history,
      now: DateTime.now(),
      unit: unit,
    ),
    history: _history,
  );

  @override
  Future<ContextHistory> contextHistory({
    List<DeloadWindow> deloadWeeks = const [],
  }) async => ContextHistory(
    muscleGroups: {
      firstId: const ['Chest', 'Triceps'],
      secondId: const ['Chest', 'Triceps'],
    },
    past: {
      for (final id in [firstId, secondId])
        id: {
          for (final e in _history)
            e.workoutSessionId!: const WorkoutContext(
              position: 1,
              sameMuscleSets: 0,
              weightedSets: 0,
            ),
        },
    },
    setCounts: const {},
    calibration: const ContextCalibration(changePerSet: -0.01, shifts: true),
  );

  @override
  Future<List<TrainedSession>> recentSessions({
    int days = 14,
    DateTime? now,
  }) async => const [];

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => const [];

  @override
  Future<ReadinessCalibration> readinessCalibration({
    List<DeloadWindow> deloadWeeks = const [],
  }) async => model.calibrate(const []);

  @override
  Future<ReadinessCheckIn?> readinessFor(int workoutId) async => null;

  @override
  Future<CoachRating?> ratingFor(int workoutId, int exerciseId) async => null;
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
  late Exercise bench;
  late Exercise incline;
  late Exercise pullUps;
  late Exercise squat;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_reorder_ui');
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
  }

  Future<void> initProviders(WidgetTester tester) async {
    user = UserProvider();
    exercises = ExerciseProvider();
    workouts = WorkoutProvider();
    progress = ProgressProvider();
    rest = RestTimerController(alerts: _SilentAlerts());
    await tester.runAsync(() async {
      await user.initialize();
      await user.updateAutoBackupEnabled(false);
      await Future.wait([
        exercises.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
      bench = exercises.exercises.firstWhere((e) => e.name == 'Bench Press');
      incline = exercises.exercises.firstWhere(
        (e) => e.name == 'Incline Bench Press',
      );
      pullUps = exercises.exercises.firstWhere((e) => e.name == 'Pull-ups');
      squat = exercises.exercises.firstWhere((e) => e.name == 'Squat');
    });
  }

  /// Drags from [fromHandle] vertically to [targetY] in smooth increments.
  Future<void> dragVerticallyTo(
    WidgetTester tester,
    Finder fromHandle,
    double targetY,
  ) async {
    final start = tester.getCenter(fromHandle);
    final gesture = await tester.startGesture(start);
    await tester.pump();
    final dy = targetY - start.dy;
    for (var i = 0; i < 12; i++) {
      await gesture.moveBy(Offset(0, dy / 12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  /// Finds the nearest SemanticsNode containing [target] (a Finder for an item
  /// or its key) that declares a [CustomSemanticsAction] with [actionLabel],
  /// and invokes it through that node's [SemanticsOwner].
  Future<void> performCustomAction(
    WidgetTester tester,
    Finder target,
    String actionLabel,
  ) async {
    SemanticsNode? node = tester.getSemantics(target);
    int? matchedActionId;
    while (node != null) {
      final data = node.getSemanticsData();
      final ids = data.customSemanticsActionIds;
      if (ids != null) {
        for (final id in ids) {
          final action = CustomSemanticsAction.getAction(id);
          if (action?.label == actionLabel) {
            matchedActionId = id;
            break;
          }
        }
      }
      if (matchedActionId != null) break;
      node = node.parent;
    }
    expect(
      matchedActionId,
      isNotNull,
      reason: 'Expected CustomSemanticsAction "$actionLabel" on $target',
    );
    node!.owner!.performAction(
      node.id,
      SemanticsAction.customAction,
      matchedActionId,
    );
    await settle(tester);
  }

  group('TemplateEditorScreen reordering', () {
    for (final language in ['en', 'it']) {
      for (final textScale in [1.0, 1.3]) {
        testWidgets(
          '$language at 360dp (scale $textScale): drag superset whole, drag '
          'member inside superset, save keeps setCounts & groups in lockstep, '
          'and custom semantic actions work',
          (tester) async {
            final semanticsHandle = tester.ensureSemantics();
            try {
              tester.view.physicalSize = const Size(1080, 2340);
              tester.view.devicePixelRatio = 3;
              tester.platformDispatcher.textScaleFactorTestValue = textScale;
              addTearDown(tester.view.reset);
              addTearDown(
                tester.platformDispatcher.clearTextScaleFactorTestValue,
              );

              await initProviders(tester);

              late int templateId;
              await tester.runAsync(() async {
                templateId = await WorkoutTemplateRepository().insertTemplate(
                  WorkoutTemplate(
                    name: 'Upper Split',
                    exerciseIds: [
                      bench.id!,
                      pullUps.id!,
                      incline.id!,
                      squat.id!,
                    ],
                    exerciseGroupIds: [null, pullUps.id!, pullUps.id!, null],
                    setCounts: [4, 3, 2, 5],
                    createdDate: DateTime(2026, 12, 1),
                  ),
                );
                await workouts.loadTemplates();
              });

              await tester.pumpWidget(
                MultiProvider(
                  providers: [
                    ChangeNotifierProvider.value(value: user),
                    ChangeNotifierProvider.value(value: exercises),
                    ChangeNotifierProvider.value(value: workouts),
                  ],
                  child: MaterialApp(
                    theme: AppTheme.light(),
                    locale: Locale(language),
                    localizationsDelegates:
                        AppLocalizations.localizationsDelegates,
                    supportedLocales: AppLocalizations.supportedLocales,
                    builder: (context, child) {
                      AppLocale.update(Localizations.localeOf(context));
                      return child!;
                    },
                    home: TemplateEditorScreen(
                      initial: workouts.templates.single,
                    ),
                  ),
                ),
              );
              await settle(tester);

              final l10n = lookupAppLocalizations(Locale(language));
              expect(find.text(l10n.templateReorderHint), findsOneWidget);
              expectButtonsArePressable(
                tester,
                reason: '$language template editor initial',
              );

              // Scroll the exercise list into view before dragging.
              await tester.scrollUntilVisible(
                find.text(squat.name),
                200,
                scrollable: find
                    .descendant(
                      of: find.byType(ReorderableListView).first,
                      matching: find.byType(Scrollable),
                    )
                    .first,
              );
              await settle(tester);

              // 1. Drag superset [Pull-ups, Incline Bench] UP so its top enters
              // the top half of Bench Press.
              final supersetKey = find.byKey(ValueKey('group-${pullUps.id!}'));
              final supersetHandle = find
                  .descendant(
                    of: supersetKey,
                    matching: find.byIcon(Icons.drag_handle),
                  )
                  .first;
              final benchRect = tester.getRect(
                find.byKey(ValueKey('row-${bench.id!}')),
              );
              final supersetTop = tester.getTopLeft(supersetKey).dy;
              final handleOffsetInSuperset =
                  tester.getCenter(supersetHandle).dy - supersetTop;
              await dragVerticallyTo(
                tester,
                supersetHandle,
                benchRect.top +
                    benchRect.height * 0.25 +
                    handleOffsetInSuperset,
              );

              // Verify superset stayed together and moved above Bench Press.
              expect(
                tester.getTopLeft(supersetKey).dy,
                lessThan(
                  tester
                      .getTopLeft(find.byKey(ValueKey('row-${bench.id!}')))
                      .dy,
                ),
              );

              // 2. Drag Incline Bench UP above Pull-ups INSIDE the superset.
              final inclineTile = find.byKey(ValueKey('member-${incline.id!}'));
              final pullUpsTile = find.byKey(ValueKey('member-${pullUps.id!}'));
              final inclineHandle = find.descendant(
                of: inclineTile,
                matching: find.byIcon(Icons.drag_handle),
              );
              await dragVerticallyTo(
                tester,
                inclineHandle,
                tester.getTopLeft(pullUpsTile).dy - 10,
              );
              expect(
                tester.getTopLeft(inclineTile).dy,
                lessThan(tester.getTopLeft(pullUpsTile).dy),
              );

              // 3. CustomSemanticsAction: Move Squat up above Bench Press, and
              // move Pull-ups back up above Incline Bench inside the superset.
              final widgetsL10n = WidgetsLocalizations.of(
                tester.element(find.byType(TemplateEditorScreen)),
              );
              final moveUp = widgetsL10n.reorderItemUp;
              final moveDown = widgetsL10n.reorderItemDown;
              expect(moveUp, language == 'en' ? 'Move up' : 'Sposta su');
              expect(moveDown, language == 'en' ? 'Move down' : 'Sposta giù');

              // Move Squat (outer row index 2) UP -> swaps with Bench Press.
              await performCustomAction(
                tester,
                find.byKey(ValueKey('row-${squat.id!}')),
                moveUp,
              );
              // Move whole superset (outer row index 0) DOWN -> below Squat.
              await performCustomAction(tester, supersetKey, moveDown);
              // Inside superset: [Incline, Pull-ups] -> Move Incline DOWN ->
              // [Pull-ups, Incline].
              await performCustomAction(tester, inclineTile, moveDown);

              // Final expected order: [Squat(5), Superset(Pull-ups(3), Incline(2)), Bench(4)]
              // Save and verify persisted in SQLite.
              await tester.tap(find.text(l10n.commonSave));
              await settle(tester);

              final saved = (await tester.runAsync(
                () => WorkoutTemplateRepository().getTemplateById(templateId),
              ))!;
              expect(saved.exerciseIds, [
                squat.id!,
                pullUps.id!,
                incline.id!,
                bench.id!,
              ]);
              expect(saved.exerciseGroupIds, [
                null,
                pullUps.id!,
                pullUps.id!,
                null,
              ]);
              expect(saved.exerciseGroups, [
                [pullUps.id!, incline.id!],
              ]);
              expect(saved.setCounts, [5, 3, 2, 4]);
            } finally {
              semanticsHandle.dispose();
            }
          },
        );
      }
    }

    testWidgets('dragging to the edge scrolls the page, so the last lift of a '
        'long template can become the first in one go', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await initProviders(tester);
      final ten = [for (final e in exercises.exercises.take(10)) e.id!];
      await tester.runAsync(() async {
        await WorkoutTemplateRepository().insertTemplate(
          WorkoutTemplate(
            name: 'Long day',
            exerciseIds: ten,
            createdDate: DateTime(2026, 12, 1),
          ),
        );
        await workouts.loadTemplates();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: user),
            ChangeNotifierProvider.value(value: exercises),
            ChangeNotifierProvider.value(value: workouts),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: TemplateEditorScreen(initial: workouts.templates.single),
          ),
        ),
      );
      await settle(tester);

      final page = find
          .descendant(
            of: find.byType(TemplateEditorScreen),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      final last = find.byKey(ValueKey('row-${ten.last}'));
      await tester.scrollUntilVisible(last, 200, scrollable: page);
      await settle(tester);
      final position = tester.state<ScrollableState>(page).position;
      expect(position.pixels, greaterThan(200));

      final gesture = await tester.startGesture(
        tester.getCenter(
          find.descendant(of: last, matching: find.byIcon(Icons.drag_handle)),
        ),
      );
      await tester.pump();
      final top = tester.getTopLeft(page).dy;
      await gesture.moveTo(Offset(40, top + 5));
      for (var i = 0; i < 400 && position.pixels > 0; i++) {
        await gesture.moveBy(Offset(0, i.isEven ? 1 : -1));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(position.pixels, 0, reason: 'the page follows the finger');
      // Lifted in the card's own shape, not on a square sheet behind it.
      final lifted = find.byWidgetPredicate(
        (w) => w is Material && w.elevation == 6,
      );
      expect(
        tester.widget<Material>(lifted).shape,
        AppTheme.light().cardTheme.shape,
      );
      await gesture.up();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save'));
      // Saving writes to the database, which a slow disk keeps waiting.
      for (
        var i = 0;
        i < 100 && workouts.templates.single.exerciseIds.first != ten.last;
        i++
      ) {
        await settle(tester);
      }
      final saved = workouts.templates.single;
      expect(saved.exerciseIds, [ten.last, ...ten.take(9)]);
    });

    testWidgets('reordering inside a superset canonicalises anchor on save', (
      tester,
    ) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await initProviders(tester);

        late int templateId;
        await tester.runAsync(() async {
          templateId = await WorkoutTemplateRepository().insertTemplate(
            WorkoutTemplate(
              name: 'Arms',
              exerciseIds: [bench.id!, incline.id!],
              exerciseGroupIds: [bench.id!, bench.id!],
              setCounts: [4, 2],
              createdDate: DateTime(2026, 12, 1),
            ),
          );
          await workouts.loadTemplates();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: user),
              ChangeNotifierProvider.value(value: exercises),
              ChangeNotifierProvider.value(value: workouts),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: TemplateEditorScreen(initial: workouts.templates.single),
            ),
          ),
        );
        await settle(tester);

        final widgetsL10n = WidgetsLocalizations.of(
          tester.element(find.byType(TemplateEditorScreen)),
        );
        await performCustomAction(
          tester,
          find.byKey(ValueKey('member-${incline.id!}')),
          widgetsL10n.reorderItemUp,
        );

        final l10n = lookupAppLocalizations(const Locale('en'));
        await tester.tap(find.text(l10n.commonSave));
        await settle(tester);

        final saved = (await tester.runAsync(
          () => WorkoutTemplateRepository().getTemplateById(templateId),
        ))!;
        expect(saved.exerciseIds, [incline.id!, bench.id!]);
        expect(saved.exerciseGroupIds, [incline.id!, incline.id!]);
        expect(saved.setCounts, [2, 4]);
      } finally {
        semanticsHandle.dispose();
      }
    });
  });

  group('NextWorkoutCard follows template new order', () {
    testWidgets('reordering a template shifts same-muscle target on '
        'NextWorkoutCard', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await initProviders(tester);

      late int templateId;
      await tester.runAsync(() async {
        templateId = await WorkoutTemplateRepository().insertTemplate(
          WorkoutTemplate(
            name: 'Push Day',
            // Incline Bench first (0 same-muscle sets ahead), Bench Press
            // second (6 planned sets).
            exerciseIds: [incline.id!, bench.id!],
            setCounts: [3, 6],
            createdDate: DateTime(2026, 12, 1),
          ),
        );
        await workouts.loadTemplates();
      });

      final coach = CoachProvider(
        service: _OrderSensitiveCoachService(
          firstId: bench.id!,
          secondId: incline.id!,
        ),
      );
      addTearDown(coach.dispose);
      coach.update(
        unit: 'kg',
        defaultBarWeightKg: 20,
        historyVersion: 1,
        weighInVersion: 1,
        exercises: exercises.exercises,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: user),
            ChangeNotifierProvider.value(value: exercises),
            ChangeNotifierProvider.value(value: workouts),
            ChangeNotifierProvider.value(value: coach),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: SingleChildScrollView(child: NextWorkoutCard()),
            ),
          ),
        ),
      );
      await settle(tester);

      final en = lookupAppLocalizations(const Locale('en'));
      // With [Incline (3), Bench (6)]: Incline has 0 sets ahead -> 92.5 kg.
      // Bench has 3 same-muscle sets ahead (delta 3 * -1% = -3% -> 90 kg).
      Row rowFor(String name) => tester.widget<Row>(
        find.ancestor(of: find.text(name), matching: find.byType(Row)).first,
      );
      String targetTextFor(String name) {
        final texts = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byWidget(rowFor(name)),
                matching: find.byType(Text),
              ),
            )
            .map((t) => t.data ?? '')
            .toList();
        return texts.last;
      }

      expect(targetTextFor(incline.name), '92.5 kg × 6–8');
      expect(find.text(en.coachNextOrder), findsOneWidget);

      // Reorder template to [Bench (6), Incline (3)]: now Bench is first
      // (92.5 kg) and Incline follows 6 same-muscle sets -> shifts lighter
      // to 90 kg!
      final before = workouts.templates.firstWhere((t) => t.id == templateId);
      await tester.runAsync(
        () => workouts.updateTemplate(
          before.edited(
            name: before.name,
            categoryId: before.categoryId,
            notes: before.notes,
            exerciseIds: [bench.id!, incline.id!],
            exerciseGroupIds: [null, null],
            setCounts: [6, 3],
          ),
        ),
      );
      await settle(tester);

      expect(targetTextFor(bench.name), '92.5 kg × 6–8');
      expect(targetTextFor(incline.name), '90 kg × 6–8');
    });
  });

  group('WorkoutScreen ReorderExercisesSheet', () {
    for (final language in ['en', 'it']) {
      for (final textScale in [1.0, 1.3]) {
        testWidgets(
          '$language at 360dp (scale $textScale): menu opens sheet with coach '
          'note, drags superset & inner members, supports custom semantic '
          'actions, and keeps SetInputForm state alive',
          (tester) async {
            final semanticsHandle = tester.ensureSemantics();
            try {
              tester.view.physicalSize = const Size(1080, 2340);
              tester.view.devicePixelRatio = 3;
              tester.platformDispatcher.textScaleFactorTestValue = textScale;
              addTearDown(tester.view.reset);
              addTearDown(
                tester.platformDispatcher.clearTextScaleFactorTestValue,
              );

              await initProviders(tester);

              await tester.runAsync(() async {
                await workouts.startWorkout(workoutName: 'Push / Pull');
                await workouts.addExerciseToWorkout(bench.id!);
                await workouts.groupExercises([pullUps.id!, incline.id!]);
                await workouts.addExerciseToWorkout(squat.id!);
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
                      create: (_) => CoachProvider(),
                      update: (_, user, workouts, exercises, coach) =>
                          coach!..update(
                            unit: user.weightUnit,
                            defaultBarWeightKg: user.defaultBarWeightKg,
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
                    localizationsDelegates:
                        AppLocalizations.localizationsDelegates,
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

              final l10n = lookupAppLocalizations(Locale(language));

              // Select Bench Press explicitly and type into its SetInputForm to
              // prove kept-alive state survives opening the sheet and moving
              // Bench Press to a different index.
              final typed = language == 'it' ? '82,5' : '82.5';
              workouts.selectExercise(bench.id!);
              await settle(tester);
              final formStateBefore = tester.state(find.byType(SetInputForm));
              await tester.enterText(
                find
                    .descendant(
                      of: find.byType(SetInputForm),
                      matching: find.byType(TextFormField),
                    )
                    .first,
                typed,
              );
              FocusManager.instance.primaryFocus?.unfocus();
              await settle(tester);

              // Open workout overflow menu -> Reorder exercises.
              await tester.tap(find.byTooltip(l10n.workoutOptions));
              await settle(tester);
              expect(find.text(l10n.workoutReorderExercises), findsOneWidget);
              expectButtonsArePressable(
                tester,
                reason: '$language workout menu',
              );

              await tester.tap(find.text(l10n.workoutReorderExercises));
              await settle(tester);

              expect(find.byType(ReorderExercisesSheet), findsOneWidget);
              expect(find.text(l10n.workoutReorderCoachNote), findsOneWidget);
              expectButtonsArePressable(
                tester,
                reason: '$language reorder sheet open',
              );

              // 1. Drag superset [Pull-ups, Incline Bench] UP so its top enters
              // the top half of Bench Press.
              final supersetKey = find.byKey(ValueKey('group-${pullUps.id!}'));
              final supersetHandle = find
                  .descendant(
                    of: supersetKey,
                    matching: find.byIcon(Icons.drag_handle),
                  )
                  .first;
              final benchRect = tester.getRect(
                find.byKey(ValueKey('row-${bench.id!}')),
              );
              final supersetTop = tester.getTopLeft(supersetKey).dy;
              final handleOffsetInSuperset =
                  tester.getCenter(supersetHandle).dy - supersetTop;
              await dragVerticallyTo(
                tester,
                supersetHandle,
                benchRect.top +
                    benchRect.height * 0.25 +
                    handleOffsetInSuperset,
              );
              await settle(tester);

              expect(workouts.groupedWorkoutRows(), [
                [pullUps.id!, incline.id!],
                [bench.id!],
                [squat.id!],
              ]);

              // 2. Drag Incline Bench UP above Pull-ups inside the superset.
              final inclineMember = find.byKey(
                ValueKey('member-${incline.id!}'),
              );
              final pullUpsMember = find.byKey(
                ValueKey('member-${pullUps.id!}'),
              );
              await dragVerticallyTo(
                tester,
                find.descendant(
                  of: inclineMember,
                  matching: find.byIcon(Icons.drag_handle),
                ),
                tester.getTopLeft(pullUpsMember).dy - 10,
              );
              await settle(tester);

              expect(workouts.groupedWorkoutRows(), [
                [incline.id!, pullUps.id!],
                [bench.id!],
                [squat.id!],
              ]);

              // 3. CustomSemanticsAction: Move Squat UP (above Bench Press), and
              // move Pull-ups UP inside the superset -> [Pull-ups, Incline].
              final widgetsL10n = WidgetsLocalizations.of(
                tester.element(find.byType(ReorderExercisesSheet)),
              );
              await performCustomAction(
                tester,
                find.byKey(ValueKey('row-${squat.id!}')),
                widgetsL10n.reorderItemUp,
              );
              await performCustomAction(
                tester,
                pullUpsMember,
                widgetsL10n.reorderItemUp,
              );

              expect(workouts.groupedWorkoutRows(), [
                [pullUps.id!, incline.id!],
                [squat.id!],
                [bench.id!],
              ]);
              expect(workouts.getCurrentWorkoutExercises(), [
                pullUps.id!,
                incline.id!,
                squat.id!,
                bench.id!,
              ]);

              // Verify persisted outline AND DB groupOrder match. It is written
              // after the database, which a slow disk keeps waiting.
              final shown = workouts.getCurrentWorkoutExercises();
              Future<ActiveOutline?> saved() =>
                  tester.runAsync<ActiveOutline?>(ActiveOutlineStore().read);
              var outline = await saved();
              for (
                var i = 0;
                i < 100 && !listEquals(outline?.exerciseIds, shown);
                i++
              ) {
                await settle(tester);
                outline = await saved();
              }
              expect(outline!.exerciseIds, [
                pullUps.id!,
                incline.id!,
                squat.id!,
                bench.id!,
              ]);
              final dbGroups = await tester.runAsync(
                () => WorkoutRepository().getWorkoutExerciseGroups(
                  workouts.activeWorkout!.id!,
                ),
              );
              expect(dbGroups!.map((g) => (g.exerciseId, g.groupOrder)), [
                (pullUps.id!, 0),
                (incline.id!, 1),
              ]);

              // Close the sheet and confirm Bench Press's kept-alive SetInputForm
              // kept its exact State and '82.5' input.
              await tester.tap(find.text(l10n.commonDone));
              await settle(tester);
              expect(find.byType(ReorderExercisesSheet), findsNothing);

              final listScrollable = find
                  .descendant(
                    of: find.byType(ListView),
                    matching: find.byType(Scrollable),
                  )
                  .first;
              await tester.scrollUntilVisible(
                find.text(typed),
                200,
                scrollable: listScrollable,
              );
              await settle(tester);
              expect(
                tester.state(find.byType(SetInputForm)),
                same(formStateBefore),
              );
              expect(find.text(typed), findsOneWidget);
            } finally {
              semanticsHandle.dispose();
            }
          },
        );
      }
    }
  });
}
