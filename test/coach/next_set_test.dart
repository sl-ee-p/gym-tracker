import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/load_grid.dart';
import 'package:gym_app/coach/next_set.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/utils/plate_calculator.dart';

final _day0 = DateTime(2026, 7, 1);

/// One set in kg, with an optional RPE.
CoachSet s(double w, int r, [double? rpe]) =>
    CoachSet(weightKg: w, reps: r, rpe: rpe);

/// One session [day] days after day 0.
CoachExposure ex(int day, List<CoachSet> sets) => CoachExposure(
  date: _day0.add(Duration(days: day)),
  sets: sets,
);

/// [n] identical weekly sessions.
List<CoachExposure> weekly(int n, List<CoachSet> sets) => [
  for (var i = 0; i < n; i++) ex(i * 7, sets),
];

/// 27.5 kg × 10, 9 every week: range 8-10, one rep lost per set, two sets.
/// The plan is 30 kg × 8-10.
final _steady = weekly(6, [s(27.5, 10), s(27.5, 9)]);

/// Same, but the second set keeps every rep: the usual drop is 0.
final _noDrop = weekly(6, [s(27.5, 10), s(27.5, 10)]);

/// 30 × 10, 8: the 2nd set is short, so the plan is 30 × 10, then × 9.
final _secondShort = weekly(6, [s(30, 10), s(30, 8)]);

/// A lifter who logs RPE 10 on every set, and one who logs 8.
final _rpe10 = weekly(6, [s(27.5, 10, 10), s(27.5, 9, 10)]);
final _rpe8 = weekly(6, [s(27.5, 10, 8), s(27.5, 9, 8)]);

const _lb = 1 / coachLbsPerKg;
const _bar = CoachEquipment.plates(barWeightKg: 20);

class _Case {
  const _Case(
    this.name,
    this.history,
    this.today, {
    this.daysAfterLast = 3,
    this.unit = 'kg',
    this.equipment = const CoachEquipment.stack(),
    this.rating,
    this.planWeight,
    required this.action,
    required this.weight,
    required this.repsMin,
    this.repsMax,
    this.reasons = const [],
    this.rest,
    this.setNumber,
  });

  final String name;
  final List<CoachExposure> history;
  final List<CoachSet> today;
  final int daysAfterLast;
  final String unit;
  final CoachEquipment equipment;
  final CoachRating? rating;

  /// The session plan's weight, checked so a broken fixture shows up as
  /// such rather than as a wrong next set.
  final double? planWeight;
  final NextSetAction action;
  final double weight;
  final int repsMin;
  final int? repsMax;
  final List<SetReasonCode> reasons;
  final NextSetRest? rest;
  final int? setNumber;
}

