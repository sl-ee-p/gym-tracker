import '../models/exercise.dart';
import '../models/exercise_category.dart';
import 'database_helper.dart';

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
    final exercisesInCategory = await _dbHelper.query(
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

    return await _dbHelper.delete(
      'exercise_categories',
      where: 'id = ?',
      whereArgs: [id],
    );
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
    return await _dbHelper.update(
      'exercises',
      exercise.toMap(),
      where: 'id = ?',
      whereArgs: [exercise.id],
    );
  }

  Future<int> deleteExercise(int id) async {
    return await _dbHelper.delete(
      'exercises',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// How many sets were logged for [exerciseId], warm-ups included.
  Future<int> countSets(int exerciseId) async {
    final rows = await _dbHelper.rawQuery(
      'SELECT COUNT(*) AS count FROM exercise_sets WHERE exerciseId = ?',
      [exerciseId],
    );
    return (rows.first['count'] as num?)?.toInt() ?? 0;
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
    if (await countSets(exerciseId) > 0) {
      await setArchived(exerciseId, now ?? DateTime.now());
      return true;
    }
    await deleteExercise(exerciseId);
    return false;
  }

  /// Gives every set whose exercise row is missing an archived exercise
  /// named `Deleted exercise #<id>`, and returns how many it created. Runs
  /// after a restore, since a backup from before v16 may hold such sets.
  /// The v16 migration has its own frozen copy.
  Future<int> repairOrphanedSets({DateTime? now}) async {
    return _dbHelper.transaction((txn) async {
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