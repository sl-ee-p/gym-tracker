// Plan 13 A6 (roadmap P4-M6): Key Lifts pure-Dart calculation engine and
// single-query SQL loader.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart' show DeloadWindow;
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/metrics/key_lifts.dart';
import 'package:gym_app/metrics/metrics.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/services/analytics_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/utils/app_date.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

KeyLiftSession _session(
  int id,
  DateTime date,
  List<(double?, int?)> sets,
) => KeyLiftSession(
  workoutId: id,
  date: date,
  sets: [
    for (final (w, r) in sets) KeyLiftSet(weightKg: w, reps: r),
  ],
);

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('calendar months & V4 availability', () {
    test('addCalendarMonths clamps month ends and leap years', () {
      expect(addCalendarMonths(DateTime(2026, 12, 31), -3), DateTime(2026, 9, 30));
      expect(addCalendarMonths(DateTime(2026, 12, 31), -6), DateTime(2026, 6, 30));
      expect(addCalendarMonths(DateTime(2026, 12, 31), -12), DateTime(2025, 12, 31));
      expect(addCalendarMonths(DateTime(2026, 8, 31), -6), DateTime(2026, 2, 28));
      expect(addCalendarMonths(DateTime(2024, 8, 31), -6), DateTime(2024, 2, 29));
      expect(addCalendarMonths(DateTime(2024, 2, 29), 12), DateTime(2025, 2, 28));
      expect(addCalendarMonths(DateTime(2026, 1, 15), -3), DateTime(2025, 10, 15));
    });

    test('V4 owner timeline: first workout 3 Jun 2026 on 31 Dec 2026', () {
      final first = DateTime(2026, 6, 3, 18, 30);
      final now = DateTime(2026, 12, 31, 12);

      final m3 = keyLiftPeriodAvailability(
        KeyLiftPeriod.threeMonths,
        firstWorkoutDate: first,
        now: now,
      );
      final m6 = keyLiftPeriodAvailability(
        KeyLiftPeriod.sixMonths,
        firstWorkoutDate: first,
        now: now,
      );
      final m12 = keyLiftPeriodAvailability(
        KeyLiftPeriod.twelveMonths,
        firstWorkoutDate: first,
        now: now,
      );

      expect(m3.available, isTrue);
      expect(m3.opensOn, DateTime(2026, 9, 3));
      expect(m6.available, isTrue);
      expect(m6.opensOn, DateTime(2026, 12, 3));
      expect(m12.available, isFalse);
      expect(m12.opensOn, DateTime(2027, 6, 3));

      // Exact boundary: day before unlock is still unavailable; unlock day opens.
      final dayBefore = keyLiftPeriodAvailability(
        KeyLiftPeriod.twelveMonths,
        firstWorkoutDate: first,
        now: DateTime(2027, 6, 2, 23, 59),
      );
      final unlockDay = keyLiftPeriodAvailability(
        KeyLiftPeriod.twelveMonths,
        firstWorkoutDate: first,
        now: DateTime(2027, 6, 3, 0, 1),
      );
      expect(dayBefore.available, isFalse);
      expect(unlockDay.available, isTrue);
    });

    test('no workouts at all: every period is unavailable with null opensOn', () {
      for (final period in KeyLiftPeriod.values) {
        final avail = keyLiftPeriodAvailability(
          period,
          firstWorkoutDate: null,
          now: DateTime(2026, 12, 31),
        );
        expect(avail.available, isFalse);
        expect(avail.opensOn, isNull);
      }
    });
  });

  group('window boundaries & DST', () {
    const bench = KeyLiftExercise(id: 1, name: 'Bench Press');

    test('exact day 0, day 20 (in) vs day 21 and day +1 (out)', () {
      final now = DateTime(2026, 12, 31, 15, 0);
      final avail = keyLiftPeriodAvailability(
        KeyLiftPeriod.threeMonths,
        firstWorkoutDate: DateTime(2026, 1, 1),
        now: now,
      );
      // Now window: [2026-12-11 .. 2026-12-31] (21 calendar days inclusive).
      // Then window: [2026-09-10 .. 2026-09-30] (21 calendar days inclusive).
      expect(avail.nowStart, DateTime(2026, 12, 11));
      expect(avail.nowEnd, DateTime(2026, 12, 31));
      expect(avail.thenStart, DateTime(2026, 9, 10));
      expect(avail.thenEnd, DateTime(2026, 9, 30));

      final cmp = compareKeyLift(
        exercise: bench,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          // Day 21 before thenEnd -> OUT (heavier so we can assert it's ignored!)
          _session(1, DateTime(2026, 9, 9, 23, 59), [(200, 5)]),
          // Day 20 before thenEnd -> IN
          _session(2, DateTime(2026, 9, 10, 0, 1), [(80, 5)]),
          // Day 0 of thenEnd -> IN
          _session(3, DateTime(2026, 9, 30, 23, 59), [(85, 5)]),
          // Day after thenEnd -> OUT of then window
          _session(4, DateTime(2026, 10, 1, 0, 1), [(200, 5)]),
          // Day 21 before nowEnd -> OUT of now window
          _session(5, DateTime(2026, 12, 10, 23, 59), [(200, 5)]),
          // Day 20 before nowEnd -> IN
          _session(6, DateTime(2026, 12, 11, 0, 1), [(90, 5)]),
          // Day 0 of nowEnd -> IN
          _session(7, DateTime(2026, 12, 31, 23, 59), [(95, 5)]),
          // Future session (day +1) -> OUT
          _session(8, DateTime(2027, 1, 1, 0, 1), [(300, 5)]),
        ],
      );

      expect(cmp.status, KeyLiftStatus.compared);
      expect(cmp.thenSessions, 2);
      expect(cmp.nowSessions, 2);
      expect(cmp.thenBest!.weightKg, 85);
      expect(cmp.nowBest!.weightKg, 95);
    });

    test('DST spring-forward and fall-back keep exact 21-day calendar span', () {
      // Spring forward in Europe (29 Mar 2026) and US (8 Mar 2026):
      // window ending 2026-04-02 spans 2026-03-13 .. 2026-04-02 (21 days).
      final springNow = DateTime(2026, 4, 2, 23, 30);
      final springAvail = keyLiftPeriodAvailability(
        KeyLiftPeriod.threeMonths,
        firstWorkoutDate: DateTime(2025, 1, 1),
        now: springNow,
      );
      expect(daysBetween(springAvail.nowStart, springAvail.nowEnd), 20);
      expect(springAvail.nowStart, DateTime(2026, 3, 13));

      final springCmp = compareKeyLift(
        exercise: bench,
        period: KeyLiftPeriod.threeMonths,
        availability: springAvail,
        sessions: [
          _session(1, DateTime(2025, 12, 15, 18), [(80, 5)]),
          _session(2, DateTime(2026, 1, 2, 18), [(82.5, 5)]),
          // Day 21 before springNow -> OUT even across 23h DST day!
          _session(3, DateTime(2026, 3, 12, 23, 50), [(180, 5)]),
          // Day 20 before springNow -> IN
          _session(4, DateTime(2026, 3, 13, 0, 10), [(90, 5)]),
          // Day 0 -> IN
          _session(5, DateTime(2026, 4, 2, 23, 50), [(92.5, 5)]),
        ],
      );
      expect(springCmp.status, KeyLiftStatus.compared);
      expect(springCmp.nowSessions, 2);
      expect(springCmp.nowBest!.weightKg, 92.5);

      // Fall back in Europe (25 Oct 2026) and US (1 Nov 2026):
      // window ending 2026-11-05 spans 2026-10-16 .. 2026-11-05 (21 days).
      final fallNow = DateTime(2026, 11, 5, 0, 30);
      final fallAvail = keyLiftPeriodAvailability(
        KeyLiftPeriod.threeMonths,
        firstWorkoutDate: DateTime(2025, 1, 1),
        now: fallNow,
      );
      expect(daysBetween(fallAvail.nowStart, fallAvail.nowEnd), 20);
      expect(fallAvail.nowStart, DateTime(2026, 10, 16));

      final fallCmp = compareKeyLift(
        exercise: bench,
        period: KeyLiftPeriod.threeMonths,
        availability: fallAvail,
        sessions: [
          _session(1, DateTime(2026, 7, 20, 18), [(80, 5)]),
          _session(2, DateTime(2026, 8, 5, 18), [(82.5, 5)]),
          // Day 21 before fallNow -> OUT even across 25h DST day!
          _session(3, DateTime(2026, 10, 15, 23, 55), [(180, 5)]),
          // Day 20 before fallNow -> IN
          _session(4, DateTime(2026, 10, 16, 0, 5), [(90, 5)]),
          _session(5, DateTime(2026, 11, 5, 23, 55), [(95, 5)]),
        ],
      );
      expect(fallCmp.status, KeyLiftStatus.compared);
      expect(fallCmp.nowSessions, 2);
      expect(fallCmp.nowBest!.weightKg, 95);
    });
  });

  group('minimum session count, warm-ups & deload weeks', () {
    const squat = KeyLiftExercise(id: 2, name: 'Squat');
    final now = DateTime(2026, 12, 31);
    final avail = keyLiftPeriodAvailability(
      KeyLiftPeriod.threeMonths,
      firstWorkoutDate: DateTime(2026, 1, 1),
      now: now,
    );

    test('fewer than 2 sessions in then, now, or both suppresses delta', () {
      final onlyOneThen = compareKeyLift(
        exercise: squat,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 20), [(100, 5)]),
          _session(2, DateTime(2026, 12, 20), [(110, 5)]),
          _session(3, DateTime(2026, 12, 28), [(112.5, 5)]),
        ],
      );
      expect(onlyOneThen.status, KeyLiftStatus.notEnoughThen);
      expect(onlyOneThen.delta, isNull);
      expect(onlyOneThen.thenSessions, 1);
      expect(onlyOneThen.nowSessions, 2);

      final onlyOneNow = compareKeyLift(
        exercise: squat,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(100, 5)]),
          _session(2, DateTime(2026, 9, 25), [(102.5, 5)]),
          _session(3, DateTime(2026, 12, 28), [(112.5, 5)]),
        ],
      );
      expect(onlyOneNow.status, KeyLiftStatus.notEnoughNow);
      expect(onlyOneNow.delta, isNull);

      final neither = compareKeyLift(
        exercise: squat,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 20), [(100, 5)]),
          _session(2, DateTime(2026, 12, 28), [(110, 5)]),
        ],
      );
      expect(neither.status, KeyLiftStatus.notEnoughBoth);
      expect(neither.delta, isNull);
    });

    test('warm-ups and deload weeks are excluded', () {
      final deload = DeloadWindow(
        DateTime(2026, 12, 21),
        DateTime(2026, 12, 28),
      );
      final cmp = compareKeyLift(
        exercise: squat,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        deloadWeeks: [deload],
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(100, 5)]),
          _session(2, DateTime(2026, 9, 25), [(105, 5)]),
          // Session with only warm-up sets: must NOT count!
          KeyLiftSession(
            workoutId: 3,
            date: DateTime(2026, 12, 15),
            sets: const [KeyLiftSet(weightKg: 140, reps: 5, isWarmup: true)],
          ),
          // Session inside deload week: must NOT count!
          _session(4, DateTime(2026, 12, 23), [(70, 5)]),
          // Only 1 real qualifying session in now window, with a heavy warm-up:
          KeyLiftSession(
            workoutId: 5,
            date: DateTime(2026, 12, 29),
            sets: const [
              KeyLiftSet(weightKg: 200, reps: 5, isWarmup: true),
              KeyLiftSet(weightKg: 110, reps: 5, isWarmup: false),
            ],
          ),
        ],
      );

      expect(cmp.status, KeyLiftStatus.notEnoughNow);
      expect(cmp.nowSessions, 1);
      expect(cmp.nowBest!.weightKg, 110);
      expect(cmp.delta, isNull);
      // Deload session excluded from sparkline too: only sessions 1, 2, 5.
      expect(cmp.sparkline, hasLength(3));
    });
  });

  group('each lift in its own terms', () {
    final now = DateTime(2026, 12, 31);
    final avail = keyLiftPeriodAvailability(
      KeyLiftPeriod.threeMonths,
      firstWorkoutDate: DateTime(2026, 1, 1),
      now: now,
    );

    test('external <= 12 reps uses Epley e1RM and best weight', () {
      const bench = KeyLiftExercise(id: 1, name: 'Bench Press');
      final cmp = compareKeyLift(
        exercise: bench,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(95, 8)]),
          _session(2, DateTime(2026, 9, 25), [(100, 8), (80, 15)]),
          _session(3, DateTime(2026, 12, 18), [(105, 8)]),
          _session(4, DateTime(2026, 12, 28), [(110, 8)]),
        ],
      );
      expect(cmp.status, KeyLiftStatus.compared);
      expect(cmp.measure, KeyLiftMeasure.e1rmAndWeight);
      expect(cmp.thenBest!.weightKg, 100);
      expect(cmp.thenBest!.e1rmKg, closeTo(estimateOneRepMax(100, 8)!, 1e-9));
      expect(cmp.nowBest!.weightKg, 110);
      expect(cmp.nowBest!.e1rmKg, closeTo(estimateOneRepMax(110, 8)!, 1e-9));
      expect(cmp.delta!.direction, KeyLiftDirection.up);
      expect(
        cmp.delta!.e1rmDeltaKg,
        closeTo(estimateOneRepMax(110, 8)! - estimateOneRepMax(100, 8)!, 1e-9),
      );
      expect(cmp.delta!.e1rmPercent, closeTo(0.10, 1e-9));
      expect(cmp.delta!.weightDeltaKg, closeTo(10, 1e-9));
    });

    test('external > 12 reps has NO e1RM (best set only); 12 vs 13 boundary', () {
      const raises = KeyLiftExercise(id: 3, name: 'Lateral Raises');
      final over12 = compareKeyLift(
        exercise: raises,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(12, 14)]),
          _session(2, DateTime(2026, 9, 25), [(12, 15)]),
          _session(3, DateTime(2026, 12, 18), [(12, 16)]),
          _session(4, DateTime(2026, 12, 28), [(12, 18)]),
        ],
      );
      expect(over12.status, KeyLiftStatus.compared);
      expect(over12.measure, KeyLiftMeasure.bestSetOnly);
      expect(over12.thenBest!.e1rmKg, isNull);
      expect(over12.nowBest!.e1rmKg, isNull);
      expect(over12.delta!.e1rmDeltaKg, isNull);
      expect(over12.delta!.e1rmPercent, isNull);
      expect(over12.delta!.direction, KeyLiftDirection.up);
      expect(over12.delta!.repsDelta, 3);
      // Constant weight across period -> sparkline plots reps so climb is visible.
      expect(over12.sparkline.map((p) => p.value).toList(), [14, 15, 16, 18]);

      // A lighter set of few reps doesn't bring it back.
      final mixed = compareKeyLift(
        exercise: raises,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(12, 14), (10, 8)]),
          _session(2, DateTime(2026, 9, 25), [(12, 15), (10, 8)]),
          _session(3, DateTime(2026, 12, 18), [(12, 16), (10, 8)]),
          _session(4, DateTime(2026, 12, 28), [(12, 18), (10, 8)]),
        ],
      );
      expect(mixed.measure, KeyLiftMeasure.bestSetOnly);
      expect(mixed.nowBest!.e1rmKg, isNull);
      expect(mixed.delta!.repsDelta, 3);

      // Exact boundary: 12 reps HAS e1RM; 13 reps does NOT.
      final at12 = compareKeyLift(
        exercise: raises,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(12, 12)]),
          _session(2, DateTime(2026, 9, 25), [(12, 12)]),
          _session(3, DateTime(2026, 12, 18), [(14, 12)]),
          _session(4, DateTime(2026, 12, 28), [(14, 12)]),
        ],
      );
      expect(at12.measure, KeyLiftMeasure.e1rmAndWeight);
      expect(at12.nowBest!.e1rmKg, closeTo(estimateOneRepMax(14, 12)!, 1e-9));

      final at13 = compareKeyLift(
        exercise: raises,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(12, 12)]),
          _session(2, DateTime(2026, 9, 25), [(12, 12)]),
          _session(3, DateTime(2026, 12, 18), [(12, 13)]),
          _session(4, DateTime(2026, 12, 28), [(12, 13)]),
        ],
      );
      expect(at13.measure, KeyLiftMeasure.bestSetOnly);
      expect(at13.nowBest!.e1rmKg, isNull);
      expect(at13.delta!.e1rmDeltaKg, isNull);
    });

    test('bodyweight lift: placeholder < 1 kg = BW, then added load & most reps', () {
      const pullups = KeyLiftExercise(
        id: 4,
        name: 'Pull-ups',
        loadType: LoadType.bodyweight,
      );
      // Unweighted (0.1 kg placeholder) climbing reps:
      final unweighted = compareKeyLift(
        exercise: pullups,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(0.1, 7)]),
          _session(2, DateTime(2026, 9, 25), [(0.1, 8)]),
          _session(3, DateTime(2026, 12, 18), [(0.0, 10)]),
          _session(4, DateTime(2026, 12, 28), [(null, 12)]),
        ],
      );
      expect(unweighted.status, KeyLiftStatus.compared);
      expect(unweighted.measure, KeyLiftMeasure.bodyweight);
      expect(unweighted.thenBest!.weightKg, 0);
      expect(unweighted.nowBest!.weightKg, 0);
      expect(unweighted.thenBest!.mostReps, 8);
      expect(unweighted.nowBest!.mostReps, 12);
      expect(unweighted.delta!.direction, KeyLiftDirection.up);
      expect(unweighted.delta!.repsDelta, 4);
      expect(unweighted.thenBest!.e1rmKg, isNull);

      // Graduating from unweighted BW to added load (+10 kg) is normal progression:
      final weighted = compareKeyLift(
        exercise: pullups,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(0.1, 10)]),
          _session(2, DateTime(2026, 9, 25), [(0.0, 12)]),
          _session(3, DateTime(2026, 11, 1), [(5.0, 8)]),
          _session(4, DateTime(2026, 12, 18), [(10.0, 6), (0.0, 14)]),
          _session(5, DateTime(2026, 12, 28), [(10.0, 8), (0.0, 15)]),
        ],
      );
      expect(weighted.status, KeyLiftStatus.compared);
      expect(weighted.measure, KeyLiftMeasure.bodyweight);
      expect(weighted.thenBest!.weightKg, 0);
      expect(weighted.nowBest!.weightKg, 10);
      expect(weighted.nowBest!.reps, 8);
      expect(weighted.nowBest!.mostReps, 15);
      expect(weighted.delta!.direction, KeyLiftDirection.up);
      expect(weighted.delta!.weightDeltaKg, 10);
      expect(weighted.sparkline.map((p) => p.value).toList(), [0, 0, 5, 10, 10]);
    });

    test('assisted lift: LESS assistance is UP and sparkline goes UP', () {
      const assistedDips = KeyLiftExercise(
        id: 5,
        name: 'Assisted Dips',
        loadType: LoadType.assisted,
      );
      final improved = compareKeyLift(
        exercise: assistedDips,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(35, 8)]),
          _session(2, DateTime(2026, 9, 25), [(30, 8)]),
          _session(3, DateTime(2026, 11, 1), [(25, 8)]),
          _session(4, DateTime(2026, 12, 18), [(20, 8)]),
          _session(5, DateTime(2026, 12, 28), [(15, 8)]),
        ],
      );
      expect(improved.status, KeyLiftStatus.compared);
      expect(improved.measure, KeyLiftMeasure.assisted);
      expect(improved.thenBest!.weightKg, 30);
      expect(improved.nowBest!.weightKg, 15);
      expect(improved.delta!.direction, KeyLiftDirection.up);
      expect(improved.delta!.weightDeltaKg, -15);
      // Sparkline negates assistance so upward slope = less assistance = stronger!
      expect(
        improved.sparkline.map((p) => p.value).toList(),
        [-35, -30, -25, -20, -15],
      );

      // More assistance -> DOWN:
      final regressed = compareKeyLift(
        exercise: assistedDips,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(15, 8)]),
          _session(2, DateTime(2026, 9, 25), [(15, 8)]),
          _session(3, DateTime(2026, 12, 18), [(25, 8)]),
          _session(4, DateTime(2026, 12, 28), [(20, 8)]),
        ],
      );
      expect(regressed.status, KeyLiftStatus.compared);
      expect(regressed.delta!.direction, KeyLiftDirection.down);
      expect(regressed.delta!.weightDeltaKg, 5);
    });

    test('both-sides lift computes reps and 12-rep cap per side (odd floors)', () {
      const splitSquat = KeyLiftExercise(
        id: 6,
        name: 'Bulgarian Split Squat',
        repsBothSides: true,
      );
      // 17 total reps -> 8 per side (floors); 24 total -> 12 per side (e1RM allowed!).
      final withinCap = compareKeyLift(
        exercise: splitSquat,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(40, 17)]),
          _session(2, DateTime(2026, 9, 25), [(40, 20)]),
          _session(3, DateTime(2026, 12, 18), [(45, 22)]),
          _session(4, DateTime(2026, 12, 28), [(45, 24)]),
        ],
      );
      expect(withinCap.status, KeyLiftStatus.compared);
      expect(withinCap.measure, KeyLiftMeasure.e1rmAndWeight);
      expect(withinCap.thenBest!.reps, 10);
      expect(withinCap.nowBest!.reps, 12);
      expect(withinCap.nowBest!.e1rmKg, closeTo(estimateOneRepMax(45, 12)!, 1e-9));

      // 26 total reps -> 13 per side (> 12 -> NO e1RM!).
      final overCap = compareKeyLift(
        exercise: splitSquat,
        period: KeyLiftPeriod.threeMonths,
        availability: avail,
        sessions: [
          _session(1, DateTime(2026, 9, 15), [(20, 26)]),
          _session(2, DateTime(2026, 9, 25), [(20, 28)]),
          _session(3, DateTime(2026, 12, 18), [(20, 30)]),
          _session(4, DateTime(2026, 12, 28), [(20, 32)]),
        ],
      );
      expect(overCap.measure, KeyLiftMeasure.bestSetOnly);
      expect(overCap.thenBest!.reps, 14);
      expect(overCap.nowBest!.reps, 16);
      expect(overCap.nowBest!.e1rmKg, isNull);
      expect(overCap.delta!.repsDelta, 2);
    });
  });

  group('a lift logged another way inside the period', () {
    final now = DateTime(2026, 12, 31);
    final avail = keyLiftPeriodAvailability(
      KeyLiftPeriod.threeMonths,
      firstWorkoutDate: DateTime(2026, 1, 1),
      now: now,
    );
    KeyLiftComparison compare(
      List<(DateTime, double?, int)> sessions, {
      LoadType loadType = LoadType.external,
      bool bothSides = false,
      double? bodyWeightKg = 75,
    }) => compareKeyLift(
      exercise: KeyLiftExercise(
        id: 10,
        name: 'Lift',
        loadType: loadType,
        repsBothSides: bothSides,
      ),
      period: KeyLiftPeriod.threeMonths,
      availability: avail,
      bodyWeightKg: bodyWeightKg,
      sessions: [
        for (final (i, (date, kg, reps)) in sessions.indexed)
          _session(i + 1, date, [(kg, reps)]),
      ],
    );
    final sep15 = DateTime(2026, 9, 15);
    final sep25 = DateTime(2026, 9, 25);
    final nov1 = DateTime(2026, 11, 1);
    final dec18 = DateTime(2026, 12, 18);
    final dec28 = DateTime(2026, 12, 28);

    test('weights in one window only: nothing to subtract', () {
      final cmp = compare([
        (sep15, 0.1, 10),
        (sep25, 0.1, 12),
        (dec18, 60, 8),
        (dec28, 62.5, 8),
      ]);
      expect(cmp.status, KeyLiftStatus.loggingChanged);
      expect(cmp.delta, isNull);
      expect(cmp.sparkline, isEmpty);
    });

    // The database doesn't date these changes, so what they do to the numbers
    // is all there is to go by.
    for (final (what, cmp) in [
      (
        'body weight logged as the load, then only what is added',
        compare([
          (sep15, 80, 8),
          (sep25, 82.5, 8),
          (nov1, 0, 8),
          (dec18, 5, 8),
          (dec28, 5, 9),
        ], loadType: LoadType.bodyweight),
      ),
      (
        'assistance, then body weight alone',
        compare([
          (sep15, 25, 8),
          (sep25, 22.5, 8),
          (dec18, 0, 8),
          (dec28, 0, 9),
        ], loadType: LoadType.bodyweight),
      ),
      (
        'assistance, then body weight and a little more, no body weight known',
        compare([
          (sep15, 20, 8),
          (sep25, 15, 8),
          (dec18, 0, 8),
          (dec28, 5, 8),
        ], loadType: LoadType.bodyweight, bodyWeightKg: null),
      ),
      (
        'the load, then the assistance',
        compare([
          (sep15, 70, 8),
          (sep25, 70, 8),
          (dec18, 20, 8),
          (dec28, 20, 8),
        ], loadType: LoadType.assisted),
      ),
      (
        'one side, then both',
        compare([
          (sep15, 40, 8),
          (sep25, 40, 8),
          (nov1, 40, 16),
          (dec18, 40, 16),
          (dec28, 40, 18),
        ], bothSides: true),
      ),
    ]) {
      test('$what: the change is shown, not judged', () {
        expect(cmp.status, KeyLiftStatus.compared);
        expect(cmp.delta, isNotNull);
        expect(cmp.jumped, isTrue);
      });
    }

    test('real gains keep their figures, however large', () {
      final bench = compare([
        (sep15, 20, 8),
        (sep25, 20, 10),
        (nov1, 35, 8),
        (dec18, 50, 8),
        (dec28, 52.5, 8),
      ]);
      expect(bench.status, KeyLiftStatus.compared);
      expect(bench.delta!.direction, KeyLiftDirection.up);
      expect(bench.delta!.weightDeltaKg, 32.5);

      final pullUps = compare([
        (sep15, 0, 4),
        (sep25, 0, 4),
        (dec18, 0, 7),
        (dec28, 0, 8),
      ], loadType: LoadType.bodyweight);
      expect(pullUps.delta!.repsDelta, 4);

      final assisted = compare([
        (sep15, 45, 8),
        (sep25, 45, 8),
        (dec18, 20, 8),
        (dec28, 15, 8),
      ], loadType: LoadType.assisted);
      expect(assisted.delta!.direction, KeyLiftDirection.up);
      expect(assisted.delta!.weightDeltaKg, -30);
    });

    test('steps no larger than training makes them are not a jump', () {
      expect(
        compare([
          (sep15, 60, 8),
          (sep25, 65, 8),
          (nov1, 75, 8),
          (dec18, 85, 8),
          (dec28, 90, 8),
        ]).jumped,
        isFalse,
      );
      // The first added load, and less help, are gains like any other.
      expect(
        compare([
          (sep15, 0, 10),
          (sep25, 0, 12),
          (dec18, 10, 8),
          (dec28, 10, 9),
        ], loadType: LoadType.bodyweight).jumped,
        isFalse,
      );
      expect(
        compare([
          (sep15, 30, 8),
          (sep25, 25, 8),
          (dec18, 15, 8),
          (dec28, 10, 8),
        ], loadType: LoadType.assisted).jumped,
        isFalse,
      );
      // A lighter belt, still a belt.
      expect(
        compare([
          (sep15, 15, 8),
          (sep25, 15, 8),
          (dec18, 10, 8),
          (dec28, 10, 8),
        ], loadType: LoadType.bodyweight).jumped,
        isFalse,
      );
      // One odd session at the end is not another way of logging.
      expect(
        compare([
          (sep15, 60, 8),
          (sep25, 60, 8),
          (dec18, 62.5, 8),
          (dec28, 30, 8),
        ]).jumped,
        isFalse,
      );
    });

    test('gradual 12-month progression is not a jump', () {
      const squat = KeyLiftExercise(id: 15, name: 'Squat');
      final avail12 = keyLiftPeriodAvailability(
        KeyLiftPeriod.twelveMonths,
        firstWorkoutDate: DateTime(2025, 1, 1),
        now: now,
      );
      // 39 sessions every 10 days from 2025-12-15 through 2026-12-30
      // (at least 2 sessions in both the 12-month "then" and "now" windows).
      final sessions = [
        for (var i = 0; i <= 38; i++)
          _session(
            i + 1,
            addDays(DateTime(2025, 12, 15), i * 10),
            [(60.0 + i * 2.5, 5)],
          ),
      ];
      final cmp = compareKeyLift(
        exercise: squat,
        period: KeyLiftPeriod.twelveMonths,
        availability: avail12,
        sessions: sessions,
      );
      expect(cmp.status, KeyLiftStatus.compared);
      expect(cmp.jumped, isFalse);
      expect(cmp.delta!.direction, KeyLiftDirection.up);
    });
  });

  group('selection, no ranking & golden synthetic history', () {
    test('pinned lifts preserve exact pinned order (never ranked) and cap at 6', () {
      final exercises = {
        for (var i = 1; i <= 8; i++)
          i: KeyLiftExercise(id: i, name: 'Lift $i'),
      };
      final sessions = {
        for (var i = 1; i <= 8; i++)
          i: [
            _session(i * 10 + 1, DateTime(2026, 9, 15), [(50.0, 5)]),
            _session(i * 10 + 2, DateTime(2026, 9, 25), [(50.0, 5)]),
            _session(i * 10 + 3, DateTime(2026, 12, 18), [(50.0 + i * 5, 5)]),
            _session(i * 10 + 4, DateTime(2026, 12, 28), [(50.0 + i * 5, 5)]),
          ],
      };
      final report = computeKeyLifts(
        exercises: exercises,
        sessionsByExercise: sessions,
        firstWorkoutDate: DateTime(2026, 1, 1),
        now: DateTime(2026, 12, 31),
        pinnedIds: [7, 2, 999, 5, 1, 8, 3, 4],
      );
      expect(report.isPinned, isTrue);
      // 999 dropped, exact pinned order preserved, capped at 6 (not sorted by gain!).
      expect(report.selectedExerciseIds, [7, 2, 5, 1, 8, 3]);
      expect(
        report
            .comparisonsFor(KeyLiftPeriod.threeMonths)
            .map((c) => c.exercise.id)
            .toList(),
        [7, 2, 5, 1, 8, 3],
      );
    });

    test('golden synthetic history & single SQL query match coach main lifts', () async {
      final tempDir = Directory.systemTemp.createTempSync('gym_app_key_lifts');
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

      final span = (await db.rawQuery(
        'SELECT MIN(date) AS lo, MAX(date) AS hi FROM workout_sessions WHERE isCompleted = 1',
      )).single;
      final firstDate = DateTime.parse(span['lo'] as String);
      final latestDate = DateTime.parse(span['hi'] as String);

      // Compare against DeloadWeekPlanner.mainLifts over the last 56 days.
      final repo = WorkoutRepository();
      final recent = await repo.getTrainedSessionsSince(
        DateTime(
          latestDate.year,
          latestDate.month,
          latestDate.day - todayWindowDays,
        ),
      );
      final allEx = {
        for (final row in await db.query('exercises'))
          (row['id'] as num).toInt(): Exercise.fromMap(row),
      };
      final expectedMain = const DeloadWeekPlanner().mainLifts(
        recent,
        (id) {
          final e = allEx[id];
          return e != null &&
              !e.isArchived &&
              e.isWeightBased &&
              e.isRepsBased &&
              !e.isTimeBased;
        },
      );

      final report = await AnalyticsService().keyLifts(now: latestDate);
      expect(report.isPinned, isFalse);
      expect(report.firstWorkoutDate, firstDate);
      expect(report.selectedExerciseIds, expectedMain);
      expect(report.selectedExerciseIds.length, inInclusiveRange(1, maxKeyLifts));
      expect(report.availabilityOf(KeyLiftPeriod.threeMonths).available, isTrue);

      // No false-positive loggingChanged on clean synthetic progression.
      for (final cmp in report.comparisonsFor(KeyLiftPeriod.threeMonths)) {
        expect(cmp.status, isNot(KeyLiftStatus.loggingChanged));
        expect(cmp.jumped, isFalse);
      }

      // Pinning an exercise with 0 sets in the window still resolves via the
      // same single SQL query.
      final unusedId = await db.insert('exercises', {
        'name': 'Never Logged Lift',
        'categoryId': 1,
        'loadType': 'bodyweight',
      });
      final pinnedReport = await AnalyticsService().keyLifts(
        now: latestDate,
        pinnedIds: [unusedId, expectedMain.first],
      );
      expect(pinnedReport.isPinned, isTrue);
      expect(pinnedReport.selectedExerciseIds, [unusedId, expectedMain.first]);
      final unusedCmp = pinnedReport
          .comparisonsFor(KeyLiftPeriod.threeMonths)
          .first;
      expect(unusedCmp.exercise.name, 'Never Logged Lift');
      expect(unusedCmp.status, KeyLiftStatus.notEnoughBoth);
      expect(unusedCmp.delta, isNull);
    });
  });
}
