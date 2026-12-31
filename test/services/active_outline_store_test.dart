// Plan 13 A0: ActiveOutlineStore keeps the running workout's exercise order
// in SharedPreferences, serialises writes so the latest wins, ignores damaged
// data, and never travels in backups.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/workout_session.dart';
import 'package:gym_app/services/active_outline_store.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  final date = DateTime(2026, 12, 31, 18, 4, 5, 6, 7);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('writes and reads back an outline matching its workout', () async {
    final store = ActiveOutlineStore();
    final outline = ActiveOutline(
      workoutId: 7,
      workoutDate: date,
      exerciseIds: const [30, 10, 20],
    );
    await store.write(outline);

    final saved = (await store.read())!;
    expect(saved.workoutId, 7);
    expect(saved.workoutDate, date);
    expect(saved.exerciseIds, [30, 10, 20]);

    // Fits the workout even after a SQLite round trip.
    final fromDb = WorkoutSession.fromMap(
      WorkoutSession(id: 7, date: date).toMap(),
    );
    expect(saved.fits(fromDb), isTrue);
    expect(saved.fits(WorkoutSession(id: 8, date: date)), isFalse);
    expect(
      saved.fits(WorkoutSession(id: 7, date: DateTime(2026, 12, 30, 18))),
      isFalse,
      reason: 'a restored database can reuse the same id with another date',
    );
    expect(saved.fits(WorkoutSession(date: date)), isFalse);
  });

  test('clear and write(null) remove the stored key', () async {
    final store = ActiveOutlineStore();
    final prefs = await SharedPreferences.getInstance();
    await store.write(
      ActiveOutline(workoutId: 1, workoutDate: date, exerciseIds: const [1, 2]),
    );
    expect(prefs.containsKey(ActiveOutlineStore.prefsKey), isTrue);

    await store.clear();
    expect(prefs.containsKey(ActiveOutlineStore.prefsKey), isFalse);
    expect(await store.read(), isNull);

    await store.write(
      ActiveOutline(workoutId: 1, workoutDate: date, exerciseIds: const []),
    );
    expect((await store.read())!.exerciseIds, isEmpty);
    await store.write(null);
    expect(prefs.containsKey(ActiveOutlineStore.prefsKey), isFalse);
  });

  test('damaged or invalid JSON returns null, unknown keys are ignored', () async {
    final store = ActiveOutlineStore();
    for (final raw in [
      '',
      '{',
      '[]',
      '42',
      'null',
      '{"workoutId":7}',
      '{"workoutId":"7","workoutDate":"${date.toIso8601String()}","exerciseIds":[1]}',
      '{"workoutId":7.5,"workoutDate":"${date.toIso8601String()}","exerciseIds":[1]}',
      '{"workoutId":7,"workoutDate":"not-a-date","exerciseIds":[1]}',
      '{"workoutId":7,"workoutDate":123,"exerciseIds":[1]}',
      '{"workoutId":7,"workoutDate":"${date.toIso8601String()}","exerciseIds":"1,2"}',
      '{"workoutId":7,"workoutDate":"${date.toIso8601String()}","exerciseIds":[1,"2"]}',
      '{"workoutId":7,"workoutDate":"${date.toIso8601String()}","exerciseIds":[1,null]}',
    ]) {
      SharedPreferences.setMockInitialValues({
        ActiveOutlineStore.prefsKey: raw,
      });
      expect(await store.read(), isNull, reason: raw);
    }

    // Forward-compatible with future fields (such as A1's swappedFrom) and
    // deduplicates repeated ids in first-seen order.
    SharedPreferences.setMockInitialValues({
      ActiveOutlineStore.prefsKey: jsonEncode({
        'workoutId': 7,
        'workoutDate': date.toIso8601String(),
        'exerciseIds': [30, 10, 30, 20, 10],
        'swappedFrom': {'20': 15},
      }),
    });
    final parsed = (await store.read())!;
    expect(parsed.workoutId, 7);
    expect(parsed.workoutDate, date);
    expect(parsed.exerciseIds, [30, 10, 20]);
  });

  test('replaceExercise swaps in place or drops duplicates', () async {
    final store = ActiveOutlineStore();
    Future<List<int>> mergeOn(List<int> ids, int source, int target) async {
      await store.write(
        ActiveOutline(workoutId: 1, workoutDate: date, exerciseIds: ids),
      );
      await store.replaceExercise(source, target);
      return (await store.read())!.exerciseIds;
    }

    expect(await mergeOn([1, 2, 3], 2, 4), [1, 4, 3]);
    expect(await mergeOn([1, 4, 2, 3], 2, 4), [1, 4, 3]);
    expect(await mergeOn([1, 2, 3, 4], 2, 4), [1, 3, 4]);
    expect(await mergeOn([1, 3], 2, 4), [1, 3]);
    expect(await mergeOn([1, 2, 3], 2, 2), [1, 2, 3]);

    // No-op when nothing is stored.
    await store.clear();
    await store.replaceExercise(2, 4);
    expect(await store.read(), isNull);
  });

  test('serialises concurrent writes: one at a time, latest wins', () async {
    String? stored;
    var inFlight = 0;
    var maxInFlight = 0;
    final written = <String?>[];
    final gates = <Completer<void>>[];

    final store = ActiveOutlineStore(
      readRaw: () async => stored,
      writeRaw: (value) async {
        inFlight++;
        if (inFlight > maxInFlight) maxInFlight = inFlight;
        written.add(value);
        final gate = Completer<void>();
        gates.add(gate);
        try {
          await gate.future;
          stored = value;
        } finally {
          inFlight--;
        }
      },
    );

    ActiveOutline outline(List<int> ids) =>
        ActiveOutline(workoutId: 5, workoutDate: date, exerciseIds: ids);

    final f1 = store.write(outline([1]));
    final f2 = store.write(outline([1, 2]));
    final f3 = store.write(outline([1, 2, 3]));
    final f4 = store.write(outline([3, 1, 2]));

    // Only the first write has entered storage; 2 and 3 are superseded by 4.
    expect(gates, hasLength(1));
    expect(inFlight, 1);

    // A read while a write is in flight waits for the latest write to finish.
    final pendingRead = store.read();

    gates[0].complete();
    await Future<void>.delayed(Duration.zero);
    expect(gates, hasLength(2));
    expect(maxInFlight, 1);

    gates[1].complete();
    await Future.wait([f1, f2, f3, f4]);

    expect(maxInFlight, 1);
    expect(written, hasLength(2), reason: 'intermediate writes coalesced');
    expect((await pendingRead)!.exerciseIds, [3, 1, 2]);
    expect((await store.read())!.exerciseIds, [3, 1, 2]);

    // A clear queued behind a write wins over it.
    final f5 = store.write(outline([9]));
    final fClear = store.clear();
    expect(gates, hasLength(3));
    gates[2].complete();
    await Future<void>.delayed(Duration.zero);
    expect(gates, hasLength(4));
    expect(written.last, isNull);
    gates[3].complete();
    await Future.wait([f5, fClear]);
    expect(await store.read(), isNull);
  });

  test('a failing write does not throw or block later writes', () async {
    String? stored;
    var fail = true;
    final store = ActiveOutlineStore(
      readRaw: () async => stored,
      writeRaw: (value) async {
        if (fail) throw StateError('disk full');
        stored = value;
      },
    );

    await store.write(
      ActiveOutline(workoutId: 1, workoutDate: date, exerciseIds: const [1]),
    );
    expect(await store.read(), isNull);

    fail = false;
    await store.write(
      ActiveOutline(workoutId: 1, workoutDate: date, exerciseIds: const [2]),
    );
    expect((await store.read())!.exerciseIds, [2]);
  });

  test('outline key is excluded from backups', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('gym_app_outline_bk');
    final db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    addTearDown(() async {
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      tempDir.deleteSync(recursive: true);
    });

    expect(
      BackupService.backedUpPrefs,
      isNot(contains(ActiveOutlineStore.prefsKey)),
    );
    await ActiveOutlineStore().write(
      ActiveOutline(workoutId: 1, workoutDate: date, exerciseIds: const [1, 2]),
    );
    final exported = await BackupService.exportAllAsJson();
    expect(exported, isNot(contains(ActiveOutlineStore.prefsKey)));
  });
}