final _cases = <_Case>[
  _Case(
    'the owner\'s example: 30 × 8 planned, got 5, so lighter',
    _steady,
    [s(30, 5)],
    planWeight: 30,
    action: NextSetAction.stepDown,
    weight: 27.5,
    repsMin: 7,
    repsMax: 10,
    reasons: [SetReasonCode.setTooHard, SetReasonCode.setStepDown],
    rest: NextSetRest.long,
    setNumber: 2,
  ),
  _Case(
    'in the range: hold, minus the usual drop',
    _steady,
    [s(30, 9)],
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 8,
    reasons: [SetReasonCode.setFatigueExpected],
    rest: NextSetRest.normal,
  ),
  _Case(
    'above the range: hold, minus the usual drop',
    _steady,
    [s(30, 12)],
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 11,
    reasons: [SetReasonCode.setFatigueExpected],
  ),
  _Case(
    'top of the range at an easy RPE: hold at the top, short rest',
    _steady,
    [s(30, 10, 7)],
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 10,
    reasons: [SetReasonCode.setFeltEasy],
    rest: NextSetRest.short,
  ),
  _Case(
    'a "too easy" rating counts as an easy set',
    _steady,
    [s(30, 10)],
    rating: CoachRating.tooEasy,
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 10,
    reasons: [SetReasonCode.setFeltEasy],
  ),
  _Case(
    'a "too hard" rating allows one more rep of drop',
    _steady,
    [s(30, 10)],
    rating: CoachRating.tooHard,
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 8,
    reasons: [SetReasonCode.setFeltHard],
    rest: NextSetRest.long,
  ),
  _Case(
    'failed set: two steps lighter, longer rest',
    _steady,
    [s(30, 3)],
    action: NextSetAction.stepDown,
    weight: 25,
    repsMin: 8,
    repsMax: 10,
    reasons: [
      SetReasonCode.setTooHard,
      SetReasonCode.setFailed,
      SetReasonCode.setStepDown,
    ],
    rest: NextSetRest.long,
  ),
  _Case(
    'four reps under the range: two steps lighter',
    _steady,
    [s(30, 4)],
    action: NextSetAction.stepDown,
    weight: 25,
    repsMin: 10,
    repsMax: 10,
    reasons: [SetReasonCode.setTooHard, SetReasonCode.setStepDown],
  ),
  _Case(
    'in the range, but the next set is predicted under it: lighter',
    [
      ...weekly(2, [s(30, 10), s(30, 7)]),
      for (var i = 2; i < 6; i++) ex(i * 7, [s(30, 9), s(30, 6)]),
    ],
    [s(30, 9)],
    planWeight: 30,
    action: NextSetAction.stepDown,
    weight: 27.5,
    repsMin: 9,
    repsMax: 10,
    reasons: [SetReasonCode.setFatigueExpected, SetReasonCode.setStepDown],
  ),
  _Case(
    'a failed set after a good one is an off set: same weight, rest longer',
    _steady,
    [s(30, 9), s(30, 3)],
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 7,
    reasons: [
      SetReasonCode.plannedSetsDone,
      SetReasonCode.setTooHard,
      SetReasonCode.setFailed,
    ],
    rest: NextSetRest.long,
  ),
  _Case(
    'one under the range with no usual drop: hold, honest target',
    _noDrop,
    [s(30, 7)],
    planWeight: 30,
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 7,
    reasons: [SetReasonCode.setTooHard],
    rest: NextSetRest.long,
  ),
  _Case(
    'set 1 as planned: set 2 keeps the plan\'s own target',
    _secondShort,
    [s(30, 10)],
    planWeight: 30,
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 9,
    reasons: [SetReasonCode.setOnPlan],
  ),
  _Case(
    'usual sets done: the advice is for an optional extra set',
    _steady,
    [s(30, 9), s(30, 8)],
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 7,
    reasons: [SetReasonCode.plannedSetsDone, SetReasonCode.setFatigueExpected],
    setNumber: 3,
  ),
  _Case(
    'after a step down, the next set builds on the lighter weight',
    _steady,
    [s(30, 5), s(27.5, 8)],
    action: NextSetAction.hold,
    weight: 27.5,
    repsMin: 7,
    reasons: [SetReasonCode.plannedSetsDone, SetReasonCode.setFatigueExpected],
  ),
  _Case(
    'a heavier weight than advised is judged on its own',
    _steady,
    [s(32.5, 6)],
    action: NextSetAction.stepDown,
    weight: 30,
    repsMin: 8,
    repsMax: 10,
    reasons: [SetReasonCode.setTooHard, SetReasonCode.setStepDown],
  ),
  _Case(
    'RPE 10 is normal for a lifter who always logs 10',
    _rpe10,
    [s(30, 10, 10)],
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 9,
    reasons: [SetReasonCode.setFatigueExpected],
  ),
  _Case(
    'RPE 10 is hard for a lifter who usually logs 8',
    _rpe8,
    [s(30, 10, 10)],
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 8,
    reasons: [SetReasonCode.setFeltHard],
    rest: NextSetRest.long,
  ),
  _Case(
    'warm-ups and empty sets never count',
    _steady,
    [s(0, 10), s(30, 0), s(30, 9)],
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 8,
    setNumber: 2,
  ),
  _Case(
    'after a cautious plan, an easy set earns one step back up',
    _steady,
    [s(27.5, 11, 6)],
    daysAfterLast: 20,
    planWeight: 27.5,
    action: NextSetAction.stepUp,
    weight: 30,
    repsMin: 8,
    repsMax: 10,
    reasons: [SetReasonCode.setFeltEasy, SetReasonCode.setStepUp],
  ),
  _Case(
    '...but only once',
    _steady,
    [s(27.5, 11, 6), s(30, 11, 6)],
    daysAfterLast: 20,
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 10,
    reasons: [SetReasonCode.plannedSetsDone, SetReasonCode.setFeltEasy],
  ),
  _Case(
    'without a cautious plan an easy set never adds weight',
    _steady,
    [s(30, 12, 6)],
    action: NextSetAction.hold,
    weight: 30,
    repsMin: 10,
  ),
  _Case(
    'lb lifter: the lighter weight is on the lb grid',
    weekly(6, [s(100 * _lb, 10), s(100 * _lb, 9)]),
    [s(105 * _lb, 5)],
    unit: 'lbs',
    planWeight: 105,
    action: NextSetAction.stepDown,
    weight: 100,
    repsMin: 6,
    repsMax: 10,
  ),
  _Case(
    'barbell: the plates decide the lighter weight',
    weekly(6, [s(60, 10), s(60, 9)]),
    [s(62.5, 4)],
    equipment: _bar,
    planWeight: 62.5,
    action: NextSetAction.stepDown,
    weight: 57.5,
    repsMin: 6,
    repsMax: 10,
  ),
  _Case(
    'dumbbells: the rack decides the lighter weight',
    [
      ...weekly(2, [s(16, 10), s(16, 9)]),
      ex(14, [s(18, 10), s(18, 9)]),
      ex(21, [s(18, 10), s(18, 9)]),
      ex(28, [s(20, 10), s(20, 9)]),
      ex(35, [s(20, 10), s(20, 9)]),
    ],
    [s(22, 3)],
    planWeight: 22,
    action: NextSetAction.stepDown,
    weight: 18,
    repsMin: 9,
    repsMax: 10,
  ),
  _Case(
    'an empty bar can\'t go lighter: hold, rest longer',
    weekly(6, [s(20, 10), s(20, 9)]),
    [s(20, 3)],
    equipment: _bar,
    action: NextSetAction.hold,
    weight: 20,
    repsMin: 2,
    reasons: [SetReasonCode.setTooHard, SetReasonCode.setFailed],
    rest: NextSetRest.long,
  ),
];

