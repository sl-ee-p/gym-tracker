import 'package:sqflite/sqflite.dart';

import 'exercise_repository.dart';

/// What a clean-up takes away, by kind.
class LeftoverCounts {
  const LeftoverCounts({
    this.groups = 0,
    this.ratings = 0,
    this.checkIns = 0,
    this.habitLogs = 0,
    this.mealItems = 0,
    this.templates = 0,
    this.sets = 0,
  });

  final int groups;
  final int ratings;
  final int checkIns;
  final int habitLogs;
  final int mealItems;

  /// Templates that named an exercise that doesn't exist.
  final int templates;

  /// Sets that got an archived exercise back: they stay.
  final int sets;

  int get removed =>
      groups + ratings + checkIns + habitLogs + mealItems + templates;

  bool get isEmpty => removed + sets == 0;
}

/// Clears away the rows that point at nothing, which `DatabaseConsistency`
/// finds. Never anything the lifter logged: a set in the future, a doubled set
/// number, several open workouts and a set without its workout stay as they
/// are. Safe to run twice, for a change that is finished after a kill.
class LeftoverRepair {
  const LeftoverRepair._();

  static Future<LeftoverCounts> run(Database db, {DateTime? now}) =>
      db.transaction((txn) => _apply(txn, now));

  /// What [run] would do, counted by doing it and taking it back.
  static Future<LeftoverCounts> preview(Database db) async {
    late LeftoverCounts counts;
    try {
      await db.transaction((txn) async {
        counts = await _apply(txn, null);
        throw const _TakenBack();
      });
    } on _TakenBack {
      // Nothing was changed.
    }
    return counts;
  }

  static Future<LeftoverCounts> _apply(Transaction txn, DateTime? now) async {
    const noExercise =
        'NOT EXISTS (SELECT 1 FROM exercises x WHERE x.id = exerciseId)';
    const noWorkout =
        'NOT EXISTS (SELECT 1 FROM workout_sessions x '
        'WHERE x.id = workoutSessionId)';

    // First the sets: the exercise they get back may be the one a rating or a
    // template is looking for.
    final sets =
        (await txn.rawQuery(
              'SELECT COUNT(*) AS n FROM exercise_sets WHERE $noExercise',
            )).single['n']!
            as int;
    if (sets > 0) await ExerciseRepository.addMissingExercises(txn, now: now);

    // A superset that loses all but one of its lifts is none any more.
    final broken = await txn.rawQuery(
      'SELECT DISTINCT workoutSessionId, groupId FROM workout_exercise_groups '
      'WHERE $noExercise AND NOT ($noWorkout)',
    );
    var groups = await txn.delete(
      'workout_exercise_groups',
      where: '$noWorkout OR $noExercise',
    );
    for (final row in broken) {
      const same = 'workoutSessionId = ? AND groupId = ?';
      final args = [row['workoutSessionId'], row['groupId']];
      groups += await txn.delete(
        'workout_exercise_groups',
        where:
            '$same AND (SELECT COUNT(*) FROM workout_exercise_groups '
            'WHERE $same) = 1',
        whereArgs: [...args, ...args],
      );
    }

    return LeftoverCounts(
      sets: sets,
      groups: groups,
      ratings: await txn.delete(
        'coach_feedback',
        where: '$noWorkout OR $noExercise',
      ),
      checkIns: await txn.delete('readiness', where: noWorkout),
      habitLogs: await txn.delete(
        'habit_logs',
        where:
            'NOT EXISTS (SELECT 1 FROM habit_definitions x '
            'WHERE x.id = habitId)',
      ),
      mealItems: await txn.delete(
        'meal_template_items',
        where:
            'NOT EXISTS (SELECT 1 FROM meal_templates x '
            'WHERE x.id = templateId)',
      ),
      templates: await _templates(txn),
    );
  }

  /// Takes the ids that don't exist out of the templates, each with its place
  /// in the two columns beside it.
  static Future<int> _templates(Transaction txn) async {
    final known = {
      for (final row in await txn.rawQuery('SELECT id FROM exercises'))
        '${row['id']}',
    };
    const beside = ['exerciseGroupIds', 'setCounts'];
    var changed = 0;
    for (final row in await txn.query(
      'workout_templates',
      columns: ['id', 'exerciseIds', ...beside],
    )) {
      final ids = (row['exerciseIds'] as String? ?? '').split(',');
      final kept = [
        for (final (i, id) in ids.indexed)
          if (known.contains(id.trim())) i,
      ];
      final wanted = ids.where((id) => id.trim().isNotEmpty).length;
      if (kept.length == wanted) continue;
      String only(String column) {
        final values = column.split(',');
        return [
          for (final i in kept) i < values.length ? values[i] : '',
        ].join(',');
      }

      await txn.update(
        'workout_templates',
        {
          'exerciseIds': [for (final i in kept) ids[i].trim()].join(','),
          for (final column in beside)
            if (row[column] case final String value) column: only(value),
        },
        where: 'id = ?',
        whereArgs: [row['id']],
      );
      changed++;
    }
    return changed;
  }
}

/// Ends the transaction of a [LeftoverRepair.preview] without keeping it.
class _TakenBack implements Exception {
  const _TakenBack();
}
