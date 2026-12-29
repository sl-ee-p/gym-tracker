// The rules that changed with engine version 4 (docs/COACH.md § 18): no added
// weight on a pure bodyweight lift on a low day, an assisted lift's ceiling,
// a deload week spent resting, windows counted in calendar days, and the next
// set measured against the plan the lifter was shown.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';

final _day0 = DateTime(2026, 7, 1, 18);

DateTime _day(int day, {int minutes = 0}) =>
    DateTime(2026, 7, 1 + day, 18, minutes);

CoachExposure _ex(int day, List<(double, int)> sets, {int minutes = 0}) =>
    CoachExposure(
      date: _day(day, minutes: minutes),
      sets: [for (final (w, r) in sets) CoachSet(weightKg: w, reps: r)],
    );

List<CoachExposure> _flat(int n, List<(double, int)> sets, {int every = 7}) => [
  for (var i = 0; i < n; i++) _ex(i * every, sets),
];

const _engine = ProgressionEngine();

final _low = ReadinessAdjustment(
  checkIn: ReadinessCheckIn(date: _day0, sleep: 1, soreness: 1, energy: 1),
  calibration: const ReadinessCalibration(belief: 1, lowDays: 8),
);

typedef _Plan = ({
  BodyLoad load,
  List<CoachExposure> history,
  CoachReport engine,
  CoachReport shown,
});

/// The plan for the day after [logged], on a low day with [low].
_Plan _plan(LoadType type, List<CoachExposure> logged, {bool low = false}) {
  final load = BodyLoad.of(
    type,
    history: logged,
    bodyWeightKg: 80,
    unit: 'kg',
    config: _engine.config,
  )!;
  final history = load.historyToEngine(logged);
  var report = _engine.analyze(
    history,
    now: logged.last.date.add(const Duration(days: 3)),
    unit: 'kg',
    equipment: load.equipment,
  );
  if (low) {
    report = _engine.withReadiness(
      report,
      _low,
      history: history,
      equipment: load.equipment,
    );
  }
  return (
    load: load,
    history: history,
    engine: report,
    shown: load.reportToLogged(report),
  );
}

List<CoachReasonCode> _codes(CoachReport r) => [
  for (final x in r.suggestion!.reasons) x.code,
];

