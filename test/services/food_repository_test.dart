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
}
