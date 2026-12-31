// Plan 13 C1: Edit a saved meal (F8).
// Covers editing meal name, grams/portions/deleted-food/fixed-macro items,
// adding from FoodScreen, removing, preventing empty save, drag & accessible
// Move up/down reordering, hideCalories everywhere, Undo restoring exact
// previous snapshot, past food_entries unchanged, double-tap Save guard, and
// EN & IT at 360 dp with expectButtonsArePressable.

import 'dart:async';
import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/food/food_catalog.dart';
import 'package:gym_app/food/macros.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/models/food.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/screens/body/body_labels.dart';
import 'package:gym_app/screens/body/food_screen.dart';
import 'package:gym_app/screens/body/meal_edit_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/food_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/system_nav_bar_spacer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/tappable.dart';

class _DelayedBodyProvider extends BodyProvider {
  int saveCalls = 0;
  Completer<void>? nextSave;
  bool failNextSave = false;

  @override
  Future<void> saveMeal(SavedMeal meal) async {
    saveCalls++;
    final pending = nextSave;
    if (pending != null) {
      nextSave = null;
      await pending.future;
    }
    if (failNextSave) {
      failNextSave = false;
      throw StateError('disk full');
    }
    await super.saveMeal(meal);
  }
}

class _CountingNavigatorObserver extends NavigatorObserver {
  int popCount = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    popCount++;
  }
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late Database db;
  late FoodRepository repo;

  final oats = foodCatalog.firstWhere((f) => f.key == 'oats');
  final egg = foodCatalog.firstWhere((f) => f.key == 'egg');
  final milk = foodCatalog.firstWhere((f) => f.key == 'milkWhole');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('meal_edit_test');
    db = await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db'));
    DatabaseHelper.setDatabaseForTesting(db);
    repo = FoodRepository();
  });

  tearDown(() async {
    BodyProvider.clock = DateTime.now;
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    dir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  Future<void> settle(WidgetTester tester, {int rounds = 5}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitFor(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 60 && !ready(); i++) {
      await settle(tester, rounds: 1);
    }
    expect(ready(), isTrue);
  }

  Future<({AppLocalizations l10n, UserProvider user, BodyProvider body})>
  pumpHost(
    WidgetTester tester, {
    required Widget home,
    String language = 'en',
    double textScale = 1.0,
    bool hideCalories = false,
    BodyProvider? bodyOverride,
    NavigatorObserver? observer,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340); // 360 x 780 dp
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final user = UserProvider();
    final body = bodyOverride ?? BodyProvider();
    await tester.runAsync(() async {
      await user.initialize();
      if (hideCalories) {
        await user.updateBody((b) => b.copyWith(hideCalories: true));
      }
      await body.refresh();
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: body),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [?observer],
          builder: (context, child) {
            AppLocale.update(Localizations.localeOf(context));
            return child!;
          },
          home: home,
        ),
      ),
    );
    await settle(tester);
    return (
      l10n: lookupAppLocalizations(Locale(language)),
      user: user,
      body: body,
    );
  }

  for (final language in ['en', 'it']) {
    testWidgets(
      'full edit flow from FoodScreen sheet: name, grams, portions, fixed macros, remove, add, save, past entries untouched, and undo in $language',
      (tester) async {
        final today = DateTime(2026, 12, 30, 9);
        BodyProvider.clock = () => today;

        // Seed custom portion food + saved meal + already-logged entries.
        late Food bread;
        late SavedMeal original;
        await tester.runAsync(() async {
          final breadId = await repo.saveFood(
            const Food(
              name: 'Sourdough',
              per: Macros(kcal: 200, protein: 7, carbs: 40, fat: 1),
              perPortion: true,
            ),
          );
          bread = Food(
            id: breadId,
            name: 'Sourdough',
            per: const Macros(kcal: 200, protein: 7, carbs: 40, fat: 1),
            perPortion: true,
          );
          await repo.saveMeal(
            SavedMeal(
              name: 'Porridge',
              items: [
                MealItem.ofFood(oats, 100, name: 'Oats'),
                MealItem.ofFood(bread, 1, name: 'Sourdough'),
                const MealItem(
                  name: 'Coffee bar',
                  macros: Macros(kcal: 90, protein: 2, carbs: 10, fat: 4),
                ),
                MealItem.ofFood(milk, 200, name: 'Whole milk'),
              ],
            ),
          );
          original = (await repo.getMeals()).single;
          await repo.addEntries(
            original.entries(
              day: DailyHabits.keyOf(today),
              slot: MealSlot.breakfast,
              times: 1,
              known: [bread, ...foodCatalog],
            ),
          );
        });
        final pastEntriesBefore = (await tester.runAsync(
          () => repo.getEntriesSince('2026-12-01'),
        ))!;
        expect(pastEntriesBefore, hasLength(4));

        final (:l10n, :user, :body) = await pumpHost(
          tester,
          language: language,
          home: FoodScreen(day: today, slot: MealSlot.breakfast),
        );

        // Open saved meal sheet -> tap Edit -> opens MealEditScreen.
        await tester.tap(find.text('Porridge'));
        await settle(tester);
        expect(find.text(l10n.commonEdit), findsOneWidget);
        await tester.tap(find.text(l10n.commonEdit));
        await settle(tester);

        expect(find.byType(MealEditScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(MealEditScreen),
            matching: find.byType(SystemNavBarSpacer),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        expectButtonsArePressable(tester, reason: 'MealEditScreen $language');

        Finder inEditor(Finder matching) => find.descendant(
          of: find.byType(MealEditScreen),
          matching: matching,
        );

        // 1. Edit meal name.
        await tester.enterText(
          inEditor(find.widgetWithText(TextFormField, l10n.foodNameField)),
          'Power Breakfast',
        );
        await tester.pump();

        // 2. Edit grams item (oats: 100 g -> 150 g).
        final oatsLabel = foodLabel(l10n, 'oats', '');
        await tester.tap(inEditor(find.text(oatsLabel)));
        await settle(tester);
        final sheetFields = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextFormField),
        );
        await tester.enterText(sheetFields.first, '150');
        await tester.pump();
        await tester.tap(find.text(l10n.commonSave).last);
        await settle(tester);
        expect(
          inEditor(find.textContaining(l10n.foodGrams('150'))),
          findsOneWidget,
        );

        // 3. Edit portion item (Sourdough: 1 -> 2.5 portions).
        await tester.tap(inEditor(find.text('Sourdough')));
        await settle(tester);
        await tester.enterText(sheetFields.first, '2.5');
        await tester.pump();
        await tester.tap(find.text(l10n.commonSave).last);
        await settle(tester);
        expect(inEditor(find.textContaining('500 kcal')), findsOneWidget);

        // 4. Edit fixed-macros item (Coffee bar -> Espresso bar, 140 kcal, 10 g protein).
        await tester.tap(inEditor(find.text('Coffee bar')));
        await settle(tester);
        await tester.enterText(sheetFields.at(0), 'Espresso bar');
        await tester.enterText(sheetFields.at(1), '140');
        await tester.enterText(sheetFields.at(2), '10');
        await tester.pump();
        await tester.tap(find.text(l10n.commonSave).last);
        await settle(tester);
        expect(inEditor(find.text('Espresso bar')), findsOneWidget);
        expect(inEditor(find.textContaining('140 kcal')), findsOneWidget);

        // 5. Remove milk item.
        final milkLabel = foodLabel(l10n, 'milkWhole', '');
        await tester.tap(
          inEditor(find.byTooltip(l10n.mealRemoveItem(milkLabel))),
        );
        await settle(tester);
        expect(inEditor(find.text(milkLabel)), findsNothing);

        // 6. Add items from the existing FoodScreen picker:
        //    - quick-add (+) an egg
        //    - tap row (amount sheet) for another egg (duplicate item key test)
        //    - add an "Only numbers" item
        await tester.tap(inEditor(find.text(l10n.macroAdd)));
        await settle(tester);
        final picker = find.byType(FoodScreen).last;
        // Saved meals are not shown in meal-picker mode.
        expect(
          find.descendant(of: picker, matching: find.text(l10n.mealsSaved)),
          findsNothing,
        );
        await tester.enterText(
          find.descendant(of: picker, matching: find.byType(TextField)),
          language == 'it' ? 'uovo' : 'egg',
        );
        await settle(tester);
        final eggLabel = foodLabel(l10n, 'egg', '');
        await tester.tap(
          find.descendant(
            of: picker,
            matching: find.bySemanticsLabel(l10n.foodAddThis(eggLabel)),
          ),
        );
        await settle(tester);
        expect(
          find.descendant(of: picker, matching: find.text(l10n.mealFoods(4))),
          findsOneWidget,
        );
        // Tap row to add a second egg with custom grams via _AmountSheet.
        await tester.tap(
          find.descendant(of: picker, matching: find.text(eggLabel)).first,
        );
        await settle(tester);
        await tester.enterText(sheetFields.first, '120');
        await tester.pump();
        await tester.tap(find.text(l10n.commonAdd).last);
        await settle(tester);
        expect(
          find.descendant(of: picker, matching: find.text(l10n.mealFoods(5))),
          findsOneWidget,
        );
        // Add an "Only numbers" item from the picker.
        await tester.tap(
          find.descendant(of: picker, matching: find.text(l10n.foodNumbers)),
        );
        await settle(tester);
        await tester.enterText(sheetFields.at(0), 'Sauce');
        await tester.enterText(sheetFields.at(1), '60');
        await tester.pump();
        await tester.tap(find.text(l10n.commonSave).last);
        await settle(tester);
        expect(
          find.descendant(of: picker, matching: find.text(l10n.mealFoods(6))),
          findsOneWidget,
        );
        await tester.tap(
          find.descendant(of: picker, matching: find.text(l10n.commonDone)),
        );
        await settle(tester);
        expect(find.byType(MealEditScreen), findsOneWidget);
        expect(inEditor(find.text(eggLabel)), findsNWidgets(2));
        expect(inEditor(find.text('Sauce')), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 7. Save and return to FoodScreen.
        await tester.tap(inEditor(find.text(l10n.commonSave)));
        await waitFor(
          tester,
          () => body.meals.single.name == 'Power Breakfast',
        );
        await settle(tester);

        expect(find.byType(MealEditScreen), findsNothing);
        expect(find.text('Power Breakfast'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final saved = (await tester.runAsync(() => repo.getMeals()))!.single;
        expect(saved.id, original.id);
        expect(saved.name, 'Power Breakfast');
        expect(saved.items, hasLength(6));
        expect(saved.items[0].amount, 150);
        expect((saved.items[1].amount, saved.items[1].perPortion), (2.5, true));
        expect(
          (
            saved.items[2].name,
            saved.items[2].amount,
            saved.items[2].macros.kcal,
            saved.items[2].macros.protein,
          ),
          ('Espresso bar', null, 140.0, 10.0),
        );
        expect(saved.items[3].catalogKey, 'egg');
        expect(
          (saved.items[4].catalogKey, saved.items[4].amount),
          ('egg', 120.0),
        );
        expect(
          (saved.items[5].name, saved.items[5].macros.kcal),
          ('Sauce', 60.0),
        );

        // Past food_entries logged before editing must remain untouched.
        final pastEntriesAfter = (await tester.runAsync(
          () => repo.getEntriesSince('2026-12-01'),
        ))!;
        expect(pastEntriesAfter, hasLength(pastEntriesBefore.length));
        for (var i = 0; i < pastEntriesBefore.length; i++) {
          expect(pastEntriesAfter[i].toMap(), pastEntriesBefore[i].toMap());
          expect(pastEntriesAfter[i].id, pastEntriesBefore[i].id);
        }

        // 8. Undo restores exact previous meal (name, items, order, amounts).
        await tester.tap(find.text(l10n.backupsUndo));
        await waitFor(tester, () => body.meals.single.name == 'Porridge');
        await settle(tester);

        final undone = (await tester.runAsync(() => repo.getMeals()))!.single;
        expect(undone.id, original.id);
        expect(undone.name, original.name);
        expect(undone.items, hasLength(original.items.length));
        for (var i = 0; i < original.items.length; i++) {
          expect(undone.items[i].toMap(), original.items[i].toMap());
        }
      },
    );
  }

  testWidgets(
    'item whose backing custom food was deleted keeps stored figures and scales cleanly',
    (tester) async {
      late SavedMeal original;
      await tester.runAsync(() async {
        final skyrId = await repo.saveFood(
          const Food(
            name: 'Skyr',
            per: Macros(kcal: 63, protein: 11, carbs: 4, fat: .2),
          ),
        );
        final skyr = Food(
          id: skyrId,
          name: 'Skyr',
          per: const Macros(kcal: 63, protein: 11, carbs: 4, fat: .2),
        );
        await repo.saveMeal(
          SavedMeal(
            name: 'Bowl',
            items: [
              MealItem.ofFood(skyr, 200, name: 'Skyr'),
              MealItem.ofFood(oats, 50, name: 'Oats'),
            ],
          ),
        );
        await repo.deleteFood(skyrId);
        original = (await repo.getMeals()).single;
      });

      final (:l10n, :user, :body) = await pumpHost(
        tester,
        home: MealEditScreen(meal: original),
      );
      expect(body.foods, isEmpty);
      expect(find.text('Skyr'), findsOneWidget);
      // 200 g of 63 kcal / 11 g protein = 126 kcal · 22 g protein.
      expect(find.textContaining('126 kcal'), findsOneWidget);

      // Scale deleted backing food from 200 g -> 300 g (189 kcal, 33 g protein).
      await tester.tap(find.text('Skyr'));
      await settle(tester);
      final field = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(field.first, '300');
      await tester.pump();
      await tester.tap(find.text(l10n.commonSave).last);
      await settle(tester);
      expect(find.textContaining('189 kcal'), findsOneWidget);

      await tester.tap(find.text(l10n.commonSave));
      await waitFor(tester, () => body.meals.single.items.first.amount == 300);

      final saved = (await tester.runAsync(() => repo.getMeals()))!.single;
      expect(saved.items.first.amount, 300);
      expect(saved.items.first.macros.kcal, closeTo(189, .01));
      expect(saved.items.first.macros.protein, closeTo(33, .01));
    },
  );

  testWidgets('cannot save with 0 items or blank name', (tester) async {
    late SavedMeal original;
    await tester.runAsync(() async {
      await repo.saveMeal(
        SavedMeal(
          name: 'Solo',
          items: [MealItem.ofFood(oats, 100, name: 'Oats')],
        ),
      );
      original = (await repo.getMeals()).single;
    });

    final (:l10n, :user, :body) = await pumpHost(
      tester,
      home: MealEditScreen(meal: original),
    );

    // Blank name prevented.
    await tester.enterText(
      find.widgetWithText(TextFormField, l10n.foodNameField),
      '   ',
    );
    await tester.tap(find.text(l10n.commonSave));
    await settle(tester);
    expect(find.text(l10n.foodNameMissing), findsOneWidget);
    expect(body.meals.single.name, 'Solo');

    // Restore valid name, then remove the only item.
    await tester.enterText(
      find.widgetWithText(TextFormField, l10n.foodNameField),
      'Solo',
    );
    final oatsLabel = foodLabel(l10n, 'oats', '');
    await tester.tap(find.byTooltip(l10n.mealRemoveItem(oatsLabel)));
    await settle(tester);

    expect(find.text(l10n.mealEditEmpty), findsOneWidget);
    final saveButton = tester.widget<TextButton>(
      find.widgetWithText(TextButton, l10n.commonSave),
    );
    expect(saveButton.onPressed, isNull);
    expect(body.meals.single.items, hasLength(1));
  });

  testWidgets(
    'reordering works via accessible Move up/down custom actions and drag handle, and persists',
    (tester) async {
      late SavedMeal original;
      await tester.runAsync(() async {
        await repo.saveMeal(
          SavedMeal(
            name: 'Trio',
            items: [
              MealItem.ofFood(oats, 80, name: 'Oats'),
              MealItem.ofFood(egg, 100, name: 'Egg'),
              MealItem.ofFood(milk, 200, name: 'Whole milk'),
            ],
          ),
        );
        original = (await repo.getMeals()).single;
      });

      final (:l10n, :user, :body) = await pumpHost(
        tester,
        home: MealEditScreen(meal: original),
      );
      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.pump();
        expectButtonsArePressable(tester, reason: 'reorder screen');

        final oatsLabel = foodLabel(l10n, 'oats', '');
        final eggLabel = foodLabel(l10n, 'egg', '');
        final milkLabel = foodLabel(l10n, 'milkWhole', '');

        final moveUpId = CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: l10n.mealMoveUp),
        );
        final moveDownId = CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: l10n.mealMoveDown),
        );

        SemanticsNode rowNode(String label) {
          final node = tester.getSemantics(find.text(label));
          // Walk up if needed to the node holding custom actions.
          SemanticsNode? current = node;
          while (current != null) {
            final ids = current.getSemanticsData().customSemanticsActionIds;
            if (ids != null && ids.isNotEmpty) return current;
            current = current.parent;
          }
          return node;
        }

        // First has Move down only; middle has both; last has Move up only.
        expect(rowNode(oatsLabel).getSemanticsData().customSemanticsActionIds, [
          moveDownId,
        ]);
        expect(
          rowNode(eggLabel).getSemanticsData().customSemanticsActionIds,
          unorderedEquals([moveUpId, moveDownId]),
        );
        expect(rowNode(milkLabel).getSemanticsData().customSemanticsActionIds, [
          moveUpId,
        ]);

        // Invoke Move down on Oats -> [Egg, Oats, Milk].
        final oatsNode = rowNode(oatsLabel);
        oatsNode.owner!.performAction(
          oatsNode.id,
          SemanticsAction.customAction,
          moveDownId,
        );
        await tester.pumpAndSettle();

        // Invoke Move up on Milk -> [Egg, Milk, Oats].
        final milkNode = rowNode(milkLabel);
        milkNode.owner!.performAction(
          milkNode.id,
          SemanticsAction.customAction,
          moveUpId,
        );
        await tester.pumpAndSettle();

        expect(
          tester.getTopLeft(find.text(eggLabel)).dy,
          lessThan(tester.getTopLeft(find.text(milkLabel)).dy),
        );
        expect(
          tester.getTopLeft(find.text(milkLabel)).dy,
          lessThan(tester.getTopLeft(find.text(oatsLabel)).dy),
        );

        // Drag handle of item 0 (Egg) down to the bottom -> [Milk, Oats, Egg].
        final handles = find.byIcon(Icons.drag_handle);
        final rowHeight =
            tester.getCenter(handles.at(1)).dy -
            tester.getCenter(handles.at(0)).dy;
        final gesture = await tester.startGesture(
          tester.getCenter(handles.at(0)),
        );
        await tester.pump();
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(Offset(0, rowHeight * 2.2 / 10));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await gesture.up();
        await tester.pumpAndSettle();

        // Save and verify persisted order [Milk, Oats, Egg].
        await tester.tap(find.text(l10n.commonSave));
        await waitFor(
          tester,
          () => body.meals.single.items.first.catalogKey == 'milkWhole',
        );
        final saved = (await tester.runAsync(() => repo.getMeals()))!.single;
        expect(
          [for (final item in saved.items) item.catalogKey],
          ['milkWhole', 'oats', 'egg'],
        );
      } finally {
        semanticsHandle.dispose();
      }
    },
  );

  for (final language in ['en', 'it']) {
    testWidgets(
      'hideCalories hides all kcal figures on MealEditScreen, sheets, and FoodScreen picker in $language',
      (tester) async {
        final today = DateTime(2026, 12, 30, 9);
        BodyProvider.clock = () => today;
        await tester.runAsync(() async {
          await repo.saveMeal(
            SavedMeal(
              name: 'Quiet meal',
              items: [
                MealItem.ofFood(oats, 100, name: 'Oats'),
                const MealItem(
                  name: 'Bar',
                  macros: Macros(kcal: 180, protein: 20, carbs: 15, fat: 4),
                ),
              ],
            ),
          );
        });

        final (:l10n, :user, :body) = await pumpHost(
          tester,
          language: language,
          hideCalories: true,
          home: FoodScreen(day: today, slot: MealSlot.lunch),
        );

        final kcal = find.textContaining('kcal');
        expect(kcal, findsNothing);

        // Open _MealSheet -> no kcal -> tap Edit.
        await tester.tap(find.text('Quiet meal'));
        await settle(tester);
        expect(kcal, findsNothing);
        await tester.tap(find.text(l10n.commonEdit));
        await settle(tester);

        Finder inEditor(Finder matching) => find.descendant(
          of: find.byType(MealEditScreen),
          matching: matching,
        );

        expect(kcal, findsNothing);
        expect(inEditor(find.text(l10n.macroFiber)), findsOneWidget);
        expect(inEditor(find.text(l10n.macroProtein)), findsOneWidget);

        // Open amount sheet for oats -> no kcal.
        await tester.tap(inEditor(find.text(foodLabel(l10n, 'oats', ''))));
        await settle(tester);
        expect(kcal, findsNothing);
        await tester.tap(find.text(l10n.commonSave).last);
        await settle(tester);

        // Open fixed-macros sheet -> no kcal.
        await tester.tap(inEditor(find.text('Bar')));
        await settle(tester);
        expect(kcal, findsNothing);
        await tester.tap(find.text(l10n.commonSave).last);
        await settle(tester);

        // Open FoodScreen picker -> no kcal.
        await tester.tap(inEditor(find.text(l10n.macroAdd)));
        await settle(tester);
        expect(kcal, findsNothing);
        await tester.tap(find.text(l10n.commonDone).last);
        await tester.pumpAndSettle();

        // Save -> back on FoodScreen with no kcal anywhere.
        await tester.tap(inEditor(find.text(l10n.commonSave)));
        await waitFor(
          tester,
          () => find.byType(MealEditScreen).evaluate().isEmpty,
        );
        expect(kcal, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'double-tap on Save saves once, pops once, and recovers on error',
    (tester) async {
      late SavedMeal original;
      await tester.runAsync(() async {
        await repo.saveMeal(
          SavedMeal(
            name: 'Quick',
            items: [MealItem.ofFood(oats, 100, name: 'Oats')],
          ),
        );
        original = (await repo.getMeals()).single;
      });

      final delayedBody = _DelayedBodyProvider();
      final observer = _CountingNavigatorObserver();

      final (:l10n, :user, :body) = await pumpHost(
        tester,
        bodyOverride: delayedBody,
        observer: observer,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => openMealEdit(context, original),
                child: const Text('Open editor'),
              ),
            ),
          ),
        ),
      );

      // Push MealEditScreen so we can observe Navigator pops.
      await tester.tap(find.text('Open editor'));
      await settle(tester);
      expect(find.byType(MealEditScreen), findsOneWidget);

      // First test error recovery: save fails -> stays open, re-enables Save.
      delayedBody.failNextSave = true;
      await tester.tap(find.text(l10n.commonSave));
      await settle(tester);
      expect(find.byType(MealEditScreen), findsOneWidget);
      expect(observer.popCount, 0);
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, l10n.commonSave),
            )
            .onPressed,
        isNotNull,
      );

      // Now hold the save in flight and fire two fast taps in the same frame.
      delayedBody.saveCalls = 0;
      final completer = Completer<void>();
      delayedBody.nextSave = completer;

      final save = find.text(l10n.commonSave);
      await tester.tap(save);
      await tester.tap(save, warnIfMissed: false);
      await tester.pump();

      // Button is disabled while saving; tapping again is a no-op.
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, l10n.commonSave),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(save, warnIfMissed: false);
      expect(delayedBody.saveCalls, 1);

      // Finish save -> pops exactly once.
      completer.complete();
      await waitFor(
        tester,
        () => find.byType(MealEditScreen).evaluate().isEmpty,
      );
      expect(delayedBody.saveCalls, 1);
      expect(observer.popCount, 1);
      expect(find.text('Open editor'), findsOneWidget);
      expect(find.byType(MealEditScreen), findsNothing);
    },
  );

  for (final language in ['en', 'it']) {
    testWidgets(
      'ten-item meal renders cleanly at 360 dp, 1.3x text scale in $language',
      (tester) async {
        final meal = SavedMeal(
          id: 42,
          name: language == 'it' ? 'Pranzo completo' : 'Big lunch',
          items: [
            for (final food in foodCatalog.take(10))
              MealItem.ofFood(food, food.usual, name: food.key!),
          ],
        );

        await pumpHost(
          tester,
          language: language,
          textScale: 1.3,
          home: MealEditScreen(meal: meal),
        );

        expect(tester.takeException(), isNull);
        expectButtonsArePressable(tester, reason: '10-item top $language');

        final list = find.byType(Scrollable).first;
        for (var i = 0; i < 4; i++) {
          await tester.drag(list, const Offset(0, -400));
          await settle(tester, rounds: 1);
          expect(tester.takeException(), isNull);
          expectButtonsArePressable(
            tester,
            reason: '10-item scroll $i $language',
          );
        }
      },
    );
  }
}
