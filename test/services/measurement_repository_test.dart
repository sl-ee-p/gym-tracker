// MeasurementRepository against real SQLite (sqflite_common_ffi).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/body_measurement.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/measurement_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final repo = MeasurementRepository();

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_measurement_test');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test('the latest two of each type, newest first', () async {
    Future<void> log(MeasurementType type, int day, double value) =>
        repo.insertMeasurement(
          BodyMeasurement(
            type: type,
            value: value,
            date: DateTime(2026, 12, day),
          ),
        );
    await log(MeasurementType.waist, 9, 82);
    await log(MeasurementType.waist, 1, 84);
    await log(MeasurementType.waist, 5, 83);
    // Twice on one day: the one logged last is the latest.
    await log(MeasurementType.chest, 3, 100);
    await log(MeasurementType.chest, 3, 101);
    await log(MeasurementType.hips, 2, 95);

    final latest = await repo.getLatestPerType();
    expect(
      {
        for (final MapEntry(key: type, value: entries) in latest.entries)
          type: [for (final e in entries) e.value],
      },
      {
        MeasurementType.waist: [82, 83],
        MeasurementType.chest: [101, 100],
        MeasurementType.hips: [95],
      },
    );
  });
}
