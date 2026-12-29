// P2-M2 guard: every training figure the app derives from the synthetic
// history, written to test/fixtures/metrics_golden.json before the
// calculations moved to lib/metrics/. The refactor must not change a number.
//
// Regenerate on purpose only (a P2-M3 correction):
//   UPDATE_GOLDENS=1 flutter test test/services/metrics_golden_test.dart

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/services/analytics_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _goldenPath = 'test/fixtures/metrics_golden.json';

/// Rounded so a change in summation order can't flip the last bit.
double _r(num v) => double.parse(v.toDouble().toStringAsFixed(6));

String _d(DateTime d) => d.toIso8601String();

Object? _clean(Object? v) => switch (v) {
  final DateTime d => _d(d),
  final num n when n is double => _r(n),
  final Map m => {for (final e in m.entries) '${e.key}': _clean(e.value)},
  final List l => [for (final e in l) _clean(e)],
  _ => v,
};

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('every derived figure matches the golden', () async {
    final tempDir = Directory.systemTemp.createTempSync('gym_app_metrics');
    final db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    addTearDown(() async {
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      tempDir.deleteSync(recursive: true);
    });

    final backup = jsonDecode(
      File('test/fixtures/synthetic_history.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    await DatabaseHelper().importAllTables(backup);

    // The synthetic history is all external lifts: turn three of the most
    // used into a bodyweight lift (with placeholder sets), an assisted one
    // and a both-sides one, so every load-type path has data.
    final used = await db.rawQuery('''
      SELECT exerciseId AS id FROM exercise_sets
      GROUP BY exerciseId ORDER BY COUNT(*) DESC, exerciseId LIMIT 3
    ''');
    final ids = [for (final r in used) (r['id'] as num).toInt()];
    await db.rawUpdate(
      "UPDATE exercises SET loadType = 'bodyweight' WHERE id = ?",
      [ids[0]],
    );
    await db.rawUpdate(
      'UPDATE exercise_sets SET weight = 0.1 '
      'WHERE exerciseId = ? AND id % 3 = 0',
      [ids[0]],
    );
    await db.rawUpdate(
      'UPDATE exercise_sets SET weight = weight / 4 '
      'WHERE exerciseId = ? AND id % 3 != 0',
      [ids[0]],
    );
    await db.rawUpdate(
      "UPDATE exercises SET loadType = 'assisted' WHERE id = ?",
      [ids[1]],
    );
    await db.rawUpdate('UPDATE exercises SET repsBothSides = 1 WHERE id = ?', [
      ids[2],
    ]);

    final analytics = AnalyticsService();
    final dates = await db.rawQuery(
      'SELECT MIN(date) AS lo, MAX(date) AS hi FROM workout_sessions',
    );
    final lo = DateTime.parse(dates.single['lo'] as String);
    final hi = DateTime.parse(dates.single['hi'] as String);
    final mid = lo.add(hi.difference(lo) ~/ 2);

    final out = <String, Object?>{};
    final all = await analytics.periodSummary(
      lo,
      hi.add(const Duration(days: 1)),
    );
    out['periodSummary'] = {
      'workouts': all.workouts,
      'sets': all.sets,
      'volumeKg': all.volumeKg,
      'reps': all.reps,
    };
    out['categoryVolume'] = await analytics.categoryVolume();
    out['categoryVolumeFromMid'] = await analytics.categoryVolume(
      startDate: mid,
    );
    out['workoutTotals'] = [
      for (final t in await analytics.workoutTotals())
        [t.date, t.sets, t.volumeKg, t.reps],
    ];
    out['repRangeBreakdown'] = [
      for (final b in await analytics.repRangeBreakdown())
        [b.band.name, b.sets, b.volumeKg],
    ];
    out['muscleGroupVolume'] = [
      for (final w in await analytics.muscleGroupVolume(maxWeeks: 1000))
        [w.weekStart, w.volumeByGroup],
    ];
    out['muscleGroupBalance'] = [
      for (final b in await analytics.muscleGroupBalance())
        [b.muscleGroup, b.sets, b.volumeKg, b.ratioToAverage, b.status.name],
    ];
    out['personalRecordHistory'] = [
      for (final r in await analytics.personalRecordHistory(limit: 100000))
        [r.exerciseName, r.weightKg, r.loadType.name, r.reps, r.date],
    ];

    // Dart-side totals as History, Workout Details and the PDF add them.
    final repo = WorkoutRepository();
    final types = {
      for (final r in await db.rawQuery('SELECT id, loadType FROM exercises'))
        (r['id'] as num).toInt(): LoadType.fromStored(r['loadType']),
    };
    final workoutIds = [
      for (final r in await db.rawQuery(
        'SELECT id FROM workout_sessions ORDER BY id',
      ))
        (r['id'] as num).toInt(),
    ];
    out['workoutVolumes'] = [
      for (final id in workoutIds)
        [
          id,
          (await repo.getSetsByWorkout(id))
              .where((s) => !s.isWarmup)
              .fold<double>(
                0,
                (sum, s) =>
                    sum + s.volumeFor(types[s.exerciseId] ?? LoadType.external),
              ),
        ],
    ];

    // Records replayed from scratch.
    final records = <int, List<int>>{};
    for (final id in types.keys) {
      records[id] = (await repo.recalculatePersonalRecords(id)).toList()
        ..sort();
    }
    out['recordIds'] = {for (final e in records.entries) '${e.key}': e.value};

    final progress = ProgressProvider();
    final perExercise = <String, Object?>{};
    for (final id in types.keys.toList()..sort()) {
      await progress.loadExerciseProgress(id);
      perExercise['$id'] = {
        'points': [
          for (final d in progress.exerciseProgressData)
            {for (final k in d.keys.toList()..sort()) k: d[k]},
        ],
        'repMaxes': [
          for (final m in await progress.getRepMaxes(id, types[id]!))
            [m.reps, m.weightKg, m.date],
        ],
      };
    }
    out['progress'] = perExercise;

    out['workoutsCsv'] = await DatabaseHelper().exportWorkoutsAsCsv();
    out['setsCsv'] = await DatabaseHelper().exportAllSetsAsCsv();

    final actual = const JsonEncoder.withIndent(' ').convert(_clean(out));
    final file = File(_goldenPath);
    if (Platform.environment['UPDATE_GOLDENS'] == '1') {
      file.writeAsStringSync('$actual\n');
    }
    expect(actual, file.readAsStringSync().trimRight());
  });
}
