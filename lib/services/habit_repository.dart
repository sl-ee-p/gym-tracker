import 'package:sqflite/sqflite.dart';

import '../models/daily_habits.dart';
import 'database_helper.dart';

class HabitRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  /// The habits of [day], empty when nothing was logged.
  Future<DailyHabits> getDay(String day) async {
    final rows = await _dbHelper.query(
      'daily_habits',
      where: 'day = ?',
      whereArgs: [day],
    );
    return rows.isEmpty
        ? DailyHabits(day: day)
        : DailyHabits.fromMap(rows.first);
  }

  /// The days logged since [day], oldest first.
  Future<List<DailyHabits>> getSince(String day) async => [
    for (final row in await _dbHelper.query(
      'daily_habits',
      where: 'day >= ?',
      whereArgs: [day],
      orderBy: 'day ASC',
    ))
      DailyHabits.fromMap(row),
  ];

  /// Writes a day whole, over what it had.
  Future<void> save(DailyHabits habits) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final changed = await txn.update(
        'daily_habits',
        habits.toMap(),
        where: 'day = ?',
        whereArgs: [habits.day],
      );
      if (changed == 0) {
        await txn.insert(
          'daily_habits',
          habits.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }
}
