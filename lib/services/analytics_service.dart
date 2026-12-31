import '../coach/coach_models.dart' show DeloadWindow;
import '../coach/deload_week.dart' show isDeloadWeek;
import '../metrics/key_lifts.dart';
import '../metrics/metrics.dart';
import '../models/analytics.dart';
import '../models/exercise.dart';
import '../utils/app_date.dart';
import 'database_helper.dart';
import 'workout_repository.dart';
import '../l10n/app_locale.dart';

/// Read-only aggregation for the Progress screen's Analytics tab.
///
/// Deliberately a service returning plain data rather than provider state:
/// nothing here is mutated, every figure is derived from what's already in the
/// database, and the tab reloads it when its inputs change. Keeping it out of
/// ProgressProvider also keeps that class from growing a fifth loading flag.
class AnalyticsService {
  AnalyticsService();

  final DatabaseHelper _dbHelper = DatabaseHelper();
  final WorkoutRepository _workoutRepository = WorkoutRepository();

  /// A set's weight for volume: the load of an external lift; 0 for a
  /// bodyweight or assisted one, whose logged number is added load or
  /// assistance, not the load (plan 5): those count by sets here. Needs
  /// `exercises e` joined; a set whose exercise row is gone reads external.
  static const _volumeWeight = volumeWeightSql;

  // A `startDate` or `endDate` below is a day of the range, both included.

  /// Totals for completed workouts in the half-open range [start, end).
  Future<PeriodSummary> periodSummary(DateTime start, DateTime end) async {
    final rows = await _dbHelper.rawQuery('''
      SELECT
        COUNT(DISTINCT ws.id) as workouts,
        COUNT(es.id) as sets,
        COALESCE(SUM($_volumeWeight * COALESCE(es.reps, 0)), 0) as volume,
        COALESCE(SUM(COALESCE(es.reps, 0)), 0) as reps
      FROM workout_sessions ws
      LEFT JOIN exercise_sets es
        ON es.workoutSessionId = ws.id AND es.isWarmup = 0
      LEFT JOIN exercises e ON es.exerciseId = e.id
      WHERE ws.isCompleted = 1 AND ws.date >= ? AND ws.date < ?
    ''', [start.toIso8601String(), end.toIso8601String()]);

    if (rows.isEmpty) return PeriodSummary.empty;
    final row = rows.first;
    return PeriodSummary(
      workouts: (row['workouts'] as num?)?.toInt() ?? 0,
      sets: (row['sets'] as num?)?.toInt() ?? 0,
      volumeKg: (row['volume'] as num?)?.toDouble() ?? 0,
      reps: (row['reps'] as num?)?.toInt() ?? 0,
    );
  }

  /// Leaves the sessions inside [deloadWeeks] out of a query on
  /// `workout_sessions ws`: their few, light sets are planned, and would
  /// drag a baseline. By day, as the coach does: a planned week starts on
  /// any weekday.
  static void _leaveOut(
    List<DeloadWindow> deloadWeeks,
    List<String> clauses,
    List<dynamic> args,
  ) {
    for (final week in deloadWeeks) {
      clauses.add('NOT (ws.date >= ? AND ws.date < ?)');
      args
        ..add(week.start.toIso8601String())
        ..add(week.end.toIso8601String());
    }
  }

  /// This calendar week against the previous one, both Monday-based.
  /// [deloadWeeks] mark which of the two was a deload week; the figures
  /// themselves stay whole.
  Future<WeekComparison> weekOverWeek({
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
  }) async {
    final thisWeekStart = startOfWeek(now ?? DateTime.now());
    final lastWeekStart = addDays(thisWeekStart, -7);
    final results = await Future.wait([
      periodSummary(thisWeekStart, addDays(thisWeekStart, 7)),
      periodSummary(lastWeekStart, thisWeekStart),
    ]);
    return WeekComparison(
      current: results[0],
      previous: results[1],
      currentIsDeload: isDeloadWeek(thisWeekStart, deloadWeeks),
      previousIsDeload: isDeloadWeek(lastWeekStart, deloadWeeks),
    );
  }

