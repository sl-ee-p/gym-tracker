import 'package:sqflite/sqflite.dart';

/// The checks [DatabaseConsistency.check] runs (roadmap P2-M4).
enum ConsistencyCheck {
  /// `PRAGMA quick_check`, or `integrity_check` when asked for.
  integrity,
  setWithoutWorkout,
  setWithoutExercise,
  groupWithoutWorkout,
  groupWithoutExercise,
  feedbackWithoutWorkout,
  feedbackWithoutExercise,
  readinessWithoutWorkout,
  habitLogWithoutHabit,
  mealItemWithoutMeal,
  templateWithMissingExercise,

  /// More than one workout with `isCompleted = 0`: the app keeps one.
  multipleActiveWorkouts,

  /// A set stamped over a day after now (a day of slack for time zones).
  futureSet,

  /// Two sets with the same (workout, exercise, setNumber).
  duplicateSetNumber,

  /// Completed workouts with no sets. Counted only: a finished empty
  /// workout is allowed, so it never makes a report unclean.
  emptyCompletedWorkout;

  bool get informational => this == emptyCompletedWorkout;
}

/// One check that found something: how many rows, and the first few ids
/// (or, for [ConsistencyCheck.integrity], SQLite's messages).
class ConsistencyFinding {
  const ConsistencyFinding(this.check, this.count, this.samples);

  final ConsistencyCheck check;
  final int count;
  final List<Object> samples;

  @override
  String toString() =>
      '${check.name}: $count'
      '${samples.isEmpty ? '' : ' (${samples.join(', ')})'}';
}

class ConsistencyReport {
  const ConsistencyReport(this.findings);

  /// Only the checks that found something, in [ConsistencyCheck] order.
  final List<ConsistencyFinding> findings;

  /// No finding other than an informational count.
  bool get isClean => findings.every((f) => f.check.informational);

  ConsistencyFinding? operator [](ConsistencyCheck check) {
    for (final f in findings) {
      if (f.check == check) return f;
    }
    return null;
  }

  @override
  String toString() =>
      findings.isEmpty ? 'clean' : findings.map((f) => '$f').join('\n');
}

/// Read-only checks that stand in for the foreign keys the app keeps off
/// on purpose (`PRAGMA foreign_keys` would make `deleteExercise` throw):
/// rows pointing at missing rows, and the invariants the repositories
/// assume. Repairs stay where they are (`repairOrphanedSets`); this only
/// reports, so a backup inspector, a restore and a debug screen can reuse
/// it (P2-M5/M7/M9).
class DatabaseConsistency {
  const DatabaseConsistency._();

  /// How many ids a finding keeps.
  static const int sampleSize = 10;

