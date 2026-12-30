import 'package:sqflite/sqflite.dart';

import '../food/macros.dart';
import '../models/food.dart';
import 'database_helper.dart';

/// The lifter's own foods and what was eaten each day.
class FoodRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  /// The foods typed in, by name.
  Future<List<Food>> getFoods() async => [
    for (final row in await _dbHelper.query(
      'foods',
      orderBy: 'name COLLATE NOCASE ASC, id ASC',
    ))
      Food.fromMap(row),
  ];

  /// Writes [food] and returns its id.
  Future<int> saveFood(Food food) async {
    final id = food.id;
    if (id == null) return _dbHelper.insert('foods', food.toMap());
    await _write('foods', id, food.toMap());
    return id;
  }

  /// What was eaten of it stays.
  Future<void> deleteFood(int id) async {
    final db = await _dbHelper.database;
    await db.delete('foods', where: 'id = ?', whereArgs: [id]);
  }

  /// What was eaten since [day], in the order it was logged.
  Future<List<FoodEntry>> getEntriesSince(String day) async => [
    for (final row in await _dbHelper.query(
      'food_entries',
      where: 'day >= ?',
      whereArgs: [day],
      orderBy: 'id ASC',
    ))
      FoodEntry.fromMap(row),
  ];

  /// What each day logged since [day] came to.
  Future<Map<String, Macros>> getTotalsSince(String day) async => {
    for (final row in await _dbHelper.rawQuery(
      'SELECT day, SUM(kcal) AS kcal, SUM(protein) AS protein, '
      'SUM(carbs) AS carbs, SUM(fat) AS fat, SUM(fiber) AS fiber '
      'FROM food_entries WHERE day >= ? GROUP BY day',
      [day],
    ))
      row['day'] as String: Macros.fromMap(row),
  };

  Future<void> saveEntry(FoodEntry entry) async {
    final id = entry.id;
    if (id == null) {
      await _dbHelper.insert('food_entries', entry.toMap());
    } else {
      await _write('food_entries', id, entry.toMap());
    }
  }

  /// Logs [entries] together and returns their ids. With [onlyIfEmpty],
  /// nothing at all when the day, or the meal of it they are for, has
  /// something by now: a second tap doesn't copy twice.
  Future<List<int>> addEntries(
    List<FoodEntry> entries, {
    bool onlyIfEmpty = false,
    MealSlot? slot,
  }) => _dbHelper.transaction((txn) async {
    if (entries.isEmpty) return const [];
    if (onlyIfEmpty) {
      final there = await txn.query(
        'food_entries',
        columns: ['id'],
        where: slot == null ? 'day = ?' : 'day = ? AND mealSlot = ?',
        whereArgs: [entries.first.day, ?slot?.name],
        limit: 1,
      );
      if (there.isNotEmpty) return const [];
    }
    return [
      for (final entry in entries)
        await txn.insert('food_entries', entry.toMap()),
    ];
  });

  Future<void> deleteEntries(List<int> ids) =>
      _dbHelper.transaction((txn) async {
        for (final id in ids) {
          await txn.delete('food_entries', where: 'id = ?', whereArgs: [id]);
        }
      });

  /// The saved meals, by name.
  Future<List<SavedMeal>> getMeals() async {
    final items = <int, List<MealItem>>{};
    for (final row in await _dbHelper.query(
      'meal_template_items',
      orderBy: 'sortOrder ASC, id ASC',
    )) {
      (items[(row['templateId'] as num).toInt()] ??= []).add(
        MealItem.fromMap(row),
      );
    }
    return [
      for (final row in await _dbHelper.query(
        'meal_templates',
        orderBy: 'name COLLATE NOCASE ASC, id ASC',
      ))
        SavedMeal(
          id: (row['id'] as num).toInt(),
          name: row['name'] as String,
          items: items[row['id']] ?? const [],
        ),
    ];
  }

  /// Writes [meal], over its own rows if it has an id (which may have been
  /// deleted: Undo).
  Future<void> saveMeal(SavedMeal meal) => _dbHelper.transaction((txn) async {
    final old = meal.id;
    if (old != null) await _deleteMeal(txn, old);
    final id = await txn.insert('meal_templates', {
      'id': ?old,
      'name': meal.name,
    });
    for (final (i, item) in meal.items.indexed) {
      await txn.insert('meal_template_items', {
        ...item.toMap(),
        'templateId': id,
        'sortOrder': i,
      });
    }
  });

  Future<void> deleteMeal(int id) =>
      _dbHelper.transaction((txn) => _deleteMeal(txn, id));

  static Future<void> _deleteMeal(Transaction txn, int id) async {
    await txn.delete(
      'meal_template_items',
      where: 'templateId = ?',
      whereArgs: [id],
    );
    await txn.delete('meal_templates', where: 'id = ?', whereArgs: [id]);
  }

  /// Over the row [id], or back in its place if it was deleted (Undo).
  Future<void> _write(String table, int id, Map<String, Object?> row) async {
    final db = await _dbHelper.database;
    await db.insert(table, {
      'id': id,
      ...row,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteEntry(int id) async {
    final db = await _dbHelper.database;
    await db.delete('food_entries', where: 'id = ?', whereArgs: [id]);
  }
}
