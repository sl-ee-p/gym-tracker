// Targets in pounds for a lift logged in kilograms (docs/COACH.md § 5, plan
// 13 B3): what the coach asks for can be loaded, a reason still quotes what
// was lifted, and neither a lifter in kilograms nor one who always used
// pounds sees anything move.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/load_grid.dart';
import 'package:gym_app/coach/progression_engine.dart';

const _engine = ProgressionEngine();
const _bar = CoachEquipment.plates(barWeightKg: 20);
const _stack = CoachEquipment.stack();
final _day0 = DateTime(2026, 7, 1, 18);

double _lb(double pounds) => pounds / coachLbsPerKg;

/// One session every three days, two sets each, of [tops] in kilograms.
List<CoachExposure> _logged(List<(double, int)> tops) => [
  for (final (i, (kg, reps)) in tops.indexed)
    CoachExposure(
      date: _day0.add(Duration(days: 3 * i)),
      workoutSessionId: i + 1,
      sets: [
        CoachSet(weightKg: kg, reps: reps),
        CoachSet(weightKg: kg, reps: reps),
      ],
    ),
];

CoachReport _report(
  List<CoachExposure> history, {
  CoachEquipment equipment = _stack,
  String unit = 'lbs',
}) => _engine.analyze(
  history,
  now: history.last.date.add(const Duration(days: 3)),
  unit: unit,
  equipment: equipment,
);

CoachSuggestion _next(
  List<(double, int)> tops, {
  CoachEquipment equipment = _stack,
  String unit = 'lbs',
}) => _report(_logged(tops), equipment: equipment, unit: unit).suggestion!;