void main() {
  group('a bodyweight lift never done with added load', () {
    // Three reps past the top of the range earn two steps; a low day takes
    // one off, and the other used to come out as "add 2.5 kg".
    final logged = [
      ..._flat(4, [(0, 8), (0, 8)]),
      _ex(28, [(0, 11), (0, 11)]),
    ];

    test('asks for a rep more on a normal day', () {
      final s = _plan(LoadType.bodyweight, logged).shown.suggestion!;
      expect(s.action, CoachAction.addReps);
      expect((s.weight, s.repsMin), (0, 12));
    });

    test('and never for weight on a low one', () {
      final plan = _plan(LoadType.bodyweight, logged, low: true);
      final s = plan.shown.suggestion!;
      expect(s.action, CoachAction.repeat);
      expect(s.weight, 0);
      expect(s.weightKg, 0);
      expect(s.repsMin, lessThanOrEqualTo(11));
      expect(_codes(plan.shown), contains(CoachReasonCode.readinessLighter));
      expect(
        _codes(plan.shown),
        isNot(contains(CoachReasonCode.hitTopOfRange)),
      );
    });

    NextSetAdvice after(_Plan plan, int reps) => plan.load.adviceToLogged(
      _engine.nextSet(
        plan.load.planAsShown(plan.engine),
        today: plan.load.setsToEngine([CoachSet(weightKg: 0, reps: reps)]),
        history: plan.history,
        equipment: plan.load.equipment,
      )!,
    );

    test('the next set knows the reps it was asked for', () {
      final plan = _plan(LoadType.bodyweight, logged);
      final missed = after(plan, 9);
      expect(
        missed.reasons.map((r) => r.code),
        contains(SetReasonCode.setTooHard),
      );
      expect(missed.repsMin, lessThanOrEqualTo(11));
      final made = after(plan, 12);
      expect(
        made.reasons.map((r) => r.code),
        isNot(contains(SetReasonCode.setTooHard)),
      );
    });

    test('nor does an easy first set on a low day add weight', () {
      final plan = _plan(LoadType.bodyweight, logged, low: true);
      final advice = plan.load.adviceToLogged(
        _engine.nextSet(
          plan.load.planAsShown(plan.engine),
          today: plan.load.setsToEngine(const [
            CoachSet(weightKg: 0, reps: 14),
          ]),
          history: plan.history,
          equipment: plan.load.equipment,
          rating: CoachRating.tooEasy,
        )!,
      );
      expect(advice.weight, 0);
    });
  });

  test('an assisted lift stops at no assistance, so a low day has some', () {
    final logged = [
      ..._flat(4, [(2.5, 8), (2.5, 8)]),
      _ex(28, [(2.5, 11), (2.5, 11)]),
    ];
    final normal = _plan(LoadType.assisted, logged);
    expect(normal.engine.suggestion!.weight, 80);
    expect(normal.shown.suggestion!.weight, 0);
    expect(_codes(normal.shown), contains(CoachReasonCode.assistanceDone));
    final low = _plan(LoadType.assisted, logged, low: true);
    expect(low.shown.suggestion!.weight, 2.5);
  });

  test('a body weight of nothing is no body weight', () {
    expect(
      BodyLoad.of(
        LoadType.assisted,
        history: _flat(3, [(20, 8)]),
        bodyWeightKg: 0,
        unit: 'kg',
        config: _engine.config,
      ),
      isNull,
    );
  });

  group('a deload week spent resting', () {
    final stalled = _flat(10, [(90, 8), (90, 6)]); // days 0 to 63
    CoachReport at(int day, DeloadWindow week, [List<CoachExposure>? h]) =>
        _engine.analyze(
          h ?? stalled,
          now: _day(day),
          unit: 'kg',
          deloadWeeks: [week],
        );
    final midnight = DateTime(2026, 7, 1);
    DateTime d(int day) =>
        DateTime(midnight.year, midnight.month, midnight.day + day);
    final week = DeloadWindow(d(64), d(71));

    test('is one: no second deload right after it', () {
      expect(
        at(72, DeloadWindow(d(0), d(0))).status,
        CoachStatus.stalled,
        reason: 'without it',
      );
      final r = at(72, week);
      expect(r.status, CoachStatus.holding);
      expect(r.deload, isNull);
      expect(r.suggestion!.action, CoachAction.resume);
      expect(r.suggestion!.weight, 87.5);
      expect(_codes(r), [CoachReasonCode.deloadDone]);
    });

    test('and the stall is counted afresh from the next session', () {
      final r = at(80, week, [
        ...stalled,
        _ex(73, [(90, 8), (90, 6)]),
      ]);
      expect(r.status, isNot(CoachStatus.stalled));
      expect(r.stalledSessions, 0);
    });

    test('one ended after a day or two is not', () {
      expect(at(72, DeloadWindow(d(64), d(66))).status, CoachStatus.stalled);
    });

    test('nor is one for a lift that was fine', () {
      final climb = [
        _ex(42, [(85, 8), (85, 7)]),
        _ex(49, [(87.5, 8), (87.5, 7)]),
        _ex(63, [(90, 8), (90, 7)]),
      ];
      expect(at(72, week, climb).status, CoachStatus.progressing);
    });
  });

  // Weekdays repeat, so there is always a session exactly 3, 6 or 12 weeks
  // back: half an hour either way must not decide whether it counts.
  test('the time of day changes nothing', () {
    List<CoachExposure> threeAWeek(int n, int lastMinutes) => [
      for (var i = 0; i < n; i++)
        _ex(7 * (i ~/ 3) + const [0, 2, 4][i % 3], const [
          (90, 8),
          (90, 6),
        ], minutes: i == n - 1 ? lastMinutes : 0),
    ];
    for (var n = 10; n < 45; n++) {
      final early = _engine.analyze(
        threeAWeek(n, -30),
        now: _day(7 * (n ~/ 3) + 6),
        unit: 'kg',
      );
      final late = _engine.analyze(
        threeAWeek(n, 30),
        now: _day(7 * (n ~/ 3) + 6),
        unit: 'kg',
      );
      expect(late.status, early.status, reason: '$n sessions');
      expect(late.deload?.sessions, early.deload?.sessions, reason: '$n');
    }
  });
}
