import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../models/exercise.dart';
import '../models/exercise_category.dart';
import '../models/workout_template.dart';
import 'database_helper.dart';
import 'workout_repository.dart';

/// What [ExerciseRepository.mergeExercises] would move, or moved.
class MergeCounts {
  const MergeCounts({
    required this.sets,
    required this.templates,
    required this.ratings,
  });

  final int sets;
  final int templates;
  final int ratings;
}

class ExerciseRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  // Exercise Categories
  Future<List<ExerciseCategory>> getAllCategories() async {
    final maps = await _dbHelper.query('exercise_categories', orderBy: 'name');
    return maps.map((map) => ExerciseCategory.fromMap(map)).toList();
  }

  Future<ExerciseCategory?> getCategoryById(int id) async {
    final maps = await _dbHelper.query(
      'exercise_categories',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isEmpty) return null;
    return ExerciseCategory.fromMap(maps.first);
  }

  Future<int> insertCategory(ExerciseCategory category) async {
    return await _dbHelper.insert('exercise_categories', category.toMap());
  }

  Future<int> updateCategory(ExerciseCategory category) async {
    return await _dbHelper.update(
      'exercise_categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  Future<int> deleteCategory(int id) async {
    // Exercises reference categories with no ON DELETE cascade/set-null and
    // no FK enforcement, so deleting a category that still has exercises
    // would otherwise leave them as orphaned rows pointing at a category
    // that no longer exists. Block instead of cascading — cascading would
    // also destroy any exercise_sets history logged against those
    // exercises, which is exactly the kind of data loss this app must
    // avoid.
    return _dbHelper.transaction<int>((txn) async {
      final exercisesInCategory = await txn.query(
        'exercises',
        where: 'categoryId = ?',
        whereArgs: [id],
      );
      if (exercisesInCategory.isNotEmpty) {
        throw StateError(
          'Cannot delete category: ${exercisesInCategory.length} exercise(s) '
          'still use it. Reassign or delete those exercises first.',
        );
      }

      // Templates and workouts only carry a category as a label.
      for (final table in const ['workout_templates', 'workout_sessions']) {
        await txn.update(table, {'categoryId': null},
            where: 'categoryId = ?', whereArgs: [id]);
      }
      return txn
          .delete('exercise_categories', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// How many exercises currently sit in [categoryId].
  Future<int> countExercisesInCategory(int categoryId) async {
    final rows = await _dbHelper.rawQuery(
      'SELECT COUNT(*) as count FROM exercises WHERE categoryId = ?',
      [categoryId],
    );
    return (rows.first['count'] as num?)?.toInt() ?? 0;
  }

  /// Moves every exercise in [fromCategoryId] into [toCategoryId].
  ///
  /// The escape hatch for [deleteCategory]'s refusal: a category you no longer
  /// want shouldn't force you to delete the exercises in it, which would
  /// orphan their whole logged history.
  Future<int> reassignExercises(int fromCategoryId, int toCategoryId) async {
    return await _dbHelper.rawUpdate(
      'UPDATE exercises SET categoryId = ? WHERE categoryId = ?',
      [toCategoryId, fromCategoryId],
    );
  }

  // Exercises
  Future<List<Exercise>> getAllExercises({int? categoryId}) async {
    final maps = await _dbHelper.query(
      'exercises',
      where: categoryId != null ? 'categoryId = ?' : null,
      whereArgs: categoryId != null ? [categoryId] : null,
      orderBy: 'name',
    );
    return maps.map((map) => Exercise.fromMap(map)).toList();
  }

  Future<Exercise?> getExerciseById(int id) async {
    final maps = await _dbHelper.query(
      'exercises',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isEmpty) return null;
    return Exercise.fromMap(maps.first);
  }

  Future<int> insertExercise(Exercise exercise) async {
    return await _dbHelper.insert('exercises', exercise.toMap());
  }

  Future<int> updateExercise(Exercise exercise) async {
    return _dbHelper.transaction<int>((txn) async {
      final rows = await txn
          .query('exercises', where: 'id = ?', whereArgs: [exercise.id]);
      final before = rows.isEmpty ? null : Exercise.fromMap(rows.first);
      final count = await txn.update(
        'exercises',
        exercise.toMap(),
        where: 'id = ?',
        whereArgs: [exercise.id],
      );
      // The record rule compares by load type (recordWeight): assisted flips
      // which set is the better one, bodyweight drops placeholder weights.
      if (before != null && before.loadType != exercise.loadType) {
        await WorkoutRepository()
            .recalculatePersonalRecords(exercise.id!, on: txn);
      }
      return count;
    });
  }

  /// Deletes [id] and everything that names it, except its sets: only
  /// [deleteOrArchive] and callers that checked [countSets] come here.
  Future<int> deleteExercise(int id) =>
      _dbHelper.transaction<int>((txn) => _deleteExercise(txn, id));

  static Future<int> _deleteExercise(Transaction txn, int id) async {
    for (final table in const ['workout_exercise_groups', 'coach_feedback']) {
      await txn.delete(table, where: 'exerciseId = ?', whereArgs: [id]);
    }
    await _dissolveGroupsOfOne(txn);
    await _replaceInTemplates(txn, id, null);
    await txn.update('user_profiles', {'lastProgressExerciseId': null},
        where: 'lastProgressExerciseId = ?', whereArgs: [id]);
    return txn.delete('exercises', where: 'id = ?', whereArgs: [id]);
  }

  /// Removes the superset rows left alone in their workout's group.
  static Future<void> _dissolveGroupsOfOne(Transaction txn) => txn.rawDelete(
        'DELETE FROM workout_exercise_groups WHERE id IN '
        '(SELECT MIN(id) FROM workout_exercise_groups '
        'GROUP BY workoutSessionId, groupId HAVING COUNT(*) = 1)',
      );

  /// Swaps [sourceId] for [targetId] in every template, or drops it where
  /// that is null or already in the template; returns how many had it. A
  /// superset left with one exercise is dissolved, one that lost its anchor
  /// gets a new one.
  static Future<int> _replaceInTemplates(
      Transaction txn, int sourceId, int? targetId) async {
    var changed = 0;
    for (final row in await txn.query('workout_templates')) {
      final template = WorkoutTemplate.fromMap(row);
      final ids = [...template.exerciseIds];
      if (!ids.contains(sourceId)) continue;
      changed++;
      if (targetId != null && !ids.contains(targetId)) {
        ids[ids.indexOf(sourceId)] = targetId;
      }
      final kept = [
        for (var i = 0; i < ids.length; i++)
          if (ids[i] != sourceId) i,
      ];
      final groupIds = template.exerciseGroupIds;
      final setCounts = template.setCounts;
      final members = <int, List<int>>{};
      for (final i in kept) {
        final anchor = i < groupIds.length ? groupIds[i] : null;
        if (anchor != null) members.putIfAbsent(anchor, () => []).add(ids[i]);
      }
      if (members.remove(sourceId) case final group?) {
        members[group.contains(targetId) ? targetId! : group.first] = group;
      }
      final anchorOf = {
        for (final MapEntry(key: anchor, value: group) in members.entries)
          if (group.length > 1)
            for (final id in group) id: anchor,
      };
      template.exerciseIds = [for (final i in kept) ids[i]];
      template.exerciseGroupIds = [for (final i in kept) anchorOf[ids[i]]];
      template.setCounts = [
        for (final i in kept) i < setCounts.length ? setCounts[i] : null,
      ];
      await txn.update('workout_templates', template.toMap(),
          where: 'id = ?', whereArgs: [template.id]);
    }
    return changed;
  }

  /// How many sets were logged for [exerciseId], warm-ups included.
  Future<int> countSets(int exerciseId, {DatabaseExecutor? on}) async {
    final rows = await (on ?? await _dbHelper.database).rawQuery(
      'SELECT COUNT(*) AS count FROM exercise_sets WHERE exerciseId = ?',
      [exerciseId],
    );
    return (rows.first['count'] as num?)?.toInt() ?? 0;
  }

  /// Below this, a logged weight is a placeholder: the coach's
  /// `minRealWeightKg` (the owner logs bodyweight pull-ups as 0.1 kg).
  static const placeholderWeightKg = 1.0;

  /// How many working sets of [exerciseId] carry a placeholder weight
  /// (< [placeholderWeightKg]); null when any working set has a real
  /// weight, or there are none. Drives "Looks like a bodyweight lift"
  /// (plan 5, B1).
  Future<int?> placeholderWorkingSets(int exerciseId) async {
    final row = (await _dbHelper.rawQuery(
      'SELECT COUNT(*) AS count, MAX(weight) AS top FROM exercise_sets '
      'WHERE exerciseId = ? AND isWarmup = 0 AND weight IS NOT NULL',
      [exerciseId],
    )).first;
    final count = (row['count'] as num?)?.toInt() ?? 0;
    final top = (row['top'] as num?)?.toDouble();
    if (count == 0 || top == null || top >= placeholderWeightKg) return null;
    return count;
  }

  /// Marks [exerciseId] as a bodyweight lift. With [rewritePlaceholders],
  /// its placeholder weights (< [placeholderWeightKg], warm-ups too) become
  /// 0 kg added. Its record flags are recomputed, all in one transaction.
  /// Returns how many sets were rewritten.
  Future<int> markBodyweight(
    int exerciseId, {
    required bool rewritePlaceholders,
  }) async {
    // A copy to go back to, like a restore's (kept with the newest three).
    if (rewritePlaceholders) await _dbHelper.snapshot('bodyweight');
    return _dbHelper.transaction<int>((txn) async {
      await txn.update(
        'exercises',
        {'loadType': LoadType.bodyweight.storedName},
        where: 'id = ?',
        whereArgs: [exerciseId],
      );
      final rewritten = !rewritePlaceholders
          ? 0
          : await txn.rawUpdate(
              'UPDATE exercise_sets SET weight = 0 WHERE exerciseId = ? '
              'AND weight IS NOT NULL AND weight > 0 AND weight < ?',
              [exerciseId, placeholderWeightKg],
            );
      await WorkoutRepository().recalculatePersonalRecords(exerciseId, on: txn);
      return rewritten;
    });
  }

  Future<void> setArchived(
    int exerciseId,
    DateTime? archivedAt, {
    DatabaseExecutor? on,
  }) async {
    await (on ?? await _dbHelper.database).update(
      'exercises',
      {'archivedAt': archivedAt?.toIso8601String()},
      where: 'id = ?',
      whereArgs: [exerciseId],
    );
  }

  /// "Delete" for the UI (plan 2, S3): an exercise with sets is archived,
  /// so its history keeps its name; one with none is really deleted.
  /// Returns whether it was archived.
  Future<bool> deleteOrArchive(int exerciseId, {DateTime? now}) =>
      _dbHelper.transaction((txn) async {
        if (await countSets(exerciseId, on: txn) > 0) {
          await setArchived(exerciseId, now ?? DateTime.now(), on: txn);
          return true;
        }
        await _deleteExercise(txn, exerciseId);
        return false;
      });

  /// What merging [sourceId] would move, for the confirmation.
  Future<MergeCounts> mergeCounts(int sourceId) async {
    final templates = await _dbHelper.query('workout_templates');
    final ratings = await _dbHelper.rawQuery(
      'SELECT COUNT(*) AS count FROM coach_feedback WHERE exerciseId = ?',
      [sourceId],
    );
    return MergeCounts(
      sets: await countSets(sourceId),
      templates: templates
          .where((t) =>
              WorkoutTemplate.fromMap(t).exerciseIds.contains(sourceId))
          .length,
      ratings: (ratings.first['count'] as num?)?.toInt() ?? 0,
    );
  }

  /// Runs inside the merge transaction just before the source is deleted,
  /// so a test can make it fail after everything else moved.
  @visibleForTesting
  static Future<void> Function()? mergeFaultForTesting;

  /// Moves everything logged against [sourceId] to [targetId], then deletes
  /// [sourceId] (plan 2, S4): its sets, superset groups, coach ratings and
  /// template entries. One transaction, so a failure changes nothing.
  ///
  /// Where a workout has both, the target's sets are renumbered by time and
  /// the target's own group and rating win; a template that has both keeps
  /// the target's entry. `BackupService.mergeUndoable` calls it, and then
  /// recomputes the target's personal-record flags, since two histories now
  /// make one.
  Future<MergeCounts> mergeExercises(int sourceId, int targetId) async {
    if (sourceId == targetId) {
      throw ArgumentError('An exercise cannot be merged into itself.');
    }
    return _dbHelper.transaction((txn) async {
      final exists = await txn.query('exercises',
          columns: ['id'], where: 'id IN (?, ?)', whereArgs: [sourceId, targetId]);
      if (exists.length != 2) {
        throw StateError('Both exercises must exist to merge them.');
      }

      // Only where a workout has both do the numbers clash.
      final workouts = [
        for (final row in await txn.rawQuery(
          'SELECT DISTINCT workoutSessionId FROM exercise_sets '
          'WHERE exerciseId = ? AND workoutSessionId IN '
          '(SELECT workoutSessionId FROM exercise_sets WHERE exerciseId = ?)',
          [sourceId, targetId],
        ))
          row['workoutSessionId'] as int,
      ];
      final sets = await txn.rawUpdate(
        'UPDATE exercise_sets SET exerciseId = ? WHERE exerciseId = ?',
        [targetId, sourceId],
      );
      final renumber = txn.batch();
      for (final workoutId in workouts) {
        final rows = await txn.query(
          'exercise_sets',
          columns: ['id'],
          where: 'workoutSessionId = ? AND exerciseId = ?',
          whereArgs: [workoutId, targetId],
          orderBy: 'timestamp ASC, id ASC',
        );
        for (var i = 0; i < rows.length; i++) {
          renumber.update('exercise_sets', {'setNumber': i + 1},
              where: 'id = ?', whereArgs: [rows[i]['id']]);
        }
      }
      await renumber.commit(noResult: true);

      // Both tables are unique per (workout, exercise): the target's row
      // wins where the workout has both. A superset's groupId is its anchor
      // exercise's id, so where the source's row moves, a group anchored on
      // the source is relabelled too; where the target already had a row,
      // the old label just stays a label.
      var ratings = 0;
      for (final table in const ['workout_exercise_groups', 'coach_feedback']) {
        const both = 'workoutSessionId IN '
            '(SELECT workoutSessionId FROM {t} WHERE exerciseId = ?)';
        final inBoth = both.replaceAll('{t}', table);
        await txn.rawDelete(
          'DELETE FROM $table WHERE exerciseId = ? AND $inBoth',
          [sourceId, targetId],
        );
        if (table == 'workout_exercise_groups') {
          await txn.rawUpdate(
            'UPDATE $table SET groupId = ? WHERE groupId = ? AND NOT $inBoth',
            [targetId, sourceId, targetId],
          );
        }
        final moved = await txn.rawUpdate(
          'UPDATE $table SET exerciseId = ? WHERE exerciseId = ?',
          [targetId, sourceId],
        );
        if (table == 'coach_feedback') ratings = moved;
      }
      await _dissolveGroupsOfOne(txn);

      final templates = await _replaceInTemplates(txn, sourceId, targetId);
      await txn.update('user_profiles', {'lastProgressExerciseId': targetId},
          where: 'lastProgressExerciseId = ?', whereArgs: [sourceId]);

      await mergeFaultForTesting?.call();
      await txn.delete('exercises', where: 'id = ?', whereArgs: [sourceId]);
      return MergeCounts(sets: sets, templates: templates, ratings: ratings);
    });
  }

  /// Gives every set whose exercise row is missing an archived exercise
  /// named `Deleted exercise #<id>`, and returns how many it created. Runs
  /// after a restore, since a backup from before v16 may hold such sets.
  /// The v16 migration has its own frozen copy. [on] is a trial restore's
  /// database; left out, it is the app's own.
  Future<int> repairOrphanedSets({DateTime? now, Database? on}) async {
    final db = on ?? await _dbHelper.database;
    return db.transaction((txn) => addMissingExercises(txn, now: now));
  }

  /// [repairOrphanedSets] inside a transaction of the caller's.
  static Future<int> addMissingExercises(
    DatabaseExecutor txn, {
    DateTime? now,
  }) async {
    final orphans = await txn.rawQuery(
      'SELECT DISTINCT exerciseId FROM exercise_sets '
      'WHERE exerciseId IS NOT NULL AND NOT EXISTS '
      '(SELECT 1 FROM exercises e WHERE e.id = exercise_sets.exerciseId) '
      'ORDER BY exerciseId',
    );
    if (orphans.isEmpty) return 0;
    final category = (await txn.rawQuery(
      'SELECT MIN(id) AS id FROM exercise_categories',
    )).first['id'] as int? ?? 1;
    final archivedAt = (now ?? DateTime.now()).toIso8601String();
    for (final row in orphans) {
      final id = row['exerciseId'] as int;
      await txn.insert('exercises', {
        'id': id,
        'name': 'Deleted exercise #$id',
        'categoryId': category,
        'archivedAt': archivedAt,
      });
    }
    return orphans.length;
  }

  Future<int> setFavorite(int exerciseId, bool isFavorite) async {
    return await _dbHelper.update('exercises', {'isFavorite': isFavorite ? 1 : 0},
        where: 'id = ?', whereArgs: [exerciseId]);
  }

  // Get exercises with category information
  Future<List<Map<String, dynamic>>> getExercisesWithCategory({int? categoryId}) async {
    final whereClause = categoryId != null 
        ? 'WHERE e.categoryId = ?'
        : '';
    final whereArgs = categoryId != null ? [categoryId] : <dynamic>[];

    return await _dbHelper.rawQuery('''
      SELECT 
        e.*,
        c.name as categoryName,
        c.colorValue as categoryColor
      FROM exercises e
      LEFT JOIN exercise_categories c ON e.categoryId = c.id
      $whereClause
      ORDER BY e.name
    ''', whereArgs);
  }

  // Get popular exercises based on usage in workouts
  Future<List<Exercise>> getPopularExercises({int limit = 10}) async {
    final maps = await _dbHelper.rawQuery('''
      SELECT e.*, COUNT(es.exerciseId) as usage_count
      FROM exercises e
      LEFT JOIN exercise_sets es ON e.id = es.exerciseId
      GROUP BY e.id
      ORDER BY usage_count DESC, e.name
      LIMIT ?
    ''', [limit]);
    
    return maps.map((map) => Exercise.fromMap(map)).toList();
  }
}