NextSetAdvice? _advise(
  List<CoachExposure> history,
  List<CoachSet> today, {
  int daysAfterLast = 3,
  String unit = 'kg',
  CoachEquipment equipment = const CoachEquipment.stack(),
  CoachRating? rating,
  CoachConfig config = const CoachConfig(),
  void Function(CoachReport report)? onReport,
  int? plannedSets,
}) {
  final engine = ProgressionEngine(config);
  final report = engine.analyze(
    history,
    now: history.last.date.add(Duration(days: daysAfterLast)),
    unit: unit,
    equipment: equipment,
  );
  onReport?.call(report);
  return engine.nextSet(
    report,
    today: today,
    history: history,
    equipment: equipment,
    rating: rating,
    plannedSets: plannedSets,
  );
}

void main() {
  group('NextSetPlanner table', () {
    for (final c in _cases) {
      test(c.name, () {
        final advice = _advise(
          c.history,
          c.today,
          daysAfterLast: c.daysAfterLast,
          unit: c.unit,
          equipment: c.equipment,
          rating: c.rating,
          onReport: (r) {
            if (c.planWeight != null) {
              expect(r.suggestion!.weight, closeTo(c.planWeight!, 0.001));
            }
          },
        )!;
        expect(advice.action, c.action);
        expect(advice.weight, closeTo(c.weight, 0.001));
        expect(
          advice.weightKg,
          closeTo(c.unit == 'lbs' ? c.weight * _lb : c.weight, 0.001),
        );
        expect(advice.repsMin, c.repsMin);
        expect(advice.repsMax, c.repsMax);
        if (c.reasons.isNotEmpty) {
          expect(advice.reasons.map((r) => r.code), c.reasons);
        }
        if (c.rest != null) expect(advice.rest, c.rest);
        if (c.setNumber != null) expect(advice.setNumber, c.setNumber);
      });
    }
  });

  group('a template\'s set count (plan 4 T3)', () {
    test('replaces the usual count: 3 planned, so set 3 is not optional', () {
      final usual = _advise(_steady, [s(30, 9), s(30, 8)])!;
      final planned = _advise(_steady, [s(30, 9), s(30, 8)], plannedSets: 3)!;
      expect(usual.setsDone, isTrue);
      expect(planned.setNumber, 3);
      expect(planned.plannedSets, 3);
      expect(planned.plannedByTemplate, isTrue);
      expect(planned.setsDone, isFalse);
      expect(
        planned.reasons.map((r) => r.code),
        isNot(contains(SetReasonCode.plannedSetsDone)),
      );
      // Only the count changes: the weight and reps are the same advice.
      expect(planned.action, usual.action);
      expect(planned.weight, usual.weight);
      expect(planned.repsMin, usual.repsMin);
      expect(planned.repsMax, usual.repsMax);
    });

    test('1 planned: done after one set, the next is optional', () {
      final advice = _advise(_steady, [s(30, 9)], plannedSets: 1)!;
      expect(advice.setsDone, isTrue);
      final done = advice.reasons.firstWhere(
        (r) => r.code == SetReasonCode.plannedSetsDone,
      );
      expect(done.sets, 1);
    });

    test('without one (or 0), the advice is exactly the usual', () {
      for (final planned in [null, 0]) {
        final advice = _advise(_steady, [s(30, 9)], plannedSets: planned)!;
        expect(advice.plannedSets, 2);
        expect(advice.plannedByTemplate, isFalse);
      }
    });
  });

  group('NextSetPlanner details', () {
    test('the owner\'s example says what was missed and by how much', () {
      final advice = _advise(_steady, [s(30, 5)])!;
      final tooHard = advice.reasons.first;
      expect(tooHard.code, SetReasonCode.setTooHard);
      expect(tooHard.reps, 5);
      expect(tooHard.target, 8);
      final down = advice.reasons[1];
      expect(down.weight, 27.5);
      expect(down.step, 2.5);
      expect(advice.typicalDrop, 1);
      expect(advice.dropLearned, isTrue);
      expect(advice.plannedSets, 2);
      expect(advice.setsDone, isFalse);
    });

    test('Epley steps go as far as the bottom of the range needs', () {
      final advice = _advise(_steady, [
        s(30, 5),
      ], config: const CoachConfig(nextSet: NextSetConfig(epleySteps: true)))!;
      // 30 kg × 4 predicted is about 25 kg × 10, and 27.5 only × 7.
      expect(advice.weight, 25);
      expect(advice.repsMin, 10);
    });

    test('targets may sit under the range unless honestTargets is off', () {
      expect(_advise(_steady, [s(30, 8)])!.repsMin, 7);
      final floored = _advise(
        _steady,
        [s(30, 8)],
        config: const CoachConfig(nextSet: NextSetConfig(honestTargets: false)),
      )!;
      expect(floored.repsMin, 8);
    });

    test('the A3 table as first written: a failed set goes two steps off', () {
      final advice = _advise(
        _steady,
        [s(30, 9), s(30, 3)],
        config: const CoachConfig(nextSet: NextSetConfig(failedHolds: false)),
      )!;
      expect(advice.action, NextSetAction.stepDown);
      expect(advice.weight, 25);
    });

    test('without decideOnPrediction a set in the range always holds', () {
      final history = [
        ...weekly(2, [s(30, 10), s(30, 7)]),
        for (var i = 2; i < 6; i++) ex(i * 7, [s(30, 9), s(30, 6)]),
      ];
      final advice = _advise(
        history,
        [s(30, 9)],
        config: const CoachConfig(
          nextSet: NextSetConfig(decideOnPrediction: false),
        ),
      )!;
      expect(advice.action, NextSetAction.hold);
      expect(advice.repsMin, 6);
    });

    test('ignoring RPE makes an easy set a normal one', () {
      final advice = _advise(_steady, [
        s(30, 10, 6),
      ], config: const CoachConfig(nextSet: NextSetConfig(useRpe: false)))!;
      expect(advice.reasons.single.code, SetReasonCode.setFatigueExpected);
      expect(advice.repsMin, 9);
    });

    test('no advice before the first set, on deloads, or without a plan', () {
      expect(_advise(_steady, const []), isNull);
      expect(_advise(_steady, [s(0, 10), s(30, 0)]), isNull);
      expect(_advise(weekly(6, [s(0.1, 10), s(0.1, 9)]), [s(0.1, 9)]), isNull);

      const engine = ProgressionEngine();
      final deload = CoachReport(
        status: CoachStatus.deloading,
        range: const RepRange(8, 10, learned: true),
        step: 2.5,
        unit: 'kg',
        exposures: 6,
        suggestion: const CoachSuggestion(
          action: CoachAction.deload,
          weight: 25,
          weightKg: 25,
          repsMin: 8,
          repsMax: 8,
        ),
      );
      expect(
        engine.nextSet(deload, today: [s(25, 8)], history: _steady),
        isNull,
      );
      final empty = engine.analyze(const [], now: _day0, unit: 'kg');
      expect(
        engine.nextSet(empty, today: [s(25, 8)], history: const []),
        isNull,
      );
    });

    test('a baseline plan anchors the range on its own target', () {
      // One session of 40 × 5: the plan is 40 × 6, not the default 8-12.
      final history = [
        ex(0, [s(40, 5), s(40, 4)]),
      ];
      final advice = _advise(history, [s(40, 6)])!;
      expect(advice.action, NextSetAction.hold);
      expect(advice.weight, 40);
      expect(advice.repsMin, 5);
      expect(advice.dropLearned, isFalse);
    });

    test('editing a set re-plans from scratch', () {
      final before = _advise(_steady, [s(30, 5)])!;
      final after = _advise(_steady, [s(30, 9)])!;
      expect(before.weight, 27.5);
      expect(after.weight, 30);
    });
  });

  group('FatigueModel', () {
    test('learns the median drop for each set position', () {
      final m = FatigueModel.learn([
        ex(0, [s(30, 10), s(30, 8), s(30, 7)]),
        ex(7, [s(30, 10), s(30, 9), s(30, 7)]),
        ex(14, [s(30, 10), s(30, 8), s(30, 7)]),
      ], const NextSetConfig());
      expect(m.dropAfter(0, 10), 2);
      expect(m.dropAfter(1, 8), 1);
      expect(m.dropAfter(2, 7), 1, reason: 'borrows the last learned');
      expect(m.dropLearnedAt(0), isTrue);
      expect(m.usualSets, 3);
      expect(m.setsLearned, isTrue);
    });

    test('fragments and weight changes are not drops', () {
      final m = FatigueModel.learn([
        for (var i = 0; i < 3; i++)
          ex(i * 7, [s(30, 10), s(30, 9), s(30, 3), s(25, 8)]),
      ], const NextSetConfig());
      expect(m.dropAfter(0, 10), 1);
      // 9 -> 3 is a fragment and 3 -> 25 kg a weight change: nothing
      // learned past set 1, so set 2 borrows set 1's drop.
      expect(m.dropAfter(1, 9), 1);
      expect(m.dropAfter(2, 3), 1);
    });

    test('a gain from one set to the next is no drop at all', () {
      final m = FatigueModel.learn(
        weekly(3, [s(30, 8), s(30, 9)]),
        const NextSetConfig(),
      );
      expect(m.dropAfter(0, 8), 0);
    });

    test('without three sessions: 1 rep, or 2 above 12 reps', () {
      final m = FatigueModel.learn(
        weekly(2, [s(30, 10), s(30, 6)]),
        const NextSetConfig(),
      );
      expect(m.dropAfter(0, 10), 1);
      expect(m.dropAfter(0, 15), 2);
      expect(m.dropLearnedAt(0), isFalse);
      expect(m.usualSets, 2);
      expect(m.setsLearned, isFalse);
      expect(FatigueModel.learn(const [], const NextSetConfig()).usualSets, 3);
    });

    test('only the recent sessions count', () {
      final m = FatigueModel.learn([
        ...weekly(12, [s(30, 10), s(30, 6)]),
        for (var i = 0; i < 12; i++) ex(100 + i * 7, [s(30, 10), s(30, 9)]),
      ], const NextSetConfig());
      expect(m.dropAfter(0, 10), 1);
    });

    test('usual RPE per set, else overall, else the default', () {
      final m = FatigueModel.learn(
        weekly(3, [s(30, 10, 9), s(30, 9, 10)]),
        const NextSetConfig(),
      );
      expect(m.usualRpeAt(0), 9);
      expect(m.usualRpeAt(1), 10);
      expect(m.usualRpeAt(2), 9.5);
      expect(
        FatigueModel.learn(_steady, const NextSetConfig()).usualRpeAt(0),
        9,
      );
    });
  });

  for (final (name, config) in [
    ('default', const CoachConfig()),
    (
      'A3 as first written',
      const CoachConfig(
        nextSet: NextSetConfig(
          honestTargets: false,
          decideOnPrediction: false,
          failedHolds: false,
        ),
      ),
    ),
    (
      'Epley steps',
      const CoachConfig(nextSet: NextSetConfig(epleySteps: true)),
    ),
  ]) {
    _properties(name, config);
  }
}

