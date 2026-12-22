// Plan 5 B2: bodyweight and assisted lifts through the unchanged engine
// (docs/COACH.md § 16). The table of rules, then properties over many
// generated histories.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';

final _day0 = DateTime(2026, 7, 1);

CoachExposure ex(int day, List<(double, int)> sets) => CoachExposure(
  date: _day0.add(Duration(days: day)),
  sets: [for (final (w, r) in sets) CoachSet(weightKg: w, reps: r)],
);

/// Weekly sessions with the same sets.
List<CoachExposure> weekly(int n, List<(double, int)> sets) => [
  for (var i = 0; i < n; i++) ex(i * 7, sets),
];

/// What CoachService.analyse does for a non-external lift.
({CoachReport report, BodyLoad load, CoachReport engine}) run(
  LoadType type,
  List<CoachExposure> logged, {
  double bodyWeightKg = 80,
  String unit = 'kg',
  CoachGoal goal = CoachGoal.balanced,
}) {
  final config = CoachConfig.forGoal(goal);
  final load = BodyLoad.of(
    type,
    history: logged,
    bodyWeightKg: bodyWeightKg,
    unit: unit,
    config: config,
  )!;
  // Three days after the last session: no "welcome back" cut.
  final now = logged
      .map((e) => e.date)
      .reduce((a, b) => a.isAfter(b) ? a : b)
      .add(const Duration(days: 3));
  final engine = ProgressionEngine(config).analyze(
    load.historyToEngine(logged),
    now: now,
    unit: unit,
    equipment: load.equipment,
  );
  return (report: load.reportToLogged(engine), load: load, engine: engine);
}