  static Future<ConsistencyReport> check(
    DatabaseExecutor db, {
    bool fullIntegrityCheck = false,
    DateTime? now,
  }) async {
    final findings = <ConsistencyFinding>[];

    final integrity = await db.rawQuery(
      fullIntegrityCheck ? 'PRAGMA integrity_check' : 'PRAGMA quick_check',
    );
    final problems = [
      for (final row in integrity)
        if (row.values.first != 'ok') '${row.values.first}',
    ];
    if (problems.isNotEmpty) {
      findings.add(
        ConsistencyFinding(
          ConsistencyCheck.integrity,
          problems.length,
          problems.take(sampleSize).toList(),
        ),
      );
    }

    Future<void> ids(
      ConsistencyCheck check,
      String sql, [
      List<Object?> args = const [],
    ]) async {
      final rows = await db.rawQuery(sql, args);
      if (rows.isEmpty) return;
      findings.add(
        ConsistencyFinding(check, rows.length, [
          for (final row in rows.take(sampleSize)) row.values.first as Object,
        ]),
      );
    }

    String missing(String table, String column, String target) =>
        'SELECT t.id FROM $table t WHERE NOT EXISTS '
        '(SELECT 1 FROM $target x WHERE x.id = t.$column) ORDER BY t.id';

    await ids(
      ConsistencyCheck.setWithoutWorkout,
      missing('exercise_sets', 'workoutSessionId', 'workout_sessions'),
    );
    await ids(
      ConsistencyCheck.setWithoutExercise,
      missing('exercise_sets', 'exerciseId', 'exercises'),
    );
    await ids(
      ConsistencyCheck.groupWithoutWorkout,
      missing(
        'workout_exercise_groups',
        'workoutSessionId',
        'workout_sessions',
      ),
    );
    await ids(
      ConsistencyCheck.groupWithoutExercise,
      missing('workout_exercise_groups', 'exerciseId', 'exercises'),
    );
    await ids(
      ConsistencyCheck.feedbackWithoutWorkout,
      missing('coach_feedback', 'workoutSessionId', 'workout_sessions'),
    );
    await ids(
      ConsistencyCheck.feedbackWithoutExercise,
      missing('coach_feedback', 'exerciseId', 'exercises'),
    );
    await ids(
      ConsistencyCheck.readinessWithoutWorkout,
      missing('readiness', 'workoutSessionId', 'workout_sessions'),
    );
    await ids(
      ConsistencyCheck.habitLogWithoutHabit,
      missing('habit_logs', 'habitId', 'habit_definitions'),
    );
    await ids(
      ConsistencyCheck.mealItemWithoutMeal,
      missing('meal_template_items', 'templateId', 'meal_templates'),
    );

    // Templates store their exercises as comma-joined ids (WorkoutTemplate).
    final exerciseIds = {
      for (final row in await db.rawQuery('SELECT id FROM exercises'))
        (row['id'] as num).toInt(),
    };
    final badTemplates = <int>[];
    for (final row in await db.rawQuery(
      'SELECT id, exerciseIds FROM workout_templates ORDER BY id',
    )) {
      final listed = (row['exerciseIds'] as String? ?? '')
          .split(',')
          .where((s) => s.trim().isNotEmpty)
          .map((s) => int.tryParse(s.trim()));
      if (listed.any((id) => id == null || !exerciseIds.contains(id))) {
        badTemplates.add((row['id'] as num).toInt());
      }
    }
    if (badTemplates.isNotEmpty) {
      findings.add(
        ConsistencyFinding(
          ConsistencyCheck.templateWithMissingExercise,
          badTemplates.length,
          badTemplates.take(sampleSize).toList(),
        ),
      );
    }

    final active = await db.rawQuery(
      'SELECT id FROM workout_sessions WHERE isCompleted = 0 ORDER BY id',
    );
    if (active.length > 1) {
      findings.add(
        ConsistencyFinding(
          ConsistencyCheck.multipleActiveWorkouts,
          active.length,
          [for (final row in active.take(sampleSize)) row['id'] as Object],
        ),
      );
    }

    // Timestamps are local ISO-8601 text, so they compare as strings.
    final limit = (now ?? DateTime.now()).add(const Duration(days: 1));
    await ids(
      ConsistencyCheck.futureSet,
      'SELECT id FROM exercise_sets WHERE timestamp > ? ORDER BY id',
      [limit.toIso8601String()],
    );

    await ids(ConsistencyCheck.duplicateSetNumber, '''
      SELECT MIN(id) FROM exercise_sets
      GROUP BY workoutSessionId, exerciseId, setNumber
      HAVING COUNT(*) > 1
      ORDER BY MIN(id)
    ''');

    await ids(ConsistencyCheck.emptyCompletedWorkout, '''
      SELECT ws.id FROM workout_sessions ws
      WHERE ws.isCompleted = 1 AND NOT EXISTS
        (SELECT 1 FROM exercise_sets es WHERE es.workoutSessionId = ws.id)
      ORDER BY ws.id
    ''');

    return ConsistencyReport(findings);
  }

  /// The days of the workouts the sets of [finding] belong to, oldest first:
  /// where to go and look. Of its samples only.
  static Future<List<DateTime>> workoutDaysOf(
    DatabaseExecutor db,
    ConsistencyFinding finding,
  ) async {
    final marks = List.filled(finding.samples.length, '?').join(', ');
    final rows = await db.rawQuery(
      'SELECT DISTINCT substr(ws.date, 1, 10) AS day FROM exercise_sets es '
      'INNER JOIN workout_sessions ws ON ws.id = es.workoutSessionId '
      'WHERE es.id IN ($marks) ORDER BY day',
      finding.samples,
    );
    return [for (final row in rows) DateTime.parse(row['day']! as String)];
  }
}
