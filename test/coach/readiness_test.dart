// The readiness check-in (docs/COACH.md § 14): the score, the calibration
// from the lifter's own low days, and the one-step shift of the session
// plan. With no check-in, or a day that isn't low, the report is untouched.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';

final _day0 = DateTime(2026, 7, 1);

DateTime _d(int day) => _day0.add(Duration(days: day));

CoachExposure _ex(int day, List<(double, int)> sets) => CoachExposure(
  date: _d(day),
  sets: [for (final (w, r) in sets) CoachSet(weightKg: w, reps: r)],
);

/// Weekly, 85 → 87.5 → 90 kg with the top set at 8: progressing.
final _climb = [
  _ex(0, [(85, 8), (85, 7)]),
  _ex(7, [(87.5, 8), (87.5, 7)]),
  _ex(14, [(90, 8), (90, 7)]),
];

const _engine = ProgressionEngine();
const _model = ReadinessModel();

ReadinessCheckIn _c(int day, int sleep, int soreness, int energy) =>
    ReadinessCheckIn(
      date: _d(day),
      sleep: sleep,
      soreness: soreness,
      energy: energy,
    );

CoachReport _report() => _engine.analyze(
  _climb,
  now: _d(21).add(const Duration(hours: 18)),
  unit: 'kg',
);

const _hurts = ReadinessCalibration(belief: 1, lowDays: 0);
const _fine = ReadinessCalibration(belief: -1, lowDays: 4);