void main() {
  group('body weight lookup', () {
    final entries = [
      (date: DateTime(2026, 6, 1), kg: 82.0),
      (date: DateTime(2026, 7, 10), kg: 80.5),
      (date: DateTime(2026, 7, 30), kg: 79.0),
    ];

    test('nearest entry within 14 days, either side', () {
      expect(BodyLoad.bodyWeightAt(DateTime(2026, 7, 12), entries), 80.5);
      expect(BodyLoad.bodyWeightAt(DateTime(2026, 7, 25), entries), 79.0);
    });

    test('otherwise the latest before, then the nearest, then the profile',
        () {
      expect(BodyLoad.bodyWeightAt(DateTime(2026, 6, 25), entries), 82.0);
      expect(BodyLoad.bodyWeightAt(DateTime(2026, 5, 1), entries), 82.0);
      expect(
        BodyLoad.bodyWeightAt(DateTime(2026, 5, 1), const [], fallbackKg: 75),
        75,
      );
      expect(BodyLoad.bodyWeightAt(DateTime(2026, 5, 1), const []), isNull);
    });
  });

  group('across lifts (deload weeks, check-ins)', () {
    final entries = [
      (date: DateTime(2026, 7, 1), kg: 80.0),
      (date: DateTime(2026, 9, 1), kg: 70.0),
    ];

    test('external lifts come back as they are', () {
      final h = weekly(3, [(80, 8)]);
      expect(BodyLoad.acrossLifts(LoadType.external, h, const []), same(h));
    });

    test('one body weight, the one at the last session', () {
      final assisted = BodyLoad.acrossLifts(
          LoadType.assisted, [ex(0, [(30, 8)]), ex(7, [(25, 8)])], entries)!;
      expect([for (final e in assisted) e.sets.first.weightKg], [50, 55]);
      final belted = BodyLoad.acrossLifts(
          LoadType.bodyweight, [ex(0, [(0.1, 8)]), ex(7, [(10, 8)])], entries)!;
      expect([for (final e in belted) e.sets.first.weightKg], [80, 90]);
    });

    test('null without a body weight, unless the profile has one', () {
      final h = weekly(3, [(30, 8)]);
      expect(BodyLoad.acrossLifts(LoadType.assisted, h, const []), isNull);
      final p = BodyLoad.acrossLifts(LoadType.assisted, h, const [],
          fallbackKg: 75)!;
      expect(p.first.sets.first.weightKg, 45);
    });
  });

  test('external lifts and an unknown body weight get no adapter', () {
    final h = weekly(4, [(80, 8)]);
    expect(
      BodyLoad.of(LoadType.external,
          history: h, bodyWeightKg: 80, unit: 'kg',
          config: const CoachConfig()),
      isNull,
    );
    expect(
      BodyLoad.of(LoadType.bodyweight,
          history: h, bodyWeightKg: null, unit: 'kg',
          config: const CoachConfig()),
      isNull,
    );
  });

  group('bodyweight, never with added load', () {
    test('the 0.1 kg placeholder reads as nothing added', () {
      final r = run(LoadType.bodyweight, weekly(4, [(0.1, 8), (0.1, 7)]));
      expect(r.load.usedAddedLoad, isFalse);
      expect(r.load.engineKg(0.1), 80);
      expect(r.report.status, isNot(CoachStatus.unsupported));
      expect(r.report.lastTopSet!.weightKg, 0);
      expect(r.report.loadType, LoadType.bodyweight);
    });

    test('top of the range on every set: one more rep, not weight', () {
      final h = [
        ex(0, [(0, 8), (0, 7)]),
        ex(7, [(0, 9), (0, 8)]),
        ex(14, [(0, 10), (0, 9)]),
        ex(21, [(0, 10), (0, 10)]),
      ];
      final r = run(LoadType.bodyweight, h);
      expect(r.engine.suggestion!.action, CoachAction.addWeight);
      final s = r.report.suggestion!;
      expect(s.action, CoachAction.addReps);
      expect(s.weight, 0);
      expect((s.repsMin, s.repsMax), (11, 11));
      final why = s.reasons.last;
      expect(why.code, CoachReasonCode.bodyweightMoreReps);
      expect((why.reps, why.target, why.sessions), (10, 11, 15));
    });

    test('at the rep cap: add weight from the grid', () {
      final r = run(LoadType.bodyweight, weekly(4, [(0, 15), (0, 15)]));
      final s = r.report.suggestion!;
      expect(s.action, CoachAction.addWeight);
      expect(s.weight, 2.5);
      expect(s.reasons.last.code, CoachReasonCode.bodyweightAddLoad);
      expect(s.reasons.last.target, 15);
    });

    test('the Strength goal caps the ladder at 12', () {
      final r = run(
        LoadType.bodyweight,
        weekly(4, [(0, 12), (0, 12)]),
        goal: CoachGoal.strength,
      );
      expect(r.load.repCap, 12);
      expect(r.report.suggestion!.action, CoachAction.addWeight);
    });
  });

  test('bodyweight with added load: weight goes on like any lift', () {
    final h = [
      ex(0, [(5, 8), (5, 7)]),
      ex(7, [(7.5, 8), (7.5, 7)]),
      ex(14, [(10, 8), (10, 7)]),
      ex(21, [(10, 8), (10, 8)]),
    ];
    final r = run(LoadType.bodyweight, h);
    expect(r.load.usedAddedLoad, isTrue);
    final s = r.report.suggestion!;
    expect(s.action, CoachAction.addWeight);
    expect(s.weight, 12.5);
    expect(s.reasons.map((x) => x.code),
        isNot(contains(CoachReasonCode.bodyweightMoreReps)));
    // Reasons with a weight read as added load.
    expect(
      s.reasons.firstWhere((x) => x.code == CoachReasonCode.hitTopOfRange)
          .weight,
      10,
    );
  });

  group('assisted', () {
    test('progress is less assistance', () {
      final h = [
        ex(0, [(35, 8), (35, 7)]),
        ex(7, [(32.5, 8), (32.5, 7)]),
        ex(14, [(30, 8), (30, 7)]),
        ex(21, [(30, 8), (30, 8)]),
      ];
      final s = run(LoadType.assisted, h).report.suggestion!;
      expect(s.action, CoachAction.addWeight);
      expect(s.weight, 27.5);
    });

    test('never below zero: at 0 the coach says it is a bodyweight lift',
        () {
      final h = [
        ex(0, [(7.5, 8), (7.5, 7)]),
        ex(7, [(5, 8), (5, 7)]),
        ex(14, [(2.5, 8), (2.5, 7)]),
        ex(21, [(2.5, 8), (2.5, 8)]),
      ];
      // A body weight where the next step lands exactly on none.
      final s = run(LoadType.assisted, h).report.suggestion!;
      expect(s.weight, 0);
      expect(s.reasons.last.code, CoachReasonCode.assistanceDone);
      expect(s.reasons.last.weight, 2.5);
    });

    test('missing twice steps back to more assistance', () {
      final h = [
        ex(0, [(30, 8), (30, 7)]),
        ex(7, [(27.5, 8), (27.5, 7)]),
        ex(14, [(25, 5), (25, 4)]),
        ex(21, [(25, 5), (25, 4)]),
      ];
      final s = run(LoadType.assisted, h).report.suggestion!;
      expect(s.action, CoachAction.stepBack);
      expect(s.weight, greaterThan(25));
    });

    test('the next set after a failed one gets more assistance', () {
      final h = [
        ex(0, [(30, 8), (30, 7), (30, 6)]),
        ex(7, [(27.5, 8), (27.5, 7), (27.5, 6)]),
        ex(14, [(25, 8), (25, 7), (25, 6)]),
        ex(21, [(25, 8), (25, 7), (25, 6)]),
      ];
      final r = run(LoadType.assisted, h);
      final engine = const ProgressionEngine();
      final today = [const CoachSet(weightKg: 25, reps: 2)];
      final advice = engine.nextSet(
        r.engine,
        today: r.load.setsToEngine(today),
        history: r.load.historyToEngine(h),
        equipment: r.load.equipment,
      );
      final logged = r.load.adviceToLogged(advice!);
      expect(logged.action, NextSetAction.stepDown);
      expect(logged.weight, greaterThan(25));
    });
  });

  test('lb users: added load in lb, on a 5 lb step', () {
    double lb(double v) => v / coachLbsPerKg;
    final h = [
      ex(0, [(lb(10), 8), (lb(10), 7)]),
      ex(7, [(lb(15), 8), (lb(15), 7)]),
      ex(14, [(lb(20), 8), (lb(20), 7)]),
      ex(21, [(lb(20), 8), (lb(20), 8)]),
    ];
    final s = run(LoadType.bodyweight, h, unit: 'lbs').report.suggestion!;
    expect(s.action, CoachAction.addWeight);
    expect(s.weight, closeTo(25, 0.02));
    expect(s.weightKg, closeTo(lb(25), 0.01));
  });

  group('properties over generated histories', () {
    final rng = math.Random(17);
    List<CoachExposure> randomHistory({required bool assisted}) {
      var w = assisted ? 10 + 2.5 * rng.nextInt(12) : 2.5 * rng.nextInt(6);
      return [
        for (var i = 0; i < 3 + rng.nextInt(10); i++)
          () {
            if (rng.nextInt(3) == 0) {
              w = math.max(0, w + (rng.nextBool() ? 2.5 : -2.5));
            }
            final reps = 3 + rng.nextInt(12);
            return ex(i * (4 + rng.nextInt(6)), [
              (w, reps),
              (w, math.max(1, reps - rng.nextInt(3))),
            ]);
          }(),
      ];
    }

    test('weights are never negative, and never heavier than ever after a '
        'miss', () {
      for (var i = 0; i < 400; i++) {
        final assisted = i.isEven;
        final h = randomHistory(assisted: assisted);
        final r = run(
          assisted ? LoadType.assisted : LoadType.bodyweight,
          h,
          bodyWeightKg: 60 + rng.nextInt(40).toDouble(),
        );
        final s = r.report.suggestion;
        if (s != null) {
          expect(s.weight, greaterThanOrEqualTo(0));
          // The rule may build on an earlier session than the last (a step
          // back reads as a deload), so the bound is the heaviest load
          // ever lifted: least assistance, most added.
          final logged = [for (final e in h) ...e.sets.map((x) => x.weightKg)];
          final least = logged.reduce(math.min);
          final most = logged.reduce(math.max);
          final missed = s.reasons.any((x) =>
              x.code == CoachReasonCode.missedTwice ||
              x.code == CoachReasonCode.belowRange);
          if (assisted && missed) {
            expect(s.weight, greaterThanOrEqualTo(least - 0.001),
                reason: '${h.map((e) => e.sets)} -> $s ${s.reasons}');
          }
          if (!assisted && missed) {
            expect(s.weight, lessThanOrEqualTo(most + 0.001));
          }
        }
        expect(r.report.deload?.weight ?? 0, greaterThanOrEqualTo(0));
      }
    });

    test('the rep ladder is monotone: more reps never lowers the target', () {
      for (var reps = 8; reps < 15; reps++) {
        final a = run(LoadType.bodyweight, weekly(4, [(0, reps), (0, reps)]));
        final b = run(
          LoadType.bodyweight,
          weekly(4, [(0, reps + 1), (0, reps + 1)]),
        );
        final sa = a.report.suggestion!, sb = b.report.suggestion!;
        expect(sb.repsMin >= sa.repsMin || sb.weight > sa.weight, isTrue,
            reason: '$reps → $sa, ${reps + 1} → $sb');
      }
    });
  });
}
