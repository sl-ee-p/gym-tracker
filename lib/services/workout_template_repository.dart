import '../models/workout_template.dart';
import 'database_helper.dart';

class WorkoutTemplateRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  Future<List<WorkoutTemplate>> getAllTemplates() async {
    // The lifter's own order once they have reordered (sortOrder, v15);
    // before that, and for templates added since, newest first.
    final maps = await _dbHelper.query(
      'workout_templates',
      orderBy: 'sortOrder IS NULL, sortOrder, createdDate DESC',
    );
    return maps.map((map) => WorkoutTemplate.fromMap(map)).toList();
  }

  Future<WorkoutTemplate?> getTemplateById(int id) async {
    final maps = await _dbHelper.query(
      'workout_templates',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isEmpty) return null;
    return WorkoutTemplate.fromMap(maps.first);
  }

  Future<int> insertTemplate(WorkoutTemplate template) async {
    return await _dbHelper.insert('workout_templates', template.toMap());
  }

  Future<int> updateTemplate(WorkoutTemplate template) async {
    return await _dbHelper.update(
      'workout_templates',
      template.toMap(),
      where: 'id = ?',
      whereArgs: [template.id],
    );
  }

  /// Stores [ids]' positions (0, 1, …) as their sortOrder, in one go.
  Future<void> updateSortOrders(List<int> ids) async {
    await _dbHelper.transaction<void>((txn) async {
      for (var i = 0; i < ids.length; i++) {
        await txn.update(
          'workout_templates',
          {'sortOrder': i},
          where: 'id = ?',
          whereArgs: [ids[i]],
        );
      }
    });
  }

  Future<int> deleteTemplate(int id) async {
    return await _dbHelper.delete(
      'workout_templates',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
