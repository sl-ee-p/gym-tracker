import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/food/macros.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/models/food.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/food_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory dir;
  late FoodRepository repository;

  const skyr = Food(
    name: 'skyr',
    per: Macros(kcal: 63, protein: 11, carbs: 4, fat: .2),
  );
  const oats = Food(key: 'oats', per: Macros(kcal: 379, protein: 13.2));

  FoodEntry eaten(Food food, double amount, String day) =>
      FoodEntry.of(food, amount, day: day, name: food.name);

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('food');
    DatabaseHelper.setDatabaseForTesting(
      await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db')),
    );
    repository = FoodRepository();
  });

  tearDown(() async {
    BodyProvider.clock = DateTime.now;
    await (await DatabaseHelper().database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    dir.deleteSync(recursive: true);
  });

  test('foods come back by name, changed and deleted', () async {
    final id = await repository.saveFood(skyr);
    await repository.saveFood(
      const Food(name: 'Bread', per: Macros(kcal: 250), perPortion: true),
    );
    var foods = await repository.getFoods();
    expect([for (final food in foods) food.name], ['Bread', 'skyr']);
    expect(foods.first.perPortion, isTrue);
    expect(foods.last.per.protein, 11);

    await repository.saveFood(
      Food(id: id, name: 'Skyr', per: const Macros(kcal: 65)),
    );
    foods = await repository.getFoods();
    expect((foods.last.id, foods.last.per.kcal), (id, 65));
    await repository.deleteFood(id);
    expect(await repository.getFoods(), hasLength(1));
  });

  test('changing or deleting a food leaves what was eaten alone', () async {
    final body = BodyProvider();
    final day = DailyHabits.keyOf(DateTime.now());
    final food = await body.saveFood(skyr);
    await body.saveEntry(eaten(food, 200, day));
    await body.saveFood(
      Food(id: food.id, name: 'Skyr', per: const Macros(kcal: 1)),
    );
    await body.deleteFood(food.id!);
    expect(body.foods, isEmpty);
    expect(body.macrosOn(DateTime.now()).kcal, 126);
    body.dispose();
  });

  test('days add up, and the last amount of each food comes first', () async {
    BodyProvider.clock = () => DateTime(2026, 12, 28, 13);
    final body = BodyProvider();
    await body.refresh();
    final food = await body.saveFood(skyr);
    await body.saveEntry(eaten(oats, 50, '2026-12-27'));
    await body.saveEntry(eaten(food, 150, '2026-12-28'));
    await body.saveEntry(eaten(oats, 80, '2026-12-28'));
    // Too long ago to be shown.
    await body.saveEntry(eaten(oats, 999, '2026-11-20'));
    await body.saveEntry(
      const FoodEntry(day: '2026-12-28', macros: Macros(kcal: 700)),
    );

    expect(
      body.macrosOn(DateTime(2026, 12, 28)).kcal,
      closeTo(94.5 + 303.2 + 700, .01),
    );
    expect(body.eatenOn(DateTime(2026, 12, 27)), hasLength(1));
    expect(body.eatenOn(DateTime(2026, 11, 20)), isEmpty);
    expect(
      [for (final entry in body.lastEaten) (entry.catalogKey, entry.amount)],
      [('oats', 80), (null, 150)],
    );
    body.dispose();
  });

  test('a deleted entry can come back where it was', () async {
    final body = BodyProvider();
    final now = DateTime.now();
    final day = DailyHabits.keyOf(now);
    await body.saveEntry(eaten(oats, 50, day));
    await body.saveEntry(eaten(oats, 60, day));
    final first = body.eatenOn(now).first;
    await body.deleteEntry(first.id!);
    expect(body.eatenOn(now), hasLength(1));
    await body.saveEntry(first);
    expect([for (final e in body.eatenOn(now)) e.amount], [50, 60]);
    await body.saveEntry(first.withAmount(100));
    expect(body.eatenOn(now), hasLength(2));
    expect(body.eatenOn(now).first.macros.kcal, closeTo(379, .01));
    body.dispose();
  });

  test('food logged while everything is being read again is kept', () async {
    final body = BodyProvider();
    final now = DateTime.now();
    final reading = body.refresh();
    await body.saveEntry(eaten(oats, 50, DailyHabits.keyOf(now)));
    await reading;
    expect(body.eatenOn(now), hasLength(1));
    body.dispose();
  });

  test('a backup carries the foods and what was eaten', () async {
    final id = await repository.saveFood(skyr);
    await repository.saveEntry(
      eaten(Food(id: id, name: 'skyr', per: skyr.per), 200, '2026-12-28'),
    );
    final backup = await DatabaseHelper().exportAllTables();
    await DatabaseHelper().clearAllData();
    expect(await repository.getFoods(), isEmpty);
    expect(await repository.getEntriesSince('2026-01-01'), isEmpty);
    await DatabaseHelper().importAllTables(backup);
    final entry = (await repository.getEntriesSince('2026-01-01')).single;
    expect((entry.foodId, entry.amount, entry.macros.protein), (id, 200, 22));
    expect((await repository.getFoods()).single.name, 'skyr');
  });

  group('meals', () {
    FoodEntry at(MealSlot? slot, String day, double kcal) => FoodEntry(
      day: day,
      slot: slot,
      name: 'x',
      macros: Macros(kcal: kcal, fiber: 2),
    );

    test('the day before is copied once, whole or a meal', () async {
      BodyProvider.clock = () => DateTime(2026, 12, 30, 9);
      final body = BodyProvider();
      final today = DateTime(2026, 12, 30);
      await repository.addEntries([
        at(MealSlot.breakfast, '2026-12-29', 300),
        at(MealSlot.lunch, '2026-12-29', 700),
        at(null, '2026-12-29', 50),
        at(MealSlot.lunch, '2026-12-28', 999),
      ]);
      expect(
        await body.copyDayBefore(today, slot: MealSlot.breakfast),
        hasLength(1),
      );
      expect(
        await body.copyDayBefore(today, slot: MealSlot.breakfast),
        isEmpty,
      );
      // The day isn't empty any more.
      expect(await body.copyDayBefore(today), isEmpty);
      final ids = await body.copyDayBefore(today, slot: MealSlot.lunch);
      expect(body.macrosOn(today).kcal, 1000);
      expect(body.macrosOn(today).fiber, 4);
      await body.deleteEntries(ids);
      expect(body.macrosOn(today).kcal, 300);
      expect(body.eatenOn(today).single.slot, MealSlot.breakfast);

      // Two quick taps: once.
      await body.deleteEntries([body.eatenOn(today).single.id!]);
      final both = await Future.wait([
        body.copyDayBefore(today),
        body.copyDayBefore(today),
      ]);
      expect(both.map((ids) => ids.length), unorderedEquals([3, 0]));
      expect(body.macrosOn(today).kcal, 1050);
      body.dispose();
    });

    test(
      'are kept with their foods, renamed, deleted and brought back',
      () async {
        final id = await repository.saveFood(skyr);
        final entry = eaten(
          Food(id: id, name: 'skyr', per: skyr.per),
          200,
          '2026-12-28',
        );
        await repository.saveMeal(
          SavedMeal(
            name: 'Breakfast',
            items: [MealItem.of(entry), MealItem.of(at(null, 'x', 90))],
          ),
        );
        var meal = (await repository.getMeals()).single;
        expect([for (final item in meal.items) item.name], ['skyr', 'x']);
        expect(meal.items.first.foodId, id);

        // Its food is gone: the numbers it had are still there.
        await repository.deleteFood(id);
        expect(meal.macrosNow(await repository.getFoods()).protein, 22);

        await repository.saveMeal(
          SavedMeal(id: meal.id, name: 'Early', items: meal.items),
        );
        meal = (await repository.getMeals()).single;
        expect((meal.name, meal.items.length), ('Early', 2));

        final backup = await DatabaseHelper().exportAllTables();
        await repository.deleteMeal(meal.id!);
        expect(await repository.getMeals(), isEmpty);
        final db = await DatabaseHelper().database;
        expect(await db.query('meal_template_items'), isEmpty);
        await repository.saveMeal(meal);
        expect((await repository.getMeals()).single.items, hasLength(2));

        await DatabaseHelper().clearAllData();
        expect(await repository.getMeals(), isEmpty);
        await DatabaseHelper().importAllTables(backup);
        expect((await repository.getMeals()).single.name, 'Early');
      },
    );

    test('editing a meal keeps its id, persists order, leaves past entries untouched, and supports undo', () async {
      final skyrId = await repository.saveFood(skyr);
      final skyrFood = Food(id: skyrId, name: 'skyr', per: skyr.per);
      await repository.saveMeal(
        SavedMeal(
          name: 'Morning',
          items: [
            MealItem.ofFood(oats, 80, name: 'Oats'),
            MealItem.ofFood(skyrFood, 200, name: 'skyr'),
            const MealItem(name: 'Coffee', macros: Macros(kcal: 90)),
          ],
        ),
      );
      final original = (await repository.getMeals()).single;

      // Log this meal to a day before editing it.
      await repository.addEntries(
        original.entries(
          day: '2026-12-28',
          slot: MealSlot.breakfast,
          times: 1,
          known: [skyrFood, oats],
        ),
      );
      final entriesBefore = await repository.getEntriesSince('2026-12-01');
      expect(entriesBefore, hasLength(3));

      // Edit: rename, reorder, edit amounts, remove one item.
      final edited = SavedMeal(
        id: original.id,
        name: 'Post-workout',
        items: [
          original.items[2],
          original.items[0].withAmount(120, const [oats]),
        ],
      );
      await repository.saveMeal(edited);

      final afterEdit = (await repository.getMeals()).single;
      expect(afterEdit.id, original.id);
      expect(afterEdit.name, 'Post-workout');
      expect(
        [for (final item in afterEdit.items) item.name],
        ['Coffee', 'Oats'],
      );
      expect(afterEdit.items[1].amount, 120);

      // Past food_entries must not change.
      final entriesAfter = await repository.getEntriesSince('2026-12-01');
      expect(entriesAfter, hasLength(entriesBefore.length));
      for (var i = 0; i < entriesBefore.length; i++) {
        expect(entriesAfter[i].toMap(), entriesBefore[i].toMap());
        expect(entriesAfter[i].id, entriesBefore[i].id);
      }

      // Undo restores exact previous meal (name, items, order, amounts, id).
      await repository.saveMeal(original);
      final restored = (await repository.getMeals()).single;
      expect(restored.id, original.id);
      expect(restored.name, 'Morning');
      expect(
        [for (final item in restored.items) (item.name, item.amount)],
        [('Oats', 80.0), ('skyr', 200.0), ('Coffee', null)],
      );
    });
  });
}
