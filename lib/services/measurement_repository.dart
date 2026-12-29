import '../models/body_measurement.dart';
import 'database_helper.dart';

class MeasurementRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  Future<int> insertMeasurement(BodyMeasurement measurement) {
    return _dbHelper.insert('body_measurements', measurement.toMap());
  }

  Future<int> updateMeasurement(BodyMeasurement measurement) {
    return _dbHelper.update(
      'body_measurements',
      measurement.toMap(),
      where: 'id = ?',
      whereArgs: [measurement.id],
    );
  }

  Future<int> deleteMeasurement(int id) {
    return _dbHelper.delete(
      'body_measurements',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Every entry of every type, oldest first.
  Future<List<BodyMeasurement>> getAll() async {
    final rows = await _dbHelper.query(
      'body_measurements',
      orderBy: 'date ASC, id ASC',
    );
    return rows.map(BodyMeasurement.fromMap).whereType<BodyMeasurement>().toList();
  }

  /// Every entry of [type], oldest first — the order a chart plots them in.
  Future<List<BodyMeasurement>> getEntries(MeasurementType type) async {
    final rows = await _dbHelper.query(
      'body_measurements',
      where: 'type = ?',
      whereArgs: [type.key],
      orderBy: 'date ASC, id ASC',
    );
    return rows.map(BodyMeasurement.fromMap).whereType<BodyMeasurement>().toList();
  }

  /// The two most recent entries per type, newest first, keyed by type —
  /// enough for the overview's "latest value, and change since last time".
  /// Types with no entries are absent.
  Future<Map<MeasurementType, List<BodyMeasurement>>> getLatestPerType() async {
    final rows = await _dbHelper.rawQuery('''
      SELECT * FROM (
        SELECT *, ROW_NUMBER() OVER (
          PARTITION BY type ORDER BY date DESC, id DESC
        ) AS place FROM body_measurements
      ) WHERE place <= 2 ORDER BY date DESC, id DESC
    ''');
    final result = <MeasurementType, List<BodyMeasurement>>{};
    for (final measurement
        in rows.map(BodyMeasurement.fromMap).whereType<BodyMeasurement>()) {
      result.putIfAbsent(measurement.type, () => []).add(measurement);
    }
    return result;
  }
}
