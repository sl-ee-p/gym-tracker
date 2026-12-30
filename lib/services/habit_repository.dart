import 'package:sqflite/sqflite.dart';

import '../models/daily_habits.dart';
import '../models/habit_definition.dart';
import 'database_helper.dart';

/// What was done of a habit on a day.
typedef HabitLog = ({String day, int habitId, double value});

/// Water, sleep, steps and energy (`daily_habits`), the habits as the lifter
/// set them (`habit_definitions`) and what was done of the others
/// (`habit_logs`).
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

  /// The habits with a row, the archived ones too.
  Future<List<HabitDefinition>> getDefinitions() async => [
    for (final row in await _dbHelper.query(
      'habit_definitions',
      orderBy: 'sortOrder ASC, id ASC',
    ))
      HabitDefinition.fromMap(row),
  ];

  /// Writes [habits] together, each over its own row if it has one.
  Future<void> saveDefinitions(Iterable<HabitDefinition> habits) =>
      _dbHelper.transaction((txn) async {
        for (final habit in habits) {
          if (habit.id == null) {
            if (habit.key != null) {
              // Update in place by key so a concurrent tap preserves the
              // row's id and never orphans habit_logs.
              final changed = await txn.update(
                'habit_definitions',
                habit.toMap(),
                where: 'key = ?',
                whereArgs: [habit.key],
              );
              if (changed > 0) continue;
            }
            await txn.insert(
              'habit_definitions',
              habit.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          } else {
            await txn.update(
              'habit_definitions',
              habit.toMap(),
              where: 'id = ?',
              whereArgs: [habit.id],
            );
          }
        }
      });

  /// Deletes a habit and all that was logged of it.
  Future<void> deleteDefinition(int id) => _dbHelper.transaction((txn) async {
    await txn.delete('habit_logs', where: 'habitId = ?', whereArgs: [id]);
    await txn.delete('habit_definitions', where: 'id = ?', whereArgs: [id]);
  });

  /// What was logged since [day], oldest first.
  Future<List<HabitLog>> getLogsSince(String day) async => [
    for (final row in await _dbHelper.query(
      'habit_logs',
      where: 'day >= ?',
      whereArgs: [day],
      orderBy: 'day ASC, id ASC',
    ))
      (
        day: row['day'] as String,
        habitId: (row['habitId'] as num).toInt(),
        value: (row['value'] as num).toDouble(),
      ),
  ];

  /// The first day anything was logged of each habit: by [Habit], or by the
  /// id of its definition.
  Future<Map<Object, String>> getFirstDays() async {
    final core = (await _dbHelper.rawQuery(
      'SELECT ${[for (final habit in Habit.values) 'MIN(CASE WHEN ${habit.name} > 0 THEN day END) AS ${habit.name}'].join(', ')} '
      'FROM daily_habits',
    )).single;
    return {
      for (final habit in Habit.values) habit: ?core[habit.name] as String?,
      for (final row in await _dbHelper.rawQuery(
        'SELECT habitId, MIN(day) AS day FROM habit_logs GROUP BY habitId',
      ))
        (row['habitId'] as num).toInt(): row['day'] as String,
    };
  }

  /// Writes what was done of a habit on a day; 0 takes it away.
  Future<void> saveLog(HabitLog log) => _dbHelper.transaction((txn) async {
    await txn.delete(
      'habit_logs',
      where: 'day = ? AND habitId = ?',
      whereArgs: [log.day, log.habitId],
    );
    if (log.value > 0) {
      await txn.insert('habit_logs', {
        'day': log.day,
        'habitId': log.habitId,
        'value': log.value,
      });
    }
  });
}
