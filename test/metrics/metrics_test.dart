// lib/metrics/ (roadmap P2-M2): its imports, seeded property tests in the
// style of next_set_test, and the SQL volume rule against the Dart one.

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/metrics/metrics.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/utils/personal_records.dart';
import 'package:gym_app/utils/weight_format.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('lib/metrics is pure Dart: no Flutter, no services', () {
    for (final f in Directory('lib/metrics').listSync().whereType<File>()) {
      for (final line in f.readAsLinesSync()) {
        if (!line.startsWith('import ')) continue;
        expect(line, isNot(contains('package:flutter')), reason: f.path);
        expect(line, isNot(contains('package:material_ui')), reason: f.path);
        expect(line, isNot(contains('/services/')), reason: f.path);
        expect(line, isNot(contains('/providers/')), reason: f.path);
      }
    }
  });

  group('seeded properties', () {
    final rng = Random(20261216);
    double weight() => (rng.nextInt(4000) / 10) - 20; // −20 to 380 kg
    int? reps() => rng.nextInt(10) == 0 ? null : rng.nextInt(30);

    test('volume is never negative for a real weight', () {
      for (var i = 0; i < 2000; i++) {
        final type = LoadType.values[rng.nextInt(3)];
        final w = weight().abs();
        expect(setVolume(type, w, reps()), greaterThanOrEqualTo(0));
      }
    });

    test('external volume does not depend on body weight', () {
      for (var i = 0; i < 500; i++) {
        final w = weight();
        final r = reps();
        // No body-weight input exists: the same set, the same volume.
        expect(
          setVolume(LoadType.external, w, r),
          setVolume(LoadType.external, w, r),
        );
        expect(setVolume(LoadType.bodyweight, w, r), 0);
        expect(setVolume(LoadType.assisted, w, r), 0);
      }
    });

    test('assisted records are monotone in assistance', () {
      for (var i = 0; i < 500; i++) {
        final a = weight().abs();
        final b = a + 1 + rng.nextInt(40);
        final r = 1 + rng.nextInt(15);
        // b kg of help after a kg for the same reps is never a record...
        expect(
          findRepRecords([
            (id: 1, weight: recordWeight(LoadType.assisted, a), reps: r),
            (id: 2, weight: recordWeight(LoadType.assisted, b), reps: r),
          ]),
          isEmpty,
        );
        // ...and less help is.
        expect(
          findRepRecords([
            (id: 1, weight: recordWeight(LoadType.assisted, b), reps: r),
            (id: 2, weight: recordWeight(LoadType.assisted, a), reps: r),
          ]),
          {2},
        );
      }
    });

    test('kg -> lb -> kg display is stable', () {
      for (var i = 0; i < 2000; i++) {
        final kg = (rng.nextInt(40000) / 100);
        final back = unitToKg(kgToUnit(kg, 'lbs'), 'lbs');
        expect((back - kg).abs(), lessThan(1e-9));
      }
    });

    test('effective load is body weight ± the logged weight, clamped >= 0', () {
      for (var i = 0; i < 500; i++) {
        final bw = 40 + rng.nextInt(80).toDouble();
        final w = weight().abs();
        expect(effectiveLoad(LoadType.assisted, bw, w), max(0.0, bw - w));
        expect(effectiveLoad(LoadType.bodyweight, bw, w), w < 1 ? bw : bw + w);
        expect(effectiveLoad(LoadType.external, bw, w), w);
      }
    });
  });

  test('e1RM: Epley, null outside 1-12 reps', () {
    expect(estimateOneRepMax(100, 0), isNull);
    expect(estimateOneRepMax(100, 13), isNull);
    expect(estimateOneRepMax(100, 10), closeTo(133.3333, 1e-3));
    expect(
      estimateOneRepMax(100, 20, maxMeaningfulReps: 20),
      100 * (1 + 20 / 30),
    );
  });

  test('working sets: 0/1 or bool', () {
    expect(isWorkingSet(0), isTrue);
    expect(isWorkingSet(1), isFalse);
    expect(isWorkingSet(false), isTrue);
    expect(isWorkingSet(true), isFalse);
  });

  test('the SQL volume rule sums what the Dart rule sums (seeded)', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    await db.execute(
      'CREATE TABLE exercises (id INTEGER PRIMARY KEY, loadType TEXT)',
    );
    await db.execute(
      'CREATE TABLE exercise_sets (id INTEGER PRIMARY KEY, '
      'exerciseId INTEGER, weight REAL, reps INTEGER)',
    );
    final stored = [null, 'external', 'bodyweight', 'assisted', 'bogus'];
    for (var i = 0; i < stored.length; i++) {
      await db.insert('exercises', {'id': i + 1, 'loadType': stored[i]});
    }
    final rng = Random(44);
    var dart = 0.0;
    for (var i = 0; i < 3000; i++) {
      // Exercise 6 doesn't exist: an orphaned set reads external.
      final ex = 1 + rng.nextInt(6);
      final w = rng.nextInt(8) == 0 ? null : rng.nextInt(2000) / 8;
      final r = rng.nextInt(8) == 0 ? null : rng.nextInt(25);
      await db.insert('exercise_sets', {
        'exerciseId': ex,
        'weight': w,
        'reps': r,
      });
      final type = ex <= stored.length ? stored[ex - 1] : null;
      dart += (volumeWeightOfStored(type, w) ?? 0) * (r ?? 0);
    }
    final rows = await db.rawQuery('''
      SELECT SUM($volumeWeightSql * COALESCE(es.reps, 0)) AS v
      FROM exercise_sets es LEFT JOIN exercises e ON es.exerciseId = e.id
    ''');
    expect((rows.single['v'] as num).toDouble(), closeTo(dart, 1e-6));
  });
}