void _properties(String name, CoachConfig config) {
  group('NextSetPlanner properties, $name (randomised, seeded)', () {
    final scenarios = [
      for (var seed = 0; seed < 600; seed++) _Scenario.generate(seed, config),
    ].whereType<_Scenario>().toList();

    test('enough scenarios are generated', () {
      expect(scenarios.length, greaterThan(400));
      expect(scenarios.where((x) => x.unit == 'lbs'), isNotEmpty);
      expect(scenarios.where((x) => x.equipment.plateLoaded), isNotEmpty);
    });

    test('never repeats a target that was just missed by more than 1', () {
      var checked = 0;
      for (final x in scenarios) {
        for (var k = 0; k < x.today.length; k++) {
          final (w, reps) = x.targetFor(k);
          final set = x.today[k];
          final missed =
              (x.toUnit(set.weightKg) - w).abs() < 0.01 && set.reps < reps - 1;
          if (!missed) continue;
          checked++;
          final next = x.advice[k]!;
          expect(
            (next.weight - w).abs() < 0.01 && next.repsMin >= reps,
            isFalse,
            reason: '${x.describe()} after set ${k + 1}: $next',
          );
        }
      }
      expect(checked, greaterThan(100));
    });

    test('every weight is loadable', () {
      for (final x in scenarios) {
        for (var k = 0; k < x.today.length; k++) {
          final a = x.advice[k]!;
          final w0 = x.toUnit(x.today[k].weightKg);
          expect(
            x.loadable(a.weight, w0),
            isTrue,
            reason: '${x.describe()} after set ${k + 1}: $a',
          );
          expect(
            a.weightKg,
            closeTo(x.unit == 'lbs' ? a.weight * _lb : a.weight, 1e-9),
          );
        }
      }
    });

    test('weight never goes above the last set, except one cautious step', () {
      for (final x in scenarios) {
        var ups = 0;
        for (var k = 0; k < x.today.length; k++) {
          final a = x.advice[k]!;
          final w0 = x.toUnit(x.today[k].weightKg);
          if (a.action == NextSetAction.stepUp) {
            ups++;
            expect(x.cautious, isTrue, reason: x.describe());
          } else {
            expect(
              a.weight,
              lessThanOrEqualTo(w0 + 0.001),
              reason: '${x.describe()} after set ${k + 1}: $a',
            );
          }
        }
        expect(ups, lessThanOrEqualTo(1), reason: x.describe());
      }
    });

    // A failed set after a good one is an off set and holds the weight
    // (NextSetConfig.failedHolds), so across that boundary a few more reps
    // can mean a lighter next set; on either side of it, never.
    test('more reps never earn a lighter or easier next set', () {
      for (final x in scenarios) {
        final last = x.today.length - 1;
        NextSetAdvice? previous;
        var previousFailed = false;
        for (var reps = 1; reps <= 25; reps++) {
          final today = [
            ...x.today.take(last),
            CoachSet(
              weightKg: x.today[last].weightKg,
              reps: reps,
              rpe: x.today[last].rpe,
            ),
          ];
          final a = x.engine.nextSet(
            x.report,
            today: today,
            history: x.history,
            equipment: x.equipment,
            rating: x.rating,
          )!;
          final failed = a.reasons.any(
            (r) => r.code == SetReasonCode.setFailed,
          );
          final offSetBoundary =
              previousFailed &&
              !failed &&
              x.engine.config.nextSet.failedHolds &&
              last > 0;
          if (previous != null && !offSetBoundary) {
            final heavier = a.weight > previous.weight + 0.001;
            final same = (a.weight - previous.weight).abs() <= 0.001;
            expect(
              heavier || (same && a.repsMin >= previous.repsMin),
              isTrue,
              reason:
                  '${x.describe()} set ${last + 1} × ${reps - 1} -> '
                  '$previous, × $reps -> $a',
            );
          }
          previous = a;
          previousFailed = failed;
        }
      }
    });
  });
}

