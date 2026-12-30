import '../models/body_measurement.dart';
import '../utils/app_date.dart';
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

  /// Logs every entry in [values] for the local calendar day of [at] inside
  /// one transaction, updating that day's latest entry per type when one
  /// already exists (instead of scanning the entire history).
  Future<void> upsertForDate(
    Map<MeasurementType, double> values,
    DateTime at, {
    String? notes,
  }) async {
    if (values.isEmpty) return;
    final dayStart = startOfDay(at);
    final nextDay = addDays(dayStart, 1);
    final fromIso = dayStart.toIso8601String();
    final toIso = nextDay.toIso8601String();
    await _dbHelper.transaction((txn) async {
      for (final MapEntry(key: type, :value) in values.entries) {
        final rows = await txn.query(
          'body_measurements',
          where: 'type = ? AND date >= ? AND date < ?',
          whereArgs: [type.key, fromIso, toIso],
          orderBy: 'date DESC, id DESC',
          limit: 1,
        );
        final last = rows.isEmpty ? null : BodyMeasurement.fromMap(rows.first);
        if (last != null && last.id != null) {
          await txn.update(
            'body_measurements',
            BodyMeasurement(
              id: last.id,
              type: type,
              value: value,
              date: last.date,
              notes: notes ?? last.notes,
            ).toMap(),
            where: 'id = ?',
            whereArgs: [last.id],
          );
        } else {
          await txn.insert(
            'body_measurements',
            BodyMeasurement(type: type, value: value, date: at, notes: notes)
                .toMap(),
          );
        }
      }
    });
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
