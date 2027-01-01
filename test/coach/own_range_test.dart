// The lifter's own rep range and effort (docs/COACH.md § 21, plan 13 G1).
// Without them every answer is as before: engine_v6_test.dart holds a digest
// of those, and the coach guard its reports.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';

const _engine = ProgressionEngine();
final _day0 = DateTime(2026, 7, 1);

DateTime _d(int day) => DateTime(_day0.year, _day0.month, _day0.day + day);

CoachExposure _ex(int day, List<(double, int)> sets) => CoachExposure(
  date: _d(day),
  sets: [for (final (w, r) in sets) CoachSet(weightKg: w, reps: r)],
  workoutSessionId: day,
);

/// [count] weekly sessions of 60 kg, 8 and 7 reps.
List<CoachExposure> _sixtyByEight([int count = 6]) => [
  for (var i = 0; i < count; i++) _ex(7 * i, [(60, 8), (60, 7)]),
];

CoachReport _plan(
  List<CoachExposure> history, {
  OwnReps? own,
  int? nowDay,
  ProgressionEngine engine = _engine,
  bool bothSides = false,
  List<DeloadWindow> weeks = const [],
}) => engine.analyze(
  history,
  now: nowDay == null
      ? history.last.date.add(const Duration(days: 7))
      : _d(nowDay),
  unit: 'kg',
  ownReps: own,
  repsBothSides: bothSides,
  deloadWeeks: weeks,
);

/// Trains once a week as the coach says, [weeks] times, with a best of
/// [oneRepMax] that doesn't change: as many reps as it allows, up to what was
/// asked. Returns what was asked and done.
List<({CoachSuggestion asked, int reps})> _follow(
  List<CoachExposure> history,
  OwnReps own, {
  required double oneRepMax,
  int weeks = 8,
}) {
  final past = [...history];
  final done = <({CoachSuggestion asked, int reps})>[];
  for (var i = 0; i < weeks; i++) {
    final day = calendarDays(past.last.date) + 7;
    final s = _plan(past, own: own, nowDay: day).suggestion!;
    final can = (30 * (oneRepMax / s.weightKg - 1)).floor();
    final reps = max(1, min(can, s.repsMax));
    past.add(_ex(day, [(s.weightKg, reps), (s.weightKg, max(1, reps - 1))]));
    done.add((asked: s, reps: reps));
  }
  return done;
}

int calendarDays(DateTime date) => DateTime.utc(
  date.year,
  date.month,
  date.day,
).difference(DateTime.utc(_day0.year, _day0.month, _day0.day)).inDays;

