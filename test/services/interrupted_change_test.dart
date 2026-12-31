// Roadmap P2-M8: a restore, clear, merge, coach reset, repair or Undo that is cut
// off at any stage. A kill is finished by the next launch, a failure is taken
// back whole. Real SQLite; a "relaunch" reopens the file as main.dart does.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/coach_review_store.dart';
import 'package:gym_app/services/data_journal.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/db_snapshots.dart';
import 'package:gym_app/services/device_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _backfillKey = 'backfill_workout_id';

/// The seeded exercises the merge works on.
const _source = 1;
const _target = 2;

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final helper = DatabaseHelper();
  late Directory tempDir;
  late String dbPath;
  late DateTime clock;

  Future<int> addWorkout(int day, List<(int, double)> sets) async {
    final id = await helper.insert('workout_sessions', {
      'date': DateTime(2026, 12, day, 18).toIso8601String(),
      'isCompleted': 1,
    });
    for (final (i, (exercise, weight)) in sets.indexed) {
      await helper.insert('exercise_sets', {
        'workoutSessionId': id,
        'exerciseId': exercise,
        'setNumber': i + 1,
        'weight': weight,
        'reps': 8,
        'timestamp': DateTime(2026, 12, day, 18, i).toIso8601String(),
      });
      await helper.insert('coach_feedback', {
        'workoutSessionId': id,
        'exerciseId': exercise,
        'date': DateTime(2026, 12, day, 18).toIso8601String(),
        'action': 'hold',
        'weightKg': weight,
        'repsMin': 6,
        'repsMax': 8,
        'rating': 1,
      });
    }
    return id;
  }

  /// A phone with three workouts, a training block and a backfill mark.
  Future<void> startOver() async {
    SharedPreferences.setMockInitialValues({
      CoachReviewStore.blockKey: '{"start":"phone"}',
    });
    tempDir = Directory.systemTemp.createTempSync('gym_app_interrupted');
    DbSnapshots.directoryOverride = () async =>
        Directory(p.join(tempDir.path, 'snapshots'));
    clock = DateTime(2026, 12, 20, 18);
    DbSnapshots.now = () => clock;
    dbPath = p.join(tempDir.path, 'gym_tracker.db');
    DatabaseHelper.setDatabaseForTesting(
      await helper.openWithSafetyNet(dbPath),
    );
    await addWorkout(1, [(_source, 60), (_target, 50)]);
    await addWorkout(2, [(_source, 62.5)]);
    final last = await addWorkout(3, [(_target, 70)]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_backfillKey, last);
  }

  Future<void> cleanUp() async {
    BackupService.changeFaultForTesting = null;
    DatabaseHelper.replaceFaultForTesting = null;
    DeviceStorage.freeBytesForTesting = null;
    DbSnapshots.now = DateTime.now;
    await (await helper.database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    tempDir.deleteSync(recursive: true);
  }

  setUp(startOver);
  tearDown(cleanUp);

  Future<void> relaunch() async {
    await (await helper.database).close();
    DatabaseHelper.setDatabaseForTesting(
      await helper.openWithSafetyNet(dbPath),
    );
    await BackupService.resumeInterrupted();
  }

  /// Everything a change can touch, comparable between two folders.
  /// Without [ids] when the defaults were seeded once more, under new ones.
  Future<Map<String, Object?>> state({bool ids = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final undo = await DbSnapshots.undoRecord();
    return {
      for (final table in DatabaseHelper.dataTables)
        table: [
          for (final row in await helper.query(table, orderBy: 'id'))
            {
              for (final MapEntry(:key, :value) in row.entries)
                if (ids || (key != 'id' && key != 'categoryId')) key: value,
            },
        ],
      'prefs': await BackupService.currentPrefs(),
      'backfill': prefs.getInt(_backfillKey),
      'undo': undo == null
          ? null
          : jsonEncode(undo).replaceAll(tempDir.path, ''),
    };
  }

  /// Another phone's backup: two workouts with stale record flags, a set
  /// whose exercise is gone, and its own training block.
  Map<String, dynamic> otherBackup(Map<String, dynamic> exported) {
    final backup = jsonDecode(jsonEncode(exported)) as Map<String, dynamic>;
    final tables = backup['tables'] as Map<String, dynamic>;
    (tables['workout_sessions'] as List).removeLast();
    final sets = tables['exercise_sets'] as List
      ..removeWhere((row) => row['workoutSessionId'] == 3);
    for (final row in sets) {
      row['isPersonalRecord'] = 1;
    }
    sets.last['exerciseId'] = 9999;
    (tables['coach_feedback'] as List).clear();
    backup['prefs'] = {CoachReviewStore.blockKey: '{"start":"backup"}'};
    return backup;
  }

  /// Rows that point at nothing, of every kind, and a few that only look odd.
  Future<void> damage() async {
    final db = await helper.database;
    for (final (workout, exercise) in [(1, 9999), (9999, _source)]) {
      await db.insert('workout_exercise_groups', {
        'workoutSessionId': workout,
        'exerciseId': exercise,
        'groupId': _source,
        'groupOrder': 1,
      });
      await db.insert('coach_feedback', {
        'workoutSessionId': workout,
        'exerciseId': exercise,
        'date': DateTime(2026, 12, 5).toIso8601String(),
        'action': 'hold',
        'weightKg': 50.0,
        'repsMin': 6,
        'repsMax': 8,
        'rating': 1,
      });
    }
    await db.insert('habit_logs', {
      'day': '2026-12-01',
      'habitId': 9999,
      'value': 1,
    });
    await db.insert('workout_templates', {
      'name': 'Broken',
      'exerciseIds': '$_source,9999,$_target',
      'exerciseGroupIds': ',9999,',
      'setCounts': '3,4,5',
      'createdDate': '2026-12-01T00:00:00.000',
    });
    await db.insert('exercise_sets', {
      'workoutSessionId': 2,
      'exerciseId': 7777,
      'setNumber': 1,
      'weight': 40.0,
      'reps': 8,
      'timestamp': '2026-12-02T18:30:00.000',
    });
  }

  final prepare = {'repair': damage};

  final operations = <String, Future<void> Function()>{
    'restore': () async => BackupService.restoreUndoable(
      otherBackup(await BackupService.exportAll()),
    ),
    // The file itself is set aside for the relaunch, byte order mark and all.
    'restore of a file': () async {
      final backup = otherBackup(await BackupService.exportAll());
      final text = const JsonEncoder.withIndent('  ').convert(backup);
      await BackupService.restoreUndoable(
        backup,
        file: Uint8List.fromList([0xef, 0xbb, 0xbf, ...utf8.encode(text)]),
      );
    },
    'clear': BackupService.clearUndoable,
    'merge': () => BackupService.mergeUndoable(_source, _target),
    'coach reset': BackupService.resetCoachUndoable,
    'coach reset of one exercise': () =>
        BackupService.resetCoachUndoable(exerciseId: _source),
    'repair': BackupService.repairUndoable,
    'undo of a repair': () async {
      BackupService.changeFaultForTesting = null;
      await damage();
      await BackupService.repairUndoable();
      clock = clock.add(const Duration(hours: 1));
    },
    'undo of a restore': () async {
      BackupService.changeFaultForTesting = null;
      await BackupService.restoreUndoable(
        otherBackup(await BackupService.exportAll()),
      );
      clock = clock.add(const Duration(hours: 1));
    },
    'undo of a merge after a reset': () async {
      BackupService.changeFaultForTesting = null;
      await BackupService.resetCoachUndoable();
      clock = clock.add(const Duration(minutes: 1));
      await BackupService.mergeUndoable(_source, _target);
      clock = clock.add(const Duration(hours: 1));
    },
  };

  /// Runs [name] with [fault] in place, on a phone prepared for it.
  Future<Map<String, Object?>> run(
    String name,
    Future<void> Function(ChangeStage)? fault, {
    Matcher? throws,
  }) async {
    final isUndo = name.startsWith('undo');
    await prepare[name]?.call();
    if (isUndo) await operations[name]!();
    final before = await state();
    BackupService.changeFaultForTesting = fault;
    final body = isUndo
        ? () async => BackupService.undo((await DbSnapshots.pendingUndo())!)
        : operations[name]!;
    if (throws == null) {
      await body();
    } else {
      await expectLater(body(), throws);
    }
    BackupService.changeFaultForTesting = null;
    return before;
  }

  Future<void> expectClosed() async {
    expect(await DataJournal.read(), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(DataJournal.prefsKey), isFalse);
    expect(
      (await DbSnapshots.directory()).listSync().where(
        (f) => f.path.endsWith('.json'),
      ),
      isEmpty,
      reason: 'the stashed backup is gone',
    );
  }

  for (final name in operations.keys) {
    for (final stage in ChangeStage.values) {
      test(
        '$name: killed at ${stage.name}, finished by the relaunch',
        () async {
          // A clear that runs twice seeds the default exercises twice.
          final ids = name != 'clear' || stage != ChangeStage.changed;
          final before = await run(name, null);
          final completed = await state(ids: ids);
          expect(completed, isNot(before));
          await cleanUp();
          await startOver();

          final untouched = await run(name, (reached) async {
            if (reached == stage) throw const SimulatedKill();
          }, throws: throwsA(isA<SimulatedKill>()));
          await relaunch();
          // Before the journal exists, nothing has begun.
          expect(
            await state(ids: ids),
            stage == ChangeStage.prepared ? untouched : completed,
          );
          await expectClosed();
        },
      );

      test('$name: fails at ${stage.name}, everything is as it was', () async {
        final before = await run(name, (reached) async {
          if (reached == stage) {
            throw const FileSystemException('No space left on device');
          }
        }, throws: throwsA(isA<FileSystemException>()));
        // The mark only matters while its workout is being backfilled.
        final after = await state()
          ..remove('backfill');
        expect(after, before..remove('backfill'));
        await expectClosed();
      });
    }
  }

  test('killed again while finishing: the launch after that does it', () async {
    await run('restore', null);
    final completed = await state();
    await cleanUp();
    await startOver();

    Future<void> kill(ChangeStage reached) async {
      if (reached == ChangeStage.changed) throw const SimulatedKill();
    }

    await run('restore', kill, throws: throwsA(isA<SimulatedKill>()));
    BackupService.changeFaultForTesting = kill;
    await expectLater(relaunch(), throwsA(isA<SimulatedKill>()));
    BackupService.changeFaultForTesting = null;
    await relaunch();
    expect(await state(), completed);
    await expectClosed();
  });

  test('a change no launch can finish is taken back', () async {
    final before = await run('restore', (reached) async {
      if (reached == ChangeStage.changeNoted) throw const SimulatedKill();
    }, throws: throwsA(isA<SimulatedKill>()));
    BackupService.changeFaultForTesting = (reached) async {
      if (reached == ChangeStage.databaseFinished) throw StateError('no');
    };
    await relaunch();
    expect(await state(), before);
    await expectClosed();
  });

  test('a launch that dies every time ends up with the old data', () async {
    Future<void> kill(ChangeStage reached) async {
      if (reached == ChangeStage.databaseFinished) throw const SimulatedKill();
    }

    final before = await run(
      'clear',
      kill,
      throws: throwsA(isA<SimulatedKill>()),
    );
    BackupService.changeFaultForTesting = kill;
    for (var i = 0; i < 2; i++) {
      await expectLater(relaunch(), throwsA(isA<SimulatedKill>()));
    }
    await relaunch();
    expect(await state(), before);
    await expectClosed();
  });

  test('an unreadable journal does not stop the app', () async {
    final before = await state();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(DataJournal.prefsKey, '{"operation":"other"}');
    await relaunch();
    expect(await state(), before);
    await expectClosed();
  });

  test('taking a change back fails too: Undo is still on offer', () async {
    DatabaseHelper.replaceFaultForTesting = () async =>
        throw const FileSystemException('No space left on device');
    final before = await run('clear', (reached) async {
      if (reached == ChangeStage.changed) throw StateError('no');
    }, throws: throwsStateError);
    DatabaseHelper.replaceFaultForTesting = null;
    await expectClosed();
    expect(await helper.query('workout_sessions'), isEmpty);
    await BackupService.undo((await DbSnapshots.pendingUndo())!);
    final after = await state()
      ..remove('backfill');
    expect(after, before..remove('backfill'));
  });

  group('Undo', () {
    test('after a merge, both exercises and their records are back', () async {
      final before = await state();
      final counts = await BackupService.mergeUndoable(_source, _target);
      expect(counts.sets, 2);
      final change = (await DbSnapshots.pendingUndo())!;
      expect(change.reason, DbSnapshots.mergeReason);
      expect(await BackupService.workoutsLoggedSince(change), 0);
      await addWorkout(4, [(_target, 72.5)]);
      expect(await BackupService.workoutsLoggedSince(change), 1);

      await BackupService.undo(change);
      expect(await state(), before, reason: 'the backfill mark too');
    });

    test('of a merge leaves coach settings changed since', () async {
      await BackupService.mergeUndoable(_source, _target);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(CoachReviewStore.blockKey, '{"start":"new"}');
      await BackupService.undo((await DbSnapshots.pendingUndo())!);
      expect(prefs.getString(CoachReviewStore.blockKey), '{"start":"new"}');
    });

    test('goes back one change at a time, three deep', () async {
      final states = [await state()];
      final changes = [
        BackupService.resetCoachUndoable,
        () => addWorkout(10, [(_source, 80), (_target, 80)]),
        BackupService.resetCoachUndoable,
        () => addWorkout(11, [(_source, 80), (_target, 80)]),
        () => BackupService.resetCoachUndoable(exerciseId: _source),
        () => BackupService.mergeUndoable(_source, _target),
      ];
      for (final change in changes) {
        clock = clock.add(const Duration(minutes: 1));
        await change();
        states.add(await state());
      }
      for (final (reason, back) in [
        (DbSnapshots.mergeReason, 5),
        (DbSnapshots.coachResetReason, 4),
        (DbSnapshots.coachResetReason, 2),
      ]) {
        clock = clock.add(const Duration(minutes: 1));
        final change = (await DbSnapshots.pendingUndo())!;
        expect(change.reason, reason);
        await BackupService.undo(change);
        for (final table in DatabaseHelper.dataTables) {
          expect((await state())[table], states[back][table], reason: table);
        }
      }
      expect(await DbSnapshots.pendingUndo(), isNull);
    });

    test('reads a record from before 1.18.0', () async {
      final file = await helper.snapshot(DbSnapshots.clearReason);
      SharedPreferences.setMockInitialValues({
        'db_snapshot_undo': jsonEncode({
          'file': file.path,
          'at': clock.toIso8601String(),
          'reason': 'clear',
          'prefs': <String, Object>{},
          'lastWorkoutId': 3,
        }),
      });
      final change = (await DbSnapshots.pendingUndo())!;
      expect(change.lastWorkoutId, 3);
      await BackupService.undo(change);
      expect(await DbSnapshots.pendingUndo(), isNull);
    });
  });

  group('free space', () {
    Future<int> databaseSize() async {
      var size = 0;
      for (final file in await DatabaseHelper.databaseFiles(dbPath)) {
        size += await file.length();
      }
      return size;
    }

    test('under twice the database, no change starts', () async {
      final needed = 2 * await databaseSize();
      final before = await state();
      DeviceStorage.freeBytesForTesting = (path) async {
        expect(path, tempDir.path);
        return needed - 1;
      };
      for (final name in ['clear', 'merge', 'coach reset']) {
        await expectLater(operations[name]!(), throwsA(isA<StorageFull>()));
      }
      expect(await state(), before);
      expect(await DbSnapshots.all(), isEmpty);

      DeviceStorage.freeBytesForTesting = (_) async => needed;
      await BackupService.clearUndoable();
    });

    test('a restore and its trial need room for the backup too', () async {
      final backup = otherBackup(await BackupService.exportAll());
      final size = utf8.encode(jsonEncode(backup)).length;
      final needed = 2 * await databaseSize() + size;
      DeviceStorage.freeBytesForTesting = (_) async => needed - 1;
      final full = throwsA(
        isA<StorageFull>()
            .having((e) => e.needed, 'needed', needed)
            .having((e) => e.free, 'free', needed - 1),
      );
      await expectLater(BackupService.trialRestore(backup), full);
      await expectLater(BackupService.restoreUndoable(backup), full);

      DeviceStorage.freeBytesForTesting = (_) async => needed;
      await BackupService.trialRestore(backup);
      await BackupService.restoreUndoable(backup);
    });

    test('unknown free space stops nothing', () async {
      DeviceStorage.freeBytesForTesting = (_) async => null;
      await BackupService.clearUndoable();
    });
  });
}