/// A random history, its plan, and a day of sets that mostly follows the
/// advice. Seeded, so a failure always reproduces.
class _Scenario {
  _Scenario._(
    this.engine,
    this.seed,
    this.unit,
    this.equipment,
    this.history,
    this.report,
    this.today,
    this.advice,
    this.rating,
  );

  final ProgressionEngine engine;
  final int seed;
  final String unit;
  final CoachEquipment equipment;
  final List<CoachExposure> history;
  final CoachReport report;
  final List<CoachSet> today;

  /// advice[k] is the advice after today[0..k].
  final List<NextSetAdvice?> advice;
  final CoachRating? rating;

  static _Scenario? generate(int seed, CoachConfig config) {
    final rnd = math.Random(seed);
    final unit = rnd.nextInt(3) == 0 ? 'lbs' : 'kg';
    final plates = rnd.nextInt(3) == 0;
    final equipment = plates ? _bar : const CoachEquipment.stack();
    final step = plates ? 2.5 : const [1.0, 2.0, 2.5, 5.0][rnd.nextInt(4)];
    var w = plates ? 40 + 2.5 * rnd.nextInt(30) : step * (3 + rnd.nextInt(30));
    final withRpe = rnd.nextBool();
    double? rpe() =>
        withRpe && rnd.nextInt(4) > 0 ? 6 + 0.5 * rnd.nextInt(9) : null;
    final history = <CoachExposure>[];
    final n = 1 + rnd.nextInt(12);
    for (var i = 0; i < n; i++) {
      w = math.max(step, w + step * (rnd.nextInt(3) - 1));
      var reps = 4 + rnd.nextInt(12);
      final sets = <CoachSet>[];
      for (var j = 0, count = 1 + rnd.nextInt(4); j < count; j++) {
        final lighter = rnd.nextInt(5) == 0;
        sets.add(
          CoachSet(
            weightKg: lighter ? math.max(step, w - step) : w,
            reps: math.max(1, reps),
            rpe: rpe(),
          ),
        );
        reps -= rnd.nextInt(4);
      }
      history.add(
        CoachExposure(
          date: _day0.add(Duration(days: 3 * i + rnd.nextInt(3))),
          sets: sets,
        ),
      );
    }
    final engine = ProgressionEngine(config);
    final report = engine.analyze(
      history,
      now: history.last.date.add(Duration(days: 1 + rnd.nextInt(40))),
      unit: unit,
      equipment: equipment,
    );
    final plan = report.suggestion;
    if (plan == null || plan.action == CoachAction.deload) return null;
    final rating = switch (rnd.nextInt(5)) {
      0 => CoachRating.tooEasy,
      1 => CoachRating.tooHard,
      _ => null,
    };
    final today = <CoachSet>[];
    final advice = <NextSetAdvice?>[];
    var targetKg = plan.weightKg;
    for (var k = 0, m = 1 + rnd.nextInt(5); k < m; k++) {
      final follow = rnd.nextInt(10) < 7;
      final kg = follow
          ? targetKg
          : math.max(step, targetKg + step * (rnd.nextInt(5) - 2));
      today.add(CoachSet(weightKg: kg, reps: 1 + rnd.nextInt(20), rpe: rpe()));
      final a = engine.nextSet(
        report,
        today: today,
        history: history,
        equipment: equipment,
        rating: rating,
      );
      advice.add(a);
      if (a == null) return null; // fails the "enough scenarios" test
      targetKg = a.weightKg;
    }
    return _Scenario._(
      engine,
      seed,
      unit,
      equipment,
      history,
      report,
      today,
      advice,
      rating,
    );
  }