  /// Weekly training volume per muscle group, oldest week first.
  ///
  /// The split happens in Dart, not SQL: `exercises.muscleGroups` is a
  /// comma-joined TEXT column (the same precedent as WorkoutTemplate's
  /// exerciseIds), which SQLite has no way to expand into rows.
  Future<List<MuscleGroupWeek>> muscleGroupVolume({
    DateTime? startDate,
    DateTime? endDate,
    int maxWeeks = 12,
  }) async {
    final clauses = <String>[
      'ws.isCompleted = 1',
      'es.isWarmup = 0',
      'es.weight IS NOT NULL',
      'es.reps IS NOT NULL',
    ];
    final args = <dynamic>[];
    if (startDate != null) {
      clauses.add('ws.date >= ?');
      args.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      clauses.add('ws.date < ?');
      args.add(addDays(endDate, 1).toIso8601String());
    }

    // Bodyweight and assisted lifts count by sets, elsewhere: here they would
    // only be a colour in the legend and an empty week.
    clauses.add('$_volumeWeight * es.reps > 0');
    const from = '''
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      LEFT JOIN exercises e ON es.exerciseId = e.id
''';

    // Only the weeks that are shown are read: of years of workouts, a day of
    // the first of them is all that is needed.
    final first = (await _dbHelper.rawQuery('''
      SELECT MIN(day) AS day FROM (
        SELECT MIN(substr(ws.date, 1, 10)) AS day,
          date(substr(ws.date, 1, 10), 'weekday 0', '-6 days') AS week
        $from
        WHERE ${clauses.join(' AND ')}
        GROUP BY week
        ORDER BY week DESC
        LIMIT ?
      )
    ''', [...args, maxWeeks])).first['day'] as String?;
    if (first == null) return const [];

    // A group is spelled as it was the first time, in all of the range.
    final names = _MuscleGroupNames();
    for (final row in await _dbHelper.rawQuery('''
      SELECT e.muscleGroups
      $from
      WHERE ${clauses.join(' AND ')}
      GROUP BY es.exerciseId
      ORDER BY MIN(ws.date), MIN(es.id)
    ''', args)) {
      names.of(row['muscleGroups'] as String?);
    }

    clauses.add('ws.date >= ?');
    args.add(first);
    // Summed per lift and workout: single sets would be read here only to be
    // added up.
    final rows = await _dbHelper.rawQuery('''
      SELECT ws.date, e.muscleGroups,
        SUM($_volumeWeight * es.reps) as volume
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      LEFT JOIN exercises e ON es.exerciseId = e.id
      WHERE ${clauses.join(' AND ')}
      GROUP BY ws.id, es.exerciseId
      ORDER BY ws.date ASC, MIN(es.id) ASC
    ''', args);

    final byWeek = <int, Map<String, double>>{};
    final weekStarts = <int, DateTime>{};
    for (final row in rows) {
      final date = DateTime.parse(row['date'] as String);
      final volume = (row['volume'] as num).toDouble();
      final groups = names.of(row['muscleGroups'] as String?);
      // An exercise with no muscle groups tagged still represents work done,
      // so it is bucketed rather than dropped.
      final buckets = groups.isEmpty ? const ['Untagged'] : groups;

      final weekStart = startOfWeek(date);
      final key = epochDay(weekStart);
      weekStarts[key] = weekStart;
      final week = byWeek.putIfAbsent(key, () => <String, double>{});
      for (final group in buckets) {
        week[group] = (week[group] ?? 0) + volume;
      }
    }

    return [
      for (final key in byWeek.keys.toList()..sort())
        MuscleGroupWeek(
          weekStart: weekStarts[key]!,
          volumeByGroup: byWeek[key]!,
        ),
    ];
  }

