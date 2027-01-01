// Plan 13 A5: muscles by tapping, "Main" selection and promotion, custom muscle
// preservation (lossless round trip), "Other…", live 3D figure, and full-page
// layout at 360 dp in English and Italian.

import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/screens/exercise_form_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/utils/body_regions.dart';
import 'package:gym_app/widgets/body/body_assets.dart';
import 'package:gym_app/widgets/body/body_scene.dart';
import 'package:gym_app/widgets/muscle_group_picker.dart';
import 'package:gym_app/widgets/system_nav_bar_spacer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/tappable.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final en = lookupAppLocalizations(const Locale('en'));
  final it = lookupAppLocalizations(const Locale('it'));

  group('muscle picker helpers', () {
    test('musclePreviewHeat lights main full, secondary half, rest zero', () {
      final heat = musclePreviewHeat(['Chest', 'Triceps', 'Shoulders']);
      expect(heat, hasLength(BodyRegion.values.length));
      expect(heat[BodyRegion.chest.index], 1.0);
      expect(heat[BodyRegion.triceps.index], 0.5);
      expect(heat[BodyRegion.shoulders.index], 0.5);
      expect(heat[BodyRegion.quads.index], 0.0);

      // Lower Back lights up on the 3D figure.
      final lowerBack = musclePreviewHeat(['Lower Back']);
      expect(lowerBack[BodyRegion.lowerBack.index], 1.0);

      // Custom unknown words light nothing.
      expect(musclePreviewHeat(['Wingspan Stabilizers']), everyElement(0.0));
      expect(musclePreviewHeat(const []), everyElement(0.0));
    });

    test('preferBackViewForMuscles follows the first known muscle', () {
      expect(preferBackViewForMuscles(['Back', 'Biceps']), isTrue);
      expect(preferBackViewForMuscles(['Hamstrings', 'Glutes']), isTrue);
      expect(preferBackViewForMuscles(['Lower Back']), isTrue);
      expect(preferBackViewForMuscles(['Custom', 'Lats']), isTrue);
      expect(preferBackViewForMuscles(['Chest', 'Triceps']), isFalse);
      expect(preferBackViewForMuscles(['Full Body']), isFalse);
      expect(preferBackViewForMuscles(const []), isFalse);
    });

    test('promoteMuscleToMain moves target to index 0 keeping case and order', () {
      expect(
        promoteMuscleToMain(['Chest', 'Triceps', 'Shoulders'], 1),
        ['Triceps', 'Chest', 'Shoulders'],
      );
      expect(
        promoteMuscleToMain(['TRICEPS', 'Wingspan', 'chest'], 2),
        ['chest', 'TRICEPS', 'Wingspan'],
      );
      expect(promoteMuscleToMain(['Chest'], 0), ['Chest']);
    });

    test('the main muscle is the one its sets count whole for', () {
      for (final groups in [
        ['Chest', 'Triceps'],
        ['Wingspan', 'Triceps', 'Chest'],
        ['', 'Lats'],
      ]) {
        final main = mainMuscleIndex(groups);
        final region = bodyRegionsOf([groups[main]]).first;
        expect(setCountsOf(groups, 2)[region]!.direct, 2, reason: '$groups');
      }
      expect(mainMuscleIndex(['Wingspan', 'Triceps']), 1);
      // Nothing to count: the first word stands.
      expect(mainMuscleIndex(['', 'Wingspan', 'Serratus']), 1);
      expect(mainMuscleIndex(const []), -1);
    });

    test('a lit region is taken out by what lights it, the muscle first', () {
      expect(entryLighting(BodyRegion.lats, ['Chest', 'Back']), 1);
      expect(entryLighting(BodyRegion.lats, ['Lats', 'Back']), 0);
      expect(entryLighting(BodyRegion.shins, ['Full Body']), 0);
      expect(entryLighting(BodyRegion.quads, ['quads']), 0);
      expect(entryLighting(BodyRegion.chest, ['Back']), -1);
    });

    test('parseAndAddCustomMuscles handles custom text, commas, and l10n names', () {
      expect(
        parseAndAddCustomMuscles(const [], 'Hip flexors, Serratus', en),
        ['Hip flexors', 'Serratus'],
      );
      // Typing a localised known name resolves to canonical English.
      expect(
        parseAndAddCustomMuscles(['Triceps'], 'Petto, Flessori', it),
        ['Triceps', 'Chest', 'Flessori'],
      );
      // Deduplicates without altering existing casing.
      expect(
        parseAndAddCustomMuscles(['chest'], 'Chest, Triceps', en),
        ['chest', 'Triceps'],
      );
    });
  });

  group('ExerciseFormScreen', () {
    late Directory tempDir;
    late Database db;
    late int categoryId;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = Directory.systemTemp.createTempSync('gym_app_exercise_form');
      db = await DatabaseHelper().openDatabaseAt(
        p.join(tempDir.path, 'gym_tracker.db'),
      );
      DatabaseHelper.setDatabaseForTesting(db);
      categoryId =
          (await db.query('exercise_categories')).first['id'] as int;
    });

    tearDown(() async {
      BodyAssets.reset();
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      tempDir.deleteSync(recursive: true);
      AppLocale.reset();
    });

    Future<void> settle(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 100 && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    Future<ExerciseProvider> pumpForm(
      WidgetTester tester, {
      Exercise? exercise,
      Locale locale = const Locale('en'),
      double textScale = 1.0,
    }) async {
      tester.view.physicalSize = const Size(1080, 2340); // 360 x 780 dp
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final exercises = ExerciseProvider();
      await tester.runAsync(exercises.initialize);
      final user = UserProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: exercises),
            ChangeNotifierProvider.value(value: user),
          ],
          child: MaterialApp(
            key: UniqueKey(),
            theme: AppTheme.light(),
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ExerciseFormScreen(exercise: exercise),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return exercises;
    }

    testWidgets('tapping chips in Italian stores canonical English with first as Main', (
      tester,
    ) async {
      final exercises = await pumpForm(tester, locale: const Locale('it'));
      expect(find.byType(SystemNavBarSpacer), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, it.exerciseFormName),
        'Spinte manubri',
      );
      await tester.tap(find.text(it.exerciseFormCategory));
      await tester.pumpAndSettle();
      await tester.tap(find.text(it.categoryPush).last);
      await tester.pumpAndSettle();

      // Tap Petto first -> becomes Main; figure lights chest at 1.0.
      final chestChip = find.byKey(const ValueKey('offer-muscle-Chest'));
      await tester.ensureVisible(chestChip);
      await tester.tap(chestChip);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('selected-muscle-0')), findsOneWidget);
      expect(find.text(it.exerciseFormMuscleMain), findsOneWidget);
      var scene = tester.widget<BodyScene>(find.byType(BodyScene));
      expect(scene.heat[BodyRegion.chest.index], 1.0);
      expect(scene.heat[BodyRegion.triceps.index], 0.0);

      // Tap Tricipiti second -> secondary; figure lights triceps at 0.5 and turns to back.
      final tricepsChip = find.byKey(const ValueKey('offer-muscle-Triceps'));
      await tester.ensureVisible(tricepsChip);
      await tester.tap(tricepsChip);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('selected-muscle-1')), findsOneWidget);
      scene = tester.widget<BodyScene>(find.byType(BodyScene));
      expect(scene.heat[BodyRegion.chest.index], 1.0);
      expect(scene.heat[BodyRegion.triceps.index], 0.5);
      expect(scene.controller!.facing.value, BodySceneController.back);

      // Front/Back pills manually turn the preview figure.
      await tester.ensureVisible(find.text(it.bodyViewFront));
      await tester.tap(find.text(it.bodyViewFront));
      await tester.pumpAndSettle();
      expect(scene.controller!.facing.value, BodySceneController.front);

      // Save via AppBar Save button.
      await tester.tap(find.text(it.commonSave));
      await settle(
        tester,
        () => exercises.findByName('Spinte manubri') != null,
      );

      final saved = exercises.findByName('Spinte manubri')!;
      expect(saved.muscleGroups, ['Chest', 'Triceps']);
      final row = (await tester.runAsync(
        () => db.query('exercises', where: 'id = ?', whereArgs: [saved.id]),
      ))!.single;
      expect(row['muscleGroups'], 'Chest,Triceps');
    });

    group("the lifter's own targets (plan 13, G1)", () {
      Future<int> stored(WidgetTester tester, Map<String, Object?> own) async =>
          (await tester.runAsync(
            () => db.insert('exercises', {
              ...Exercise(name: 'Panca', categoryId: categoryId).toMap(),
              ...own,
            }),
          ))!;
      Future<Map<String, Object?>> row(WidgetTester tester, int id) async =>
          (await tester.runAsync(
            () => db.query('exercises', where: 'id = ?', whereArgs: [id]),
          ))!.single;
      Future<Exercise> open(
        WidgetTester tester,
        int id, {
        Locale locale = const Locale('it'),
      }) async {
        final exercise = Exercise.fromMap(await row(tester, id));
        await pumpForm(tester, exercise: exercise, locale: locale);
        return exercise;
      }

      Future<void> type(WidgetTester tester, String label, String text) async {
        final field = find.widgetWithText(TextFormField, label);
        await tester.ensureVisible(field);
        await tester.enterText(field, text);
        await tester.pumpAndSettle();
      }

      Future<void> save(WidgetTester tester) async {
        await tester.tap(find.text(it.commonSave));
        await settle(
          tester,
          () => find.byType(ExerciseFormScreen).evaluate().isEmpty,
        );
      }

      testWidgets('are saved, shown again and taken back', (tester) async {
        final id = await stored(tester, const {});
        await open(tester, id);
        // Nothing is asked of who rates no sets.
        expect(find.text(it.exerciseFormTargetRpe), findsNothing);
        final rest = find.byKey(const ValueKey('restSelector'));
        await tester.ensureVisible(rest);
        await tester.tap(rest);
        await tester.pumpAndSettle();
        await tester.tap(find.text('02:30').last);
        await tester.pumpAndSettle();
        await type(tester, it.exerciseFormRepsFrom, '6');
        await type(tester, it.exerciseFormRepsTo, '10');
        expect(tester.takeException(), isNull);
        await save(tester);
        var saved = await row(tester, id);
        expect(
          [saved['restSeconds'], saved['repMin'], saved['repMax']],
          [150, 6, 10],
        );

        await open(tester, id);
        expect(find.text('02:30'), findsOneWidget);
        expect(find.widgetWithText(TextFormField, '6'), findsOneWidget);
        await tester.ensureVisible(rest);
        await tester.tap(rest);
        await tester.pumpAndSettle();
        await tester.tap(find.text(it.exerciseFormTargetNone).last);
        await tester.pumpAndSettle();
        await type(tester, it.exerciseFormRepsFrom, '');
        await type(tester, it.exerciseFormRepsTo, '');
        await save(tester);
        saved = await row(tester, id);
        for (final column in ['restSeconds', 'repMin', 'repMax']) {
          expect(saved[column], isNull, reason: column);
        }
      });

      testWidgets('a rest and an effort that are on no list stay as they are', (
        tester,
      ) async {
        final id = await stored(tester, {
          'restSeconds': 100,
          'targetRpe': 8.25,
          'repMin': 8,
          'repMax': 8,
        });
        await open(tester, id);
        // Set while sets were rated: it can still be seen and taken back.
        expect(find.text(it.exerciseFormTargetRpe), findsOneWidget);
        expect(find.text('01:40'), findsOneWidget);
        await save(tester);
        final saved = await row(tester, id);
        expect(saved['restSeconds'], 100);
        expect(saved['targetRpe'], 8.25);
        expect([saved['repMin'], saved['repMax']], [8, 8]);
      });

      testWidgets('half a range, or one the wrong way round, is not saved', (
        tester,
      ) async {
        final id = await stored(tester, const {});
        await open(tester, id);
        final wrong = find.text(
          it.exerciseFormRepsInvalid(Exercise.maxOwnReps),
        );
        await type(tester, it.exerciseFormRepsFrom, '8');
        // Not while the other half may still be coming.
        expect(wrong, findsNothing);
        await tester.tap(find.text(it.commonSave));
        await tester.pumpAndSettle();
        expect(find.byType(ExerciseFormScreen), findsOneWidget);
        expect(wrong, findsOneWidget);
        for (final top in ['6', '51', '0']) {
          await type(tester, it.exerciseFormRepsTo, top);
          expect(wrong, findsOneWidget, reason: top);
        }
        await type(tester, it.exerciseFormRepsTo, '12');
        expect(wrong, findsNothing);
        expect((await row(tester, id))['repMin'], isNull);
        await save(tester);
        expect((await row(tester, id))['repMin'], 8);
      });
    });

    testWidgets('promoting another selected muscle to Main updates stored order', (
      tester,
    ) async {
      final id = await tester.runAsync(
        () => ExerciseRepository().insertExercise(
          Exercise(
            name: 'Close Grip Press',
            categoryId: categoryId,
            muscleGroups: ['Chest', 'Triceps', 'Shoulders'],
          ),
        ),
      );
      final exercises = await pumpForm(
        tester,
        exercise: Exercise(
          id: id,
          name: 'Close Grip Press',
          categoryId: categoryId,
          muscleGroups: ['Chest', 'Triceps', 'Shoulders'],
        ),
      );

      // Initially Chest is Main (heat 1.0) and Triceps is secondary (0.5).
      var scene = tester.widget<BodyScene>(find.byType(BodyScene));
      expect(scene.heat[BodyRegion.chest.index], 1.0);
      expect(scene.heat[BodyRegion.triceps.index], 0.5);

      // Tap secondary selected chip Triceps to promote it to Main.
      final tricepsSelected = find.byKey(const ValueKey('selected-muscle-1'));
      await tester.ensureVisible(tricepsSelected);
      await tester.tap(tricepsSelected);
      await tester.pumpAndSettle();

      scene = tester.widget<BodyScene>(find.byType(BodyScene));
      expect(scene.heat[BodyRegion.triceps.index], 1.0);
      expect(scene.heat[BodyRegion.chest.index], 0.5);
      expect(scene.heat[BodyRegion.shoulders.index], 0.5);

      // Save and verify stored order has Triceps first.
      await tester.tap(find.text(en.commonSave));
      await settle(
        tester,
        () => exercises.getExerciseById(id!)!.muscleGroups.first == 'Triceps',
      );
      expect(
        exercises.getExerciseById(id!)!.muscleGroups,
        ['Triceps', 'Chest', 'Shoulders'],
      );
      final row = (await tester.runAsync(
        () => db.query('exercises', where: 'id = ?', whereArgs: [id]),
      ))!.single;
      expect(row['muscleGroups'], 'Triceps,Chest,Shoulders');
    });

    testWidgets('a word of the lifter\'s own is never marked Main over a muscle', (
      tester,
    ) async {
      await pumpForm(
        tester,
        exercise: Exercise(
          id: 999,
          name: 'Dips',
          categoryId: categoryId,
          muscleGroups: ['Wingspan', 'Triceps', 'Serratus', 'Chest'],
        ),
      );
      Finder chip(int index) => find.byKey(ValueKey('selected-muscle-$index'));
      Finder mainOf(int index) => find.descendant(
        of: chip(index),
        matching: find.text(en.exerciseFormMuscleMain),
      );
      expect(mainOf(1), findsOneWidget);
      expect(find.text(en.exerciseFormMuscleMain), findsOneWidget);

      // Tapping the word does nothing; tapping a muscle makes it the main one.
      await tester.ensureVisible(chip(2));
      await tester.tap(chip(2));
      await tester.pumpAndSettle();
      expect(mainOf(1), findsOneWidget);
      await tester.tap(chip(3));
      await tester.pumpAndSettle();
      expect(mainOf(0), findsOneWidget);
      final scene = tester.widget<BodyScene>(find.byType(BodyScene));
      expect(scene.heat[BodyRegion.chest.index], 1.0);
      expect(scene.heat[BodyRegion.triceps.index], 0.5);
    });

    testWidgets('a tap on a lit muscle of the figure turns it off', (
      tester,
    ) async {
      await pumpForm(
        tester,
        exercise: Exercise(
          id: 999,
          name: 'Row',
          categoryId: categoryId,
          muscleGroups: ['Back', 'Biceps'],
        ),
      );
      BodyScene scene() => tester.widget<BodyScene>(find.byType(BodyScene));
      expect(scene().heat[BodyRegion.lats.index], 1.0);

      scene().onTapRegion!(BodyRegion.lats);
      await tester.pumpAndSettle();
      expect(scene().heat[BodyRegion.lats.index], 0.0);
      expect(scene().heat[BodyRegion.biceps.index], 1.0);

      scene().onTapRegion!(BodyRegion.lats);
      await tester.pumpAndSettle();
      expect(scene().heat[BodyRegion.lats.index], 0.5);
    });

    testWidgets('where an archived exercise is found is said in full', (
      tester,
    ) async {
      final name = (await tester.runAsync(
        () => db.query('exercises', limit: 1),
      ))!.first['name'] as String;
      await tester.runAsync(
        () => db.update(
          'exercises',
          {'archivedAt': '2026-12-01T10:00:00'},
          where: 'name = ?',
          whereArgs: [name],
        ),
      );
      await pumpForm(tester, locale: const Locale('it'));
      await tester.enterText(find.byType(TextFormField).first, name);
      await tester.tap(find.text(it.commonSave));
      await tester.pumpAndSettle();
      final error = tester.renderObject<RenderParagraph>(
        find.text(it.exerciseFormNameArchived(name)),
      );
      expect(error.didExceedMaxLines, isFalse);
    });

    testWidgets('the figure and every offered muscle fit on one screen', (
      tester,
    ) async {
      await pumpForm(tester, locale: const Locale('it'));
      final page = tester.getRect(find.byType(SingleChildScrollView));
      final figure = tester.getRect(find.byType(BodyScene));
      final last = tester.getRect(find.byKey(const ValueKey('muscle-other-chip')));
      expect(last.bottom - figure.top, lessThan(page.height));
    });

    testWidgets('removing Main promotes the next selected muscle', (
      tester,
    ) async {
      await pumpForm(
        tester,
        exercise: Exercise(
          id: 999,
          name: 'Dips',
          categoryId: categoryId,
          muscleGroups: ['Triceps', 'Chest'],
        ),
      );

      final removeTriceps = find.byTooltip(
        en.exerciseFormMuscleRemove(en.muscleTriceps),
      );
      await tester.ensureVisible(removeTriceps);
      await tester.tap(removeTriceps);
      await tester.pumpAndSettle();

      // Chest is now Main (index 0) and Triceps returned to the offered chips.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('selected-muscle-0')),
          matching: find.text(en.muscleChest),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('offer-muscle-Triceps')), findsOneWidget);
      final scene = tester.widget<BodyScene>(find.byType(BodyScene));
      expect(scene.heat[BodyRegion.chest.index], 1.0);
      expect(scene.heat[BodyRegion.triceps.index], 0.0);
    });

    testWidgets('Other… dialog adds free-text custom muscles', (tester) async {
      final exercises = await pumpForm(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, en.exerciseFormName),
        'Copenhagen Plank',
      );
      await tester.tap(find.text(en.exerciseFormCategory));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.categoryCore).last);
      await tester.pumpAndSettle();

      final other = find.byKey(const ValueKey('muscle-other-chip'));
      await tester.ensureVisible(other);
      await tester.tap(other);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Hip flexors, Serratus',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(en.commonSave),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hip flexors'), findsOneWidget);
      expect(find.text('Serratus'), findsOneWidget);

      await tester.tap(find.text(en.commonSave));
      await settle(
        tester,
        () => exercises.findByName('Copenhagen Plank') != null,
      );
      expect(
        exercises.findByName('Copenhagen Plank')!.muscleGroups,
        ['Hip flexors', 'Serratus'],
      );
    });

    testWidgets(
      'round-trip without changes writes exact same custom text, order, and case',
      (tester) async {
        const rawCustom = 'TRICEPS,Wingspan Stabilizers,chest';
        final customId = (await tester.runAsync(
          () => db.insert('exercises', {
            'name': 'Custom Odd Case',
            'categoryId': categoryId,
            'muscleGroups': rawCustom,
            'isWeightBased': 1,
            'isTimeBased': 0,
            'isRepsBased': 1,
            'isFavorite': 0,
            'usesPlateCalculator': 0,
            'repsBothSides': 0,
            'loadType': 'external',
          }),
        ))!;

        final loaded = (await tester.runAsync(
          () => ExerciseRepository().getExerciseById(customId),
        ))!;
        expect(loaded.muscleGroups, ['TRICEPS', 'Wingspan Stabilizers', 'chest']);

        final exercises = await pumpForm(
          tester,
          exercise: loaded,
          locale: const Locale('it'),
        );

        // Custom word stays visible as a chip and is noted under the 3D figure;
        // known words show in Italian.
        expect(find.text('Wingspan Stabilizers'), findsOneWidget);
        expect(find.text(it.muscleTriceps), findsOneWidget);
        expect(find.text(it.muscleChest), findsOneWidget);
        expect(
          find.text(it.muscleMapNotShown('Wingspan Stabilizers')),
          findsOneWidget,
        );

        // Save without touching any muscles.
        var savedDone = false;
        exercises.addListener(() => savedDone = true);
        await tester.tap(find.text(it.commonSave));
        await settle(tester, () => savedDone);

        final row = (await tester.runAsync(
          () => db.query('exercises', where: 'id = ?', whereArgs: [customId]),
        ))!.single;
        expect(row['muscleGroups'], rawCustom);
        expect(
          exercises.getExerciseById(customId)!.muscleGroups,
          ['TRICEPS', 'Wingspan Stabilizers', 'chest'],
        );
      },
    );

    testWidgets('round-trip preserves synonym "quads" without duplicate chip', (
      tester,
    ) async {
      const rawQuads = 'quads,My Special Stabilizer';
      final id = (await tester.runAsync(
        () => db.insert('exercises', {
          'name': 'Sissy Squat',
          'categoryId': categoryId,
          'muscleGroups': rawQuads,
          'isWeightBased': 1,
          'isTimeBased': 0,
          'isRepsBased': 1,
          'isFavorite': 0,
          'usesPlateCalculator': 0,
          'repsBothSides': 0,
          'loadType': 'external',
        }),
      ))!;
      final loaded = (await tester.runAsync(
        () => ExerciseRepository().getExerciseById(id),
      ))!;

      final exercises = await pumpForm(tester, exercise: loaded);
      // Quadriceps chip is not duplicated in the offered pool.
      expect(
        find.byKey(const ValueKey('offer-muscle-Quadriceps')),
        findsNothing,
      );

      var savedDone = false;
      exercises.addListener(() => savedDone = true);
      await tester.tap(find.text(en.commonSave));
      await settle(tester, () => savedDone);

      final row = (await tester.runAsync(
        () => db.query('exercises', where: 'id = ?', whereArgs: [id]),
      ))!.single;
      expect(row['muscleGroups'], rawQuads);
    });

    testWidgets('default exercises parse cleanly and round-trip identically', (
      tester,
    ) async {
      final seededProvider = ExerciseProvider();
      await tester.runAsync(seededProvider.initialize);
      expect(seededProvider.exercises.length, greaterThanOrEqualTo(30));

      // Spot-check representative default exercises across all categories.
      for (final name in ['Bench Press', 'Face Pulls', 'Squat', 'Planks', 'Burpees']) {
        final exercise = seededProvider.findByName(name)!;
        final before = List<String>.of(exercise.muscleGroups);
        final formExercises = await pumpForm(
          tester,
          exercise: exercise,
          locale: const Locale('it'),
        );
        expect(tester.takeException(), isNull, reason: name);
        expect(find.byKey(const ValueKey('selected-muscle-0')), findsOneWidget);

        var updated = false;
        void listener() => updated = true;
        formExercises.addListener(listener);
        await tester.tap(find.text(it.commonSave));
        await settle(tester, () => updated);
        formExercises.removeListener(listener);

        expect(
          formExercises.findByName(name)!.muscleGroups,
          before,
          reason: name,
        );
      }
    });

    testWidgets('openExerciseForm pushes full page and returns saved exercise', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final exercises = ExerciseProvider();
      await tester.runAsync(exercises.initialize);
      final user = UserProvider();
      Exercise? returned;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: exercises),
            ChangeNotifierProvider.value(value: user),
          ],
          child: MaterialApp(
            key: UniqueKey(),
            theme: AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () async {
                      returned = await openExerciseForm(
                        context,
                        initialName: 'Cable Fly',
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(ExerciseFormScreen), findsOneWidget);

      await tester.tap(find.text(en.exerciseFormCategory));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.categoryPush).last);
      await tester.pumpAndSettle();

      final chestChip = find.byKey(const ValueKey('offer-muscle-Chest'));
      await tester.ensureVisible(chestChip);
      await tester.tap(chestChip);
      await tester.pumpAndSettle();

      await tester.tap(find.text(en.commonSave));
      await settle(tester, () => returned != null);
      expect(returned?.name, 'Cable Fly');
      expect(returned?.muscleGroups, ['Chest']);
    });

    for (final locale in const [Locale('en'), Locale('it')]) {
      for (final textScale in const [1.0, 1.3]) {
        testWidgets(
          '360 dp layout and pressable buttons in ${locale.languageCode} at ${textScale}x',
          (tester) async {
            final errors = <FlutterErrorDetails>[];
            final prev = FlutterError.onError;
            FlutterError.onError = errors.add;
            addTearDown(() => FlutterError.onError = prev);

            // Empty selection state first.
            await pumpForm(tester, locale: locale, textScale: textScale);
            expectButtonsArePressable(
              tester,
              reason: '${locale.languageCode} ${textScale}x empty',
            );

            // Longest Italian muscle ("Deltoidi posteriori") as Main + secondary
            // + custom word.
            await pumpForm(
              tester,
              locale: locale,
              textScale: textScale,
              exercise: Exercise(
                id: 42,
                name: 'Face Pulls',
                categoryId: categoryId,
                muscleGroups: const [
                  'Rear Delts',
                  'Front Delts',
                  'Wingspan Stabilizers',
                ],
              ),
            );
            expectButtonsArePressable(
              tester,
              reason: '${locale.languageCode} ${textScale}x top',
            );

            // Scroll to the bottom and re-check pressable buttons.
            final scrollable = tester.state<ScrollableState>(
              find.descendant(
                of: find.byType(ExerciseFormScreen),
                matching: find.byType(Scrollable),
              ).first,
            );
            scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
            await tester.pumpAndSettle();
            expectButtonsArePressable(
              tester,
              reason: '${locale.languageCode} ${textScale}x bottom',
            );

            FlutterError.onError = prev;
            expect(
              errors,
              isEmpty,
              reason: errors.map((e) => e.toString()).join('\n'),
            );
          },
        );
      }
    }
  });
}