void main() {
  group('score', () {
    test('answers around the middle, capped at ±2', () {
      expect(_c(0, 2, 2, 2).score, 0);
      expect(_c(0, 1, 2, 2).score, -1);
      expect(_c(0, 1, 1, 1).score, -2);
      expect(_c(0, 3, 3, 3).score, 2);
      expect(_c(0, 1, 3, 2).score, 0);
    });

    test('names the one bad answer, none when several are bad', () {
      expect(_c(0, 1, 2, 2).lowItem, ReadinessItem.sleep);
      expect(_c(0, 2, 1, 3).lowItem, ReadinessItem.soreness);
      expect(_c(0, 2, 2, 1).lowItem, ReadinessItem.energy);
      expect(_c(0, 1, 1, 2).lowItem, isNull);
    });

    test('a low day is a score of −1 or less', () {
      expect(_model.isLow(_c(0, 1, 2, 2)), isTrue);
      expect(_model.isLow(_c(0, 1, 3, 2)), isFalse);
    });
  });

  group('withReadiness', () {
    test('a day that is not low leaves the report as it is', () {
      final r = _report();
      final out = _engine.withReadiness(
        r,
        ReadinessAdjustment(checkIn: _c(21, 2, 2, 2), calibration: _hurts),
        history: _climb,
      );
      expect(identical(out, r), isTrue);
    });

    test('a low day starts one step lighter, same reps, and says why', () {
      final r = _report();
      final s = r.suggestion!;
      final out = _engine
          .withReadiness(
            r,
            ReadinessAdjustment(checkIn: _c(21, 1, 2, 2), calibration: _hurts),
            history: _climb,
          )
          .suggestion!;
      expect(out.weight, s.weight - 2.5);
      expect(out.weightKg, s.weightKg - 2.5);
      expect(out.repsMin, s.repsMin);
      expect(out.repsMax, s.repsMax);
      expect(out.action, s.action);
      final reason = out.reasons.last;
      expect(reason.code, CoachReasonCode.readinessLighter);
      expect(reason.item, ReadinessItem.sleep);
      expect(reason.weight, s.weight);
    });

    test('never more than one step, whatever the score', () {
      final r = _report();
      final out = _engine.withReadiness(
        r,
        ReadinessAdjustment(checkIn: _c(21, 1, 1, 1), calibration: _hurts),
        history: _climb,
      );
      expect(out.suggestion!.weight, r.suggestion!.weight - 2.5);
      expect(out.suggestion!.reasons.last.item, isNull);
    });

    test('lbs: one lbs step, kg kept in step', () {
      final r = _engine.analyze(
        _climb,
        now: _d(21).add(const Duration(hours: 18)),
        unit: 'lbs',
      );
      final out = _engine
          .withReadiness(
            r,
            ReadinessAdjustment(checkIn: _c(21, 1, 2, 2), calibration: _hurts),
            history: _climb,
          )
          .suggestion!;
      expect(out.weight, lessThan(r.suggestion!.weight));
      expect(r.suggestion!.weight - out.weight, lessThanOrEqualTo(5.01));
      expect(out.weightKg * coachLbsPerKg, closeTo(out.weight, 0.01));
    });

    test('low days that go fine: the plan stays, with the reason', () {
      final r = _report();
      final out = _engine
          .withReadiness(
            r,
            ReadinessAdjustment(checkIn: _c(21, 2, 2, 1), calibration: _fine),
            history: _climb,
          )
          .suggestion!;
      expect(out.weight, r.suggestion!.weight);
      expect(out.reasons.last.code, CoachReasonCode.readinessIgnored);
      expect(out.reasons.last.item, ReadinessItem.energy);
      expect(out.reasons.last.sessions, 4);
    });

    test('a deload is already light: untouched', () {
      final stalled = [
        for (var i = 0; i < 10; i++) _ex(7 * i, [(90, 8), (90, 6)]),
      ];
      final r = _engine.analyze(
        stalled,
        now: _d(66).add(const Duration(hours: 18)),
        unit: 'kg',
        deloadWeeks: [DeloadWindow(_d(66), _d(73))],
      );
      expect(r.suggestion!.action, CoachAction.deload);
      final out = _engine.withReadiness(
        r,
        ReadinessAdjustment(checkIn: _c(66, 1, 1, 1), calibration: _hurts),
        history: stalled,
      );
      expect(identical(out, r), isTrue);
    });
  });

  group('calibrate', () {
    ReadinessOutcome o(
      int day,
      (int, int, int) answers,
      double? perf, [
      List<CoachRating> ratings = const [],
    ]) => ReadinessOutcome(
      checkIn: _c(day, answers.$1, answers.$2, answers.$3),
      performance: perf,
      ratings: ratings,
    );

    test('no low days: the prior, a low day shifts', () {
      final c = _model.calibrate([o(0, (2, 2, 2), 0.01)]);
      expect(c.belief, 1);
      expect(c.lowDays, 0);
      expect(c.shifts, isTrue);
    });

    test('one fine low day only tempers the prior', () {
      final c = _model.calibrate([
        o(0, (2, 2, 2), 0.01),
        o(3, (2, 2, 2), 0.01),
        o(7, (1, 2, 2), 0.04),
      ]);
      expect(c.lowDays, 1);
      expect(c.belief, closeTo(1 / 3 * -1 + 2 / 3 * 1, 1e-9));
      expect(c.shifts, isTrue);
    });

    test('three low days that went as well as the others: no shift', () {
      final c = _model.calibrate([
        o(0, (3, 2, 2), 0.01),
        o(2, (2, 2, 2), 0.01),
        o(4, (1, 2, 2), 0.02),
        o(7, (2, 1, 2), 0.01),
        o(9, (2, 2, 1), 0.03),
      ]);
      expect(c.lowDays, 3);
      expect(c.shifts, isFalse);
    });

    test('low days that went worse keep the shift', () {
      final c = _model.calibrate([
        o(0, (3, 2, 2), 0.01),
        o(2, (2, 2, 2), 0.01),
        o(4, (1, 2, 2), -0.03),
        o(7, (2, 1, 2), -0.02),
        o(9, (2, 2, 1), -0.04),
      ]);
      expect(c.belief, greaterThan(0.5));
      expect(c.shifts, isTrue);
    });

    test('"too easy" on low days counts against the shift', () {
      final c = _model.calibrate([
        o(4, (1, 2, 2), null, [CoachRating.tooEasy]),
        o(7, (2, 1, 2), null, [CoachRating.tooEasy]),
        o(9, (2, 2, 1), null, [CoachRating.tooEasy, CoachRating.right]),
      ]);
      expect(c.lowDays, 3);
      expect(c.shifts, isFalse);
    });

    test('a low day with neither lifts nor ratings is not evidence', () {
      final c = _model.calibrate([o(4, (1, 2, 2), null)]);
      expect(c.lowDays, 0);
      expect(c.belief, 1);
      expect(c.meanChange, isNull);
      expect(c.measuredLowDays, 0);
    });

    test('output-only average respects fullCount threshold and baseline', () {
      // Below fullCount (2 measured low days): no meanChange yet.
      final below = _model.calibrate([
        o(0, (3, 2, 2), 0.01),
        o(2, (2, 2, 2), 0.01),
        o(4, (1, 2, 2), -0.02),
        o(7, (2, 1, 2), -0.03),
      ]);
      expect(below.lowDays, 2);
      expect(below.measuredLowDays, 2);
      expect(below.meanChange, isNull);

      // 3rd low day with ratings only still leaves only 2 measured days.
      final ratingsOnly = _model.calibrate([
        o(0, (3, 2, 2), 0.01),
        o(2, (2, 2, 2), 0.01),
        o(4, (1, 2, 2), -0.02),
        o(7, (2, 1, 2), -0.03),
        o(9, (2, 2, 1), null, [CoachRating.tooHard]),
      ]);
      expect(ratingsOnly.lowDays, 3);
      expect(ratingsOnly.measuredLowDays, 2);
      expect(ratingsOnly.meanChange, isNull);

      // At fullCount (3 measured low days), baseline (+1%) is subtracted.
      final at = _model.calibrate([
        o(0, (3, 2, 2), 0.01),
        o(2, (2, 2, 2), 0.01),
        o(4, (1, 2, 2), -0.01), // -2% vs baseline
        o(7, (2, 1, 2), -0.02), // -3% vs baseline
        o(9, (2, 2, 1), -0.018), // -2.8% vs baseline
      ]);
      expect(at.lowDays, 3);
      expect(at.measuredLowDays, 3);
      expect(at.meanChange, closeTo(-0.026, 1e-9));

      // Low days stronger than baseline give a positive meanChange.
      final stronger = _model.calibrate([
        o(0, (3, 2, 2), 0.01),
        o(2, (2, 2, 2), 0.01),
        o(4, (1, 2, 2), 0.02),
        o(7, (2, 1, 2), 0.03),
        o(9, (2, 2, 1), 0.025),
      ]);
      expect(stronger.measuredLowDays, 3);
      expect(stronger.meanChange, closeTo(0.015, 1e-9));
      expect(stronger.shifts, isFalse);

      // Window cap: only the last 6 counted low days enter meanChange.
      final capped = _model.calibrate([
        o(0, (1, 2, 2), -0.10), // falls out of window
        for (var i = 1; i <= 6; i++) o(3 * i, (1, 2, 2), -0.02),
      ]);
      expect(capped.lowDays, 6);
      expect(capped.measuredLowDays, 6);
      expect(capped.meanChange, closeTo(-0.02, 1e-9));
    });
  });

  group('performance', () {
    ReadinessSession s(int w, int ex, int day, double kg, int reps) =>
        ReadinessSession(
          workoutId: w,
          exerciseId: ex,
          date: _d(day),
          sets: [CoachSet(weightKg: kg, reps: reps)],
        );

    test('mean top-set e1RM change against each lift\'s previous session', () {
      final p = _model.performances([
        s(1, 10, 0, 100, 8),
        s(2, 10, 7, 100, 5), // weaker
        s(1, 11, 0, 50, 10),
        s(2, 11, 7, 50, 10), // same
        s(2, 12, 7, 30, 10), // no previous session
      ])[2];
      final weaker = (100 * (1 + 5 / 30)) / (100 * (1 + 8 / 30)) - 1;
      expect(p, closeTo(weaker / 2, 1e-9));
    });

    test('reps of two sides count per side', () {
      ReadinessSession both(int w, int day, int reps) => ReadinessSession(
        workoutId: w,
        exerciseId: 10,
        date: _d(day),
        sets: [CoachSet(weightKg: 20, reps: reps)],
        repsBothSides: true,
      );
      expect(
        _model.performances([both(1, 0, 20), both(2, 7, 16)])[2],
        closeTo((1 + 8 / 30) / (1 + 10 / 30) - 1, 1e-9),
      );
      // One rep in all is not a rep on each side.
      expect(_model.performances([both(1, 0, 20), both(2, 7, 1)]), isEmpty);
    });

    test('a light session counts for its day, not against the next', () {
      ReadinessSession light(int w, int day) => ReadinessSession(
        workoutId: w,
        exerciseId: 10,
        date: _d(day),
        sets: const [CoachSet(weightKg: 80, reps: 8)],
        light: true,
      );
      final p = _model.performances([
        s(1, 10, 0, 100, 8),
        light(2, 7),
        light(3, 10),
        s(4, 10, 14, 100, 8),
      ]);
      expect(p[2], closeTo(-.2, 1e-9));
      expect(p[3], closeTo(-.2, 1e-9));
      expect(p[4], closeTo(0, 1e-9));
    });

    test('nothing without a previous session in the lookback', () {
      expect(
        _model.performances([s(1, 10, 0, 100, 8), s(2, 10, 60, 100, 5)]),
        isEmpty,
      );
    });
  });
}
