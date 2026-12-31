// Plan 13 D2: a database damaged on purpose, with every kind of finding.
// Afterwards only what the lifter has to look at is left, everything else is
// the same row by row, and Undo puts even the leftovers back.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_consistency.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/db_snapshots.dart';
import 'package:gym_app/services/leftover_repair.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

typedef _Rows = Map<String, Map<int, Map<String, Object?>>>;

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late Database db;
  const at = '2026-12-01T18:00:00.000';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('leftovers');
    DbSnapshots.directoryOverride = () async =>
        Directory(p.join(dir.path, 'snapshots'));
    db = await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db'));
    DatabaseHelper.setDatabaseForTesting(db);
    // A real history around the damage: nothing of it may move.
    await DatabaseHelper().importAllTables(
      jsonDecode(File('test/fixtures/synthetic_varied.json').readAsStringSync())
          as Map<String, dynamic>,
    );
  });

  tearDown(() async {
    await (await DatabaseHelper().database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    DbSnapshots.directoryOverride = null;
    dir.deleteSync(recursive: true);
  });

  Future<_Rows> rows() async => {
    for (final table in DatabaseHelper.dataTables)
      table: {
        for (final row in await (await DatabaseHelper().database).query(table))
          row['id']! as int: row,
      },
  };

  Future<int> workout({int completed = 1}) =>
      db.insert('workout_sessions', {'date': at, 'isCompleted': completed});

  Future<int> set(int workout, int exercise, int number, {String when = at}) =>
      db.insert('exercise_sets', {
        'workoutSessionId': workout,
        'exerciseId': exercise,
        'setNumber': number,
        'weight': 60.0,
        'reps': 8,
        'timestamp': when,
      });

  Future<int> group(int workout, int exercise, int groupId) =>
      db.insert('workout_exercise_groups', {
        'workoutSessionId': workout,
        'exerciseId': exercise,
        'groupId': groupId,
        'groupOrder': 0,
      });

  Future<int> rating(int workout, int exercise) => db.insert('coach_feedback', {
    'workoutSessionId': workout,
    'exerciseId': exercise,
    'date': at,
    'action': 'hold',
    'weightKg': 60.0,
    'repsMin': 6,
    'repsMax': 8,
    'rating': 1,
  });

  Future<int> template(String ids, {String? groups, String? counts}) =>
      db.insert('workout_templates', {
        'name': 'T$ids',
        'exerciseIds': ids,
        'exerciseGroupIds': groups,
        'setCounts': counts,
        'createdDate': at,
      });

  test('every kind of leftover goes, and nothing else', () async {
    final w = await workout();
    await set(w, 1, 1);
    // To look at by hand.
    await set(w, 1, 1);
    await set(w, 2, 1, when: '2099-01-01T10:00:00.000');
    await set(8888, 1, 1);
    await workout(completed: 0);
    await workout(completed: 0);
    // A superset of three keeps two; one of two is none any more.
    await group(w, 1, 1);
    await group(w, 2, 1);
    final other = await workout();
    await set(other, 1, 1);
    final sound = await rows();

    final gone = <(String, int)>{
      ('workout_exercise_groups', await group(w, 9999, 1)),
      ('workout_exercise_groups', await group(other, 3, 3)),
      ('workout_exercise_groups', await group(other, 9998, 3)),
      ('workout_exercise_groups', await group(8888, 1, 1)),
      ('coach_feedback', await rating(8888, 1)),
      ('coach_feedback', await rating(w, 9999)),
      ('coach_feedback', await rating(8887, 9999)),
      (
        'readiness',
        await db.insert('readiness', {
          'workoutSessionId': 8888,
          'date': at,
          'sleep': 2,
          'soreness': 2,
          'energy': 2,
          'score': 0,
        }),
      ),
      (
        'habit_logs',
        await db.insert('habit_logs', {
          'day': '2026-12-01',
          'habitId': 9999,
          'value': 1,
        }),
      ),
      (
        'meal_template_items',
        await db.insert('meal_template_items', {
          'templateId': 9999,
          'name': 'Oats',
          'kcal': 1,
          'protein': 1,
          'carbs': 1,
          'fat': 1,
        }),
      ),
    };
    final broken = await template(
      '1, 9999,2,x,3',
      groups: ',5,5,,5',
      counts: '3,4,5,6',
    );
    final onlyGone = await template('9999');
    // These look for an exercise the orphaned set gets back.
    final lost = await set(w, 7777, 1);
    final kept = await rating(w, 7777);
    final fine = await template('1,7777');
    final damaged = await rows();

    final preview = await LeftoverRepair.preview(db);
    expect(await rows(), damaged, reason: 'a preview changes nothing');

    final counts = await BackupService.repairUndoable();
    for (final each in [preview, counts]) {
      expect(
        (each.groups, each.ratings, each.checkIns, each.habitLogs),
        (4, 3, 1, 1),
      );
      expect((each.mealItems, each.templates, each.sets), (1, 2, 1));
    }

    final report = await DatabaseConsistency.check(db);
    expect(
      {
        for (final finding in report.findings)
          if (!finding.check.informational) finding.check,
      },
      {
        ConsistencyCheck.setWithoutWorkout,
        ConsistencyCheck.multipleActiveWorkouts,
        ConsistencyCheck.futureSet,
        ConsistencyCheck.duplicateSetNumber,
      },
    );

    final after = await rows();
    for (final MapEntry(key: table, value: before) in damaged.entries) {
      for (final MapEntry(key: id, value: row) in before.entries) {
        if (gone.contains((table, id))) {
          expect(after[table]!.containsKey(id), isFalse, reason: '$table $id');
          expect(sound[table]!.containsKey(id), isFalse);
        } else if (table == 'workout_templates' &&
            (id == broken || id == onlyGone)) {
          expect(
            {...after[table]![id]!, ..._columnsOf(row)},
            row,
            reason: 'its name and the rest stay',
          );
        } else {
          expect(after[table]![id], row, reason: '$table $id');
        }
      }
      final added = after[table]!.keys.toSet().difference(before.keys.toSet());
      expect(added, table == 'exercises' ? {7777} : isEmpty);
    }
    final templates = after['workout_templates']!;
    expect(_columnsOf(templates[broken]!), {
      'exerciseIds': '1,2,3',
      'exerciseGroupIds': ',5,5',
      'setCounts': '3,5,',
    });
    expect(templates[onlyGone]!['exerciseIds'], '');
    expect(templates[fine]!['exerciseIds'], '1,7777');
    expect(after['exercise_sets']!.containsKey(lost), isTrue);
    expect(after['coach_feedback']!.containsKey(kept), isTrue);
    expect(after['exercises']![7777]!['archivedAt'], isNotNull);

    // Once more finds nothing to do.
    expect((await LeftoverRepair.preview(db)).isEmpty, isTrue);

    final change = (await DbSnapshots.pendingUndo())!;
    expect(change.reason, DbSnapshots.repairReason);
    await BackupService.undo(change);
    expect(await rows(), damaged);
  });

  test('a sound history: nothing to clean, nothing changed', () async {
    final before = await rows();
    expect((await LeftoverRepair.preview(db)).isEmpty, isTrue);
    expect((await LeftoverRepair.run(db)).isEmpty, isTrue);
    expect(await rows(), before);
  });

  test('where to look: the days of the workouts, each once', () async {
    final w = await workout();
    await set(w, 1, 1);
    await set(w, 1, 1);
    await set(w, 2, 1);
    await set(w, 2, 1);
    final report = await DatabaseConsistency.check(db);
    final finding = report[ConsistencyCheck.duplicateSetNumber]!;
    expect(finding.count, 2);
    expect(await DatabaseConsistency.workoutDaysOf(db, finding), [
      DateTime(2026, 12, 1),
    ]);
  });
}

Map<String, Object?> _columnsOf(Map<String, Object?> row) => {
  for (final column in ['exerciseIds', 'exerciseGroupIds', 'setCounts'])
    column: row[column],
};