void main() {
  test('what was logged in pounds, and what in kilograms', () {
    for (final pounds in [2.5, 45.0, 112.25, 135.0, 227.5]) {
      expect(LoadGrid.loggedInPounds(_lb(pounds)), isTrue, reason: '$pounds');
    }
    // 22 and 44 kg come to 48.5 and 97 lb.
    for (final kg in [20.0, 22.0, 44.0, 61.25, 104.5]) {
      expect(LoadGrid.loggedInPounds(kg), isFalse, reason: '$kg kg');
    }
    // A converted weight typed in again.
    expect(LoadGrid.loggedInPounds(_lb(230.38)), isFalse);
  });

  group('a barbell', () {
    test('repeats what the plates can make', () {
      // 104.5 kg, "230.38 lb".
      final s = _next([(104.5, 8), (104.5, 8), (104.5, 7)], equipment: _bar);
      expect((s.action, s.weight), (CoachAction.addReps, 230));
      expect(s.weightKg, closeTo(_lb(230), 1e-9));
      expect(
        _next(
          [(104.5, 8), (104.5, 8), (104.5, 7)],
          equipment: _bar,
          unit: 'kg',
        ).weight,
        104.5,
      );
    });

    test('goes up a pair of plates from there', () {
      final s = _next([(100, 8), (100, 8), (100, 8)], equipment: _bar);
      expect((s.action, s.weight), (CoachAction.addWeight, 225));
      // The reason is about what was lifted.
      expect(s.reasons.last.code, CoachReasonCode.hitTopOfRange);
      expect(s.reasons.last.weight, 220.46);
    });

    test('keeps small plates of the lifter\'s own', () {
      final own = _lb(137.5);
      final s = _next([(own, 8), (own, 8), (own, 7)], equipment: _bar);
      expect((s.action, s.weight), (CoachAction.addReps, 137.5));
    });

    test('empty, is a 45 lb bar', () {
      expect(_next([(20, 8)], equipment: _bar).weight, 45);
    });
  });

  group('a stack or dumbbells', () {
    test('the nearest step', () {
      // 22 kg: 48.5 lb.
      expect(_next([(22, 8), (22, 8), (22, 7)]).weight, 50);
      // 2 kg: under half a step, by the smallest plate.
      expect(_next([(2, 8), (2, 8), (2, 7)]).weight, 5);
      expect(_next([(1, 8), (1, 8), (1, 7)]).weight, 2.5);
    });

    test('a weight used in pounds before the step', () {
      // 57.5 lb is on this stack: 26 kg (57.32) becomes that, not 55.
      final s = _next([
        (_lb(57.5), 8),
        (_lb(57.5), 8),
        (_lb(57.5), 8),
        (26, 7),
      ]);
      expect((s.action, s.weight), (CoachAction.addReps, 57.5));
      // Not 24 kg (52.91): 55 is nearer than what was used.
      expect(
        _next([
          (_lb(57.5), 8),
          (_lb(57.5), 8),
          (_lb(57.5), 8),
          (24, 8),
          (24, 7),
        ]).weight,
        55,
      );
    });

    test('stays exactly on what was logged in pounds', () {
      expect(_next([(_lb(112.25), 8), (_lb(112.25), 7)]).weight, 112.25);
      expect(
        _next([(_lb(48.5), 8), (_lb(48.5), 8), (_lb(48.5), 7)]).weight,
        48.5,
      );
    });

    test('learns its step from one unit at a time', () {
      // 25, 27.5, 30 kg and then 55, 60, 65 lb: among all six the commonest
      // gap is the 0.12 lb between 25 kg and 55 lb.
      final report = _report(
        _logged([
          (25, 8),
          (27.5, 8),
          (30, 8),
          (_lb(55), 8),
          (_lb(60), 8),
          (_lb(65), 7),
        ]),
      );
      expect(report.step, 5);
      expect(report.suggestion!.weight, 65);
    });
  });

  test('a deload week quotes the weight lifted and asks for one to load', () {
    final history = _logged([(50, 8), (50, 8), (50, 8), (50, 8)]);
    final now = history.last.date.add(const Duration(days: 3));
    final s = _engine
        .analyze(
          history,
          now: now,
          unit: 'lbs',
          equipment: _stack,
          deloadWeeks: [
            DeloadWindow(
              now.subtract(const Duration(days: 1)),
              now.add(const Duration(days: 6)),
            ),
          ],
        )
        .suggestion!;
    expect((s.action, s.weight), (CoachAction.deload, 95));
    expect(s.reasons.single.weight, 110.23);
  });

  group('the next set', () {
    NextSetAdvice after(double kg, int reps) {
      final history = _logged([(50, 10), (50, 10), (50, 9)]);
      return _engine.nextSet(
        _report(history),
        today: [CoachSet(weightKg: kg, reps: reps)],
        history: history,
      )!;
    }

    test('holds what is loaded, a converted number too', () {
      expect(after(_lb(110), 10).weight, 110);
      expect(after(_lb(110.23), 9).weight, 110.23);
    });

    test('steps down to what can be loaded', () {
      final advice = after(_lb(110.23), 4);
      expect(advice.action, NextSetAction.stepDown);
      expect(advice.weight, 100);
    });
  });

  group('body weight', () {
    CoachReport report(LoadType type, List<(double, int)> tops) {
      final history = _logged(tops);
      final load = BodyLoad.of(
        type,
        history: history,
        bodyWeightKg: 77.2,
        unit: 'lbs',
        config: _engine.config,
      )!;
      return load.reportToLogged(
        _report(load.historyToEngine(history), equipment: load.equipment),
      );
    }

    test('what hangs from the belt can be loaded', () {
      // 10 kg, "22.05 lb".
      final s = report(LoadType.bodyweight, [
        (10, 8),
        (10, 8),
        (10, 7),
      ]).suggestion!;
      expect((s.action, s.weight), (CoachAction.addReps, 20));
      expect(s.weightKg, closeTo(_lb(20), 1e-9));
    });

    test('and what was logged in pounds stays', () {
      final own = _lb(22.5);
      final s = report(LoadType.bodyweight, [
        (own, 8),
        (own, 8),
        (own, 7),
      ]).suggestion!;
      expect((s.action, s.weight), (CoachAction.addReps, 22.5));
    });

    test('so can the help of an assisted lift', () {
      // 25 kg, "55.12 lb".
      final s = report(LoadType.assisted, [
        (25, 8),
        (25, 8),
        (25, 7),
      ]).suggestion!;
      expect((s.action, s.weight), (CoachAction.addReps, 55));
    });

    test('nothing added stays nothing', () {
      final s = report(LoadType.bodyweight, [
        (0, 8),
        (0, 8),
        (0, 7),
      ]).suggestion!;
      expect(s.weight, 0);
    });

    test('the plan the next set is measured against is the one shown', () {
      final history = _logged([(10, 8), (10, 8), (10, 7)]);
      final load = BodyLoad.of(
        LoadType.bodyweight,
        history: history,
        bodyWeightKg: 77.2,
        unit: 'lbs',
        config: _engine.config,
      )!;
      final engine = _report(
        load.historyToEngine(history),
        equipment: load.equipment,
      );
      final plan = load.planAsShown(engine);
      final shown = load.reportToLogged(engine).suggestion!;
      expect(shown.weight, 20);
      expect(
        plan.suggestion!.weight - 77.2 * coachLbsPerKg,
        closeTo(20, 0.011),
      );
      // Done as asked, the set is on plan.
      final advice = load.adviceToLogged(
        _engine.nextSet(
          plan,
          today: load.setsToEngine([
            CoachSet(weightKg: shown.weightKg, reps: shown.repsMin),
          ]),
          history: load.historyToEngine(history),
          equipment: load.equipment,
        )!,
        step: plan.step,
      );
      expect(advice.weight, closeTo(20, 0.011));
      expect(advice.action, NextSetAction.hold);
    });
  });

  test('property: after a change of unit every target can be loaded, and a '
      'weight kept is at most half a step away', () {
    final rnd = Random(11);
    var kept = 0;
    for (var n = 0; n < 4000; n++) {
      final plates = n % 3 == 0;
      final stepKg = plates ? 2.5 : const [1.0, 2.0, 2.5, 5.0][rnd.nextInt(4)];
      final stepLb = plates ? 5.0 : const [2.5, 5.0, 10.0][rnd.nextInt(3)];
      final floor = plates ? 20.0 : stepKg;
      var kg = floor + stepKg * rnd.nextInt(25);
      double? pounds;
      final sessions = 1 + rnd.nextInt(14);
      final split = 1 + rnd.nextInt(sessions);
      final base = 5 + rnd.nextInt(8);
      final tops = <(double, int)>[];
      for (var i = 0; i < sessions; i++) {
        final up = rnd.nextInt(3) == 0 ? rnd.nextInt(4) - 1 : 0;
        if (i < split) {
          kg = max(floor, kg + stepKg * up);
        } else {
          final from = plates ? 45.0 : stepLb;
          pounds = pounds == null
              ? max(
                  from,
                  from +
                      stepLb * ((kg * coachLbsPerKg - from) / stepLb).round(),
                )
              : max(from, pounds + stepLb * up);
        }
        tops.add((
          pounds == null ? kg : _lb(pounds),
          max(1, base + rnd.nextInt(6) - 3),
        ));
      }
      final report = _report(_logged(tops), equipment: plates ? _bar : _stack);
      final s = report.suggestion!;
      final why = '#$n $tops $s';
      expect(s.weight * 4, closeTo((s.weight * 4).round(), 1e-9), reason: why);
      expect(s.weight, greaterThan(0), reason: why);
      if (s.action != CoachAction.addReps && s.action != CoachAction.baseline) {
        continue;
      }
      if (report.basisWorkoutId != tops.length) continue;
      kept++;
      final shown = tops.last.$1 * coachLbsPerKg;
      expect(
        (s.weight - shown).abs(),
        lessThanOrEqualTo(report.step / 2 + 0.01),
        reason: why,
      );
      // Pounds stay as they are.
      if (pounds != null) expect(s.weight, closeTo(pounds, 0.001), reason: why);
    }
    expect(kept, greaterThan(1000));
  });
}