void main() {
  group("the lifter's own range", () {
    test('takes the place of the learned one', () {
      final learned = _plan(_sixtyByEight()).range;
      expect((learned.lo, learned.hi, learned.own), (6, 8, false));
      final report = _plan(_sixtyByEight(), own: (lo: 7, hi: 10));
      expect((report.range.lo, report.range.hi), (7, 10));
      expect(report.range.own, isTrue);
      // 8 is the top of the learned range, and two short of this one.
      expect(report.suggestion!.action, CoachAction.addReps);
      expect(report.suggestion!.repsMin, 9);
      expect(report.suggestion!.repsMax, 10);
      expect(_plan(_sixtyByEight()).suggestion!.action, CoachAction.addWeight);
    });

    test('is not moved by the training goal', () {
      for (final goal in CoachGoal.values) {
        final range = _plan(
          _sixtyByEight(),
          own: (lo: 7, hi: 10),
          engine: ProgressionEngine(CoachConfig.forGoal(goal)),
        ).range;
        expect((range.lo, range.hi), (7, 10), reason: goal.name);
        expect(range.goalAdjusted, isFalse, reason: goal.name);
      }
    });

    test('counts a side of a lift whose reps count both', () {
      final report = _plan(
        [
          for (var i = 0; i < 6; i++) _ex(7 * i, [(20, 16), (20, 14)]),
        ],
        own: (lo: 7, hi: 10),
        bothSides: true,
      );
      expect((report.range.lo, report.range.hi), (14, 20));
      expect(report.suggestion!.repsMin, 18);
      expect(report.suggestion!.repsMax, 20);
    });

    test('of one number adds weight once it is reached', () {
      final report = _plan(_sixtyByEight(), own: (lo: 8, hi: 8));
      expect(report.suggestion!.action, CoachAction.addWeight);
      expect(report.suggestion!.repsMin, 8);
      expect(report.suggestion!.repsMax, 8);
    });

    test('holds for the first sessions of a lift too', () {
      int asked(int reps) => _plan(
        [
          _ex(0, [(40, reps)]),
        ],
        own: (lo: 6, hi: 8),
      ).suggestion!.repsMin;
      expect(asked(3), 6);
      expect(asked(6), 7);
      expect(asked(12), 8);
      expect(_plan(const [], own: (lo: 6, hi: 8), nowDay: 0).range.hi, 8);
    });

    test('is not stretched where a step is a big part of the weight', () {
      final curls = [
        for (var i = 0; i < 6; i++) _ex(7 * i, [(10, 12), (10, 12)]),
      ];
      expect(_plan(curls).suggestion!.action, isNot(CoachAction.addWeight));
      final own = _plan(curls, own: (lo: 10, hi: 12)).suggestion!;
      expect(own.action, CoachAction.addWeight);
      expect(
        own.reasons.map((r) => r.code),
        isNot(contains(CoachReasonCode.bigStepRepsFirst)),
      );
    });

    test('does not change how the sets score', () {
      final plain = _plan(_sixtyByEight());
      final own = _plan(_sixtyByEight(), own: (lo: 15, hi: 20));
      expect(own.showsOneRepMax, plain.showsOneRepMax);
      expect(own.latestValueKg, plain.latestValueKg);
      expect(own.changePercent, plain.changePercent);
    });
  });

  group('a range above what the lifter does', () {
    test('goes straight to a weight that fits it', () {
      final s = _plan(_sixtyByEight(), own: (lo: 12, hi: 15)).suggestion!;
      // 60 × 8 is worth 54.3 × 12.
      expect(s.action, CoachAction.stepBack);
      expect(s.weight, 55);
      expect((s.repsMin, s.repsMax), (12, 15));
      expect(s.reasons.single.code, CoachReasonCode.ownRangeLighter);
      expect(s.reasons.single.reps, 8);
      expect(s.reasons.single.target, 12);
    });

    test('and the lighter weeks that follow are no deload', () {
      for (final max1 in [72.0, 76.0, 80.0]) {
        final done = _follow(_sixtyByEight(), (
          lo: 12,
          hi: 15,
        ), oneRepMax: max1);
        final weights = [for (final x in done) x.asked.weightKg];
        // Never back up to where the lifter can't do the reps.
        expect(weights.reduce(max), lessThanOrEqualTo(57.5), reason: '$done');
        expect(
          done.map((x) => x.asked.action),
          everyElement(isNot(anyOf(CoachAction.deload, CoachAction.resume))),
          reason: '$max1: $done',
        );
        // In the range from the third session on.
        for (final x in done.skip(2)) {
          expect(x.reps, greaterThanOrEqualTo(11), reason: '$max1: $done');
        }
      }
    });

    test('nor do they make a deload week across lifts', () {
      final history = _sixtyByEight();
      final after = [
        ...history,
        _ex(42, [(50, 13), (50, 12)]),
        _ex(49, [(50, 14), (50, 13)]),
      ];
      expect(_engine.lightSessionDates(after), isNotEmpty);
      expect(
        _engine.lightSessionDates(after, ownReps: (lo: 12, hi: 15)),
        isEmpty,
      );
    });

    test('while a real light day stays one', () {
      final after = [
        ..._sixtyByEight(),
        _ex(42, [(50, 8), (50, 8)]),
      ];
      expect(_engine.lightSessionDates(after, ownReps: (lo: 6, hi: 8)), [
        _d(42),
      ]);
      final report = _plan(after, own: (lo: 6, hi: 8));
      expect(
        report.suggestion!.reasons.first.code,
        CoachReasonCode.lightSessionIgnored,
      );
      expect(report.suggestion!.weight, greaterThanOrEqualTo(60));
    });
  });

  test('a range below what the lifter does is reached in a few sessions', () {
    final done = _follow(_sixtyByEight(), (lo: 3, hi: 5), oneRepMax: 76);
    expect(done.first.asked.action, CoachAction.addWeight);
    // Two steps at a time at most.
    var before = 60.0;
    for (final x in done) {
      expect(x.asked.weightKg - before, lessThanOrEqualTo(5.01));
      before = x.asked.weightKg;
    }
    expect(done.last.asked.weightKg, greaterThanOrEqualTo(65));
    expect(done.last.reps, inInclusiveRange(3, 5));
  });

  test('a range chosen in the middle of a stall', () {
    final stalled = [
      for (var i = 0; i < 12; i++) _ex(4 * i, [(60, 7), (60, 5)]),
    ];
    expect(_plan(stalled).status, CoachStatus.stalled);
    // Lower reps: more weight is the answer, not a deload.
    final lower = _plan(stalled, own: (lo: 4, hi: 6));
    expect(lower.suggestion!.action, CoachAction.addWeight);
    expect(lower.deload, isNull);
    // The deload of a range that changes nothing else uses its reps.
    final same = _plan(stalled, own: (lo: 5, hi: 9));
    expect(same.status, CoachStatus.stalled);
    expect(same.deload!.reps, 5);
  });

  test('a deload week done before the range was chosen stays a deload', () {
    final week = DeloadWindow(_d(42), _d(49));
    final history = [
      ..._sixtyByEight(),
      // 10% under, at the bottom of the learned range.
      _ex(43, [(52.5, 6), (52.5, 6)]),
    ];
    for (final own in [null, (lo: 3, hi: 5), (lo: 10, hi: 12)]) {
      final report = _plan(history, own: own, nowDay: 50, weeks: [week]);
      expect(report.suggestion!.action, CoachAction.resume, reason: '$own');
      expect(report.suggestion!.weight, 60, reason: '$own');
    }
  });

  test('a deload week done as asked, at the reps of the range, is one', () {
    final week = DeloadWindow(_d(42), _d(49));
    // The weight has just gone up, so 10% off it isn't light beside the
    // others: only what was asked for says that it was a deload.
    final history = [
      for (var i = 0; i < 5; i++) _ex(7 * i, [(50, 8), (50, 7)]),
      _ex(35, [(55, 8), (55, 7)]),
    ];
    const own = (lo: 10, hi: 12);
    final asked = _plan(history, own: own, nowDay: 43, weeks: [week]);
    expect(asked.suggestion!.action, CoachAction.deload);
    final (kg, reps) = (asked.suggestion!.weight, asked.suggestion!.repsMin);
    expect((kg, reps), (47.5, 10));
    final after = _plan(
      [
        ...history,
        _ex(43, [(kg, reps), (kg, reps)]),
      ],
      own: own,
      nowDay: 50,
      weeks: [week],
    );
    expect(after.suggestion!.action, CoachAction.resume);
    expect(after.suggestion!.weight, 55);
  });

  test('a bodyweight lift gets a belt at the top of the range', () {
    final history = [
      for (var i = 0; i < 6; i++) _ex(7 * i, [(0, 10), (0, 9)]),
    ];
    CoachSuggestion ask(OwnReps? own) {
      final load = BodyLoad.of(
        LoadType.bodyweight,
        history: history,
        bodyWeightKg: 80,
        unit: 'kg',
        config: _engine.config,
        ownReps: own,
      )!;
      return load
          .reportToLogged(
            _engine.analyze(
              load.historyToEngine(history),
              now: _d(42),
              unit: 'kg',
              equipment: load.equipment,
              ownReps: own,
            ),
          )
          .suggestion!;
    }

    // Reps first, up to 15, without a range.
    expect(ask(null).weight, 0);
    expect(ask(null).repsMin, 11);
    final own = ask((lo: 6, hi: 10));
    expect(own.action, CoachAction.addWeight);
    expect(own.weight, 2.5);
    expect((own.repsMin, own.repsMax), (6, 10));
  });

  group('the effort to aim for', () {
    final history = _sixtyByEight();
    NextSetAdvice after(double rpe, {double? target}) => _engine.nextSet(
      _plan(history),
      today: [CoachSet(weightKg: 62.5, reps: 8, rpe: rpe)],
      history: history,
      targetRpe: target,
    )!;
    Set<SetReasonCode> why(NextSetAdvice a) => {
      for (final r in a.reasons) r.code,
    };

    test('is what a logged effort is compared with', () {
      // Without one, the usual is 9 until the lifter has logged some.
      expect(why(after(8)), isNot(contains(SetReasonCode.setTooHard)));
      expect(after(8).rest, NextSetRest.normal);
      expect(after(8, target: 7).rest, NextSetRest.long);
      expect(after(7).rest, NextSetRest.short);
      expect(after(7, target: 7).rest, NextSetRest.normal);
    });

    test('changes nothing while sets are not rated', () {
      NextSetAdvice plain(double? target) => _engine.nextSet(
        _plan(history),
        today: const [CoachSet(weightKg: 62.5, reps: 7)],
        history: history,
        targetRpe: target,
      )!;
      final a = plain(null), b = plain(6.5);
      expect((b.weight, b.repsMin, b.rest), (a.weight, a.repsMin, a.rest));
      expect(why(b), why(a));
    });
  });
}
