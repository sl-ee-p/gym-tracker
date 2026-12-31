// Plan 13 A3: deleting a set from a past workout in one transaction with
// table-by-table Undo, PR recalculation, rating & superset cleanup, rollback
// atomicity, coach report round-trip, and duration/date-span helpers.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/workout_session.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/services/database_consistency.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/utils/workout_span.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final repo = WorkoutRepository();
  late int bench;
  late int row;
  late int curl;

  Future<int> addWorkout(DateTime date, {int? duration = 60}) =>
      db.insert('workout_sessions', {
        'date': date.toIso8601String(),
        'isCompleted': 1,
        'duration': duration,
      });

  Future<int> addSet(
    int workoutId,
    int exerciseId,
    int setNumber,
    double weight,
    int reps, {
    required DateTime timestamp,
    bool isWarmup = false,
  }) => db.insert('exercise_sets', {
    'workoutSessionId': workoutId,
    'exerciseId': exerciseId,
    'setNumber': setNumber,
    'weight': weight,
    'reps': reps,
    'timestamp': timestamp.toIso8601String(),
    'isWarmup': isWarmup ? 1 : 0,
  });

  Future<int> addFeedback(int workoutId, int exerciseId, DateTime date) =>
      db.insert('coach_feedback', {
        'workoutSessionId': workoutId,
        'exerciseId': exerciseId,
        'date': date.toIso8601String(),
        'action': 'add',
        'weightKg': 70.0,
        'repsMin': 6,
        'repsMax': 8,
        'rating': 1,
      });

  Future<void> addGroup(int workoutId, List<int> exerciseIds) async {
    final anchor = exerciseIds.first;
    for (var i = 0; i < exerciseIds.length; i++) {
      await db.insert('workout_exercise_groups', {
        'workoutSessionId': workoutId,
        'exerciseId': exerciseIds[i],
        'groupId': anchor,
        'groupOrder': i,
      });
    }
  }

  Future<Map<int, int>> recordFlags() async => {
    for (final r in await db.query('exercise_sets', orderBy: 'id'))
      r['id'] as int: r['isPersonalRecord'] as int,
  };

  Future<Map<String, List<Map<String, Object?>>>> dump() async => {
    for (final table in DatabaseHelper.dataTables)
      table: await db.query(table, orderBy: 'id'),
  };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_past_set_delete');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    final exercises = await db.query('exercises', orderBy: 'id', limit: 3);
    bench = exercises[0]['id'] as int;
    row = exercises[1]['id'] as int;
    curl = exercises[2]['id'] as int;
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test('delete middle set and undo is identical table-by-table', () async {
    final day1 = DateTime(2026, 12, 1, 18);
    final day2 = DateTime(2026, 12, 3, 18);
    final w1 = await addWorkout(day1);
    final w2 = await addWorkout(day2);
    await addSet(w1, bench, 1, 60, 8, timestamp: day1.add(const Duration(minutes: 1)));
    final s1 = await addSet(w2, bench, 1, 70, 8, timestamp: day2.add(const Duration(minutes: 1)));
    final s2 = await addSet(w2, bench, 2, 75, 8, timestamp: day2.add(const Duration(minutes: 3)));
    final s3 = await addSet(w2, bench, 3, 72.5, 8, timestamp: day2.add(const Duration(minutes: 5)));
    await addSet(w2, row, 1, 50, 10, timestamp: day2.add(const Duration(minutes: 6)));
    await addFeedback(w2, bench, day2.add(const Duration(minutes: 10)));
    await addGroup(w2, [bench, row]);
    await repo.recalculateAllPersonalRecords();

    final beforeDump = await dump();
    final beforeWorkout = (await repo.captureWorkout(w2)).tables;

    final deleted = await repo.deleteSetFromHistory(s2);
    expect(deleted.setId, s2);

    // Remaining sets renumbered cleanly; rating & group kept because working sets remain.
    final remaining = await db.query(
      'exercise_sets',
      where: 'workoutSessionId = ? AND exerciseId = ?',
      whereArgs: [w2, bench],
      orderBy: 'setNumber',
    );
    expect(remaining.map((r) => (r['id'], r['setNumber'])), [(s1, 1), (s3, 2)]);
    expect(await db.query('coach_feedback'), hasLength(1));
    expect(await db.query('workout_exercise_groups'), hasLength(2));
    expect((await DatabaseConsistency.check(db)).isClean, isTrue);

    await repo.restoreDeletedPastSet(deleted);
    expect(await dump(), beforeDump);
    expect((await repo.captureWorkout(w2)).tables, beforeWorkout);
  });

  test('deleting last working set removes rating and dissolves 2-member superset, undo restores exact ids', () async {
    final day = DateTime(2026, 12, 3, 18);
    final w = await addWorkout(day);
    final sBench = await addSet(w, bench, 1, 70, 8, timestamp: day.add(const Duration(minutes: 1)));
    await addSet(w, row, 1, 50, 10, timestamp: day.add(const Duration(minutes: 3)));
    await addFeedback(w, bench, day.add(const Duration(minutes: 10)));
    await addFeedback(w, row, day.add(const Duration(minutes: 11)));
    await addGroup(w, [bench, row]);
    await repo.recalculateAllPersonalRecords();

    final beforeDump = await dump();

    final deleted = await repo.deleteSetFromHistory(sBench);
    expect(deleted.deletedFeedback, hasLength(1));
    expect(deleted.priorGroupRows, hasLength(2));

    // Only row's feedback remains; the 2-member superset dissolved completely.
    final remainingFeedback = await db.query('coach_feedback');
    expect(remainingFeedback, hasLength(1));
    expect(remainingFeedback.single['exerciseId'], row);
    expect(await db.query('workout_exercise_groups'), isEmpty);
    expect((await DatabaseConsistency.check(db)).isClean, isTrue);

    await repo.restoreDeletedPastSet(deleted);
    expect(await dump(), beforeDump);
  });

  test('deleting last working set with a warmup remaining removes rating and group, undo restores exact ids', () async {
    final day = DateTime(2026, 12, 3, 18);
    final w = await addWorkout(day);
    final warmup = await addSet(
      w,
      bench,
      1,
      40,
      8,
      timestamp: day.add(const Duration(minutes: 1)),
      isWarmup: true,
    );
    final working = await addSet(
      w,
      bench,
      2,
      80,
      8,
      timestamp: day.add(const Duration(minutes: 3)),
    );
    await addSet(w, row, 1, 50, 10, timestamp: day.add(const Duration(minutes: 5)));
    await addFeedback(w, bench, day.add(const Duration(minutes: 10)));
    await addGroup(w, [bench, row]);
    await repo.recalculateAllPersonalRecords();

    final beforeDump = await dump();

    final deleted = await repo.deleteSetFromHistory(working);
    final benchSets = await db.query(
      'exercise_sets',
      where: 'workoutSessionId = ? AND exerciseId = ?',
      whereArgs: [w, bench],
    );
    expect(benchSets.single['id'], warmup);
    expect(benchSets.single['setNumber'], 1);
    expect(await db.query('coach_feedback'), isEmpty);
    expect(await db.query('workout_exercise_groups'), isEmpty);

    await repo.restoreDeletedPastSet(deleted);
    expect(await dump(), beforeDump);
  });

  test('3-exercise superset re-anchors on anchor delete and reorders on middle/last delete, undo restores exact ids', () async {
    final day = DateTime(2026, 12, 3, 18);
    final w = await addWorkout(day);
    final sA = await addSet(w, bench, 1, 70, 8, timestamp: day.add(const Duration(minutes: 1)));
    final sB = await addSet(w, row, 1, 50, 10, timestamp: day.add(const Duration(minutes: 2)));
    final sC = await addSet(w, curl, 1, 15, 12, timestamp: day.add(const Duration(minutes: 3)));
    await addGroup(w, [bench, row, curl]);
    await repo.recalculateAllPersonalRecords();

    final beforeDump = await dump();

    // Anchor (bench) removed -> row becomes anchor, orders become 0, 1.
    final delA = await repo.deleteSetFromHistory(sA);
    var groups = await repo.getWorkoutExerciseGroups(w);
    expect(
      groups.map((g) => (g.exerciseId, g.groupId, g.groupOrder)),
      [(row, row, 0), (curl, row, 1)],
    );
    await repo.restoreDeletedPastSet(delA);
    expect(await dump(), beforeDump);

    // Middle (row) removed -> bench stays anchor, curl becomes order 1.
    final delB = await repo.deleteSetFromHistory(sB);
    groups = await repo.getWorkoutExerciseGroups(w);
    expect(
      groups.map((g) => (g.exerciseId, g.groupId, g.groupOrder)),
      [(bench, bench, 0), (curl, bench, 1)],
    );
    await repo.restoreDeletedPastSet(delB);
    expect(await dump(), beforeDump);

    // Last (curl) removed -> bench and row keep anchor bench, orders 0, 1.
    final delC = await repo.deleteSetFromHistory(sC);
    groups = await repo.getWorkoutExerciseGroups(w);
    expect(
      groups.map((g) => (g.exerciseId, g.groupId, g.groupOrder)),
      [(bench, bench, 0), (row, bench, 1)],
    );
    await repo.restoreDeletedPastSet(delC);
    expect(await dump(), beforeDump);
  });

  test('record passes to next best set on delete and returns on undo (across workouts, same workout, first set, and assisted)', () async {
    final d1 = DateTime(2026, 12, 1, 18);
    final d2 = DateTime(2026, 12, 2, 18);
    final d3 = DateTime(2026, 12, 3, 18);
    final w1 = await addWorkout(d1);
    final w2 = await addWorkout(d2);
    final w3 = await addWorkout(d3);

    final first = await addSet(w1, bench, 1, 60, 8, timestamp: d1.add(const Duration(minutes: 1)));
    final peak = await addSet(w2, bench, 1, 80, 8, timestamp: d2.add(const Duration(minutes: 1)));
    final sameWorkoutNext = await addSet(w2, bench, 2, 75, 8, timestamp: d2.add(const Duration(minutes: 3)));
    final later = await addSet(w3, bench, 1, 70, 8, timestamp: d3.add(const Duration(minutes: 1)));
    await repo.recalculateAllPersonalRecords();

    expect((await recordFlags())[first], 0, reason: 'first set has nothing to beat');
    expect((await recordFlags())[peak], 1);
    expect((await recordFlags())[sameWorkoutNext], 0);
    expect((await recordFlags())[later], 0);

    // Deleting peak promotes sameWorkoutNext (75×8).
    final deletedPeak = await repo.deleteSetFromHistory(peak);
    expect((await recordFlags())[sameWorkoutNext], 1);
    expect((await recordFlags())[later], 0);

    // Deleting sameWorkoutNext too promotes later (70×8).
    final deletedSecond = await repo.deleteSetFromHistory(sameWorkoutNext);
    expect((await recordFlags())[later], 1);

    // Undoing in reverse restores every PR flag identically.
    await repo.restoreDeletedPastSet(deletedSecond);
    expect((await recordFlags())[sameWorkoutNext], 1);
    expect((await recordFlags())[later], 0);

    await repo.restoreDeletedPastSet(deletedPeak);
    expect((await recordFlags())[peak], 1);
    expect((await recordFlags())[sameWorkoutNext], 0);
    expect((await recordFlags())[later], 0);

    // Deleting the very first set demotes peak (now first set ever), undo restores it.
    final deletedFirst = await repo.deleteSetFromHistory(first);
    expect((await recordFlags())[peak], 0);
    await repo.restoreDeletedPastSet(deletedFirst);
    expect((await recordFlags())[peak], 1);

    // Assisted lift: less assistance is harder (PR).
    final catId = (await db.query('exercise_categories', limit: 1)).single['id'];
    final dip = await db.insert('exercises', {
      'name': 'Assisted Dip Test',
      'categoryId': catId,
      'loadType': 'assisted',
    });
    await addSet(w1, dip, 1, 30, 8, timestamp: d1.add(const Duration(minutes: 10)));
    final dipPeak = await addSet(w2, dip, 1, 10, 8, timestamp: d2.add(const Duration(minutes: 10)));
    final dipLater = await addSet(w3, dip, 1, 20, 8, timestamp: d3.add(const Duration(minutes: 10)));
    await repo.recalculateAllPersonalRecords();
    expect((await recordFlags())[dipPeak], 1);
    expect((await recordFlags())[dipLater], 0);

    final deletedDip = await repo.deleteSetFromHistory(dipPeak);
    expect((await recordFlags())[dipLater], 1);
    await repo.restoreDeletedPastSet(deletedDip);
    expect((await recordFlags())[dipPeak], 1);
    expect((await recordFlags())[dipLater], 0);
  });

  test('undo in a workout moved meanwhile puts the set at its new date', () async {
    final start = DateTime(2026, 12, 1, 18);
    final workout = await addWorkout(start);
    final only = await addSet(
      workout, bench, 1, 60, 8,
      timestamp: start.add(const Duration(minutes: 5)),
    );
    await addSet(
      workout, row, 1, 50, 8,
      timestamp: start.add(const Duration(minutes: 9)),
    );
    await addFeedback(workout, bench, start.add(const Duration(minutes: 6)));

    final deleted = await repo.deleteSetFromHistory(only);
    final moved = DateTime(2026, 11, 20, 7);
    await repo.moveWorkout(workout, moved);
    await repo.restoreDeletedPastSet(deleted);

    final set = (await db.query('exercise_sets',
        where: 'id = ?', whereArgs: [only])).single;
    expect(set['timestamp'],
        moved.add(const Duration(minutes: 5)).toIso8601String());
    final rating = (await db.query('coach_feedback')).single;
    expect(rating['date'],
        moved.add(const Duration(minutes: 6)).toIso8601String());
  });

  test('transaction atomicity: failure mid-delete or mid-undo leaves all tables unchanged', () async {
    final day1 = DateTime(2026, 12, 1, 18);
    final day2 = DateTime(2026, 12, 3, 18);
    final w1 = await addWorkout(day1);
    final w2 = await addWorkout(day2);
    await addSet(w1, bench, 1, 60, 8, timestamp: day1.add(const Duration(minutes: 1)));
    final sBench = await addSet(w2, bench, 1, 80, 8, timestamp: day2.add(const Duration(minutes: 1)));
    await addSet(w2, row, 1, 50, 10, timestamp: day2.add(const Duration(minutes: 2)));
    await addFeedback(w2, bench, day2.add(const Duration(minutes: 5)));
    await addGroup(w2, [bench, row]);
    await repo.recalculateAllPersonalRecords();

    final before = await dump();

    // 1. Fail on coach_feedback delete (after exercise_sets row is already deleted).
    await db.execute(
      'CREATE TRIGGER fail_feedback BEFORE DELETE ON coach_feedback '
      "BEGIN SELECT RAISE(ABORT, 'feedback-boom'); END",
    );
    await expectLater(
      repo.deleteSetFromHistory(sBench),
      throwsA(isA<DatabaseException>()),
    );
    expect(await dump(), before);
    await db.execute('DROP TRIGGER fail_feedback');

    // 2. Fail on workout_exercise_groups delete (after set AND feedback deleted).
    await db.execute(
      'CREATE TRIGGER fail_groups BEFORE DELETE ON workout_exercise_groups '
      "BEGIN SELECT RAISE(ABORT, 'groups-boom'); END",
    );
    await expectLater(
      repo.deleteSetFromHistory(sBench),
      throwsA(isA<DatabaseException>()),
    );
    expect(await dump(), before);
    await db.execute('DROP TRIGGER fail_groups');

    // 3. Fail on PR update (last step of transaction).
    await db.execute(
      'CREATE TRIGGER fail_pr BEFORE UPDATE ON exercise_sets '
      "BEGIN SELECT RAISE(ABORT, 'pr-boom'); END",
    );
    await expectLater(
      repo.deleteSetFromHistory(sBench),
      throwsA(isA<DatabaseException>()),
    );
    expect(await dump(), before);
    await db.execute('DROP TRIGGER fail_pr');

    // 4. Succeed with delete, then fail mid-Undo on coach_feedback insert.
    final deleted = await repo.deleteSetFromHistory(sBench);
    final afterDelete = await dump();
    await db.execute(
      'CREATE TRIGGER fail_undo_feedback BEFORE INSERT ON coach_feedback '
      "BEGIN SELECT RAISE(ABORT, 'undo-boom'); END",
    );
    await expectLater(
      repo.restoreDeletedPastSet(deleted),
      throwsA(isA<DatabaseException>()),
    );
    expect(await dump(), afterDelete);
    await db.execute('DROP TRIGGER fail_undo_feedback');

    // Clean undo succeeds after trigger removed.
    await repo.restoreDeletedPastSet(deleted);
    expect(await dump(), before);
  });

  test('coach report, deload weeks, and review sessions after delete + undo equal before', () async {
    final exercises = [
      for (final r in await db.query('exercises', orderBy: 'id', limit: 3))
        Exercise.fromMap(r),
    ];
    final lift = exercises.first;

    // 5 sessions over recent weeks so Coach produces a concrete suggestion,
    // plus a coach rating on the latest session (single working set on the
    // latest session, plus another lift's set so the workout isn't empty).
    final now = DateTime.now();
    late int latestSetId;
    for (var i = 0; i < 5; i++) {
      final date = DateTime(now.year, now.month, now.day - (14 - i * 3), 18);
      final wid = await addWorkout(date);
      final weight = 70.0 + i * 2.5;
      final s1 = await addSet(wid, lift.id!, 1, weight, 8, timestamp: date.add(const Duration(minutes: 1)));
      if (i < 4) {
        await addSet(wid, lift.id!, 2, weight, 8, timestamp: date.add(const Duration(minutes: 4)));
      } else {
        latestSetId = s1;
        await addSet(wid, exercises[1].id!, 1, 50, 10, timestamp: date.add(const Duration(minutes: 4)));
        await addFeedback(wid, lift.id!, date.add(const Duration(minutes: 10)));
      }
    }
    await repo.recalculateAllPersonalRecords();

    final service = CoachService();
    final workouts = WorkoutProvider();
    await workouts.initialize();
    final coach = CoachProvider();

    void syncCoach() => coach.update(
      unit: 'kg',
      defaultBarWeightKg: 20,
      enabled: true,
      historyVersion: workouts.historyVersion,
      exercises: exercises,
    );

    Future<CoachReport> loadReport() async {
      syncCoach();
      coach.reportFor(lift);
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        final r = coach.reportFor(lift);
        if (r != null) return r;
      }
      throw StateError('Coach report did not load');
    }

    String describe(CoachReport r) => [
      r.status.name,
      r.exposures,
      r.range.lo,
      r.range.hi,
      r.step,
      r.suggestion?.action.name,
      r.suggestion?.weightKg,
      r.suggestion?.repsMin,
      r.suggestion?.repsMax,
      r.suggestion?.reasons
          .map(
            (e) =>
                '${e.code.name}:${e.weight}:${e.reps}:${e.target}:${e.sessions}:${e.percent}:${e.direction}',
          )
          .join(','),
    ].join('|');

    final fixedNow = DateTime(now.year, now.month, now.day, 20);
    final beforeAnalysis = await service.analyse(
      lift,
      unit: 'kg',
      defaultBarWeightKg: 20,
      now: fixedNow,
    );
    final beforeReport = await loadReport();
    final beforeSessions = await service.recentSessions(now: fixedNow);
    final beforeRecords = await service.recentRecords(now: fixedNow);
    final beforeDeloads = await service.detectedDeloadWeeks();
    final versionBefore = workouts.historyVersion;

    // Delete the only working set of lift in the latest workout -> removes the
    // session's exposure AND its coach_feedback rating, changing the coach report!
    final deleted = await workouts.deleteSetFromHistory(latestSetId);
    expect(workouts.historyVersion, greaterThan(versionBefore));
    final versionAfterDelete = workouts.historyVersion;

    final midAnalysis = await service.analyse(
      lift,
      unit: 'kg',
      defaultBarWeightKg: 20,
      now: fixedNow,
    );
    expect(
      describe(midAnalysis.report),
      isNot(describe(beforeAnalysis.report)),
      reason: 'deleting the latest rated exposure must change the coach report',
    );
    expect(midAnalysis.report.exposures, beforeAnalysis.report.exposures - 1);

    syncCoach();
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      coach.reportFor(lift);
    }

    // Undo restores everything (set + rating + PRs) and bumps historyVersion again.
    await workouts.restoreDeletedPastSet(deleted);
    expect(workouts.historyVersion, greaterThan(versionAfterDelete));

    final afterAnalysis = await service.analyse(
      lift,
      unit: 'kg',
      defaultBarWeightKg: 20,
      now: fixedNow,
    );
    syncCoach();
    for (var i = 0; i < 30; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      coach.reportFor(lift);
    }
    final afterReport = coach.reportFor(lift)!;
    final afterSessions = await service.recentSessions(now: fixedNow);
    final afterRecords = await service.recentRecords(now: fixedNow);
    final afterDeloads = await service.detectedDeloadWeeks();

    expect(describe(afterAnalysis.report), describe(beforeAnalysis.report));
    expect(afterAnalysis.confidence.level, beforeAnalysis.confidence.level);
    expect(describe(afterReport), describe(beforeReport));
    expect(afterSessions.length, beforeSessions.length);
    expect(afterSessions.last.workingSets, beforeSessions.last.workingSets);
    expect(afterRecords.length, beforeRecords.length);
    expect(afterDeloads, beforeDeloads);
  });

  test('deleting a light set changes detected deload weeks and undo restores them', () async {
    final baseMonday = DateTime(2026, 10, 5, 18); // Monday
    final lifts = [bench, row, curl];

    // 4 normal weeks at 100 kg × 8 for all 3 lifts.
    for (var week = 0; week < 4; week++) {
      final d = baseMonday.add(Duration(days: week * 7));
      final wid = await addWorkout(d);
      for (final lift in lifts) {
        await addSet(wid, lift, 1, 100, 8, timestamp: d.add(const Duration(minutes: 1)));
        await addSet(wid, lift, 2, 100, 8, timestamp: d.add(const Duration(minutes: 3)));
      }
    }

    // Week 5: light session (60 kg × 6) for all 3 lifts -> detected as a deload week.
    final deloadDay = baseMonday.add(const Duration(days: 28));
    final deloadWorkout = await addWorkout(deloadDay);
    late int curlLightSetId;
    for (final lift in lifts) {
      final sid = await addSet(
        deloadWorkout,
        lift,
        1,
        60,
        6,
        timestamp: deloadDay.add(const Duration(minutes: 1)),
      );
      if (lift == curl) curlLightSetId = sid;
    }
    await repo.recalculateAllPersonalRecords();

    final service = CoachService();
    final beforeDeloads = await service.detectedDeloadWeeks();
    expect(beforeDeloads, hasLength(1));

    // Delete curl's light set -> only 2 light lifts left (< minLightLifts 3) -> no deload week.
    final deleted = await repo.deleteSetFromHistory(curlLightSetId);
    expect(await service.detectedDeloadWeeks(), isEmpty);

    // Undo restores curl's light set -> detected deload week returns identically.
    await repo.restoreDeletedPastSet(deleted);
    expect(await service.detectedDeloadWeeks(), beforeDeloads);
  });

  test('setsSpan and workoutSpan reflect duration edits and date-end interaction', () {
    final start = DateTime(2026, 12, 1, 18, 0);
    ExerciseSet setAt(int minutesOffset) => ExerciseSet(
      workoutSessionId: 1,
      exerciseId: bench,
      setNumber: 1,
      weight: 60,
      reps: 8,
      timestamp: start.add(Duration(minutes: minutesOffset)),
    );

    final noDuration = WorkoutSession(date: start, isCompleted: true);
    expect(setsSpan(noDuration, const []), Duration.zero);
    expect(setsSpan(noDuration, [setAt(5), setAt(45)]), const Duration(minutes: 45));
    // Clock skew: a set stamped before start still measures earliest..latest.
    expect(setsSpan(noDuration, [setAt(-10), setAt(45)]), const Duration(minutes: 55));

    // Lengthening duration extends workoutSpan past the sets, moving workout end.
    final short = noDuration.copyWith(duration: const Duration(minutes: 30));
    final long = noDuration.copyWith(duration: const Duration(hours: 3));
    expect(workoutSpan(short, [setAt(20)]), const Duration(minutes: 30));
    expect(workoutSpan(long, [setAt(20)]), const Duration(hours: 3));
  });
}