  /// The latest personal records, newest first, read from the persisted flag.
  Future<List<PersonalRecordEntry>> personalRecordHistory({
    int limit = 5,
    int? exerciseId,
  }) async {
    final clauses = <String>['es.isPersonalRecord = 1', 'ws.isCompleted = 1'];
    final args = <dynamic>[];
    if (exerciseId != null) {
      clauses.add('es.exerciseId = ?');
      args.add(exerciseId);
    }
    args.add(limit);

    // LEFT JOIN so a record set logged against a since-deleted exercise still
    // appears, matching the CSV export's treatment of the same case.
    final rows = await _dbHelper.rawQuery('''
      SELECT e.name as exerciseName, es.weight, es.reps, es.timestamp,
        e.loadType, e.id as exerciseId
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      LEFT JOIN exercises e ON es.exerciseId = e.id
      WHERE ${clauses.join(' AND ')}
      ORDER BY es.timestamp DESC, es.id DESC
      LIMIT ?
    ''', args);

    return [
      for (final row in rows)
        PersonalRecordEntry(
          exerciseId: (row['exerciseId'] as num?)?.toInt(),
          exerciseName:
              (row['exerciseName'] as String?) ??
              AppLocale.l10n.commonDeletedExercise,
          weightKg: (row['weight'] as num?)?.toDouble() ?? 0,
          reps: (row['reps'] as num?)?.toInt(),
          date: DateTime.parse(row['timestamp'] as String),
          loadType: LoadType.fromStored(row['loadType']),
        ),
    ];
  }

