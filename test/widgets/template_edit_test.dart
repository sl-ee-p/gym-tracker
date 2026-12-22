// Plan 4 T1: templates can be edited and duplicated, not only created and
// deleted. Real providers on a real SQLite database, in Italian.

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/data_labels.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/templates_screen.dart';
import 'package:gym_app/screens/workout_detail_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/services/workout_template_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late List<int> ids;
  late List<String> names;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_template_edit');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    final rows = await db.query('exercises', orderBy: 'id', limit: 4);
    ids = [for (final r in rows) r['id'] as int];
    names = [for (final r in rows) r['name'] as String];
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  group('WorkoutProvider', () {
    test('updateTemplate saves the new fields and keeps id and date', () async {
      final created = DateTime(2026, 11, 1);
      final id = await WorkoutTemplateRepository().insertTemplate(
        WorkoutTemplate(
          name: 'Push',
          notes: 'heavy',
          categoryId: 1,
          exerciseIds: [ids[0], ids[1]],
          createdDate: created,
        ),
      );
      final provider = WorkoutProvider();
      await provider.loadTemplates();

      await provider.updateTemplate(
        provider.templates.single.edited(
          name: 'Push A',
          categoryId: null,
          notes: null,
          exerciseIds: [ids[1], ids[2], ids[3]],
          exerciseGroupIds: [null, ids[2], ids[2]],
          setCounts: [null, 4, null],
        ),
      );

      final stored = (await WorkoutTemplateRepository().getTemplateById(id))!;
      expect(stored.name, 'Push A');
      expect(stored.categoryId, isNull);
      expect(stored.notes, isNull);
      expect(stored.exerciseIds, [ids[1], ids[2], ids[3]]);
      expect(stored.exerciseGroups, [
        [ids[2], ids[3]],
      ]);
      expect(stored.setCounts, [null, 4, null]);
      expect(stored.createdDate, created);
      expect(provider.templates.single.name, 'Push A');
    });

    test('duplicateTemplate stores an independent copy listed first', () async {
      await WorkoutTemplateRepository().insertTemplate(
        WorkoutTemplate(
          name: 'Legs',
          exerciseIds: [ids[0], ids[1]],
          exerciseGroupIds: [ids[0], ids[0]],
          createdDate: DateTime(2026, 11, 1),
        ),
      );
      final provider = WorkoutProvider();
      await provider.loadTemplates();

      final copy = await provider.duplicateTemplate(
        provider.templates.single,
        name: 'Legs (copy)',
      );

      expect(provider.templates.map((t) => t.name), ['Legs (copy)', 'Legs']);
      expect(copy.id, isNot(provider.templates.last.id));
      final stored = await WorkoutTemplateRepository().getAllTemplates();
      expect(stored, hasLength(2));
      final storedCopy = stored.firstWhere((t) => t.id == copy.id);
      expect(storedCopy.exerciseGroups, [
        [ids[0], ids[1]],
      ]);
    });
  });

  group('Templates screen (Italian)', () {
    late WorkoutProvider workouts;
    late ExerciseProvider exercises;
    late UserProvider user;

    Future<void> pumpScreen(WidgetTester tester) async {
      workouts = WorkoutProvider();
      exercises = ExerciseProvider();
      user = UserProvider();
      await tester.runAsync(() async {
        await user.initialize();
        await exercises.initialize();
        await workouts.loadTemplates();
      });
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: workouts),
            ChangeNotifierProvider.value(value: exercises),
            ChangeNotifierProvider.value(value: user),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('it'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const TemplatesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Lets real SQLite I/O finish until [done] holds, up to 5 s. A fixed
    /// wait flaked on a slow CI runner.
    Future<void> settleIo(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 50 && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
      }
    }

    testWidgets(
      'tapping a template opens it filled in, and saving updates it',
      (tester) async {
        await tester.runAsync(() async {
          await WorkoutTemplateRepository().insertTemplate(
            WorkoutTemplate(
              name: 'Pull Revised',
              notes: 'Lento in discesa',
              exerciseIds: [ids[0], ids[1], ids[2]],
              exerciseGroupIds: [null, ids[1], ids[1]],
              createdDate: DateTime(2026, 11, 1),
            ),
          );
        });
        await pumpScreen(tester);
        final it = lookupAppLocalizations(const Locale('it'));

        await tester.tap(find.text('Pull Revised'));
        await tester.pumpAndSettle();

        expect(find.text(it.templatesEdit), findsOneWidget);
        expect(find.widgetWithText(TextField, 'Pull Revised'), findsOneWidget);
        expect(
          find.widgetWithText(TextField, 'Lento in discesa'),
          findsOneWidget,
        );
        for (final name in names.take(3)) {
          expect(find.text(name), findsOneWidget);
        }
        expect(find.text(it.workoutSuperset), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextField, 'Pull Revised'),
          'Pull B',
        );
        await tester.tap(find.text(it.commonSave));
        await settleIo(
          tester,
          () =>
              find.text(it.templatesEdit).evaluate().isEmpty &&
              find.text('Pull B').evaluate().isNotEmpty,
        );

        expect(find.text(it.templatesEdit), findsNothing);
        expect(find.text('Pull B'), findsOneWidget);
        final stored = await tester.runAsync(
          () => WorkoutTemplateRepository().getAllTemplates(),
        );
        expect(stored!.single.name, 'Pull B');
        expect(stored.single.exerciseIds, [ids[0], ids[1], ids[2]]);
        expect(stored.single.exerciseGroups, [
          [ids[1], ids[2]],
        ]);
      },
    );

    testWidgets("taking a superset's first exercise leaves the rest paired", (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await WorkoutTemplateRepository().insertTemplate(
          WorkoutTemplate(
            name: 'Push',
            exerciseIds: ids,
            exerciseGroupIds: [ids[0], ids[0], ids[0], null],
            createdDate: DateTime(2026, 11, 1),
          ),
        );
      });
      await pumpScreen(tester);
      final it = lookupAppLocalizations(const Locale('it'));
      await tester.tap(find.text('Push'));
      await tester.pumpAndSettle();

      final menu = find.byTooltip(it.exercisesOptions).last;
      await tester.ensureVisible(menu);
      await tester.pumpAndSettle();
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text(it.workoutGroupWith));
      await tester.pumpAndSettle();
      await tester.tap(find.text(names[0]).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(it.pickerAddCount(1)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(it.commonSave));
      await settleIo(
        tester,
        () => find.text(it.templatesEdit).evaluate().isEmpty,
      );

      final groups = [
        for (final g in workouts.templates.single.exerciseGroups) g.toSet(),
      ];
      expect(groups, hasLength(2));
      expect(groups, contains(equals({ids[0], ids[3]})));
      expect(groups, contains(equals({ids[1], ids[2]})));
    });

    testWidgets('the editor header fits a 360 dp phone in Italian', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await WorkoutTemplateRepository().insertTemplate(
          WorkoutTemplate(
            name: 'Push',
            exerciseIds: [ids[0]],
            createdDate: DateTime(2026, 11, 1),
          ),
        );
      });
      await pumpScreen(tester);
      final it = lookupAppLocalizations(const Locale('it'));

      await tester.tap(find.text('Push'));
      await tester.pumpAndSettle();

      // One line: it used to be squeezed into a column of letters.
      final title = tester.getSize(find.text(it.navExercises));
      expect(title.height, lessThan(40));
      expect(title.width, greaterThan(60));
      expect(find.text(it.workoutAddExercise), findsOneWidget);
      expect(find.text(it.workoutAddSuperset), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Duplicate from the menu adds a "(copia)" template', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await WorkoutTemplateRepository().insertTemplate(
          WorkoutTemplate(
            name: 'Push',
            exerciseIds: [ids[0]],
            createdDate: DateTime(2026, 11, 1),
          ),
        );
      });
      await pumpScreen(tester);
      final it = lookupAppLocalizations(const Locale('it'));

      await tester.tap(find.byTooltip(it.templatesOptions));
      await tester.pumpAndSettle();
      expect(find.text(it.templatesEdit), findsOneWidget);
      expect(find.text(it.templatesDelete), findsOneWidget);
      await tester.tap(find.text(it.templatesDuplicate));
      await settleIo(
        tester,
        () =>
            find.text(it.templatesCopied('Push (copia)')).evaluate().isNotEmpty,
      );

      expect(find.text('Push (copia)'), findsWidgets);
      expect(find.text(it.templatesCopied('Push (copia)')), findsOneWidget);
      expect(workouts.templates, hasLength(2));
    });
  });

  group('Save a workout as a template (T2)', () {
    /// Logs and finishes a workout: ids[0] × 2 working sets after a
    /// warm-up, then ids[1] and ids[2] as a superset, one set each.
    Future<int> logWorkout(WorkoutProvider provider) async {
      await provider.startWorkout();
      final id = provider.activeWorkout!.id!;
      await provider.addSet(
        exerciseId: ids[0],
        weight: 40,
        reps: 8,
        isWarmup: true,
      );
      await provider.addSet(exerciseId: ids[0], weight: 60, reps: 8);
      await provider.addSet(exerciseId: ids[0], weight: 60, reps: 7);
      await provider.addSet(exerciseId: ids[1], weight: 20, reps: 10);
      await provider.addSet(exerciseId: ids[2], weight: 30, reps: 10);
      await provider.groupExercises([ids[1], ids[2]]);
      await provider.completeWorkout();
      return id;
    }

    test('saveWorkoutAsTemplate keeps order and the superset', () async {
      final provider = WorkoutProvider();
      final workoutId = await logWorkout(provider);

      final template = await provider.saveWorkoutAsTemplate(
        workoutId,
        name: 'Push',
      );

      final stored = (await WorkoutTemplateRepository().getTemplateById(
        template.id!,
      ))!;
      expect(stored.name, 'Push');
      expect(stored.exerciseIds, [ids[0], ids[1], ids[2]]);
      expect(stored.exerciseGroups, [
        [ids[1], ids[2]],
      ]);
      expect(stored.categoryId, isNotNull);
      expect(provider.templates.first.id, template.id);
    });

    testWidgets('Workout details → Save as template, in Italian', (
      tester,
    ) async {
      final workouts = WorkoutProvider();
      final exercises = ExerciseProvider();
      final user = UserProvider();
      final progress = ProgressProvider();
      late int workoutId;
      late String suggestion;
      await tester.runAsync(() async {
        await user.initialize();
        await exercises.initialize();
        workoutId = await logWorkout(workouts);
        final category = exercises.getCategoryById(
          exercises.getExerciseById(ids[0])!.categoryId,
        )!;
        suggestion = category.name;
      });
      final session = (await tester.runAsync(
        () => WorkoutRepository().getWorkoutById(workoutId),
      ))!;
      final it = lookupAppLocalizations(const Locale('it'));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: workouts),
            ChangeNotifierProvider.value(value: exercises),
            ChangeNotifierProvider.value(value: user),
            ChangeNotifierProvider.value(value: progress),
          ],
          child: MaterialApp(
            locale: const Locale('it'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: WorkoutDetailScreen(workout: session),
          ),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }

      await tester.tap(find.byTooltip(it.detailSaveAsTemplate));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      // The name starts as the workout's main category (shown translated).
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, categoryLabel(it, suggestion));
      await tester.enterText(find.byType(TextField), 'Spinta A');
      await tester.tap(find.text(it.commonSave));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(find.text(it.templateSavedAs('Spinta A')), findsOneWidget);
      expect(workouts.templates.single.name, 'Spinta A');
      expect(workouts.templates.single.exerciseIds, [ids[0], ids[1], ids[2]]);
    });
  });

  group('Planned sets (T3)', () {
    test('a workout started from a template knows its counts, also after '
        'a restart and an edit', () async {
      final templateId = await WorkoutTemplateRepository().insertTemplate(
        WorkoutTemplate(
          name: 'Pull',
          exerciseIds: [ids[0], ids[1]],
          setCounts: [3, null],
          createdDate: DateTime(2026, 11, 1),
        ),
      );
      final provider = WorkoutProvider();
      await provider.loadTemplates();
      await provider.startWorkoutFromTemplate(templateId);

      expect(provider.activeWorkout!.templateId, templateId);
      expect(provider.plannedSetsFor(ids[0]), 3);
      expect(provider.plannedSetsFor(ids[1]), isNull);
      expect(provider.plannedSetsFor(ids[2]), isNull);

      // A restart: the template id is stored on the workout, and the
      // template's exercises without a set yet come back in its order.
      await provider.addSet(exerciseId: ids[1], weight: 30, reps: 10);
      await provider.addExerciseToWorkout(ids[3]);
      final reloaded = WorkoutProvider();
      await reloaded.initialize();
      expect(reloaded.activeWorkout!.templateId, templateId);
      expect(reloaded.plannedSetsFor(ids[0]), 3);
      expect(reloaded.getCurrentWorkoutExercises(), [ids[0], ids[1]]);

      // Editing the template mid-workout changes the plan.
      await reloaded.updateTemplate(
        reloaded.templates.single.edited(
          name: 'Pull',
          categoryId: null,
          notes: null,
          exerciseIds: [ids[0], ids[1]],
          exerciseGroupIds: [null, null],
          setCounts: [4, 2],
        ),
      );
      expect(reloaded.plannedSetsFor(ids[0]), 4);
      expect(reloaded.plannedSetsFor(ids[1]), 2);

      // A deleted template plans nothing.
      await reloaded.deleteTemplate(templateId);
      expect(reloaded.plannedSetsFor(ids[0]), isNull);
    });

    test('a workout not started from a template plans nothing', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout(workoutName: 'Free');
      expect(provider.activeWorkout!.templateId, isNull);
      expect(provider.plannedSetsFor(ids[0]), isNull);
    });

    test('Save as template takes the working sets done', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout();
      final workoutId = provider.activeWorkout!.id!;
      await provider.addSet(
        exerciseId: ids[0],
        weight: 40,
        reps: 8,
        isWarmup: true,
      );
      await provider.addSet(exerciseId: ids[0], weight: 60, reps: 8);
      await provider.addSet(exerciseId: ids[0], weight: 60, reps: 7);
      await provider.addSet(exerciseId: ids[1], weight: 20, reps: 10);
      await provider.completeWorkout();

      final template = await provider.saveWorkoutAsTemplate(
        workoutId,
        name: 'Push',
      );
      final stored = (await WorkoutTemplateRepository().getTemplateById(
        template.id!,
      ))!;
      expect(stored.setCounts, [2, 1]);
    });

    testWidgets('the editor steps a set count and saves it', (tester) async {
      await tester.runAsync(() async {
        await WorkoutTemplateRepository().insertTemplate(
          WorkoutTemplate(
            name: 'Legs',
            exerciseIds: [ids[0], ids[1]],
            setCounts: [2, null],
            createdDate: DateTime(2026, 11, 1),
          ),
        );
      });
      final workouts = WorkoutProvider();
      final exercises = ExerciseProvider();
      await tester.runAsync(() async {
        await exercises.initialize();
        await workouts.loadTemplates();
      });
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: workouts),
            ChangeNotifierProvider.value(value: exercises),
          ],
          child: const MaterialApp(
            locale: Locale('it'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: TemplatesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final it = lookupAppLocalizations(const Locale('it'));

      await tester.tap(find.text('Legs'));
      await tester.pumpAndSettle();
      expect(find.text(it.templateSetCount(2)), findsOneWidget);
      expect(find.text(it.templateSetCountNone), findsOneWidget);

      // First exercise 2 → 1 → none; second none → 3 → 4.
      await tester.tap(find.byTooltip(it.templateFewerSets).first);
      await tester.pump();
      await tester.tap(find.byTooltip(it.templateFewerSets).first);
      await tester.pump();
      await tester.tap(find.byTooltip(it.templateMoreSets).last);
      await tester.pump();
      await tester.tap(find.byTooltip(it.templateMoreSets).last);
      await tester.pump();
      expect(find.text(it.templateSetCount(4)), findsOneWidget);
      expect(find.text(it.templateSetCountNone), findsOneWidget);

      await tester.tap(find.text(it.commonSave));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
      }
      final stored = await tester.runAsync(
        () => WorkoutTemplateRepository().getAllTemplates(),
      );
      expect(stored!.single.setCounts, [null, 4]);
    });
  });

  group('Order and rotation (T4)', () {
    Future<WorkoutProvider> threeTemplates() async {
      for (final (i, name) in ['Push', 'Pull', 'Legs'].indexed) {
        await WorkoutTemplateRepository().insertTemplate(
          WorkoutTemplate(
            name: name,
            exerciseIds: [ids[i]],
            createdDate: DateTime(2026, 11, 1 + i),
          ),
        );
      }
      final provider = WorkoutProvider();
      await provider.loadTemplates();
      return provider;
    }

    test('newest first until reordered; the order is stored', () async {
      final provider = await threeTemplates();
      expect(provider.templates.map((t) => t.name), ['Legs', 'Pull', 'Push']);

      // Push to the top (onReorderItem indexes: the final position).
      await provider.reorderTemplates(2, 0);
      expect(provider.templates.map((t) => t.name), ['Push', 'Legs', 'Pull']);

      final reloaded = WorkoutProvider();
      await reloaded.loadTemplates();
      expect(reloaded.templates.map((t) => t.name), ['Push', 'Legs', 'Pull']);
    });

    test('a new template goes first before any reorder, last after', () async {
      final provider = await threeTemplates();
      await provider.createTemplate(name: 'Arms', exerciseIds: [ids[3]]);
      expect(provider.templates.first.name, 'Arms');

      await provider.reorderTemplates(0, 3);
      expect(provider.templates.last.name, 'Arms');
      await provider.duplicateTemplate(
        provider.templates.first,
        name: 'Legs (copy)',
      );
      expect(provider.templates.last.name, 'Legs (copy)');

      final reloaded = WorkoutProvider();
      await reloaded.loadTemplates();
      expect(
        reloaded.templates.map((t) => t.name),
        provider.templates.map((t) => t.name),
      );
    });

    testWidgets('the rotation switch shows with 2+ templates and is saved', (
      tester,
    ) async {
      await tester.runAsync(threeTemplates);
      final workouts = WorkoutProvider();
      final exercises = ExerciseProvider();
      final user = UserProvider();
      await tester.runAsync(() async {
        await user.initialize();
        await exercises.initialize();
        await workouts.loadTemplates();
      });
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: workouts),
            ChangeNotifierProvider.value(value: exercises),
            ChangeNotifierProvider.value(value: user),
          ],
          child: const MaterialApp(
            locale: Locale('it'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: TemplatesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final it = lookupAppLocalizations(const Locale('it'));

      expect(find.text(it.templatesRotation), findsOneWidget);
      expect(user.templateRotation, isFalse);
      await tester.tap(find.text(it.templatesRotation));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
      }
      expect(user.templateRotation, isTrue);
      final stored = await tester.runAsync(() => db.query('user_profiles'));
      expect(stored!.single['templateRotation'], 1);
    });
  });
}
