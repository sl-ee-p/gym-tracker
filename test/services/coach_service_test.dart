// CoachService against real SQLite (sqflite_common_ffi), like the other
// repository tests: only completed workouts and working sets reach the
// engine, and the exercise's settings pick the rounding.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/confidence.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/workout_session.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Counts the reads of the whole history; the first [failures] throw.
class _CountingRepository extends WorkoutRepository {
  int reads = 0;
  int failures = 0;

  /// The reads of one lift by itself.
  int single = 0;

  @override
  Future<List<Map<String, dynamic>>> getExerciseProgressData(
    int exerciseId, {
    DateTime? startDate,
    DateTime? endDate,
  }) {
    single++;
    return super.getExerciseProgressData(
      exerciseId,
      startDate: startDate,
      endDate: endDate,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getCoachWorkingSets() async {
    reads++;
    if (failures-- > 0) throw StateError('no database');
    return super.getCoachWorkingSets();
  }
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final repo = WorkoutRepository();
  final day0 = DateTime(2026, 9, 1, 18);

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_coach_test');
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

  /// One workout [day] days after day 0 with [sets] for exercise 1.
  /// Returns the workout id.
  Future<int> log(
    int day,
    List<(double, int, bool)> sets, {
    bool completed = true,
    int exerciseId = 1,
  }) async {
    final date = day0.add(Duration(days: day));
    final workoutId = await repo.insertWorkout(
      WorkoutSession(date: date, name: 'Push', isCompleted: completed),
    );
    var n = 1;
    for (final (w, r, warmup) in sets) {
      await repo.insertSet(
        ExerciseSet(
          workoutSessionId: workoutId,
          exerciseId: exerciseId,
          setNumber: n,
          weight: w,
          reps: r,
          isWarmup: warmup,
          timestamp: date.add(Duration(minutes: n++)),
        ),
      );
    }
    return workoutId;
  }

  Future<void> rate(
    int workoutId,
    int day,
    CoachRating rating, {
    int exerciseId = 1,
    double weightKg = 90,
  }) => repo.upsertCoachFeedback(
    workoutSessionId: workoutId,
    exerciseId: exerciseId,
    feedback: CoachFeedback(
      date: day0.add(Duration(days: day)),
      action: CoachAction.addWeight,
      weightKg: weightKg,
      repsMin: 6,
      repsMax: 8,
      rating: rating,
    ),
  );

  Exercise machine() => Exercise(id: 1, name: 'Chest Press', categoryId: 1);

  test('three completed workouts give a learned suggestion', () async {
    await log(0, [(40, 10, true), (85, 8, false), (85, 7, false)]);
    await log(7, [(40, 10, true), (87.5, 8, false), (87.5, 7, false)]);
    await log(14, [(40, 10, true), (90, 8, false), (90, 7, false)]);

    final report = await CoachService().reportFor(
      machine(),
      unit: 'kg',
      defaultBarWeightKg: 20,
      now: day0.add(const Duration(days: 17)),
    );

    expect(report.status, CoachStatus.progressing);
    expect(report.exposures, 3);
    expect(report.range.toString(), '6-8');
    expect(report.suggestion!.action, CoachAction.addWeight);
    expect(report.suggestion!.weight, 92.5);
  });

  test('the workout in progress and warm-ups are ignored', () async {
    await log(0, [(85, 8, false), (85, 7, false)]);
    await log(7, [(100, 3, false)], completed: false);
    await log(8, [(20, 12, true)]);

    final report = await CoachService().reportFor(
      machine(),
      unit: 'kg',
      defaultBarWeightKg: 20,
      now: day0.add(const Duration(days: 9)),
    );

    expect(report.status, CoachStatus.baseline);
    expect(report.exposures, 1);
    expect(report.suggestion!.weight, 85);
  });

  test('lb display converts the suggestion', () async {
    for (var i = 0; i < 3; i++) {
      await log(i * 7, [(100 / coachLbsPerKg, 8, false)]);
    }
    final report = await CoachService().reportFor(
      machine(),
      unit: 'lbs',
      defaultBarWeightKg: 20,
      now: day0.add(const Duration(days: 17)),
    );
    expect(report.suggestion!.weight, 105);
  });

  test('timed and unweighted exercises are unsupported', () async {
    final service = CoachService();
    for (final e in [
      Exercise(id: 1, name: 'Plank', categoryId: 1, isTimeBased: true),
      Exercise(id: 1, name: 'Push-up', categoryId: 1, isWeightBased: false),
    ]) {
      final r = await service.reportFor(e, unit: 'kg', defaultBarWeightKg: 20);
      expect(r.status, CoachStatus.unsupported, reason: e.name);
    }
  });

  test(
    'recent sessions: completed, inside the window, warm-ups ignored',
    () async {
      final now = day0.add(const Duration(days: 60));
      await log(1, [(80, 8, false)]); // 59 days before now: outside
      await log(10, [(80, 8, false)], exerciseId: 2);
      await log(10, [(60, 8, false)]); // same day, another workout
      await log(20, [(40, 10, true)], exerciseId: 3); // warm-ups only
      await log(30, [(85, 8, false)], completed: false);
      await log(40, [
        (40, 10, true),
        (85, 8, false),
        (85, 7, false),
      ], exerciseId: 4);

      final sessions = await CoachService(repository: repo)
          .recentSessions(now: now);
      expect(sessions.map((s) => s.workingSets), [
        {2: 1},
        {1: 1},
        {4: 2},
      ]);
      expect(sessions.every((s) => s.workoutId != null), isTrue);
      expect(sessions.first.name, 'Push');
      expect(sessions.last.date, day0.add(const Duration(days: 40)));
    },
  );

  test('personal records since a date: completed workouts only', () async {
    await log(1, [(80, 8, false)]); // before the date
    await log(10, [(85, 8, false), (40, 10, true)]);
    await log(12, [(90, 8, false)], completed: false);
    await repo.recalculatePersonalRecords(1);

    final records = await repo.getPersonalRecordsSince(
      day0.add(const Duration(days: 5)),
    );
    expect(records.map((r) => (r['weight'], r['reps'])), [(85.0, 8)]);

    final week = await CoachService(repository: repo)
        .recentRecords(now: day0.add(const Duration(days: 20)));
    // The first set ever has nothing to beat, so it isn't a "New best".
    expect(week.map((r) => (r.weightKg, r.reps)), [(85.0, 8)]);
    expect(week.single.date, day0.add(const Duration(days: 10)));
  });

  test('exposuresFromRows groups by workout and drops warm-ups', () {
    final rows = [
      {
        'workoutId': 1,
        'workoutDate': '2026-09-01T18:00:00.000',
        'weight': 20.0,
        'reps': 10,
        'isWarmup': 1,
      },
      {
        'workoutId': 1,
        'workoutDate': '2026-09-01T18:00:00.000',
        'weight': 80.0,
        'reps': 8,
        'isWarmup': 0,
      },
      {
        'workoutId': 2,
        'workoutDate': '2026-09-05T18:00:00.000',
        'weight': 82.5,
        'reps': 7,
        'isWarmup': 0,
      },
    ];
    final exposures = CoachService.exposuresFromRows(rows);
    expect(exposures, hasLength(2));
    expect(exposures.first.sets.single.weightKg, 80);
    expect(exposures.last.date, DateTime(2026, 9, 5, 18));
  });

  group('feedback', () {
    Future<CoachReport> report() => CoachService().reportFor(
      machine(),
      unit: 'kg',
      defaultBarWeightKg: 20,
      now: day0.add(const Duration(days: 17)),
    );

    Future<int> climb() async {
      await log(0, [(85, 8, false), (85, 7, false)]);
      await log(7, [(87.5, 8, false), (87.5, 7, false)]);
      return log(14, [(90, 8, false), (90, 7, false)]);
    }

    test('"too hard" on the last workout holds the weight; changing the '
        'answer replaces it', () async {
      final last = await climb();

      await rate(last, 14, CoachRating.tooHard);
      expect(await repo.getCoachRating(last, 1), CoachRating.tooHard);
      var r = await report();
      expect(r.suggestion!.action, CoachAction.repeat);
      expect(r.suggestion!.weight, 90);
      expect(r.feedbackCount, 1);

      await rate(last, 14, CoachRating.right);
      expect(await repo.getCoachRating(last, 1), CoachRating.right);
      expect(await db.query('coach_feedback'), hasLength(1));
      r = await report();
      expect(r.suggestion!.action, CoachAction.addWeight);
      expect(r.suggestion!.weight, 92.5);
    });

    test(
      'a rating in the workout in progress waits for it to finish',
      () async {
        await climb();
        final open = await log(16, [(92.5, 8, false)], completed: false);
        await rate(open, 16, CoachRating.tooHard, weightKg: 92.5);

        final r = await report();
        expect(r.feedbackCount, 0);
        expect(r.calibration, 0);
      },
    );

    test('ratings on other exercises lean a new one the same way', () async {
      await climb();
      for (final d in [1, 8, 15]) {
        final w = await log(d, [(50, 10, false)], exerciseId: 2);
        await rate(w, d, CoachRating.tooHard, exerciseId: 2, weightKg: 50);
      }

      final r = await report();
      expect(r.feedbackCount, 0);
      expect(r.calibration, -1);
      // Easing off: set 2 must reach the top before the weight goes up.
      expect(r.suggestion!.action, CoachAction.repeat);
      expect(r.suggestion!.secondSetReps, 8);
    });
  });

  group('readinessCalibration', () {
    ReadinessCheckIn low(int day) => ReadinessCheckIn(
      date: day0.add(Duration(days: day)),
      sleep: 1,
      soreness: 2,
      energy: 2,
    );
    ReadinessCheckIn good(int day) => ReadinessCheckIn(
      date: day0.add(Duration(days: day)),
      sleep: 3,
      soreness: 2,
      energy: 2,
    );

    test('no check-ins: the prior, low days shift', () async {
      await log(0, [(90, 8, false)]);
      final c = await CoachService().readinessCalibration();
      expect(c.lowDays, 0);
      expect(c.shifts, isTrue);
    });

    test('low days that lifted as much as the others: no shift', () async {
      // Flat 90 × 8 every few days; the low days lift the same.
      var day = 0;
      await log(day, [(90, 8, false)]);
      for (final isLow in [false, true, false, true, false, true]) {
        day += 3;
        final id = await log(day, [(90, 8, false)]);
        await repo.saveReadiness(id, isLow ? low(day) : good(day));
      }
      final c = await CoachService().readinessCalibration();
      expect(c.lowDays, 3);
      expect(c.shifts, isFalse);
    });

    test('low days that lifted less keep the shift', () async {
      var day = 0;
      await log(day, [(90, 8, false)]);
      for (final isLow in [false, true, false, true, false, true]) {
        day += 3;
        final id = await log(day, [(90, isLow ? 6 : 8, false)]);
        await repo.saveReadiness(id, isLow ? low(day) : good(day));
      }
      final c = await CoachService().readinessCalibration();
      expect(c.lowDays, 3);
      expect(c.shifts, isTrue);
    });

    test(
      'the check-in of a workout still in progress is not evidence',
      () async {
        await log(0, [(90, 8, false)]);
        final id = await log(3, [(90, 8, false)], completed: false);
        await repo.saveReadiness(id, low(3));
        expect((await CoachService().readinessCalibration()).lowDays, 0);
      },
    );
  });

  test('says how much history stands behind the report', () async {
    Future<Confidence> on(int day) async => (await CoachService().analyse(
      Exercise(id: 1, name: 'Chest Press', categoryId: 1),
      unit: 'kg',
      defaultBarWeightKg: 20,
      now: day0.add(Duration(days: day)),
    )).confidence;
    void expectIs(Confidence c, ConfidenceLevel level, ConfidenceReason why) {
      expect(c.level, level);
      final r = c.reasons.single;
      expect((r.code, r.sessions), (why.code, why.sessions));
    }

    expectIs(
      await on(1),
      ConfidenceLevel.low,
      const ConfidenceReason(ConfidenceReasonCode.unsupported),
    );
    for (var w = 0; w < 12; w++) {
      await log(7 * w, [(50, 8, false), (50, 8, false)]);
      if (w == 1) {
        expectIs(
          await on(8),
          ConfidenceLevel.low,
          const ConfidenceReason(ConfidenceReasonCode.baseline, sessions: 2),
        );
      }
      if (w == 7) {
        expectIs(
          await on(50),
          ConfidenceLevel.moderate,
          const ConfidenceReason(ConfidenceReasonCode.fewSessions, sessions: 8),
        );
      }
    }
    expectIs(
      await on(78),
      ConfidenceLevel.high,
      const ConfidenceReason(ConfidenceReasonCode.steadyHistory, sessions: 12),
    );
  });

  group('bodyweight lifts (plan 5, B2)', () {
    Exercise pullUps(LoadType type) => Exercise(
      id: 1,
      name: 'Pull-ups',
      categoryId: 1,
      loadType: type,
    );

    Future<void> history() async {
      await log(0, [(0.1, 8, false), (0.1, 7, false)]);
      await log(7, [(0.1, 9, false), (0.1, 8, false)]);
      await log(14, [(0.1, 10, false), (0.1, 9, false)]);
      await log(21, [(0.1, 10, false), (0.1, 10, false)]);
    }

    test('without a body weight: unsupported, saying why', () async {
      await history();
      final report = await CoachService().reportFor(
        pullUps(LoadType.bodyweight),
        unit: 'kg',
        defaultBarWeightKg: 20,
        now: day0.add(const Duration(days: 24)),
      );
      expect(report.status, CoachStatus.unsupported);
      expect(report.loadType, LoadType.bodyweight);
    });

    test('external pull-ups at 0.1 kg stay unsupported, as before', () async {
      await history();
      await db.insert('weight_entries', {
        'weight': 80.0,
        'date': day0.toIso8601String(),
      });
      final report = await CoachService().reportFor(
        pullUps(LoadType.external),
        unit: 'kg',
        defaultBarWeightKg: 20,
        now: day0.add(const Duration(days: 24)),
      );
      expect(report.status, CoachStatus.unsupported);
      expect(report.loadType, LoadType.external);
    });

    test('with a logged body weight: one more rep, nothing added', () async {
      await history();
      await db.insert('weight_entries', {
        'weight': 80.0,
        'date': day0.add(const Duration(days: 20)).toIso8601String(),
      });
      final analysis = await CoachService().analyse(
        pullUps(LoadType.bodyweight),
        unit: 'kg',
        defaultBarWeightKg: 20,
        now: day0.add(const Duration(days: 24)),
      );
      final s = analysis.report.suggestion!;
      expect(s.action, CoachAction.addReps);
      expect(s.weight, 0);
      expect(s.repsMin, 11);
      expect(analysis.bodyLoad!.bodyWeightKg, 80);
      // The engine side is on effective load: what nextSet works on.
      expect(analysis.history.last.sets.first.weightKg, 80);
      expect(analysis.engineReport.suggestion!.weight, greaterThan(80));
      // Weighed 4 days ago: only the short history counts against it.
      expect(analysis.confidence.reasons.map((r) => r.code), [
        ConfidenceReasonCode.fewSessions,
      ]);
    });

    test('the profile weight stands in when nothing is logged', () async {
      await history();
      final service = CoachService()..profileBodyWeightKg = 72;
      final analysis = await service.analyse(
        pullUps(LoadType.bodyweight),
        unit: 'kg',
        defaultBarWeightKg: 20,
        now: day0.add(const Duration(days: 24)),
      );
      expect(analysis.bodyLoad!.bodyWeightKg, 72);
      expect(analysis.confidence.level, ConfidenceLevel.moderate);
      expect(
        analysis.confidence.reasons.map((r) => r.code),
        contains(ConfidenceReasonCode.bodyWeightUndated),
      );
    });
  });


  group('across lifts, on effective load', () {
    /// Three weeks of three lifts; the last week's weights are [last].
    Future<void> threeWeeks(double usual, double last) async {
      for (final (day, kg) in [(0, usual), (7, usual), (14, last)]) {
        for (final id in [1, 2, 3]) {
          await log(day, [(kg, 8, false), (kg, 8, false)], exerciseId: id);
        }
      }
    }

    Future<void> loadType(LoadType type) => db.update('exercises', {
      'loadType': type.name,
    }, where: 'id IN (1, 2, 3)');

    Future<void> weighIn(double kg) => db.insert('weight_entries', {
      'weight': kg,
      'date': day0.toIso8601String(),
    });

    test('less assistance is progress, not a deload week', () async {
      await loadType(LoadType.assisted);
      await weighIn(80);
      await threeWeeks(30, 20);
      expect(await CoachService().detectedDeloadWeeks(), isEmpty);
    });

    test('more assistance is a deload week', () async {
      await loadType(LoadType.assisted);
      await weighIn(80);
      await threeWeeks(20, 35);
      final weeks = await CoachService().detectedDeloadWeeks();
      expect(weeks, hasLength(1));
      expect(weeks.single.contains(day0.add(const Duration(days: 14))), isTrue);
    });

    test('a little less on the belt is not a deload week', () async {
      await loadType(LoadType.bodyweight);
      await weighIn(80);
      await threeWeeks(10, 7.5);
      expect(await CoachService().detectedDeloadWeeks(), isEmpty);
    });

    test('without a body weight those lifts are left out', () async {
      await loadType(LoadType.assisted);
      await threeWeeks(20, 35);
      expect(await CoachService().detectedDeloadWeeks(), isEmpty);
    });

    test('a record carries how its weight was logged', () async {
      await loadType(LoadType.assisted);
      await threeWeeks(30, 20);
      await db.update('exercise_sets', {'isPersonalRecord': 1});
      final records = await CoachService().recentRecords(
        now: day0.add(const Duration(days: 15)),
      );
      expect(records, isNotEmpty);
      expect(records.every((r) => r.loadType == LoadType.assisted), isTrue);
    });
  });

  group('the whole history', () {
    test('is read once per change', () async {
      final repository = _CountingRepository();
      final service = CoachService(repository: repository)..generation = 1;
      final workout = await log(0, [(100, 5, false)]);
      await repo.saveReadiness(
        workout,
        ReadinessCheckIn(date: day0, sleep: 3, soreness: 3, energy: 3),
      );
      await Future.wait([
        service.detectedDeloadWeeks(),
        service.contextHistory(),
        service.readinessCalibration(),
      ]);
      await service.contextHistory();
      // The Coach tab: a report for every lift.
      Future<CoachAnalysis> ask(int id) => service.analyse(
        Exercise(id: id, name: 'Lift $id', categoryId: 1),
        unit: 'kg',
        defaultBarWeightKg: 20,
      );
      final reports = await Future.wait([for (var id = 1; id <= 9; id++) ask(id)]);
      expect(reports.first.history, hasLength(1));
      expect(reports.last.history, isEmpty);
      expect((repository.reads, repository.single), (1, 0));

      service.generation = 2;
      await service.contextHistory();
      await ask(1);
      expect((repository.reads, repository.single), (2, 0));
    });

    test('is read again after a failure, and always without a count', () async {
      final repository = _CountingRepository()..failures = 1;
      final service = CoachService(repository: repository)..generation = 1;
      await expectLater(service.detectedDeloadWeeks(), throwsStateError);
      await service.detectedDeloadWeeks();
      expect(repository.reads, 2);

      service.generation = null;
      await service.detectedDeloadWeeks();
      await service.detectedDeloadWeeks();
      expect(repository.reads, 4);
    });
  });
}
