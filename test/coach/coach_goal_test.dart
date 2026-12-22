import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/training_block.dart';

final _day0 = DateTime(2026, 7, 1);

CoachExposure ex(int day, List<(double, int)> sets) => CoachExposure(
  date: _day0.add(Duration(days: day)),
  sets: [for (final (w, r) in sets) CoachSet(weightKg: w, reps: r)],
);

/// 85 -> 87.5 -> 90 kg, top set always 8 and the 2nd set 7: range 6-8.
final _climb = [
  ex(0, [(85, 8), (85, 7)]),
  ex(7, [(87.5, 8), (87.5, 7)]),
  ex(14, [(90, 8), (90, 7)]),
];

final _now = DateTime(2026, 7, 18);

CoachReport _analyze(CoachGoal goal, List<CoachExposure> history) =>
    ProgressionEngine(CoachConfig.forGoal(goal))
        .analyze(history, now: _now, unit: 'kg');

void main() {
  test('an unknown stored goal reads as balanced', () {
    expect(CoachGoal.parse(null), CoachGoal.balanced);
    expect(CoachGoal.parse('power'), CoachGoal.balanced);
    expect(CoachGoal.parse('strength'), CoachGoal.strength);
  });

  test('balanced is the default rules exactly', () {
    final histories = [
      _climb,
      [
        for (var i = 0; i < 10; i++) ex(i * 7, [(90, 8), (90, 6)]),
      ],
      [
        ex(0, [(40, 12), (40, 11)]),
        ex(7, [(40, 15), (40, 14)]),
        ex(14, [(40, 16), (40, 15)]),
      ],
    ];
    for (final h in histories) {
      final a = const ProgressionEngine().analyze(h, now: _now, unit: 'kg');
      final b = _analyze(CoachGoal.balanced, h);
      expect(b.status, a.status);
      expect(b.range.toString(), a.range.toString());
      expect(b.range.goalAdjusted, isFalse);
      expect(b.suggestion?.action, a.suggestion?.action);
      expect(b.suggestion?.weightKg, a.suggestion?.weightKg);
      expect(b.suggestion?.repsMin, a.suggestion?.repsMin);
      expect(b.suggestion?.repsMax, a.suggestion?.repsMax);
    }
  });

  group('strength', () {
    test('moves the range down and loads faster', () {
      final r = _analyze(CoachGoal.strength, _climb);
      expect(r.range.toString(), '4-6');
      expect(r.range.usualHi, 8);
      // 8 reps is the top of 4-6 plus 2: two steps at once.
      expect(r.suggestion!.action, CoachAction.addWeight);
      expect(r.suggestion!.weightKg, 95);
      expect(r.suggestion!.repsMin, 4);
      expect(r.suggestion!.repsMax, 6);
    });

    test('keeps a high-rep lift within 5-8, scored as before', () {
      final h = [
        ex(0, [(20, 14), (20, 13)]),
        ex(7, [(20, 15), (20, 14)]),
        ex(14, [(20, 15), (20, 15)]),
      ];
      final plain = const ProgressionEngine().analyze(h, now: _now, unit: 'kg');
      final r = _analyze(CoachGoal.strength, h);
      expect(r.range.hi, 8);
      expect(r.range.usualHi, plain.range.hi);
      expect(r.showsOneRepMax, plain.showsOneRepMax);
      expect(r.changePercent, plain.changePercent);
    });

    test('the default range for a new lift is 6-8', () {
      final r = _analyze(CoachGoal.strength, const []);
      expect(r.status, CoachStatus.noData);
      expect(r.range.toString(), '6-8');
      expect(r.range.learned, isFalse);
      expect(r.range.usualHi, 12);
    });
  });

  group('size', () {
    test('raises a low range to a 10 top and holds the weight', () {
      final r = _analyze(CoachGoal.size, _climb);
      expect(r.range.toString(), '8-10');
      expect(r.range.usualHi, 8);
      expect(r.suggestion!.action, isNot(CoachAction.addWeight));
      expect(r.suggestion!.weightKg, 90);
      expect(r.suggestion!.repsMax, 10);
    });

    test('leaves the 8-12 default alone', () {
      final r = _analyze(CoachGoal.size, const []);
      expect(r.range.toString(), '8-12');
      expect(r.range.goalAdjusted, isFalse);
    });
  });

  group('maintain', () {
    test('the 2nd set must reach the top before weight goes up', () {
      expect(
        const ProgressionEngine()
            .analyze(_climb, now: _now, unit: 'kg')
            .suggestion!
            .action,
        CoachAction.addWeight,
      );
      final r = _analyze(CoachGoal.maintain, _climb);
      expect(r.range.goalAdjusted, isFalse);
      expect(r.suggestion!.action, isNot(CoachAction.addWeight));
      expect(r.suggestion!.weightKg, 90);
    });

    test('never two steps at once', () {
      final h = [
        ..._climb,
        ex(21, [(90, 12), (90, 12)]),
      ];
      final plain = const ProgressionEngine().analyze(
        h,
        now: _now.add(const Duration(days: 7)),
        unit: 'kg',
      );
      final r = ProgressionEngine(CoachConfig.forGoal(CoachGoal.maintain))
          .analyze(h, now: _now.add(const Duration(days: 7)), unit: 'kg');
      expect(plain.suggestion!.weightKg, 95);
      expect(r.suggestion!.weightKg, 92.5);
    });
  });

  group('reps counted for both sides', () {
    // Low Row, one arm at a time: 16 logged = 8 a side.
    final row = [
      ex(0, [(90, 16), (90, 14)]),
      ex(7, [(90, 16), (90, 15)]),
      ex(14, [(92.5, 16), (92.5, 14)]),
    ];
    CoachReport run(CoachGoal goal, {bool bothSides = true}) =>
        ProgressionEngine(CoachConfig.forGoal(goal))
            .analyze(row, now: _now, unit: 'kg', repsBothSides: bothSides);

    test('balanced scores per side and uses per-side 2nd-set slack', () {
      final a = run(CoachGoal.balanced, bothSides: false);
      final b = run(CoachGoal.balanced);
      expect(b.range.toString(), a.range.toString());
      expect(b.range.goalAdjusted, isFalse);
      // 16 logged = 8 a side: showsOneRepMax is true (8 <= 12), and 14 on set
      // 2 (7 a side) is within 1 rep/side slack so weight goes up to 95.
      expect(b.showsOneRepMax, isTrue);
      expect(a.showsOneRepMax, isFalse);
      expect(b.suggestion!.action, CoachAction.addWeight);
      expect(b.suggestion!.weightKg, 95);
    });

    test('strength works per side: 4-6 a side is 8-12 logged', () {
      final r = run(CoachGoal.strength);
      expect(r.range.toString(), '8-12');
      expect(r.range.bothSides, isTrue);
      expect(r.range.usualHi, 16);
      // Without the flag, 16 reps would read as one long set: 6-8.
      expect(run(CoachGoal.strength, bothSides: false).range.toString(), '6-8');
    });

    test('size: 8 a side is below 10, so 16-20 logged', () {
      expect(run(CoachGoal.size).range.toString(), '16-20');
      // Without the flag the 16 is already within 10-15's reach: capped.
      expect(run(CoachGoal.size, bothSides: false).range.toString(), '12-15');
    });

    test('the default range of a new lift doubles too', () {
      final r = ProgressionEngine(CoachConfig.forGoal(CoachGoal.strength))
          .analyze(const [], now: _now, unit: 'kg', repsBothSides: true);
      // 8-12 total = 6 a side -> 4.5 -> 5 a side, so 3-5 a side.
      expect(r.range.toString(), '6-10');
    });
  });

  group('deload-week advice', () {
    const planner = DeloadWeekPlanner();
    final main = [1, 2, 3, 4, 5, 6];
    final twoStalled = {
      for (final id in main)
        id: id <= 2 ? CoachStatus.stalled : CoachStatus.progressing,
    };

    test('strength asks for one when 2 main lifts stall', () {
      expect(
        planner.recommend(
          mainLifts: main,
          statuses: twoStalled,
          weeks: const [],
          now: _now,
        ),
        isNull,
      );
      expect(
        planner.recommend(
          mainLifts: main,
          statuses: twoStalled,
          weeks: const [],
          now: _now,
          stalledNeeded: CoachConfig.forGoal(CoachGoal.strength)
              .deloadWeekStalled,
        ),
        isNotNull,
      );
    });

    test('maintain never does, nor does a running block', () {
      final all = {for (final id in main) id: CoachStatus.stalled};
      expect(
        planner.recommend(
          mainLifts: main,
          statuses: all,
          weeks: const [],
          now: _now,
          stalledNeeded: CoachConfig.forGoal(CoachGoal.maintain)
              .deloadWeekStalled,
        ),
        isNull,
      );
      expect(
        planner.recommend(
          mainLifts: main,
          statuses: all,
          weeks: const [],
          now: _now,
          blockRunning: true,
        ),
        isNull,
      );
    });
  });

  group('training block', () {
    final block = TrainingBlock.startingOn(DateTime(2026, 12, 14, 18), 5);

    test('starts at midnight and ends in a deload week', () {
      expect(block.start, DateTime(2026, 12, 14));
      expect(block.end, DateTime(2027, 1, 18));
      expect(
        block.deloadWeek,
        DeloadWindow(DateTime(2027, 1, 11), DateTime(2027, 1, 18)),
      );
    });

    test('counts weeks from the start day', () {
      expect(block.weekAt(DateTime(2026, 12, 13)), isNull);
      expect(block.weekAt(DateTime(2026, 12, 14, 9)), 1);
      expect(block.weekAt(DateTime(2026, 12, 20, 23)), 1);
      expect(block.weekAt(DateTime(2026, 12, 21)), 2);
      // Across the DST-free new year, still by calendar days.
      expect(block.weekAt(DateTime(2027, 1, 11)), 5);
      expect(block.weekAt(DateTime(2027, 1, 18)), isNull);
    });

    test('is building until the deload week', () {
      expect(block.buildingAt(DateTime(2027, 1, 10, 22)), isTrue);
      expect(block.buildingAt(DateTime(2027, 1, 11)), isFalse);
    });
  });
}