  /// Volume per exercise category over the range, for the breakdown chart.
  Future<Map<String, double>> categoryVolume({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final clauses = <String>[
      'ws.isCompleted = 1',
      'es.isWarmup = 0',
      'es.weight IS NOT NULL',
      'es.reps IS NOT NULL',
    ];
    final args = <dynamic>[];
    if (startDate != null) {
      clauses.add('ws.date >= ?');
      args.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      clauses.add('ws.date < ?');
      args.add(addDays(endDate, 1).toIso8601String());
    }

    final rows = await _dbHelper.rawQuery('''
      SELECT COALESCE(c.name, 'Uncategorised') as categoryName,
             SUM($_volumeWeight * es.reps) as volume
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      LEFT JOIN exercises e ON es.exerciseId = e.id
      LEFT JOIN exercise_categories c ON e.categoryId = c.id
      WHERE ${clauses.join(' AND ')}
      GROUP BY categoryName
      ORDER BY volume DESC
    ''', args);

    return {
      for (final row in rows)
        row['categoryName'] as String: (row['volume'] as num?)?.toDouble() ?? 0,
    };
  }

  /// One row per completed workout in the (inclusive) range, oldest first —
  /// no bucketing, no grouping. The raw feed [groupWorkoutTotals] (trend
  /// chart) and [weeklyGoalAdherence] (consistency card) each bucket for
  /// themselves, so the query lives here exactly once.
  Future<List<WorkoutTotal>> workoutTotals({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final clauses = <String>['ws.isCompleted = 1'];
    final args = <dynamic>[];
    if (startDate != null) {
      clauses.add('ws.date >= ?');
      args.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      clauses.add('ws.date < ?');
      args.add(addDays(endDate, 1).toIso8601String());
    }

    final rows = await _dbHelper.rawQuery('''
      SELECT
        ws.date as date,
        COUNT(CASE WHEN es.isWarmup = 0 THEN es.id END) as sets,
        COALESCE(SUM(CASE WHEN es.isWarmup = 0
          THEN $_volumeWeight * COALESCE(es.reps, 0) ELSE 0 END), 0) as volume,
        COALESCE(SUM(CASE WHEN es.isWarmup = 0
          THEN COALESCE(es.reps, 0) ELSE 0 END), 0) as reps
      FROM workout_sessions ws
      LEFT JOIN exercise_sets es ON es.workoutSessionId = ws.id
      LEFT JOIN exercises e ON es.exerciseId = e.id
      WHERE ${clauses.join(' AND ')}
      GROUP BY ws.id
      ORDER BY ws.date ASC
    ''', args);

    return [
      for (final row in rows)
        WorkoutTotal(
          date: DateTime.parse(row['date'] as String),
          sets: (row['sets'] as num?)?.toInt() ?? 0,
          volumeKg: (row['volume'] as num?)?.toDouble() ?? 0,
          reps: (row['reps'] as num?)?.toInt() ?? 0,
        ),
    ];
  }

  /// How training over the range splits across muscle groups, relative to
  /// each other — flags groups that are getting disproportionately little or
  /// much work.
  ///
  /// Untagged exercises are dropped entirely rather than bucketed under some
  /// placeholder: unlike [muscleGroupVolume] (which is asking "how much work
  /// happened, broken down by tag"), this is asking "is any real muscle
  /// under-served", and an "Untagged" bucket isn't a muscle — folding it in
  /// would only distort the average every other group is judged against.
  ///
  /// [deloadWeeks] are left out: they cut the main lifts, not every muscle
  /// alike.
  Future<List<MuscleGroupBalance>> muscleGroupBalance({
    DateTime? startDate,
    DateTime? endDate,
    List<DeloadWindow> deloadWeeks = const [],
    double underTrainedThreshold = 0.5,
    double overTrainedThreshold = 1.5,
  }) async {
    final clauses = <String>['ws.isCompleted = 1', 'es.isWarmup = 0'];
    final args = <dynamic>[];
    if (startDate != null) {
      clauses.add('ws.date >= ?');
      args.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      clauses.add('ws.date < ?');
      args.add(addDays(endDate, 1).toIso8601String());
    }
    _leaveOut(deloadWeeks, clauses, args);

    // A bodyweight or timed-hold set (no weight logged) still counts as a
    // set of work toward the group; it just adds nothing to the volume.
    final rows = await _dbHelper.rawQuery('''
      SELECT e.muscleGroups, COUNT(es.id) as sets,
        COALESCE(SUM($_volumeWeight * COALESCE(es.reps, 0)), 0) as volume
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      LEFT JOIN exercises e ON es.exerciseId = e.id
      WHERE ${clauses.join(' AND ')}
      GROUP BY es.exerciseId
      ORDER BY MIN(es.id)
    ''', args);

    final names = _MuscleGroupNames();
    final byGroup = <String, ({int sets, double volume})>{};
    for (final row in rows) {
      final groups = names.of(row['muscleGroups'] as String?);
      if (groups.isEmpty) continue;

      final sets = (row['sets'] as num).toInt();
      final volume = (row['volume'] as num).toDouble();

      for (final group in groups) {
        final existing = byGroup[group];
        byGroup[group] = (
          sets: (existing?.sets ?? 0) + sets,
          volume: (existing?.volume ?? 0) + volume,
        );
      }
    }

    return classifyMuscleGroupBalance(
      byGroup,
      underTrainedThreshold: underTrainedThreshold,
      overTrainedThreshold: overTrainedThreshold,
    );
  }

  /// Adherence to the weekly workout goal, one entry per week, oldest first.
  ///
  /// The range defaults to everything since the earliest completed workout
  /// and always excludes the current, still-in-progress week — the
  /// dashboard's [WeeklyGoalSummary] already shows that week live, and a
  /// streak/adherence figure has no business judging a week that hasn't
  /// finished. Trimmed to the most recent [maxWeeks] so a long history
  /// doesn't make this card (or its chart) unbounded.
  ///
  /// Weeks are judged whole: a range starting mid-week still counts all the
  /// workouts of that week, and one ending mid-week leaves that week out.
  Future<List<WeeklyAdherence>> weeklyGoalAdherence({
    required int goal,
    DateTime? startDate,
    DateTime? endDate,
    int maxWeeks = 26,
    DateTime? now,
  }) async {
    final currentWeekStart = startOfWeek(now ?? DateTime.now());
    var rangeStart = startDate == null ? null : startOfWeek(startDate);
    if (rangeStart == null) {
      final first = (await _dbHelper.rawQuery(
        'SELECT MIN(date) AS date FROM workout_sessions WHERE isCompleted = 1',
      )).first['date'] as String?;
      if (first == null) return [];
      rangeStart = startOfWeek(DateTime.parse(first));
      // Weeks before these would be read only to be trimmed.
      final oldest = addDays(
          startOfWeek(endDate ?? currentWeekStart), -7 * (maxWeeks + 1));
      if (rangeStart.isBefore(oldest)) rangeStart = oldest;
    }
    final totals =
        await workoutTotals(startDate: rangeStart, endDate: endDate);
    // A range nobody trained in has nothing to judge.
    if (startDate != null && totals.isEmpty) return [];

    // The day after, so that a range ending on a Sunday keeps its last week.
    var rangeEndExclusive = endDate == null
        ? currentWeekStart
        : startOfWeek(addDays(endDate, 1));
    if (rangeEndExclusive.isAfter(currentWeekStart)) {
      rangeEndExclusive = currentWeekStart;
    }

    if (!rangeEndExclusive.isAfter(rangeStart)) return [];

    var weeks = buildWeeklyAdherence(
      totals,
      rangeStart: rangeStart,
      rangeEndExclusive: rangeEndExclusive,
      goal: goal,
    );

    if (weeks.length > maxWeeks) {
      weeks = weeks.sublist(weeks.length - maxWeeks);
    }
    return weeks;
  }

  /// Sets and volume grouped by rep-range training focus (strength /
  /// hypertrophy / endurance), every band present even when empty.
  ///
  /// The 5/12 cutoffs match [estimateOneRepMax]'s `maxMeaningfulReps` of 12,
  /// so "hypertrophy" here is exactly the rep range that formula still trusts.
  ///
  /// [deloadWeeks] are left out: their reps aren't the usual focus.
  Future<List<RepRangeSummary>> repRangeBreakdown({
    DateTime? startDate,
    DateTime? endDate,
    List<DeloadWindow> deloadWeeks = const [],
  }) async {
    final clauses = <String>[
      'ws.isCompleted = 1',
      'es.isWarmup = 0',
      'es.reps IS NOT NULL',
      'es.reps > 0',
    ];
    final args = <dynamic>[];
    if (startDate != null) {
      clauses.add('ws.date >= ?');
      args.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      clauses.add('ws.date < ?');
      args.add(addDays(endDate, 1).toIso8601String());
    }
    _leaveOut(deloadWeeks, clauses, args);

    final rows = await _dbHelper.rawQuery('''
      SELECT
        CASE
          WHEN $repsPerSideSql <= 5 THEN 'strength'
          WHEN $repsPerSideSql <= 12 THEN 'hypertrophy'
          ELSE 'endurance'
        END as band,
        COUNT(es.id) as sets,
        COALESCE(SUM($_volumeWeight * es.reps), 0) as volume
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      LEFT JOIN exercises e ON es.exerciseId = e.id
      WHERE ${clauses.join(' AND ')}
      GROUP BY band
    ''', args);

    final byBand = <String, ({int sets, double volume})>{
      for (final row in rows)
        row['band'] as String: (
          sets: (row['sets'] as num).toInt(),
          volume: (row['volume'] as num?)?.toDouble() ?? 0,
        ),
    };

    const bandKeys = {
      RepRangeBand.strength: 'strength',
      RepRangeBand.hypertrophy: 'hypertrophy',
      RepRangeBand.endurance: 'endurance',
    };

    return [
      for (final band in RepRangeBand.values)
        RepRangeSummary(
          band: band,
          sets: byBand[bandKeys[band]]?.sets ?? 0,
          volumeKg: byBand[bandKeys[band]]?.volume ?? 0,
        ),
    ];
  }

  /// Key lifts over 3, 6, and 12 months (Plan 13 A6, roadmap P4-M6), loaded
  /// with one SQL query across all lifts.
  Future<KeyLiftsReport> keyLifts({
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    List<int> pinnedIds = const [],
    double? bodyWeightKg,
  }) async {
    final at = now ?? DateTime.now();
    final dataset = await _workoutRepository.getKeyLiftsDataset(
      since: keyLiftsQuerySince(at),
      pinnedIds: pinnedIds,
    );
    return computeKeyLifts(
      exercises: dataset.exercises,
      sessionsByExercise: dataset.sessionsByExercise,
      firstWorkoutDate: dataset.firstWorkoutDate,
      now: at,
      deloadWeeks: deloadWeeks,
      pinnedIds: pinnedIds,
      bodyWeightKg: bodyWeightKg,
    );
  }
}

/// Everything the Analytics tab needs, loaded together so the tab makes one
/// round trip rather than five that each repaint independently.
class AnalyticsSnapshot {
  const AnalyticsSnapshot({
    required this.keyLifts,
    required this.weekComparison,
    required this.muscleGroupWeeks,
    required this.personalRecords,
    required this.categoryVolume,
    required this.workoutTotals,
    required this.muscleGroupBalance,
    required this.weeklyAdherence,
    required this.repRangeBreakdown,
    this.deloadWeeks = const [],
  });

  final KeyLiftsReport keyLifts;
  final WeekComparison weekComparison;
  final List<MuscleGroupWeek> muscleGroupWeeks;
  final List<PersonalRecordEntry> personalRecords;
  final Map<String, double> categoryVolume;

  /// The raw per-workout feed behind the long-term trend chart.
  final List<WorkoutTotal> workoutTotals;
  final List<MuscleGroupBalance> muscleGroupBalance;
  final List<WeeklyAdherence> weeklyAdherence;
  final List<RepRangeSummary> repRangeBreakdown;

  /// The weeks the snapshot was built with, planned and detected.
  final List<DeloadWindow> deloadWeeks;

  /// What the balance and rep-range cards left out of the range.
  DeloadShare get deloadShare => DeloadShare.of(workoutTotals, deloadWeeks);

  static Future<AnalyticsSnapshot> load(
    AnalyticsService service, {
    DateTime? startDate,
    DateTime? endDate,
    required int weeklyGoal,
    List<DeloadWindow> deloadWeeks = const [],
    List<int> pinnedKeyLiftIds = const [],
    double? bodyWeightKg,
  }) async {
    final results = await Future.wait([
      service.keyLifts(
          deloadWeeks: deloadWeeks,
          pinnedIds: pinnedKeyLiftIds,
          bodyWeightKg: bodyWeightKg),
      service.weekOverWeek(deloadWeeks: deloadWeeks),
      service.muscleGroupVolume(startDate: startDate, endDate: endDate),
      service.personalRecordHistory(),
      service.categoryVolume(startDate: startDate, endDate: endDate),
      service.workoutTotals(startDate: startDate, endDate: endDate),
      service.muscleGroupBalance(
          startDate: startDate, endDate: endDate, deloadWeeks: deloadWeeks),
      // Deliberately not scoped to the tab's startDate/endDate filter: like
      // weekOverWeek and personalRecordHistory above, adherence is inherently
      // a rolling "how am I doing lately" figure (capped at maxWeeks weeks,
      // always excluding the still-open current week), not a snapshot of an
      // arbitrary picked range. A deload week counts as the trained week it
      // is: showing up is what this measures.
      service.weeklyGoalAdherence(goal: weeklyGoal),
      service.repRangeBreakdown(
          startDate: startDate, endDate: endDate, deloadWeeks: deloadWeeks),
    ]);
    return AnalyticsSnapshot(
      keyLifts: results[0] as KeyLiftsReport,
      weekComparison: results[1] as WeekComparison,
      muscleGroupWeeks: results[2] as List<MuscleGroupWeek>,
      personalRecords: results[3] as List<PersonalRecordEntry>,
      categoryVolume: results[4] as Map<String, double>,
      workoutTotals: results[5] as List<WorkoutTotal>,
      muscleGroupBalance: results[6] as List<MuscleGroupBalance>,
      weeklyAdherence: results[7] as List<WeeklyAdherence>,
      repRangeBreakdown: results[8] as List<RepRangeSummary>,
      deloadWeeks: deloadWeeks,
    );
  }
}

/// Reads the comma-joined `muscleGroups` column for one query.
///
/// The groups are typed by hand, so "chest" and "Chest" are the same muscle:
/// the first spelling met names them all.
class _MuscleGroupNames {
  final Map<String, String> _spelling = {};

  List<String> of(String? stored) => {
        for (final group in stored?.split(',') ?? const <String>[])
          if (group.trim().isNotEmpty)
            _spelling.putIfAbsent(
                group.trim().toLowerCase(), () => group.trim()),
      }.toList();
}
