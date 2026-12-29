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
    return _dbHelper.transaction<int>((txn) async {
      // Exercises reference categories with no ON DELETE cascade/set-null and
      // no FK enforcement, so deleting a category that still has exercises
      // would otherwise leave them as orphaned rows pointing at a category
      // that no longer exists. Block instead of cascading — cascading would
      // also destroy any exercise_sets history logged against those
      // exercises, which is exactly the kind of data loss this app must
      // avoid.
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

      // Clear optional category references on templates and sessions so
      // TemplateEditorScreen never receives a deleted categoryId.
      await txn.update(
        'workout_templates',
        {'categoryId': null},
        where: 'categoryId = ?',
        whereArgs: [id],
      );
      await txn.update(
        'workout_sessions',
        {'categoryId': null},
        where: 'categoryId = ?',
        whereArgs: [id],
      );

      return txn.delete(
        'exercise_categories',
        where: 'id = ?',
        whereArgs: [id],
      );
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
      final beforeRows = exercise.id == null
          ? const <Map<String, Object?>>[]
          : await txn.query(
              'exercises',
              where: 'id = ?',
              whereArgs: [exercise.id],
            );
      final before =
          beforeRows.isEmpty ? null : Exercise.fromMap(beforeRows.first);
      final count = await txn.update(
        'exercises',
        exercise.toMap(),
        where: 'id = ?',
        whereArgs: [exercise.id],
      );
      // Any loadType change can change which sets count as records (assisted
      // reverses comparison; bodyweight collapses <1 kg placeholders to 0).
      if (before != null && before.loadType != exercise.loadType) {
        await WorkoutRepository()
            .recalculatePersonalRecords(exercise.id!, on: txn);
      }
      return count;
    });
  }

  /// Removes [exerciseId] from any template's parallel arrays, cleaning up
  /// surviving group anchors and dissolving 1-member groups.
  static Future<void> _removeExerciseFromTemplates(
    Transaction txn,
    int exerciseId,
  ) async {
    for (final row in await txn.query('workout_templates')) {
      final template = WorkoutTemplate.fromMap(row);
      if (!template.exerciseIds.contains(exerciseId)) continue;
      final ids = <int>[];
      final groups = <int?>[];
      final setCounts = <int?>[];
      for (var i = 0; i < template.exerciseIds.length; i++) {
        if (template.exerciseIds[i] == exerciseId) continue;
        ids.add(template.exerciseIds[i]);
        groups.add(i < template.exerciseGroupIds.length
            ? template.exerciseGroupIds[i]
            : null);
        setCounts.add(i < template.setCounts.length ? template.setCounts[i] : null);
      }
      _normalizeTemplateGroups(ids, groups);
      template.exerciseIds = ids;
      template.exerciseGroupIds = groups;
      template.setCounts = setCounts;
      await txn.update(
        'workout_templates',
        template.toMap(),
        where: 'id = ?',
        whereArgs: [template.id],
      );
    }
  }

  /// Re-anchors any group whose anchor is no longer in [ids] and dissolves
  /// groups with fewer than 2 remaining members.
  static void _normalizeTemplateGroups(List<int> ids, List<int?> groups) {
    final membersByAnchor = <int, List<int>>{};
    for (var i = 0; i < groups.length; i++) {
      final anchor = groups[i];
      if (anchor == null) continue;
      membersByAnchor.putIfAbsent(anchor, () => []).add(i);
    }
    for (final entry in membersByAnchor.entries) {
      final indices = entry.value;
      if (indices.length < 2) {
        for (final i in indices) {
          groups[i] = null;
        }
      } else if (!ids.contains(entry.key)) {
        final newAnchor = ids[indices.first];
        for (final i in indices) {
          groups[i] = newAnchor;
        }
      }
    }
  }

  /// Removes singleton groups (<2 members) and re-anchors any group whose
  /// anchor exercise is no longer in the group for [workoutSessionIds].
  static Future<void> _pruneWorkoutGroups(
    Transaction txn,
    Iterable<int> workoutSessionIds,
  ) async {
    for (final workoutId in workoutSessionIds) {
      final rows = await txn.query(
        'workout_exercise_groups',
        where: 'workoutSessionId = ?',
        whereArgs: [workoutId],
        orderBy: 'groupId ASC, groupOrder ASC, id ASC',
      );
      final byGroup = <int, List<Map<String, Object?>>>{};
      for (final row in rows) {
        final gid = (row['groupId'] as num).toInt();
        byGroup.putIfAbsent(gid, () => []).add(row);
      }
      for (final entry in byGroup.entries) {
        final members = entry.value;
        if (members.length < 2) {
          await txn.delete(
            'workout_exercise_groups',
            where: 'workoutSessionId = ? AND groupId = ?',
            whereArgs: [workoutId, entry.key],
          );
        } else {
          final memberIds = [
            for (final m in members) (m['exerciseId'] as num).toInt(),
          ];
          final anchor =
              memberIds.contains(entry.key) ? entry.key : memberIds.first;
          for (var i = 0; i < members.length; i++) {
            final row = members[i];
            if ((row['groupId'] as num).toInt() != anchor ||
                (row['groupOrder'] as num).toInt() != i) {
              await txn.update(
                'workout_exercise_groups',
                {'groupId': anchor, 'groupOrder': i},
                where: 'id = ?',
                whereArgs: [row['id']],
              );
            }
          }
        }
      }
    }
  }

  Future<int> deleteExercise(int id) async {
    return _dbHelper.transaction<int>((txn) async {
      final groupWorkouts = [
        for (final row in await txn.rawQuery(
          'SELECT DISTINCT workoutSessionId FROM workout_exercise_groups WHERE exerciseId = ?',
          [id],
        ))
          (row['workoutSessionId'] as num).toInt(),
      ];
      await txn.delete(
        'workout_exercise_groups',
        where: 'exerciseId = ?',
        whereArgs: [id],
      );
      await _pruneWorkoutGroups(txn, groupWorkouts);
      await txn.delete(
        'coach_feedback',
        where: 'exerciseId = ?',
        whereArgs: [id],
      );
      await _removeExerciseFromTemplates(txn, id);
      await txn.rawUpdate(
        'UPDATE user_profiles SET lastProgressExerciseId = NULL '
        'WHERE lastProgressExerciseId = ?',
        [id],
      );
      return txn.delete(
        'exercises',
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  /// How many sets were logged for [exerciseId], warm-ups included.
  Future<int> countSets(int exerciseId) async {
    final rows = await _dbHelper.rawQuery(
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
  /// 0 kg added, in the same transaction, and its record flags are
  /// recomputed. Returns how many sets were rewritten.
  Future<int> markBodyweight(
    int exerciseId, {
    required bool rewritePlaceholders,
  }) async {
    // A copy to go back to, like a restore's (kept with the newest three).
    if (rewritePlaceholders) await _dbHelper.snapshot('bodyweight');
    return _dbHelper.transaction<int>((txn) async {
      final beforeRows = await txn.query(
        'exercises',
        columns: ['loadType'],
        where: 'id = ?',
        whereArgs: [exerciseId],
      );
      final beforeType = beforeRows.isEmpty
          ? null
          : LoadType.fromStored(beforeRows.first['loadType']);

      await txn.update(
        'exercises',
        {'loadType': LoadType.bodyweight.storedName},
        where: 'id = ?',
        whereArgs: [exerciseId],
      );
      final rewritten = rewritePlaceholders
          ? await txn.rawUpdate(
              'UPDATE exercise_sets SET weight = 0 WHERE exerciseId = ? '
              'AND weight IS NOT NULL AND weight > 0 AND weight < ?',
              [exerciseId, placeholderWeightKg],
            )
          : 0;
      if (rewritten > 0 ||
          (beforeType != null && beforeType != LoadType.bodyweight)) {
        await WorkoutRepository()
            .recalculatePersonalRecords(exerciseId, on: txn);
      }
      return rewritten;
    });
  }

  Future<void> setArchived(int exerciseId, DateTime? archivedAt) async {
    await _dbHelper.update(
      'exercises',
      {'archivedAt': archivedAt?.toIso8601String()},
      where: 'id = ?',
      whereArgs: [exerciseId],
    );
  }

  /// "Delete" for the UI (plan 2, S3): an exercise with sets is archived,
  /// so its history keeps its name; one with none is really deleted.
  /// Returns whether it was archived.
  Future<bool> deleteOrArchive(int exerciseId, {DateTime? now}) async {
    return _dbHelper.transaction<bool>((txn) async {
      final rows = await txn.rawQuery(
        'SELECT COUNT(*) AS count FROM exercise_sets WHERE exerciseId = ?',
        [exerciseId],
      );
      final setCount = (rows.first['count'] as num?)?.toInt() ?? 0;
      if (setCount > 0) {
        await txn.update(
          'exercises',
          {'archivedAt': (now ?? DateTime.now()).toIso8601String()},
          where: 'id = ?',
          whereArgs: [exerciseId],
        );
        return true;
      }
      final groupWorkouts = [
        for (final row in await txn.rawQuery(
          'SELECT DISTINCT workoutSessionId FROM workout_exercise_groups WHERE exerciseId = ?',
          [exerciseId],
        ))
          (row['workoutSessionId'] as num).toInt(),
      ];
      await txn.delete(
        'workout_exercise_groups',
        where: 'exerciseId = ?',
        whereArgs: [exerciseId],
      );
      await _pruneWorkoutGroups(txn, groupWorkouts);
      await txn.delete(
        'coach_feedback',
        where: 'exerciseId = ?',
        whereArgs: [exerciseId],
      );
      await _removeExerciseFromTemplates(txn, exerciseId);
      await txn.rawUpdate(
        'UPDATE user_profiles SET lastProgressExerciseId = NULL '
        'WHERE lastProgressExerciseId = ?',
        [exerciseId],
      );
      await txn.delete(
        'exercises',
        where: 'id = ?',
        whereArgs: [exerciseId],
      );
      return false;
    });
  }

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

      final workouts = [
        for (final row in await txn.rawQuery(
          'SELECT DISTINCT workoutSessionId FROM exercise_sets WHERE exerciseId = ?',
          [sourceId],
        ))
          row['workoutSessionId'] as int,
      ];
      final sets = await txn.rawUpdate(
        'UPDATE exercise_sets SET exerciseId = ? WHERE exerciseId = ?',
        [targetId, sourceId],
      );
      for (final workoutId in workouts) {
        final rows = await txn.query(
          'exercise_sets',
          columns: ['id'],
          where: 'workoutSessionId = ? AND exerciseId = ?',
          whereArgs: [workoutId, targetId],
          orderBy: 'timestamp ASC, id ASC',
        );
        for (var i = 0; i < rows.length; i++) {
          await txn.update('exercise_sets', {'setNumber': i + 1},
              where: 'id = ?', whereArgs: [rows[i]['id']]);
        }
      }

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
            'UPDATE $table SET groupId = ? WHERE groupId = ?',
            [targetId, sourceId],
          );
        }
        final moved = await txn.rawUpdate(
          'UPDATE $table SET exerciseId = ? WHERE exerciseId = ?',
          [targetId, sourceId],
        );
        if (table == 'coach_feedback') ratings = moved;
      }

      var templates = 0;
      for (final row in await txn.query('workout_templates')) {
        final template = WorkoutTemplate.fromMap(row);
        if (!template.exerciseIds.contains(sourceId)) continue;
        templates++;
        final hasTarget = template.exerciseIds.contains(targetId);
        final ids = <int>[];
        final groups = <int?>[];
        final setCounts = <int?>[];
        var replacedOnce = hasTarget;
        for (var i = 0; i < template.exerciseIds.length; i++) {
          final id = template.exerciseIds[i];
          final group = i < template.exerciseGroupIds.length
              ? template.exerciseGroupIds[i]
              : null;
          final count =
              i < template.setCounts.length ? template.setCounts[i] : null;
          if (id == sourceId) {
            if (replacedOnce) continue;
            replacedOnce = true;
            ids.add(targetId);
            groups.add(group == sourceId ? targetId : group);
            setCounts.add(count);
          } else {
            ids.add(id);
            groups.add(group == sourceId ? targetId : group);
            setCounts.add(count);
          }
        }
        _normalizeTemplateGroups(ids, groups);
        template.exerciseIds = ids;
        template.exerciseGroupIds = groups;
        template.setCounts = setCounts;
        await txn.update('workout_templates', template.toMap(),
            where: 'id = ?', whereArgs: [template.id]);
      }

      await txn.rawUpdate(
        'UPDATE user_profiles SET lastProgressExerciseId = ? '
        'WHERE lastProgressExerciseId = ?',
        [targetId, sourceId],
      );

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
    return db.transaction((txn) async {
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
    });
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

  // Get popular exercises based on usage in completed workouts (active only)
  Future<List<Exercise>> getPopularExercises({int limit = 10}) async {
    final maps = await _dbHelper.rawQuery('''
      SELECT e.*, COUNT(es.id) as usage_count
      FROM exercises e
      LEFT JOIN exercise_sets es ON e.id = es.exerciseId
      LEFT JOIN workout_sessions ws ON ws.id = es.workoutSessionId AND ws.isCompleted = 1
      WHERE e.archivedAt IS NULL
      GROUP BY e.id
      ORDER BY COUNT(ws.id) DESC, e.name
      LIMIT ?
    ''', [limit]);

    return maps.map((map) => Exercise.fromMap(map)).toList();
  }
}