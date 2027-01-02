import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../coach/coach_models.dart';
import '../coach/readiness.dart';
import '../coach/today_plan.dart';
import '../metrics/key_lifts.dart';
import '../metrics/metrics.dart';
import '../models/exercise.dart' show Exercise;
import '../models/workout_session.dart';
import '../models/exercise_set.dart';
import '../models/workout_exercise_group.dart';
import '../models/workout_template.dart';
import '../utils/app_date.dart';
import '../utils/personal_records.dart';
import 'database_helper.dart';

/// What History is filtered by (plan 3, H4). Every field narrows.
class HistoryQuery {
  const HistoryQuery({
    this.text = '',
    this.extraTerms = const [],
    this.exerciseId,
    this.categoryId,
    this.from,
    this.recordsOnly = false,
  });

  final String text;

  /// More spellings of [text] to match: the stored English names of default
  /// categories and muscle groups whose translation matches it ("Petto" →
  /// "Chest").
  final List<String> extraTerms;
  final int? exerciseId;
  final int? categoryId;

  /// Workouts on or after this moment.
  final DateTime? from;
  final bool recordsOnly;

  bool get isEmpty =>
      text.trim().isEmpty &&
      exerciseId == null &&
      categoryId == null &&
      from == null &&
      !recordsOnly;
}

/// What a completed workout adds to the totals ([WorkoutRepository.getWorkoutWork]).
typedef WorkoutWork = ({DateTime date, int sets, double volumeKg});

/// A workout's rows in every table that holds them, as stored.
class WorkoutRows {
  const WorkoutRows(this.tables);

  final Map<String, List<Map<String, Object?>>> tables;

  List<Map<String, Object?>> get sets => tables['exercise_sets'] ?? const [];

  Set<int> get exerciseIds => {
        for (final set in sets) (set['exerciseId'] as num).toInt(),
      };

  /// Sets flagged as a record when the rows were taken.
  int get records => sets.where((s) => s['isPersonalRecord'] == 1).length;
}

/// The rows removed or modified when a set is deleted from a past workout,
/// so Undo can restore the exact same ids, set numbers, rating and superset
/// group rows (plan 13, A3).
class DeletedPastSet {
  const DeletedPastSet({
    required this.workoutDate,
    required this.setRow,
    required this.priorSetNumbers,
    required this.deletedFeedback,
    required this.priorGroupRows,
    this.promotedSetId,
  });

  /// When the workout was, as stored: it can be moved before Undo.
  final String workoutDate;

  /// The deleted `exercise_sets` row, including its original `id`.
  final Map<String, Object?> setRow;

  /// Remaining set id -> its `setNumber` before renumbering.
  final Map<int, int> priorSetNumbers;

  /// Removed `coach_feedback` rows for `(workoutSessionId, exerciseId)`.
  final List<Map<String, Object?>> deletedFeedback;

  /// Every `workout_exercise_groups` row of the affected group before removal.
  final List<Map<String, Object?>> priorGroupRows;

  /// The set that completed the deleted one, and became a set of its own.
  final int? promotedSetId;

  int get setId => (setRow['id'] as num).toInt();
  int get workoutSessionId => (setRow['workoutSessionId'] as num).toInt();
  int get exerciseId => (setRow['exerciseId'] as num).toInt();
}

/// One exercise in one finished workout: when, and its working sets.
typedef PastSession = ({DateTime date, List<ExerciseSet> sets});

class WorkoutRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  // Workout Sessions
  Future<List<WorkoutSession>> getAllWorkouts({int? limit}) async {
    final maps = await _dbHelper.query(
      'workout_sessions',
      orderBy: 'date DESC',
      limit: limit,
    );
    return maps.map((map) => WorkoutSession.fromMap(map)).toList();
  }

  /// Completed workouts matching [query], newest first, [limit] at a time
  /// (plan 3, H4). In SQL, so History doesn't load everything.
  Future<List<WorkoutSession>> searchWorkouts(
    HistoryQuery query, {
    int limit = 50,
    int offset = 0,
  }) async {
    final (where, args) = await _historyWhere(query);
    final maps = await _dbHelper.rawQuery(
      'SELECT ws.* FROM workout_sessions ws WHERE $where '
      'ORDER BY ws.date DESC, ws.id DESC LIMIT ? OFFSET ?',
      [...args, limit, offset],
    );
    return maps.map(WorkoutSession.fromMap).toList();
  }

  /// How many workouts match [query] in each month (`2026-12` → 9).
  Future<Map<String, int>> countWorkoutsByMonth(HistoryQuery query) async {
    final (where, args) = await _historyWhere(query);
    final rows = await _dbHelper.rawQuery(
      'SELECT substr(ws.date, 1, 7) AS month, COUNT(*) AS n '
      'FROM workout_sessions ws WHERE $where GROUP BY month',
      args,
    );
    return {
      for (final row in rows) row['month'] as String: (row['n'] as num).toInt(),
    };
  }

  /// The WHERE clause for [query] over `workout_sessions ws`.
  ///
  /// The text matches the stored name, the notes, and through the sets the
  /// names, categories and muscle groups of the exercises; that also covers
  /// the derived names (lib/utils/workout_naming.dart), which come from
  /// those. A template whose name matches finds the workouts started from
  /// it, and unnamed ones that cover it by the N3 rule.
  Future<(String, List<Object?>)> _historyWhere(HistoryQuery query) async {
    final clauses = <String>['ws.isCompleted = 1'];
    final args = <Object?>[];
    const inSets = 'EXISTS (SELECT 1 FROM exercise_sets es '
        'WHERE es.workoutSessionId = ws.id AND ';
    if (query.from case final from?) {
      clauses.add('ws.date >= ?');
      args.add(from.toIso8601String());
    }
    if (query.exerciseId case final id?) {
      // Not EXISTS: SQLite then takes the exercise index and reads every set
      // of the exercise again for each workout (P2-M10).
      clauses.add('ws.id IN (SELECT es.workoutSessionId FROM exercise_sets es '
          'WHERE es.exerciseId = ?)');
      args.add(id);
    }
    if (query.categoryId case final id?) {
      clauses.add('${inSets}es.exerciseId IN '
          '(SELECT id FROM exercises WHERE categoryId = ?))');
      args.add(id);
    }
    if (query.recordsOnly) {
      clauses.add('${inSets}es.isPersonalRecord = 1)');
    }
    final terms = {
      query.text.trim(),
      ...query.extraTerms,
    }.where((t) => t.isNotEmpty).map(_likePattern).toList();
    if (terms.isNotEmpty) {
      final any = <String>[];
      for (final term in terms) {
        any.add("ws.name LIKE ? ESCAPE '\\'");
        any.add("ws.notes LIKE ? ESCAPE '\\'");
        args.addAll([term, term]);
      }
      // The exercises first, once: joined in, their names were compared again
      // for every set of every workout.
      final exercises = await _dbHelper.rawQuery(
        'SELECT e.id FROM exercises e '
        'LEFT JOIN exercise_categories c ON c.id = e.categoryId '
        'WHERE ${[
          for (final _ in terms)
            "e.name LIKE ? ESCAPE '\\' OR c.name LIKE ? ESCAPE '\\' "
                "OR e.muscleGroups LIKE ? ESCAPE '\\'",
        ].join(' OR ')}',
        [for (final term in terms) ...[term, term, term]],
      );
      if (exercises.isNotEmpty) {
        any.add('ws.id IN (SELECT es.workoutSessionId FROM exercise_sets es '
            'WHERE es.exerciseId IN '
            '(${exercises.map((row) => row['id'] as int).join(',')}))');
      }
      final text = query.text.trim();
      if (text.isNotEmpty) {
        final templates = await _dbHelper.rawQuery(
          "SELECT * FROM workout_templates WHERE name LIKE ? ESCAPE '\\'",
          [_likePattern(text)],
        );
        for (final t in templates.map(WorkoutTemplate.fromMap)) {
          any.add('ws.templateId = ?');
          args.add(t.id);
          final ids = t.exerciseIds.toSet().toList();
          if (ids.length < TodayPlanner.minSharedExercises) continue;
          final needed = [TodayPlanner.minSharedExercises, (ids.length + 1) ~/ 2]
              .reduce((a, b) => a > b ? a : b);
          any.add("((ws.name IS NULL OR trim(ws.name) = '') AND "
              '(SELECT COUNT(DISTINCT es.exerciseId) FROM exercise_sets es '
              'WHERE es.workoutSessionId = ws.id AND es.isWarmup = 0 AND '
              'es.exerciseId IN (${List.filled(ids.length, '?').join(',')})) >= ?)');
          args.addAll([...ids, needed]);
        }
      }
      clauses.add('(${any.join(' OR ')})');
    }
    return (clauses.join(' AND '), args);
  }

  /// `%text%` for LIKE, with `%`, `_` and the escape itself escaped.
  static String _likePattern(String text) =>
      '%${text.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_')}%';

  Future<List<WorkoutSession>> getWorkoutsByDateRange(DateTime start, DateTime end) async {
    final maps = await _dbHelper.query(
      'workout_sessions',
      where: 'date >= ? AND date <= ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'date DESC',
    );
    return maps.map((map) => WorkoutSession.fromMap(map)).toList();
  }

  Future<WorkoutSession?> getWorkoutById(int id) async {
    final maps = await _dbHelper.query(
      'workout_sessions',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isEmpty) return null;
    return WorkoutSession.fromMap(maps.first);
  }

  Future<WorkoutSession?> getActiveWorkout() async {
    final maps = await _dbHelper.query(
      'workout_sessions',
      where: 'isCompleted = ?',
      whereArgs: [0],
      orderBy: 'date DESC',
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return WorkoutSession.fromMap(maps.first);
  }

  Future<int> insertWorkout(WorkoutSession workout) async {
    return await _dbHelper.insert('workout_sessions', workout.toMap());
  }

  Future<int> updateWorkout(WorkoutSession workout) async {
    return await _dbHelper.update(
      'workout_sessions',
      workout.toMap(),
      where: 'id = ?',
      whereArgs: [workout.id],
    );
  }

  /// The tables that hold a workout's rows, keyed by the column naming it.
  static const _workoutTables = {
    'workout_sessions': 'id',
    'exercise_sets': 'workoutSessionId',
    'workout_exercise_groups': 'workoutSessionId',
    'coach_feedback': 'workoutSessionId',
    'readiness': 'workoutSessionId',
  };

  /// Every row of workout [id], as stored, for Undo after a delete.
  Future<WorkoutRows> captureWorkout(int id, {DatabaseExecutor? on}) async {
    final db = on ?? await _dbHelper.database;
    return WorkoutRows({
      for (final MapEntry(key: table, value: column) in _workoutTables.entries)
        table: [
          for (final row in await db.query(
            table,
            where: '$column = ?',
            whereArgs: [id],
          ))
            Map<String, Object?>.of(row),
        ],
    });
  }

  /// Deletes workout [id] like [deleteWorkout], returning its rows so
  /// [restoreWorkoutRows] can put it back (plan 3, H1).
  Future<WorkoutRows> deleteWorkoutKeepingRows(int id) =>
      _dbHelper.transaction((txn) async {
        final rows = await captureWorkout(id, on: txn);
        await _deleteWorkout(txn, id);
        return rows;
      });

  /// Puts back a workout deleted by [deleteWorkoutKeepingRows], with its
  /// original ids, and recomputes the records its sets take part in, all in
  /// one transaction.
  Future<void> restoreWorkoutRows(WorkoutRows rows) async {
    await _dbHelper.transaction<void>((txn) async {
      for (final table in _workoutTables.keys) {
        for (final row in rows.tables[table] ?? const []) {
          await txn.insert(table, row);
        }
      }
      for (final exerciseId in rows.exerciseIds) {
        await recalculatePersonalRecords(exerciseId, on: txn);
      }
    });
  }

  /// Deletes set [setId] from a past workout in one transaction: removes the
  /// set, renumbers remaining sets of that exercise in that workout, deletes
  /// its coach rating and updates/dissolves its superset group when no working
  /// set of that lift remains, and recomputes personal records (plan 13, A3).
  ///
  /// Returns a [DeletedPastSet] snapshot so [restoreDeletedPastSet] can put
  /// every row back with its exact original ids and numbers.
  Future<DeletedPastSet> deleteSetFromHistory(int setId) =>
      _dbHelper.transaction((txn) async {
        final rows = await txn.query(
          'exercise_sets',
          where: 'id = ?',
          whereArgs: [setId],
        );
        if (rows.isEmpty) throw StateError('Set $setId not found');
        final setRow = Map<String, Object?>.of(rows.single);
        final workoutId = (setRow['workoutSessionId'] as num).toInt();
        final exerciseId = (setRow['exerciseId'] as num).toInt();

        await txn.delete(
          'exercise_sets',
          where: 'id = ?',
          whereArgs: [setId],
        );
        final promotedSetId = await _promotePartOf(txn, setRow);

        final remaining = await txn.query(
          'exercise_sets',
          where: 'workoutSessionId = ? AND exerciseId = ?',
          whereArgs: [workoutId, exerciseId],
          orderBy: 'setNumber ASC, timestamp ASC, id ASC',
        );
        final priorSetNumbers = <int, int>{};
        for (var i = 0; i < remaining.length; i++) {
          final id = (remaining[i]['id'] as num).toInt();
          final oldNumber = (remaining[i]['setNumber'] as num).toInt();
          final newNumber = i + 1;
          if (oldNumber != newNumber) {
            priorSetNumbers[id] = oldNumber;
            await txn.update(
              'exercise_sets',
              {'setNumber': newNumber},
              where: 'id = ?',
              whereArgs: [id],
            );
          }
        }

        final hasWorkingSet = remaining.any(
          (row) => (row['isWarmup'] as num?)?.toInt() == 0,
        );
        final deletedFeedback = <Map<String, Object?>>[];
        final priorGroupRows = <Map<String, Object?>>[];
        if (!hasWorkingSet) {
          final feedbackRows = await txn.query(
            'coach_feedback',
            where: 'workoutSessionId = ? AND exerciseId = ?',
            whereArgs: [workoutId, exerciseId],
          );
          for (final row in feedbackRows) {
            deletedFeedback.add(Map<String, Object?>.of(row));
          }
          if (feedbackRows.isNotEmpty) {
            await txn.delete(
              'coach_feedback',
              where: 'workoutSessionId = ? AND exerciseId = ?',
              whereArgs: [workoutId, exerciseId],
            );
          }

          final ownGroup = await txn.query(
            'workout_exercise_groups',
            where: 'workoutSessionId = ? AND exerciseId = ?',
            whereArgs: [workoutId, exerciseId],
          );
          if (ownGroup.isNotEmpty) {
            final groupId = (ownGroup.single['groupId'] as num).toInt();
            final groupMembers = await txn.query(
              'workout_exercise_groups',
              where: 'workoutSessionId = ? AND groupId = ?',
              whereArgs: [workoutId, groupId],
              orderBy: 'groupOrder ASC, id ASC',
            );
            for (final row in groupMembers) {
              priorGroupRows.add(Map<String, Object?>.of(row));
            }
            final survivors = [
              for (final row in groupMembers)
                if ((row['exerciseId'] as num).toInt() != exerciseId) row,
            ];
            if (survivors.length < 2) {
              await txn.delete(
                'workout_exercise_groups',
                where: 'workoutSessionId = ? AND groupId = ?',
                whereArgs: [workoutId, groupId],
              );
            } else {
              await txn.delete(
                'workout_exercise_groups',
                where: 'id = ?',
                whereArgs: [ownGroup.single['id']],
              );
              final newAnchor = exerciseId == groupId
                  ? (survivors.first['exerciseId'] as num).toInt()
                  : groupId;
              for (var i = 0; i < survivors.length; i++) {
                final row = survivors[i];
                final oldAnchor = (row['groupId'] as num).toInt();
                final oldOrder = (row['groupOrder'] as num).toInt();
                if (oldAnchor != newAnchor || oldOrder != i) {
                  await txn.update(
                    'workout_exercise_groups',
                    {'groupId': newAnchor, 'groupOrder': i},
                    where: 'id = ?',
                    whereArgs: [row['id']],
                  );
                }
              }
            }
          }
        }

        await recalculatePersonalRecords(exerciseId, on: txn);
        final workout = await txn.query(
          'workout_sessions',
          columns: ['date'],
          where: 'id = ?',
          whereArgs: [workoutId],
        );
        return DeletedPastSet(
          workoutDate: workout.single['date'] as String,
          setRow: setRow,
          priorSetNumbers: priorSetNumbers,
          deletedFeedback: deletedFeedback,
          priorGroupRows: priorGroupRows,
          promotedSetId: promotedSetId,
        );
      });

  /// Restores a set deleted by [deleteSetFromHistory] in one transaction:
  /// original set id and set numbers, any deleted coach rating and modified
  /// superset group rows, and recalculated personal records. In a workout
  /// moved meanwhile they shift with it, as [moveWorkout] does.
  Future<void> restoreDeletedPastSet(DeletedPastSet deleted) async {
    await _dbHelper.transaction<void>((txn) async {
      final workout = await txn.query(
        'workout_sessions',
        columns: ['date'],
        where: 'id = ?',
        whereArgs: [deleted.workoutSessionId],
      );
      if (workout.isEmpty) {
        throw StateError('Workout ${deleted.workoutSessionId} not found');
      }
      final offset = DateTime.parse(workout.single['date'] as String)
          .difference(DateTime.parse(deleted.workoutDate));
      Map<String, Object?> shifted(Map<String, Object?> row, String column) =>
          offset == Duration.zero
              ? row
              : {
                  ...row,
                  column: DateTime.parse(row[column] as String)
                      .add(offset)
                      .toIso8601String(),
                };
      for (final entry in deleted.priorSetNumbers.entries) {
        await txn.update(
          'exercise_sets',
          {'setNumber': entry.value},
          where: 'id = ?',
          whereArgs: [entry.key],
        );
      }
      await txn.insert('exercise_sets', shifted(deleted.setRow, 'timestamp'));
      if (deleted.promotedSetId case final id?) {
        await txn.update('exercise_sets', {'continuesSet': 1},
            where: 'id = ?', whereArgs: [id]);
      }
      for (final row in deleted.deletedFeedback) {
        await txn.insert('coach_feedback', shifted(row, 'date'));
      }
      if (deleted.priorGroupRows.isNotEmpty) {
        for (final row in deleted.priorGroupRows) {
          await txn.delete(
            'workout_exercise_groups',
            where: 'workoutSessionId = ? AND exerciseId = ?',
            whereArgs: [deleted.workoutSessionId, row['exerciseId']],
          );
        }
        for (final row in deleted.priorGroupRows) {
          await txn.insert('workout_exercise_groups', row);
        }
      }
      await recalculatePersonalRecords(deleted.exerciseId, on: txn);
    });
  }

  /// Moves workout [id] to [date]. Its sets, check-in and coach ratings
  /// shift by the same offset, so their order and spacing hold; records
  /// are recomputed, since what came "earlier" changed (plan 3, H1).
  Future<void> moveWorkout(int id, DateTime date) async {
    await _dbHelper.transaction<void>((txn) async {
      final rows = await captureWorkout(id, on: txn);
      final sessions = rows.tables['workout_sessions']!;
      if (sessions.isEmpty) throw StateError('Workout $id not found');
      final offset =
          date.difference(DateTime.parse(sessions.single['date'] as String));
      String shift(Object? value) =>
          DateTime.parse(value as String).add(offset).toIso8601String();
      await txn.update('workout_sessions', {'date': date.toIso8601String()},
          where: 'id = ?', whereArgs: [id]);
      for (final (table, column) in const [
        ('exercise_sets', 'timestamp'),
        ('coach_feedback', 'date'),
        ('readiness', 'date'),
      ]) {
        for (final row in rows.tables[table]!) {
          await txn.update(table, {column: shift(row[column])},
              where: 'id = ?', whereArgs: [row['id']]);
        }
      }
      for (final exerciseId in rows.exerciseIds) {
        await recalculatePersonalRecords(exerciseId, on: txn);
      }
    });
  }

  /// Deletes the workout and every set logged against it.
  ///
  /// The sets go explicitly rather than through the `ON DELETE CASCADE` the
  /// schema declares on `exercise_sets.workoutSessionId`. That cascade has
  /// never fired: SQLite enforces foreign keys per connection and only when
  /// `PRAGMA foreign_keys` is ON, which this app deliberately never sets —
  /// `exercise_sets.exerciseId` references `exercises` with no ON DELETE
  /// clause, so enforcement would make `deleteExercise` start throwing (the
  /// UI only hard-deletes an exercise with no sets; one with sets is
  /// archived since v16). Until this, cancelling a workout orphaned its
  /// sets forever: invisible to every screen, but still counted by the
  /// Progress screen's all-time max weight.
  Future<int> deleteWorkout(int id) =>
      _dbHelper.transaction<int>((txn) => _deleteWorkout(txn, id));

  Future<int> _deleteWorkout(Transaction txn, int id) async {
    final affectedExerciseIds = (await txn.rawQuery(
      'SELECT DISTINCT exerciseId FROM exercise_sets WHERE workoutSessionId = ?',
      [id],
    ))
        .map((row) => (row['exerciseId'] as num).toInt())
        .toList();

    await txn.delete(
      'exercise_sets',
      where: 'workoutSessionId = ?',
      whereArgs: [id],
    );
    // Same reasoning as exercise_sets above: no cascade ever fires, so a
    // deleted/cancelled workout would otherwise leave its group rows
    // behind forever.
    await txn.delete(
      'workout_exercise_groups',
      where: 'workoutSessionId = ?',
      whereArgs: [id],
    );
    await txn.delete(
      'coach_feedback',
      where: 'workoutSessionId = ?',
      whereArgs: [id],
    );
    await txn.delete(
      'readiness',
      where: 'workoutSessionId = ?',
      whereArgs: [id],
    );
    final deleted = await txn
        .delete('workout_sessions', where: 'id = ?', whereArgs: [id]);
    // Same reason deleteSet recomputes: isPersonalRecord is a running
    // maximum over history, so removing sets can promote later ones. On
    // [txn], because the app's own connection would deadlock against it.
    for (final exerciseId in affectedExerciseIds) {
      await recalculatePersonalRecords(exerciseId, on: txn);
    }
    return deleted;
  }

  /// This workout's superset/circuit groupings, ordered so members of the
  /// same group are contiguous and in [WorkoutExerciseGroup.groupOrder].
  Future<List<WorkoutExerciseGroup>> getWorkoutExerciseGroups(
      int workoutId) async {
    final maps = await _dbHelper.query(
      'workout_exercise_groups',
      where: 'workoutSessionId = ?',
      whereArgs: [workoutId],
      orderBy: 'groupId, groupOrder',
    );
    return maps.map((map) => WorkoutExerciseGroup.fromMap(map)).toList();
  }

  /// Adds or moves [exerciseId] into group [groupId] at [groupOrder].
  ///
  /// The unique index on (workoutSessionId, exerciseId) means an exercise
  /// can only ever be in one group per workout, so moving it — including
  /// into a different group — is delete-then-insert inside one transaction
  /// rather than a plain insert.
  Future<void> upsertWorkoutExerciseGroup({
    required int workoutSessionId,
    required int exerciseId,
    required int groupId,
    required int groupOrder,
  }) async {
    await _dbHelper.transaction<void>((txn) async {
      await txn.delete(
        'workout_exercise_groups',
        where: 'workoutSessionId = ? AND exerciseId = ?',
        whereArgs: [workoutSessionId, exerciseId],
      );
      await txn.insert('workout_exercise_groups', {
        'workoutSessionId': workoutSessionId,
        'exerciseId': exerciseId,
        'groupId': groupId,
        'groupOrder': groupOrder,
      });
    });
  }

  /// Replaces [oldExerciseId] with [newExerciseId] in its superset/circuit
  /// group for [workoutSessionId] in one transaction, preserving member order
  /// and updating every member's `groupId` to [newGroupId] when the anchor
  /// changed (plan 13, A1).
  Future<void> replaceWorkoutExerciseGroupMember({
    required int workoutSessionId,
    required int oldExerciseId,
    required int newExerciseId,
    required int newGroupId,
    required List<int> orderedMembers,
  }) async {
    await _dbHelper.transaction<void>((txn) async {
      await txn.delete(
        'workout_exercise_groups',
        where: 'workoutSessionId = ? AND exerciseId = ?',
        whereArgs: [workoutSessionId, oldExerciseId],
      );
      for (var i = 0; i < orderedMembers.length; i++) {
        final memberId = orderedMembers[i];
        await txn.delete(
          'workout_exercise_groups',
          where: 'workoutSessionId = ? AND exerciseId = ?',
          whereArgs: [workoutSessionId, memberId],
        );
        await txn.insert('workout_exercise_groups', {
          'workoutSessionId': workoutSessionId,
          'exerciseId': memberId,
          'groupId': newGroupId,
          'groupOrder': i,
        });
      }
    });
  }

  /// Rewrites `groupOrder` (0..n-1) for every member of [groupId] in
  /// [workoutSessionId] in one SQLite transaction (plan 13, A2).
  Future<void> reorderWorkoutExerciseGroup({
    required int workoutSessionId,
    required int groupId,
    required List<int> orderedMembers,
  }) async {
    await _dbHelper.transaction<void>((txn) async {
      for (var i = 0; i < orderedMembers.length; i++) {
        await txn.update(
          'workout_exercise_groups',
          {'groupOrder': i},
          where: 'workoutSessionId = ? AND exerciseId = ? AND groupId = ?',
          whereArgs: [workoutSessionId, orderedMembers[i], groupId],
        );
      }
    });
  }

  /// Saves how the coach's suggestion felt for [exerciseId] in
  /// [workoutSessionId], replacing an earlier answer for the same pair.
  Future<void> upsertCoachFeedback({
    required int workoutSessionId,
    required int exerciseId,
    required CoachFeedback feedback,
  }) async {
    await _dbHelper.transaction<void>((txn) async {
      await txn.delete(
        'coach_feedback',
        where: 'workoutSessionId = ? AND exerciseId = ?',
        whereArgs: [workoutSessionId, exerciseId],
      );
      await txn.insert('coach_feedback', {
        'workoutSessionId': workoutSessionId,
        'exerciseId': exerciseId,
        'date': feedback.date.toIso8601String(),
        'action': feedback.action.name,
        'weightKg': feedback.weightKg,
        'repsMin': feedback.repsMin,
        'repsMax': feedback.repsMax,
        'rating': feedback.rating.value,
      });
    });
  }

  /// Deletes the rating saved for [exerciseId] in [workoutSessionId].
  Future<void> deleteCoachRating(int workoutSessionId, int exerciseId) =>
      _dbHelper.delete(
        'coach_feedback',
        where: 'workoutSessionId = ? AND exerciseId = ?',
        whereArgs: [workoutSessionId, exerciseId],
      );

  /// The rating saved for [exerciseId] in [workoutSessionId], if any.
  Future<CoachRating?> getCoachRating(
      int workoutSessionId, int exerciseId) async {
    final rows = await _dbHelper.query(
      'coach_feedback',
      where: 'workoutSessionId = ? AND exerciseId = ?',
      whereArgs: [workoutSessionId, exerciseId],
    );
    if (rows.isEmpty) return null;
    return CoachRating.fromValue((rows.first['rating'] as num).toInt());
  }

  /// [exerciseId]'s ratings from completed workouts, dated like the
  /// workout so the coach can match them to what was lifted.
  /// [before] keeps only workouts before that moment (a backfilled
  /// workout's coach plan, plan 3 H3).
  Future<List<CoachFeedback>> getCoachFeedback(
    int exerciseId, {
    DateTime? before,
  }) async {
    final rows = await _dbHelper.rawQuery('''
      SELECT ws.date AS workoutDate, cf.workoutSessionId, cf.action,
             cf.weightKg, cf.repsMin, cf.repsMax, cf.rating
      FROM coach_feedback cf
      INNER JOIN workout_sessions ws ON cf.workoutSessionId = ws.id
      WHERE cf.exerciseId = ? AND ws.isCompleted = 1
        ${before == null ? '' : 'AND ws.date < ?'}
      ORDER BY ws.date ASC
    ''', [exerciseId, ?before?.toIso8601String()]);
    return [for (final row in rows) _feedbackOf(row)];
  }

  static CoachFeedback _feedbackOf(Map<String, Object?> row) => CoachFeedback(
        date: DateTime.parse(row['workoutDate'] as String),
        action: CoachAction.values.firstWhere(
          (a) => a.name == row['action'],
          orElse: () => CoachAction.repeat,
        ),
        weightKg: (row['weightKg'] as num).toDouble(),
        repsMin: (row['repsMin'] as num).toInt(),
        repsMax: (row['repsMax'] as num).toInt(),
        rating: CoachRating.fromValue((row['rating'] as num).toInt()),
        workoutSessionId: (row['workoutSessionId'] as num).toInt(),
      );

  /// [getCoachFeedback] of every exercise at once, newest workout first: in
  /// this order [getRecentCoachRatings] takes its twenty.
  Future<List<({int exerciseId, CoachFeedback feedback})>>
      getAllCoachFeedback() async => [
            for (final row in await _dbHelper.rawQuery('''
              SELECT cf.exerciseId, ws.date AS workoutDate,
                     cf.workoutSessionId, cf.action,
                     cf.weightKg, cf.repsMin, cf.repsMax, cf.rating
              FROM coach_feedback cf
              INNER JOIN workout_sessions ws ON cf.workoutSessionId = ws.id
              WHERE ws.isCompleted = 1
              ORDER BY ws.date DESC, cf.id ASC
            '''))
              (
                exerciseId: (row['exerciseId'] as num).toInt(),
                feedback: _feedbackOf(row),
              ),
          ];

  static const recentRatings = 20;

  /// The most recent ratings (-1/0/1) for every exercise but
  /// [excludeExerciseId], deloads left out: the coach's prior for an
  /// exercise with few ratings of its own.
  Future<List<int>> getRecentCoachRatings({
    required int excludeExerciseId,
    int limit = recentRatings,
    DateTime? before,
  }) async {
    final rows = await _dbHelper.rawQuery('''
      SELECT cf.rating
      FROM coach_feedback cf
      INNER JOIN workout_sessions ws ON cf.workoutSessionId = ws.id
      WHERE cf.exerciseId != ? AND ws.isCompleted = 1 AND cf.action != 'deload'
        ${before == null ? '' : 'AND ws.date < ?'}
      ORDER BY ws.date DESC, cf.id ASC
      LIMIT ?
    ''', [excludeExerciseId, ?before?.toIso8601String(), limit]);
    return [for (final row in rows) (row['rating'] as num).toInt()];
  }

  /// Deletes the coach's ratings for [exerciseId], or every rating when it
  /// is null ("Reset what the coach learned"). Returns how many went.
  Future<int> deleteCoachFeedback({int? exerciseId}) async {
    if (exerciseId == null) {
      return _dbHelper.transaction<int>((txn) => txn.delete('coach_feedback'));
    }
    return _dbHelper.delete(
      'coach_feedback',
      where: 'exerciseId = ?',
      whereArgs: [exerciseId],
    );
  }

  /// How many ratings [exerciseId] has, or every exercise when null.
  Future<int> countCoachFeedback({int? exerciseId}) async {
    final rows = await _dbHelper.rawQuery(
      exerciseId == null
          ? 'SELECT COUNT(*) AS n FROM coach_feedback'
          : 'SELECT COUNT(*) AS n FROM coach_feedback WHERE exerciseId = ?',
      [?exerciseId],
    );
    return (rows.first['n'] as num).toInt();
  }

  /// Saves (or replaces) the readiness check-in of [workoutSessionId].
  Future<void> saveReadiness(
    int workoutSessionId,
    ReadinessCheckIn checkIn,
  ) async {
    await _dbHelper.transaction<void>((txn) async {
      await txn.delete(
        'readiness',
        where: 'workoutSessionId = ?',
        whereArgs: [workoutSessionId],
      );
      await txn.insert('readiness', {
        'workoutSessionId': workoutSessionId,
        'date': checkIn.date.toIso8601String(),
        'sleep': checkIn.sleep,
        'soreness': checkIn.soreness,
        'energy': checkIn.energy,
        'score': checkIn.score,
      });
    });
  }

  /// The check-in of [workoutSessionId], if one was given.
  Future<ReadinessCheckIn?> getReadiness(int workoutSessionId) async {
    final rows = await _dbHelper.query(
      'readiness',
      where: 'workoutSessionId = ?',
      whereArgs: [workoutSessionId],
    );
    return rows.isEmpty ? null : _readinessFrom(rows.first);
  }

  /// Check-ins of completed workouts, oldest first, with each workout's id
  /// and the ratings given in it (deloads left out): what the coach learns
  /// the effect of a low day from.
  Future<List<(int, ReadinessCheckIn, List<CoachRating>)>>
      getReadinessHistory() async {
    final rows = await _dbHelper.rawQuery('''
      SELECT r.workoutSessionId, ws.date AS workoutDate, r.sleep, r.soreness,
             r.energy
      FROM readiness r
      INNER JOIN workout_sessions ws ON r.workoutSessionId = ws.id
      WHERE ws.isCompleted = 1
      ORDER BY ws.date ASC
    ''');
    if (rows.isEmpty) return const [];
    final ratings = <int, List<CoachRating>>{};
    for (final row in await _dbHelper.rawQuery('''
      SELECT cf.workoutSessionId, cf.rating
      FROM coach_feedback cf
      INNER JOIN readiness r ON r.workoutSessionId = cf.workoutSessionId
      WHERE cf.action != 'deload'
    ''')) {
      ratings
          .putIfAbsent(row['workoutSessionId'] as int, () => [])
          .add(CoachRating.fromValue((row['rating'] as num).toInt()));
    }
    return [
      for (final row in rows)
        (
          row['workoutSessionId'] as int,
          _readinessFrom({...row, 'date': row['workoutDate']}),
          ratings[row['workoutSessionId']] ?? const <CoachRating>[],
        ),
    ];
  }

  static ReadinessCheckIn _readinessFrom(Map<String, dynamic> row) =>
      ReadinessCheckIn(
        date: DateTime.parse(row['date'] as String),
        sleep: (row['sleep'] as num).toInt(),
        soreness: (row['soreness'] as num).toInt(),
        energy: (row['energy'] as num).toInt(),
      );

  /// Removes [exerciseId]'s group membership for [workoutSessionId], if any.
  Future<void> deleteWorkoutExerciseGroup(
      int workoutSessionId, int exerciseId) async {
    await _dbHelper.delete(
      'workout_exercise_groups',
      where: 'workoutSessionId = ? AND exerciseId = ?',
      whereArgs: [workoutSessionId, exerciseId],
    );
  }

  Future<int> completeWorkout(int workoutId, {Duration? duration}) async {
    final updateData = <String, dynamic>{
      'isCompleted': 1,
    };
    if (duration != null) {
      updateData['duration'] = duration.inMinutes;
    }
    
    return await _dbHelper.update(
      'workout_sessions',
      updateData,
      where: 'id = ?',
      whereArgs: [workoutId],
    );
  }

  // Exercise Sets
  Future<List<ExerciseSet>> getSetsByWorkout(int workoutId) async {
    final maps = await _dbHelper.query(
      'exercise_sets',
      where: 'workoutSessionId = ?',
      whereArgs: [workoutId],
      orderBy: 'exerciseId, setNumber',
    );
    return maps.map((map) => ExerciseSet.fromMap(map)).toList();
  }

  /// Fetches sets for multiple workouts in one query (grouped by
  /// [ExerciseSet.workoutSessionId] on the caller's side) instead of one
  /// query per workout.
  Future<List<ExerciseSet>> getSetsByWorkouts(List<int> workoutIds) async {
    // Chunked: Android 10's SQLite takes at most 999 bound variables. In id
    // order, so the chunks come back in the order one query would give.
    final ids = workoutIds.toSet().toList()..sort();
    final sets = <ExerciseSet>[];
    const chunkSize = 500;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final chunk =
          ids.sublist(i, i + chunkSize > ids.length ? ids.length : i + chunkSize);
      final placeholders = List.filled(chunk.length, '?').join(',');
      final maps = await _dbHelper.query(
        'exercise_sets',
        where: 'workoutSessionId IN ($placeholders)',
        whereArgs: chunk,
        orderBy: 'workoutSessionId, exerciseId, setNumber',
      );
      sets.addAll(maps.map(ExerciseSet.fromMap));
    }
    return sets;
  }

  Future<List<ExerciseSet>> getSetsByExercise(int exerciseId, {int? limit}) async {
    final maps = await _dbHelper.query(
      'exercise_sets',
      where: 'exerciseId = ?',
      whereArgs: [exerciseId],
      orderBy: 'timestamp DESC',
      limit: limit,
    );
    return maps.map((map) => ExerciseSet.fromMap(map)).toList();
  }

  Future<ExerciseSet?> getSetById(int id) async {
    final maps = await _dbHelper.query(
      'exercise_sets',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isEmpty) return null;
    return ExerciseSet.fromMap(maps.first);
  }

  Future<int> insertSet(ExerciseSet set) async {
    return await _dbHelper.insert('exercise_sets', set.toMap());
  }

  Future<int> updateSet(ExerciseSet set) async {
    return await _dbHelper.update(
      'exercise_sets',
      set.toMap(),
      where: 'id = ?',
      whereArgs: [set.id],
    );
  }

  /// Saves an edited set. Returns the id of the one that completed it, if the
  /// edit made it a warm-up: that one is a set of its own now.
  Future<int?> saveEditedSet(ExerciseSet set) =>
      _dbHelper.transaction((txn) async {
        final before = await txn.query(
          'exercise_sets',
          where: 'id = ?',
          whereArgs: [set.id],
        );
        await txn.update(
          'exercise_sets',
          set.toMap(),
          where: 'id = ?',
          whereArgs: [set.id],
        );
        return before.isEmpty || !set.isWarmup
            ? null
            : _promotePartOf(txn, before.single);
      });

  /// After [row], a stored set, is gone or no working set any more: what
  /// completed it would complete the set before it, or none. So it becomes a
  /// set of its own, with whatever completes it in turn. Returns its id.
  static Future<int?> _promotePartOf(
    DatabaseExecutor db,
    Map<String, Object?> row,
  ) async {
    if (!isCountedSet(row['isWarmup'], row['continuesSet'])) return null;
    final next = await db.query(
      'exercise_sets',
      columns: ['id', 'continuesSet'],
      where: 'workoutSessionId = ? AND exerciseId = ? '
          'AND setNumber > ? AND isWarmup = 0',
      whereArgs: [row['workoutSessionId'], row['exerciseId'], row['setNumber']],
      orderBy: 'setNumber ASC, id ASC',
      limit: 1,
    );
    if (next.isEmpty || next.single['continuesSet'] != 1) return null;
    final id = next.single['id'] as int;
    await db.update('exercise_sets', {'continuesSet': 0},
        where: 'id = ?', whereArgs: [id]);
    return id;
  }

  Future<LoadType> _loadType(DatabaseExecutor db, int exerciseId) async {
    final rows = await db.rawQuery(
      'SELECT loadType FROM exercises WHERE id = ?',
      [exerciseId],
    );
    return LoadType.fromStored(rows.isEmpty ? null : rows.first['loadType']);
  }

  /// Recomputes `isPersonalRecord` for every set of [exerciseId] and returns
  /// the ids that are now flagged.
  ///
  /// Needed because the flag depends on everything logged before a set:
  /// deleting or editing a set (or the record itself) can change every later
  /// set's answer. Replays [findRepRecords], the same rule addSet applies
  /// live — warm-ups and sets missing weight/reps never count, and an
  /// exercise's first set has nothing to beat.
  ///
  /// [on] is a trial restore's database or an open transaction; left out, it
  /// is the app's own.
  Future<Set<int>> recalculatePersonalRecords(int exerciseId,
      {DatabaseExecutor? on}) async {
    final db = on ?? await _dbHelper.database;
    final rows = await db.rawQuery(
      // Joined only to skip sets whose workout no longer exists; deliberately
      // no isCompleted filter, since this runs mid-workout from deleteSet and
      // must see the same history isRepPersonalRecord does.
      'SELECT es.id, es.weight, es.reps FROM exercise_sets es '
      'INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id '
      'WHERE es.exerciseId = ? AND es.isWarmup = 0 '
      'AND es.weight IS NOT NULL AND es.reps IS NOT NULL '
      // id breaks ties so two sets sharing a timestamp replay deterministically.
      'ORDER BY es.timestamp ASC, es.id ASC',
      [exerciseId],
    );
    // An assisted lift's weight is the help: less is the harder set, so the
    // rule runs on the negated number (plan 5); a bodyweight placeholder is
    // no added load (P2-M4).
    final type = await _loadType(db, exerciseId);

    final recordIds = findRepRecords(rows.map((row) => (
          id: (row['id'] as num).toInt(),
          weight: recordWeight(type, (row['weight'] as num).toDouble()),
          reps: (row['reps'] as num).toInt(),
        )));

    await db.rawUpdate(
      'UPDATE exercise_sets SET isPersonalRecord = 0 WHERE exerciseId = ?',
      [exerciseId],
    );
    await _flagRecords(db, recordIds, true);
    return recordIds;
  }

  static Iterable<List<int>> _chunks(List<int> ids, int size) sync* {
    for (var i = 0; i < ids.length; i += size) {
      yield ids.sublist(i, math.min(i + size, ids.length));
    }
  }

  /// Blanket updates rather than one per set: an exercise with hundreds of
  /// logged sets would otherwise mean hundreds of round trips. Chunked,
  /// because rep records are common enough that a long history can pass
  /// SQLite's bound-variable limit.
  static Future<void> _flagRecords(
    DatabaseExecutor db,
    Iterable<int> setIds,
    bool isRecord,
  ) async {
    for (final chunk in _chunks(setIds.toList(), 500)) {
      final placeholders = List.filled(chunk.length, '?').join(',');
      await db.rawUpdate(
        'UPDATE exercise_sets SET isPersonalRecord = ${isRecord ? 1 : 0} '
        'WHERE id IN ($placeholders)',
        chunk,
      );
    }
  }

  /// Recalculates every stored record flag once when they come from an
  /// older record rule ([recordRuleVersion]); a fresh install has nothing
  /// to redo. Run at startup, after the database opens.
  Future<void> ensureRecordRuleCurrent(SharedPreferences prefs) async {
    const key = 'record_rule_version';
    if ((prefs.getInt(key) ?? 1) >= recordRuleVersion) return;
    await recalculateAllPersonalRecords();
    await prefs.setInt(key, recordRuleVersion);
  }

  /// [recalculatePersonalRecords] for every exercise that has a set — for
  /// after a backup restore, whose flags may come from an older rule.
  ///
  /// A restore does this twice (its trial too), so the exercises are read a
  /// few at a time, not one by one, and only flags that change are written.
  /// Not all in one go either: tens of thousands of rows at once hold the
  /// screen up.
  Future<void> recalculateAllPersonalRecords({Database? on}) async {
    final db = on ?? await _dbHelper.database;
    await db.transaction<void>((txn) async {
      final lifts = await txn.rawQuery(
        'SELECT es.exerciseId, e.loadType FROM exercise_sets es '
        'LEFT JOIN exercises e ON es.exerciseId = e.id GROUP BY es.exerciseId',
      );
      final types = {
        for (final row in lifts)
          (row['exerciseId'] as num).toInt():
              LoadType.fromStored(row['loadType']),
      };
      final records = <int>{};
      for (final some in _chunks(types.keys.toList(), 8)) {
        // The rows, and their order, of [recalculatePersonalRecords].
        final rows = await txn.rawQuery(
          'SELECT es.id, es.exerciseId, es.weight, es.reps '
          'FROM exercise_sets es '
          'INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id '
          'WHERE es.exerciseId IN (${some.map((_) => '?').join(',')}) '
          'AND es.isWarmup = 0 '
          'AND es.weight IS NOT NULL AND es.reps IS NOT NULL '
          'ORDER BY es.exerciseId, es.timestamp ASC, es.id ASC',
          some,
        );
        final byLift = <int, List<RecordCandidate>>{};
        for (final row in rows) {
          final lift = (row['exerciseId'] as num).toInt();
          byLift.putIfAbsent(lift, () => []).add((
            id: (row['id'] as num).toInt(),
            weight:
                recordWeight(types[lift]!, (row['weight'] as num).toDouble()),
            reps: (row['reps'] as num).toInt(),
          ));
        }
        for (final sets in byLift.values) {
          records.addAll(findRepRecords(sets));
        }
      }
      final flagged = {
        for (final row in await txn.rawQuery(
          'SELECT id FROM exercise_sets WHERE isPersonalRecord IS NOT 0',
        ))
          (row['id'] as num).toInt(),
      };
      await _flagRecords(txn, flagged.difference(records), false);
      await _flagRecords(txn, records.difference(flagged), true);
    });
  }

  /// Deletes a set of the running workout. Returns the id of the one that
  /// completed it, if any: that one is a set of its own now.
  Future<int?> deleteSet(int id) => _dbHelper.transaction((txn) async {
        final row = await txn.query(
          'exercise_sets',
          where: 'id = ?',
          whereArgs: [id],
        );
        if (row.isEmpty) return null;
        await txn.delete('exercise_sets', where: 'id = ?', whereArgs: [id]);
        return _promotePartOf(txn, row.single);
      });

  /// The working sets of the last [limit] finished workouts that have any of
  /// [exerciseId], newest workout first; only those before [before] if given.
  Future<List<PastSession>> getLastSessions(
    int exerciseId, {
    DateTime? before,
    int limit = 3,
  }) async {
    final rows = await _dbHelper.rawQuery('''
      SELECT es.*, ws.date AS workoutDate
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      WHERE es.exerciseId = ? AND es.isWarmup = 0
        AND es.workoutSessionId IN (
          SELECT w.id
          FROM exercise_sets s
          INNER JOIN workout_sessions w ON s.workoutSessionId = w.id
          WHERE s.exerciseId = ? AND s.isWarmup = 0 AND w.isCompleted = 1
            ${before == null ? '' : 'AND w.date < ?'}
          GROUP BY w.id
          ORDER BY w.date DESC, w.id DESC
          LIMIT ?
        )
      ORDER BY ws.date DESC, ws.id DESC, es.setNumber, es.id
    ''', [exerciseId, exerciseId, ?before?.toIso8601String(), limit]);
    final byWorkout = <int, PastSession>{};
    for (final row in rows) {
      byWorkout
          .putIfAbsent(
            row['workoutSessionId'] as int,
            () => (
              date: DateTime.parse(row['workoutDate'] as String),
              sets: <ExerciseSet>[],
            ),
          )
          .sets
          .add(ExerciseSet.fromMap(row));
    }
    return byWorkout.values.toList();
  }

  // Get progress data for an exercise (for charts)
  Future<List<Map<String, dynamic>>> getExerciseProgressData(
    int exerciseId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    // isCompleted = 1 matches getWorkoutDates and getWorkoutStatistics. Without
    // it the workout currently in progress plotted as a chart point that moved
    // as you logged sets, and an abandoned session stayed on the chart forever.
    String whereClause = 'es.exerciseId = ? AND ws.isCompleted = 1';
    List<dynamic> whereArgs = [exerciseId];

    if (startDate != null) {
      whereClause += ' AND ws.date >= ?';
      whereArgs.add(startDate.toIso8601String());
    }

    if (endDate != null) {
      whereClause += ' AND ws.date <= ?';
      whereArgs.add(endDate.toIso8601String());
    }

    return await _dbHelper.rawQuery('''
      SELECT 
        es.*,
        ws.id as workoutId,
        ws.date as workoutDate,
        ws.name as workoutName
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      WHERE $whereClause
      ORDER BY ws.date ASC, es.setNumber ASC, es.id ASC
    ''', whereArgs);
  }

  /// Completed workouts in the half-open range [start, end).
  Future<int> countCompletedWorkouts({DateTime? start, DateTime? end}) async {
    final clauses = <String>['isCompleted = 1'];
    final args = <dynamic>[];
    if (start != null) {
      clauses.add('date >= ?');
      args.add(start.toIso8601String());
    }
    if (end != null) {
      clauses.add('date < ?');
      args.add(end.toIso8601String());
    }
    final rows = await _dbHelper.rawQuery(
      'SELECT COUNT(*) as count FROM workout_sessions WHERE ${clauses.join(' AND ')}',
      args,
    );
    return (rows.first['count'] as num?)?.toInt() ?? 0;
  }

  /// The most recent personal-record sets, newest first, from the [offset]th.
  ///
  /// Reads the persisted isPersonalRecord flag rather than recomputing maxima,
  /// so this reflects what was a record *when it was logged* — the same thing
  /// the "New best" badge shows on the set itself.
  Future<List<Map<String, dynamic>>> getRecentPersonalRecords({
    int limit = 5,
    int offset = 0,
  }) async {
    // LEFT JOIN so a record logged against a since-deleted exercise still
    // appears, matching how the CSV export treats the same situation.
    return await _dbHelper.rawQuery('''
      SELECT e.name as exerciseName, e.loadType, es.weight, es.reps,
        es.timestamp, e.id as exerciseId
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      LEFT JOIN exercises e ON es.exerciseId = e.id
      WHERE es.isPersonalRecord = 1 AND ws.isCompleted = 1
      ORDER BY es.timestamp DESC, es.id DESC
      LIMIT ? OFFSET ?
    ''', [limit, offset]);
  }

  /// Every completed workout, oldest first, with its working sets and the
  /// kilos they moved ([volumeWeightSql]): what round totals are counted from.
  Future<List<WorkoutWork>> getWorkoutWork() async {
    final rows = await _dbHelper.rawQuery('''
      SELECT ws.date, $setCountSql as sets,
        COALESCE(SUM($volumeWeightSql * COALESCE(es.reps, 0)), 0) as volumeKg
      FROM workout_sessions ws
      LEFT JOIN exercise_sets es
        ON es.workoutSessionId = ws.id AND es.isWarmup = 0
      LEFT JOIN exercises e ON es.exerciseId = e.id
      WHERE ws.isCompleted = 1
      GROUP BY ws.id
      ORDER BY ws.date ASC, ws.id ASC
    ''');
    return [
      for (final row in rows)
        (
          date: DateTime.parse(row['date'] as String),
          sets: (row['sets'] as num).toInt(),
          volumeKg: (row['volumeKg'] as num).toDouble(),
        ),
    ];
  }

  /// The completed workouts since [start], oldest first, with each
  /// exercise's working sets (warm-ups don't count). Feeds the Coach tab.
  Future<List<TrainedSession>> getTrainedSessionsSince(DateTime start) async {
    final rows = await _dbHelper.rawQuery('''
      SELECT ws.id as workoutId, ws.date, ws.name, ws.templateId,
        es.exerciseId, $setCountSql as sets
      FROM workout_sessions ws
      INNER JOIN exercise_sets es ON es.workoutSessionId = ws.id
      WHERE ws.isCompleted = 1 AND ws.date >= ? AND es.isWarmup = 0
      GROUP BY ws.id, es.exerciseId
      ORDER BY ws.date ASC
    ''', [start.toIso8601String()]);
    final sessions = <int, TrainedSession>{};
    for (final row in rows) {
      final id = row['workoutId'] as int;
      final session = sessions.putIfAbsent(
        id,
        () => TrainedSession(
          date: DateTime.parse(row['date'] as String),
          name: row['name'] as String?,
          workingSets: {},
          workoutId: id,
          templateId: (row['templateId'] as num?)?.toInt(),
        ),
      );
      session.workingSets[(row['exerciseId'] as num).toInt()] =
          (row['sets'] as num).toInt();
    }
    return sessions.values.toList();
  }

  /// Every working set (no warm-ups) of completed workouts, without those that
  /// complete another (lighter, and after a failure: they would read as its
  /// next set), for the
  /// exercises the coach steers (weight x reps, not timed), oldest first.
  /// Feeds every report, the deload-week detector (docs/COACH.md § 13) and
  /// the check-in calibration (§ 14).
  Future<List<Map<String, dynamic>>> getCoachWorkingSets() async {
    return await _dbHelper.rawQuery('''
      SELECT ws.id as workoutId, ws.date as workoutDate, es.exerciseId,
        es.weight, es.reps, es.rpe, e.loadType, e.repsBothSides,
        e.repMin, e.repMax
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      INNER JOIN exercises e ON es.exerciseId = e.id
      WHERE ws.isCompleted = 1 AND $countedSetSql
        AND e.isWeightBased = 1 AND e.isRepsBased = 1 AND e.isTimeBased = 0
      ORDER BY ws.date ASC, es.setNumber ASC, es.id ASC
    ''');
  }

  /// The exercise of every working set of the completed workouts, in the
  /// order they were logged, for the coach's workout context: of every
  /// exercise, coached or not.
  Future<List<({int workoutId, int exerciseId})>> getWorkingSetOrder() async => [
    for (final row in await _dbHelper.rawQuery('''
      SELECT es.workoutSessionId AS workoutId, es.exerciseId
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      WHERE ws.isCompleted = 1 AND $countedSetSql
      ORDER BY ws.date ASC, es.timestamp ASC, es.id ASC
    '''))
      (
        workoutId: row['workoutId'] as int,
        exerciseId: row['exerciseId'] as int,
      ),
  ];

  /// Every exercise's muscle groups, archived ones included.
  Future<Map<int, List<String>>> getMuscleGroups() async => {
    for (final row in await _dbHelper.query('exercises'))
      row['id'] as int: Exercise.fromMap(row).muscleGroups,
  };

  /// Sets flagged as personal records in completed workouts since [start],
  /// oldest first (the "New best" rule, `lib/utils/personal_records.dart`).
  Future<List<Map<String, dynamic>>> getPersonalRecordsSince(
    DateTime start,
  ) async {
    return await _dbHelper.rawQuery('''
      SELECT ws.date, es.exerciseId, e.name as exerciseName, es.weight,
        es.reps, e.loadType
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      LEFT JOIN exercises e ON es.exerciseId = e.id
      WHERE es.isPersonalRecord = 1 AND ws.isCompleted = 1 AND ws.date >= ?
      ORDER BY es.timestamp ASC
    ''', [start.toIso8601String()]);
  }

  /// The date of the [n]th completed workout (1-based), for dating a
  /// "100th workout" milestone. Null if there aren't that many yet.
  Future<DateTime?> getNthWorkoutDate(int n) async {
    if (n < 1) return null;
    final rows = await _dbHelper.rawQuery(
      'SELECT date FROM workout_sessions WHERE isCompleted = 1 '
      'ORDER BY date ASC LIMIT 1 OFFSET ?',
      [n - 1],
    );
    if (rows.isEmpty) return null;
    return DateTime.parse(rows.first['date'] as String);
  }

  /// The exercise with the most recent logged set in a completed workout, or
  /// null if nothing has been logged yet.
  ///
  /// The Progress tab used to default to `exercises.first`, which is whichever
  /// exercise the seed data inserted first — almost never one the user has
  /// trained, so the chart opened on a permanent "No Progress Data" state and
  /// read as broken.
  Future<int?> getMostRecentlyTrainedExerciseId() async {
    final rows = await _dbHelper.rawQuery('''
      SELECT es.exerciseId
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      WHERE ws.isCompleted = 1
      ORDER BY es.timestamp DESC
      LIMIT 1
    ''');
    if (rows.isEmpty) return null;
    return (rows.first['exerciseId'] as num?)?.toInt();
  }

  /// All-time bests for an exercise, as the Progress screen displays them.
  ///
  /// Deliberately the same population ProgressProvider aggregates for the
  /// chart: completed workouts only, no warm-ups, and any set carrying a
  /// weight — reps may be null. Both halves of that matter:
  ///
  /// * The join excludes the workout currently in progress, so "all-time"
  ///   can't quote a weight the chart beside it doesn't show yet. (It also
  ///   excluded orphaned sets, back when those existed.)
  /// * Requiring `reps IS NOT NULL`, as this used to, let a weighted set with
  ///   no reps raise the chart's visible max but not this one — so all-time
  ///   read *lower* than the visible max, which is impossible, and the caption
  ///   silently vanished.
  ///
  /// This is the display definition only. Personal-record detection uses
  /// [isRepPersonalRecord], which answers a different question.
  ///
  /// 'maxWeight' is the best number in the terms of [type] ([recordWeight]):
  /// the least assistance of an assisted lift, and a bodyweight one's
  /// placeholder is no added load.
  Future<Map<String, dynamic>?> getExercisePersonalRecords(
    int exerciseId, {
    LoadType type = LoadType.external,
  }) async {
    final results = await _dbHelper.rawQuery('''
      SELECT
        ABS(MAX(${recordWeightSql(type)})) as maxWeight
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      WHERE es.exerciseId = ?
        AND ws.isCompleted = 1
        AND es.isWarmup = 0
        AND es.weight IS NOT NULL
    ''', [exerciseId]);

    if (results.isEmpty) return null;
    return results.first;
  }

  /// The most weight and the most reps of [exerciseId] in any working set, the
  /// running workout's included; without the set [except].
  Future<({double? weight, int? reps})> getMostLogged(
    int exerciseId, {
    int? except,
  }) async {
    final row = (await _dbHelper.rawQuery('''
      SELECT MAX(weight) AS weight, MAX(reps) AS reps
      FROM exercise_sets
      WHERE exerciseId = ? AND isWarmup = 0 AND id IS NOT ?
    ''', [exerciseId, except])).single;
    return (
      weight: (row['weight'] as num?)?.toDouble(),
      reps: row['reps'] as int?,
    );
  }

  /// Whether a new [weight] × [reps] set of [exerciseId] would be a personal
  /// record against everything already logged — see [findRepRecords]. Call
  /// it *before* inserting the set, so the set can't match itself.
  ///
  /// Unlike [getExercisePersonalRecords] this does *not* filter on
  /// `isCompleted`, and must not: a set has to beat the ones logged minutes
  /// earlier in the same unfinished session, or every set of a session that
  /// beats the old best would be flagged a new best. The join is only here to
  /// exclude sets whose workout no longer exists.
  Future<bool> isRepPersonalRecord(
    int exerciseId, {
    required double weight,
    required int reps,
  }) async {
    // On recordWeight, as the replay: an assisted set matches with at most
    // this much help, a bodyweight placeholder is no added load.
    final type = await _loadType(await _dbHelper.database, exerciseId);
    final compared = recordWeightSql(type);
    final rows = await _dbHelper.rawQuery('''
      SELECT
        COUNT(*) as total,
        SUM(CASE WHEN $compared >= ? AND es.reps >= ? THEN 1 ELSE 0 END)
          as matching
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      WHERE es.exerciseId = ?
        AND es.isWarmup = 0
        AND es.weight IS NOT NULL
        AND es.reps IS NOT NULL
    ''', [recordWeight(type, weight), reps, exerciseId]);

    final total = (rows.first['total'] as num?)?.toInt() ?? 0;
    final matching = (rows.first['matching'] as num?)?.toInt() ?? 0;
    // No history at all: the first set has nothing to beat.
    return total > 0 && matching == 0;
  }

  /// Every non-warm-up set of [exerciseId] with weight and reps, from
  /// completed workouts — the input to [computeRepMaxes]. Completed only,
  /// like [getExercisePersonalRecords], so the table beside the chart can't
  /// quote a set the chart doesn't show yet.
  Future<List<({double weight, int reps, DateTime date})>> getRepMaxSets(
      int exerciseId) async {
    final rows = await _dbHelper.rawQuery('''
      SELECT es.weight, es.reps, es.timestamp
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      WHERE es.exerciseId = ?
        AND ws.isCompleted = 1
        AND es.isWarmup = 0
        AND es.weight IS NOT NULL
        AND es.reps IS NOT NULL
    ''', [exerciseId]);

    return [
      for (final row in rows)
        (
          weight: (row['weight'] as num).toDouble(),
          reps: (row['reps'] as num).toInt(),
          date: DateTime.parse(row['timestamp'] as String),
        ),
    ];
  }

  /// One SQL query for Key Lifts (Plan 13 A6): returns the earliest completed
  /// workout date across all history, all non-warm-up sets of completed
  /// workouts on or after [since], and metadata for any [pinnedIds] (so a
  /// pinned lift with no sets in the window still resolves).
  Future<({
    DateTime? firstWorkoutDate,
    Map<int, KeyLiftExercise> exercises,
    Map<int, List<KeyLiftSession>> sessionsByExercise,
  })> getKeyLiftsDataset({
    required DateTime since,
    List<int> pinnedIds = const [],
  }) async {
    final cleanPins = [
      for (final id in pinnedIds.toSet())
        if (id > 0) id,
    ];
    final args = <Object?>[since.toIso8601String(), ...cleanPins];
    final pinBranch = cleanPins.isEmpty
        ? ''
        : '''
      UNION ALL
      SELECT
        2 AS kind,
        NULL AS workoutId,
        NULL AS workoutDate,
        e.id AS exerciseId,
        NULL AS weight,
        NULL AS reps,
        NULL AS continuesSet,
        e.name AS exerciseName,
        e.loadType,
        e.repsBothSides,
        e.isWeightBased,
        e.isRepsBased,
        e.isTimeBased,
        e.archivedAt
      FROM exercises e
      WHERE e.id IN (${List.filled(cleanPins.length, '?').join(',')})
    ''';

    final rows = await _dbHelper.rawQuery('''
      SELECT
        0 AS kind,
        NULL AS workoutId,
        MIN(date) AS workoutDate,
        NULL AS exerciseId,
        NULL AS weight,
        NULL AS reps,
        NULL AS continuesSet,
        NULL AS exerciseName,
        NULL AS loadType,
        NULL AS repsBothSides,
        NULL AS isWeightBased,
        NULL AS isRepsBased,
        NULL AS isTimeBased,
        NULL AS archivedAt
      FROM workout_sessions
      WHERE isCompleted = 1
      UNION ALL
      SELECT
        1 AS kind,
        ws.id AS workoutId,
        ws.date AS workoutDate,
        es.exerciseId,
        es.weight,
        es.reps,
        es.continuesSet,
        e.name AS exerciseName,
        e.loadType,
        e.repsBothSides,
        e.isWeightBased,
        e.isRepsBased,
        e.isTimeBased,
        e.archivedAt
      FROM workout_sessions ws
      INNER JOIN exercise_sets es
        ON es.workoutSessionId = ws.id AND es.isWarmup = 0
      INNER JOIN exercises e
        ON es.exerciseId = e.id
      WHERE ws.isCompleted = 1 AND ws.date >= ?
      $pinBranch
      ORDER BY kind ASC, workoutDate ASC, workoutId ASC
    ''', args);

    DateTime? firstWorkoutDate;
    final exercises = <int, KeyLiftExercise>{};
    final byExerciseAndWorkout =
        <int, Map<int, ({DateTime date, List<KeyLiftSet> sets})>>{};

    KeyLiftExercise exerciseFromRow(Map<String, Object?> row, int id) =>
        KeyLiftExercise(
          id: id,
          name: (row['exerciseName'] as String?) ?? '',
          loadType: LoadType.fromStored(row['loadType']),
          repsBothSides: row['repsBothSides'] == 1,
          isWeightBased: row['isWeightBased'] == 1,
          isRepsBased: row['isRepsBased'] == 1,
          isTimeBased: row['isTimeBased'] == 1,
          isArchived: row['archivedAt'] != null,
        );

    for (final row in rows) {
      final kind = (row['kind'] as num).toInt();
      if (kind == 0) {
        final raw = row['workoutDate'] as String?;
        if (raw != null) firstWorkoutDate = DateTime.parse(raw);
        continue;
      }
      final exerciseId = (row['exerciseId'] as num).toInt();
      exercises.putIfAbsent(exerciseId, () => exerciseFromRow(row, exerciseId));
      if (kind != 1) continue;

      final workoutId = (row['workoutId'] as num).toInt();
      final byWorkout = byExerciseAndWorkout.putIfAbsent(
        exerciseId,
        () => <int, ({DateTime date, List<KeyLiftSet> sets})>{},
      );
      final bucket = byWorkout.putIfAbsent(
        workoutId,
        () => (
          date: DateTime.parse(row['workoutDate'] as String),
          sets: <KeyLiftSet>[],
        ),
      );
      bucket.sets.add(
        KeyLiftSet(
          weightKg: (row['weight'] as num?)?.toDouble(),
          reps: (row['reps'] as num?)?.toInt(),
          continuesSet: row['continuesSet'] == 1,
        ),
      );
    }

    final sessionsByExercise = <int, List<KeyLiftSession>>{
      for (final entry in byExerciseAndWorkout.entries)
        entry.key: [
          for (final w in entry.value.entries)
            KeyLiftSession(
              workoutId: w.key,
              date: w.value.date,
              sets: w.value.sets,
            ),
        ],
    };

    return (
      firstWorkoutDate: firstWorkoutDate,
      exercises: exercises,
      sessionsByExercise: sessionsByExercise,
    );
  }

  /// Distinct calendar dates (time discarded) with a completed workout.
  /// Truncation happens in Dart, not SQL, for correctness independent of
  /// SQLite date-string parsing quirks — fine for a single-user log.
  Future<List<DateTime>> getWorkoutDates({DateTime? start, DateTime? end}) async {
    String whereClause = 'isCompleted = 1';
    final whereArgs = <dynamic>[];
    if (start != null) {
      whereClause += ' AND date >= ?';
      whereArgs.add(DateTime(start.year, start.month, start.day).toIso8601String());
    }
    if (end != null) {
      whereClause += ' AND date < ?';
      whereArgs.add(addDays(end, 1).toIso8601String());
    }
    final maps = await _dbHelper.rawQuery('SELECT DISTINCT date FROM workout_sessions WHERE $whereClause', whereArgs);
    final dates = maps.map((row) => DateTime.parse(row['date'] as String))
        .map((dt) => DateTime(dt.year, dt.month, dt.day)).toSet().toList()..sort();
    return dates;
  }
}
