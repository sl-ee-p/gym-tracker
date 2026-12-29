import 'package:sqflite/sqflite.dart';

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

  Future<void> saveEntry(FoodEntry entry) async {
    final id = entry.id;
    if (id == null) {
      await _dbHelper.insert('food_entries', entry.toMap());
    } else {
      await _write('food_entries', id, entry.toMap());
    }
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