  double toUnit(double kg) =>
      ((unit == 'lbs' ? kg * coachLbsPerKg : kg) * 100).roundToDouble() / 100;

  /// What set k+1 (0-based k) was asked for: the plan for the first set,
  /// then the advice after the set before it.
  (double, int) targetFor(int k) {
    if (k == 0) return (report.suggestion!.weight, report.suggestion!.repsMin);
    final a = advice[k - 1]!;
    return (a.weight, a.repsMin);
  }

  bool get cautious {
    final s = report.suggestion!;
    return s.action == CoachAction.stepBack ||
        s.action == CoachAction.resume ||
        s.reasons.any(
          (r) =>
              r.code == CoachReasonCode.welcomeBack ||
              r.code == CoachReasonCode.readinessLighter,
        );
  }

  /// The weight just lifted, a plate-loadable weight, or for stack
  /// equipment a weight already used or planned, or whole steps from the
  /// last set.
  bool loadable(double w, double w0) {
    if ((w - w0).abs() < 0.01) return true;
    // These lifters log in kilograms: shown in pounds, a target is a weight
    // that pounds can load, not a converted one.
    if (unit == 'lbs') return LoadGrid.isQuarterPound(w);
    if (equipment.plateLoaded) {
      final achieved = PlateCalculator.calculate(
        targetWeight: w + 0.001,
        barWeight: PlateDefaults.barWeightFor(unit),
        availablePlates: PlateDefaults.platesFor(unit),
      ).achievedWeight;
      return (achieved - w).abs() < 0.01;
    }
    final used = {
      for (final e in history)
        for (final set in e.sets) toUnit(set.weightKg),
      for (final set in today) toUnit(set.weightKg),
      report.suggestion!.weight,
    };
    if (used.any((u) => (u - w).abs() < 0.01)) return true;
    final steps = (w - w0) / report.step;
    return (steps - steps.roundToDouble()).abs() < 1e-6;
  }

  String describe() =>
      'seed $seed ($unit, ${equipment.plateLoaded ? 'plates' : 'stack'}, '
      'plan ${report.suggestion}, range ${report.range}, today $today)';
}
