// The rules that changed with engine version 2 (docs/COACH.md § 18): reps
// per side, breaks and deloads in the comparison window, the lightest
// loadable weight, ratings by workout, and the next set after them.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';

final _day0 = DateTime(2026, 7, 1);

DateTime _day(int day) => _day0.add(Duration(days: day));

CoachExposure ex(int day, List<(double, int)> sets, {int? workout}) =>
    CoachExposure(
      date: _day(day),
      sets: [for (final (w, r) in sets) CoachSet(weightKg: w, reps: r)],
      workoutSessionId: workout,
    );

/// [n] identical sessions, [every] days apart.
List<CoachExposure> flat(
  int n,
  List<(double, int)> sets, {
  int startDay = 0,
  int every = 7,
}) => [for (var i = 0; i < n; i++) ex(startDay + i * every, sets)];

const _engine = ProgressionEngine();

CoachReport run(
  List<CoachExposure> history,
  int day, {
  bool bothSides = false,
  CoachEquipment equipment = const CoachEquipment.stack(),
  List<CoachFeedback> feedback = const [],
}) => _engine.analyze(
  history,
  now: _day(day),
  unit: 'kg',
  equipment: equipment,
  feedback: feedback,
  repsBothSides: bothSides,
);

Set<CoachReasonCode> codes(CoachReport r) => {
  for (final x in r.suggestion!.reasons) x.code,
};

void main() {
  group('both sides', () {
    // 22 in total is 11 a side.
    final history = flat(4, [(24, 22), (24, 22)]);

    test('the estimate is of one side, so it stays a 1RM', () {
      final r = run(history, 24, bothSides: true);
      expect(r.showsOneRepMax, isTrue);
      expect(r.trend.last.valueKg, closeTo(24 * (1 + 11 / 30), 1e-9));
    });

    test('one more rep is one more on each side', () {
      final r = run(
        [
          ...flat(3, [(24, 22), (24, 22)]),
          ex(21, [(24, 20), (24, 18)]),
        ],
        24,
        bothSides: true,
      );
      expect(r.range.toString(), '18-22');
      expect(r.suggestion!.action, CoachAction.addReps);
      expect((r.suggestion!.repsMin, r.suggestion!.repsMax), (22, 22));
    });

    test('an odd total still gets an even target', () {
      final r = run(
        [
          ...flat(3, [(24, 22), (24, 22)]),
          ex(21, [(24, 19), (24, 18)]),
        ],
        24,
        bothSides: true,
      );
      expect(r.suggestion!.repsMin, 20);
    });
  });

  group('what counts as strength lost', () {
    test('a welcome-back session is a step taken, not one to ignore', () {
      final r = run([
        ...flat(5, [(100, 8), (100, 7)]),
        ex(63, [(90, 7), (90, 6)]),
      ], 66);
      expect(codes(r), isNot(contains(CoachReasonCode.lightSessionIgnored)));
      expect(r.suggestion!.weight, 90);
    });

    test('a new best is no stall, even when the old best aged out', () {
      final r = run([
        ex(0, [(100, 10), (100, 9)]),
        ...flat(8, [(90, 8), (90, 7)], startDay: 10, every: 10),
        ex(90, [(95, 8), (95, 7)]),
      ], 93);
      expect(r.status, isNot(CoachStatus.stalled));
    });

    test('a deload does not drag the change down', () {
      final r = run([
        ex(0, [(80, 8), (80, 7)]),
        ex(7, [(82.5, 8), (82.5, 7)]),
        ex(14, [(85, 8), (85, 7)]),
        ex(21, [(87.5, 8), (87.5, 7)]),
        ex(28, [(75, 8), (75, 8)]),
      ], 31);
      expect(r.changePercent, greaterThan(0));
      expect(r.trend, hasLength(4));
    });

    test('the change says how many days it spans', () {
      expect(run(flat(3, [(90, 8), (90, 7)], every: 5), 13).changeDays, 10);
      expect(run(flat(8, [(90, 8), (90, 7)]), 52).changeDays, 28);
      expect(run(flat(1, [(90, 8)]), 3).changeDays, isNull);
    });
  });

  group('deloads', () {
    test('a break in the lift\'s own deload is not cut twice', () {
      final r = run([
        ...flat(14, [(90, 8), (90, 6)], every: 3),
        ex(42, [(80, 6), (80, 6)]),
      ], 70);
      if (r.status == CoachStatus.deloading) {
        expect(r.suggestion!.weight, 80);
        expect(codes(r), isNot(contains(CoachReasonCode.welcomeBack)));
      } else {
        fail('expected a deload, got ${r.status}: ${r.suggestion}');
      }
    });

    test('missing before and after a deload is not missing twice', () {
      final r = run([
        ...flat(10, [(90, 8), (90, 6)]),
        ex(70, [(90, 5), (90, 5)]),
        ex(77, [(80, 6), (80, 6)]),
        ex(84, [(90, 5), (90, 5)]),
      ], 87);
      expect(codes(r), isNot(contains(CoachReasonCode.missedTwice)));
      expect(r.suggestion!.weight, 90);
    });
  });

  group('the lightest loadable weight', () {
    const plates = CoachEquipment.plates(barWeightKg: 20);

    test('no step back from the empty bar: the same weight again', () {
      final r = run(
        [
          ...flat(3, [(20, 10), (20, 9)]),
          ex(21, [(20, 5), (20, 5)]),
          ex(28, [(20, 5), (20, 5)]),
        ],
        31,
        equipment: plates,
      );
      expect(r.suggestion!.action, CoachAction.repeat);
      expect(r.suggestion!.weight, 20);
      expect(codes(r), contains(CoachReasonCode.belowRange));
    });

    test('after a break on the empty bar: same weight, no cut quoted', () {
      final r = run(
        [
          ...flat(3, [(20, 10), (20, 9)]),
          ex(21, [(20, 9), (20, 9)]),
        ],
        60,
        equipment: plates,
      );
      expect(r.suggestion!.weight, 20);
      final reason = r.suggestion!.reasons.firstWhere(
        (x) => x.code == CoachReasonCode.welcomeBack,
      );
      expect(reason.percent, isNull);
      expect(reason.days, 39);
    });
  });

  group('ratings', () {
    CoachFeedback rate(int day, CoachRating rating, {int? workout}) =>
        CoachFeedback(
          date: _day(day),
          action: CoachAction.addWeight,
          weightKg: 90,
          repsMin: 6,
          repsMax: 8,
          rating: rating,
          workoutSessionId: workout,
        );

    test('two workouts in a day: the rating stays with its own', () {
      final history = [
        ex(0, [(85, 8), (85, 7)], workout: 1),
        ex(7, [(87.5, 8), (87.5, 7)], workout: 2),
        ex(14, [(87.5, 7), (87.5, 7)], workout: 3),
        ex(14, [(90, 8), (90, 7)], workout: 4),
      ];
      CoachAction action(int workout) => run(
        history,
        17,
        feedback: [rate(14, CoachRating.tooHard, workout: workout)],
      ).suggestion!.action;
      expect(action(4), CoachAction.repeat);
      expect(action(3), CoachAction.addWeight);
    });

    test('"too easy" under the range does not raise the weight', () {
      final r = run(
        [
          ex(0, [(85, 8), (85, 7)]),
          ex(7, [(87.5, 8), (87.5, 7)]),
          ex(14, [(90, 4), (90, 4)]),
        ],
        17,
        feedback: [rate(14, CoachRating.tooEasy)],
      );
      expect(r.suggestion!.action, isNot(CoachAction.addWeight));
      expect(r.suggestion!.weight, 90);
    });
  });

  group('next set', () {
    NextSetAdvice next(
      List<CoachExposure> history,
      List<CoachSet> today, {
      CoachRating? rating,
    }) {
      final day = history.last.date.difference(_day0).inDays + 3;
      return _engine.nextSet(
        run(history, day),
        today: today,
        history: history,
        rating: rating,
      )!;
    }

    test('one tap on the first set does not lower every set after it', () {
      final history = flat(5, [(82.5, 8), (80, 8), (77.5, 8)]);
      final advice = next(history, const [
        CoachSet(weightKg: 82.5, reps: 5),
        CoachSet(weightKg: 77.5, reps: 8),
      ], rating: CoachRating.tooHard);
      expect(
        advice.reasons.map((r) => r.code),
        isNot(contains(SetReasonCode.setFeltHard)),
      );
    });

    test('a jump that was too big goes back to the weight that worked', () {
      final advice = next(flat(5, [(100, 10), (100, 9)]), const [
        CoachSet(weightKg: 100, reps: 10),
        CoachSet(weightKg: 120, reps: 2),
      ]);
      expect(advice.action, NextSetAction.stepDown);
      expect(advice.weight, 100);
      expect(advice.repsMin, lessThanOrEqualTo(10));
    });

    test('a failed light set never asks for more than the range', () {
      final advice = next(flat(5, [(100, 10), (100, 9)]), const [
        CoachSet(weightKg: 100, reps: 10),
        CoachSet(weightKg: 40, reps: 2),
      ]);
      expect(advice.repsMin, lessThanOrEqualTo(10));
      expect(advice.repsMax ?? 0, lessThanOrEqualTo(10));
    });
  });

  group('body weight', () {
    BodyLoad load(List<CoachExposure> history) => BodyLoad.of(
      LoadType.bodyweight,
      history: history,
      bodyWeightKg: 80,
      unit: 'kg',
      config: _engine.config,
    )!;

    CoachReport engineReport(List<CoachExposure> history, int day) {
      final l = load(history);
      return run(l.historyToEngine(history), day, equipment: l.equipment);
    }

    test('nothing under body weight: hold, with fewer reps', () {
      final history = flat(5, [(0, 8), (0, 7)]);
      final l = load(history);
      final report = engineReport(history, 31);
      final advice = l.adviceToLogged(
        _engine.nextSet(
          report,
          today: l.setsToEngine(const [CoachSet(weightKg: 0, reps: 3)]),
          history: l.historyToEngine(history),
          equipment: l.equipment,
        )!,
      );
      expect(advice.weight, 0);
      expect(advice.repsMin, lessThan(6));
      expect(advice.action, isNot(NextSetAction.stepDown));
    });

    test('a low day cannot take weight off body weight', () {
      final history = [
        ...flat(4, [(0, 8), (0, 7)]),
        ex(28, [(0, 7), (0, 7)]),
      ];
      final l = load(history);
      final report = _engine.withReadiness(
        engineReport(history, 31),
        ReadinessAdjustment(
          checkIn: ReadinessCheckIn(
            date: _day(31),
            sleep: 1,
            soreness: 1,
            energy: 1,
          ),
          calibration: const ReadinessCalibration(belief: 1, lowDays: 8),
        ),
        history: l.historyToEngine(history),
        equipment: l.equipment,
      );
      expect(codes(report), isNot(contains(CoachReasonCode.readinessLighter)));
    });

    test('a rep more on the ladder does not also say the top was hit', () {
      final history = flat(5, [(0, 8), (0, 8)]);
      final l = load(history);
      final r = l.reportToLogged(engineReport(history, 31));
      expect(r.suggestion!.action, CoachAction.addReps);
      expect(codes(r), isNot(contains(CoachReasonCode.hitTopOfRange)));
    });

    test('after a break, no rep record is asked for', () {
      final history = flat(5, [(0, 8), (0, 8)]);
      final l = load(history);
      final r = l.reportToLogged(engineReport(history, 70));
      expect(r.suggestion!.weight, 0);
      expect(r.suggestion!.repsMin, lessThanOrEqualTo(8));
      expect(codes(r), contains(CoachReasonCode.welcomeBack));
    });
  });
}
