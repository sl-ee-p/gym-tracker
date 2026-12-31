// Engine version 6 (docs/COACH.md § 18, plan 13 B2 / F19):
// 1. In a deload week, a lift that can't get lighter (body weight, an empty
//    bar) has had its deload when it is done at that weight for no more reps
//    than the coach asked for. More reps is training, and outside a deload
//    week nothing changes.
// 2. A lift with one or two sessions repeats its last weight for fewer reps
//    in a deload week, instead of being asked for one more.
// 3. Any lift that does what the coach asked for in the week has had its
//    deload, also one whose weight had just gone up (B3).
// What pounds changed is in pounds_test.dart.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/confidence.dart';
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/progression_engine.dart';

const _engine = ProgressionEngine();
final _day0 = DateTime(2026, 7, 1);

DateTime _d(int day) => _day0.add(Duration(days: day));

CoachExposure _ex(int day, List<(double, int)> sets) => CoachExposure(
  date: _d(day),
  sets: [for (final (w, r) in sets) CoachSet(weightKg: w, reps: r)],
  workoutSessionId: day,
);

/// Runs [history] of a bodyweight lift through [BodyLoad] and [engine].
CoachReport _bwAnalyze(
  List<CoachExposure> history, {
  required int nowDay,
  double bodyWeightKg = 80,
  String unit = 'kg',
  List<DeloadWindow> weeks = const [],
  ProgressionEngine engine = _engine,
  bool repsBothSides = false,
}) {
  final load = BodyLoad.of(
    LoadType.bodyweight,
    history: history,
    bodyWeightKg: bodyWeightKg,
    unit: unit,
    config: engine.config,
  )!;
  final report = engine.analyze(
    load.historyToEngine(history),
    now: _d(nowDay).add(const Duration(hours: 18)),
    unit: unit,
    equipment: load.equipment,
    deloadWeeks: weeks,
    repsBothSides: repsBothSides,
  );
  return load.reportToLogged(report);
}

void main() {
  test('engineVersion is 6', () {
    expect(engineVersion, 6);
  });

  group('B23 · floor-bound lifts inside a deload week', () {
    // 6 weekly sessions of pure bodyweight pull-ups at 10 reps: range 8–10.
    final pullUps = [
      for (var i = 0; i < 6; i++) _ex(7 * i, [(0, 10), (0, 9)]),
    ];
    final week = DeloadWindow(_d(40), _d(47));

    test(
      'pure bodyweight deload session is recognized and never regresses',
      () {
        // Two easy sessions at BW × 7 inside the planned week (following the
        // deload target BW × 8 or easier). Under v5 these triggered `regressed`
        // and dragged down the trend.
        final history = [
          ...pullUps,
          _ex(42, [(0, 7), (0, 7)]),
          _ex(45, [(0, 7), (0, 7)]),
        ];

        // Mid-week: still deloading at BW × 8, and not "10% lighter".
        final during = _bwAnalyze(history, nowDay: 46, weeks: [week]);
        expect(during.status, CoachStatus.deloading);
        expect(during.suggestion!.action, CoachAction.deload);
        expect(during.suggestion!.weight, 0);
        expect(during.suggestion!.repsMin, 8);
        expect(
          during.suggestion!.reasons.single.code,
          CoachReasonCode.deloadWeek,
        );
        expect(during.suggestion!.reasons.single.percent, isNull);

        // After the week: resumes at BW × 8–10 with deloadWeekDone, not regressed.
        final after = _bwAnalyze(history, nowDay: 48, weeks: [week]);
        expect(after.status, CoachStatus.holding);
        expect(after.deload, isNull);
        expect(after.suggestion!.action, CoachAction.resume);
        expect(after.suggestion!.weight, 0);
        expect(after.suggestion!.repsMin, 8);
        expect(after.suggestion!.repsMax, 10);
        expect(
          after.suggestion!.reasons.single.code,
          CoachReasonCode.deloadWeekDone,
        );
        // Deload sessions do not drag down the e1RM trend.
        expect(after.trend.length, pullUps.length);
        expect(after.trend.last.date, _d(35));
      },
    );

    test('exact bottom of the range (reps == lo) qualifies as a deload', () {
      final history = [
        ...pullUps,
        _ex(42, [(0, 8), (0, 8)]),
      ];
      final after = _bwAnalyze(history, nowDay: 48, weeks: [week]);
      expect(after.suggestion!.action, CoachAction.resume);
      expect(
        after.suggestion!.reasons.single.code,
        CoachReasonCode.deloadWeekDone,
      );
      expect(after.trend.length, pullUps.length);
    });

    test('training hard at body weight through the week stays normal', () {
      // 9 reps is above lo (8), 10 reps is the top of the range: both stay
      // normal sessions, not deloads.
      for (final hardReps in [9, 10, 11]) {
        final history = [
          ...pullUps,
          _ex(42, [(0, hardReps), (0, hardReps - 1)]),
        ];
        final after = _bwAnalyze(history, nowDay: 48, weeks: [week]);
        expect(
          after.suggestion!.action,
          isNot(CoachAction.resume),
          reason: '$hardReps reps > lo=8',
        );
        expect(after.trend.length, pullUps.length + 1);
      }
    });

    test('outside a planned week, low-rep BW sessions still regress', () {
      final history = [
        ...pullUps,
        _ex(42, [(0, 7), (0, 7)]),
        _ex(49, [(0, 7), (0, 7)]),
      ];
      final plain = _bwAnalyze(history, nowDay: 52);
      expect(plain.status, CoachStatus.stalled);
      expect(plain.deload, isNotNull);
      expect(plain.deload!.trigger.code, CoachReasonCode.regressed);
    });

    test('belted BW dropping to pure BW (>92.5% effective load) qualifies', () {
      // 80 kg BW + 5 kg belt = 85 kg usual; dropping belt to 80 kg is 94.1%
      // (>92.5% weight ratio), so only the floor rule catches it.
      final belted = [
        for (var i = 0; i < 6; i++) _ex(7 * i, [(5, 8), (5, 7)]),
      ];
      final history = [
        ...belted,
        _ex(42, [(0, 6), (0, 6)]),
      ];
      final after = _bwAnalyze(history, nowDay: 48, weeks: [week]);
      expect(after.suggestion!.action, CoachAction.resume);
      expect(after.suggestion!.weight, 5);
      expect(
        after.suggestion!.reasons.single.code,
        CoachReasonCode.deloadWeekDone,
      );

      // Still belted (+5 kg) during the week is NOT at the floor.
      final stillBelted = [
        ...belted,
        _ex(42, [(5, 6), (5, 6)]),
      ];
      final notDeload = _bwAnalyze(stillBelted, nowDay: 48, weeks: [week]);
      expect(notDeload.suggestion!.action, isNot(CoachAction.resume));
    });

    test('empty bar (kg and lbs) inside a planned week is recognized', () {
      const bar = CoachEquipment.plates(barWeightKg: 20);
      final emptyBar = [
        for (var i = 0; i < 6; i++) _ex(7 * i, [(20, 10), (20, 9)]),
      ];
      final history = [
        ...emptyBar,
        _ex(42, [(20, 7), (20, 7)]),
        _ex(45, [(20, 7), (20, 7)]),
      ];
      final afterKg = _engine.analyze(
        history,
        now: _d(48),
        unit: 'kg',
        equipment: bar,
        deloadWeeks: [week],
      );
      expect(afterKg.status, CoachStatus.holding);
      expect(afterKg.deload, isNull);
      expect(afterKg.suggestion!.action, CoachAction.resume);
      expect(afterKg.suggestion!.weight, 20);
      expect(
        afterKg.suggestion!.reasons.single.code,
        CoachReasonCode.deloadWeekDone,
      );
      expect(afterKg.trend.length, emptyBar.length);

      // 45 lb empty bar in lbs (20.4117 kg).
      const bar45Kg = 45 / coachLbsPerKg;
      final emptyLbs = [
        for (var i = 0; i < 6; i++) _ex(7 * i, [(bar45Kg, 10), (bar45Kg, 9)]),
        _ex(42, [(bar45Kg, 8), (bar45Kg, 8)]),
      ];
      final afterLbs = _engine.analyze(
        emptyLbs,
        now: _d(48),
        unit: 'lbs',
        equipment: bar,
        deloadWeeks: [week],
      );
      expect(afterLbs.suggestion!.action, CoachAction.resume);
      expect(afterLbs.suggestion!.weight, closeTo(45, 0.01));
    });

    test('the empty bar is no deload for who used a lighter one', () {
      final history = [
        for (var i = 0; i < 6; i++) _ex(7 * i, [(15, 10), (15, 9)]),
        _ex(42, [(20, 7), (20, 7)]),
      ];
      final after = _engine.analyze(
        history,
        now: _d(48),
        unit: 'kg',
        equipment: const CoachEquipment.plates(barWeightKg: 20),
        deloadWeeks: [week],
      );
      expect(after.suggestion!.action, isNot(CoachAction.resume));
      expect(after.suggestion!.weight, 20);
    });

    test('loaded barbell above the empty bar does not match floor rule', () {
      const bar = CoachEquipment.plates(barWeightKg: 20);
      final loaded = [
        for (var i = 0; i < 6; i++) _ex(7 * i, [(60, 10), (60, 9)]),
        _ex(42, [(60, 7), (60, 7)]),
      ];
      final after = _engine.analyze(
        loaded,
        now: _d(48),
        unit: 'kg',
        equipment: bar,
        deloadWeeks: [week],
      );
      expect(after.suggestion!.action, isNot(CoachAction.resume));
    });

    test('repsBothSides floor-bound lift compares against total lo', () {
      const bar = CoachEquipment.plates(barWeightKg: 20);
      // 20 reps = 10/side -> range 16–20, lo = 16.
      final both = [
        for (var i = 0; i < 6; i++) _ex(7 * i, [(20, 20), (20, 18)]),
      ];
      final easy = _engine.analyze(
        [
          ...both,
          _ex(42, [(20, 16), (20, 16)]),
        ],
        now: _d(48),
        unit: 'kg',
        equipment: bar,
        repsBothSides: true,
        deloadWeeks: [week],
      );
      expect(easy.suggestion!.action, CoachAction.resume);

      final hard = _engine.analyze(
        [
          ...both,
          _ex(42, [(20, 18), (20, 18)]),
        ],
        now: _d(48),
        unit: 'kg',
        equipment: bar,
        repsBothSides: true,
        deloadWeeks: [week],
      );
      expect(hard.suggestion!.action, isNot(CoachAction.resume));
    });

    test('two deload weeks close together both recognize floor & barbell', () {
      final week1 = DeloadWindow(_d(40), _d(47));
      final week2 = DeloadWindow(_d(54), _d(61));
      // Pull-ups: normal (days 0..35), week 1 deload (days 42, 45),
      // 1 normal session (day 49), week 2 deload (days 56, 59).
      final bwHistory = [
        ...pullUps,
        _ex(42, [(0, 8), (0, 8)]),
        _ex(45, [(0, 8), (0, 8)]),
        _ex(49, [(0, 10), (0, 9)]),
        _ex(56, [(0, 8), (0, 8)]),
        _ex(59, [(0, 8), (0, 8)]),
      ];
      final bwAfter = _bwAnalyze(bwHistory, nowDay: 62, weeks: [week1, week2]);
      expect(bwAfter.suggestion!.action, CoachAction.resume);
      expect(bwAfter.deload, isNull);
      expect(bwAfter.trend.length, pullUps.length + 1);

      // Barbell: two deload weeks close together without week 1 lowering the
      // median usual weight used to judge week 2.
      final bbHistory = [
        for (var i = 0; i < 6; i++) _ex(7 * i, [(100, 8), (100, 7)]),
        _ex(42, [(90, 6), (90, 6)]),
        _ex(45, [(90, 6), (90, 6)]),
        _ex(49, [(100, 8), (100, 7)]),
        _ex(56, [(90, 6), (90, 6)]),
      ];
      final bbAfter = _engine.analyze(
        bbHistory,
        now: _d(62),
        unit: 'kg',
        deloadWeeks: [week1, week2],
      );
      expect(bbAfter.suggestion!.action, CoachAction.resume);
      expect(bbAfter.suggestion!.weight, 100);
    });

    test('detected weeks: floor-bound lifts never trigger detection on their '
        'own, and isDeloadWeek is unchanged', () {
      // lightSessionDates stays weight-ratio only, so low-rep BW sessions
      // never cause DeloadWeekPlanner.detect to invent a week.
      final history = [
        ...pullUps,
        _ex(42, [(0, 7), (0, 7)]),
      ];
      final load = BodyLoad.of(
        LoadType.bodyweight,
        history: history,
        bodyWeightKg: 80,
        unit: 'kg',
        config: _engine.config,
      )!;
      final effective = load.historyToEngine(history);
      expect(_engine.lightSessionDates(effective), isEmpty);
      final detected = const DeloadWeekPlanner().detect(
        lightDates: {1: _engine.lightSessionDates(effective)},
        sessionDates: {
          1: [for (final e in effective) e.date],
        },
      );
      expect(detected, isEmpty);

      // When a week IS detected from other lifts, passing it into analyze
      // treats an easy floor-bound session as a deload, and keeps a hard one
      // normal.
      final detectedWeek = DeloadWindow(
        DateTime(2026, 8, 10), // Monday containing _d(42) = 2026-08-12
        DateTime(2026, 8, 17),
      );
      expect(isDeloadWeek(DateTime(2026, 8, 10), [detectedWeek]), isTrue);
      expect(isDeloadWeek(DateTime(2026, 8, 17), [detectedWeek]), isFalse);
      final easy = _bwAnalyze(history, nowDay: 48, weeks: [detectedWeek]);
      expect(easy.suggestion!.action, CoachAction.resume);
    });
  });

  group('B31 · baseline lifts inside an active deload week', () {
    final week = DeloadWindow(_d(10), _d(17));

    test('1-session baseline repeats last weight for bottom of its reps', () {
      final one = [
        _ex(5, [(80, 10), (80, 9)]),
      ];
      final r = _engine.analyze(
        one,
        now: _d(11),
        unit: 'kg',
        deloadWeeks: [week],
      );
      expect(r.status, CoachStatus.baseline);
      expect(r.suggestion!.action, CoachAction.deload);
      expect(r.suggestion!.weight, 80);
      expect(r.suggestion!.repsMin, 8);
      expect(r.suggestion!.repsMax, 8);
      final why = r.suggestion!.reasons.single;
      expect(why.code, CoachReasonCode.deloadWeek);
      expect(why.days, 5);
      expect(why.weight, 80);
      expect(why.percent, isNull);

      // Once the week is over, baseline returns to normal "+1 rep".
      final after = _engine.analyze(
        one,
        now: _d(18),
        unit: 'kg',
        deloadWeeks: [week],
      );
      expect(after.status, CoachStatus.baseline);
      expect(after.suggestion!.action, CoachAction.baseline);
      expect(after.suggestion!.repsMin, 11);
    });

    test('2-session baseline works for low, high and both-sides reps', () {
      // Low reps (5): bottom is 3, never jumps up to default 8.
      final low = [
        _ex(1, [(100, 5)]),
        _ex(5, [(100, 5)]),
      ];
      final rLow = _engine.analyze(
        low,
        now: _d(11),
        unit: 'kg',
        deloadWeeks: [week],
      );
      expect(rLow.status, CoachStatus.baseline);
      expect(rLow.suggestion!.weight, 100);
      expect(rLow.suggestion!.repsMin, 3);
      expect(rLow.suggestion!.repsMax, 3);

      // High reps (15): bottom is 12 (15 - round(3)).
      final high = [
        _ex(5, [(10, 15)]),
      ];
      final rHigh = _engine.analyze(
        high,
        now: _d(11),
        unit: 'kg',
        deloadWeeks: [week],
      );
      expect(rHigh.suggestion!.weight, 10);
      expect(rHigh.suggestion!.repsMin, 12);

      // Both-sides (16 = 8/side): bottom is 12 (6/side, even).
      final both = [
        _ex(5, [(20, 16)]),
      ];
      final rBoth = _engine.analyze(
        both,
        now: _d(11),
        unit: 'kg',
        repsBothSides: true,
        deloadWeeks: [week],
      );
      expect(rBoth.suggestion!.weight, 20);
      expect(rBoth.suggestion!.repsMin, 12);
    });

    test('a second session inside the same week does not double-cut reps', () {
      final history = [
        _ex(5, [(80, 10)]),
        _ex(12, [(80, 8)]), // deload session inside week
      ];
      final mid = _engine.analyze(
        history,
        now: _d(14),
        unit: 'kg',
        deloadWeeks: [week],
      );
      expect(mid.status, CoachStatus.baseline);
      expect(mid.suggestion!.weight, 80);
      expect(mid.suggestion!.repsMin, 8);
    });

    test('a lift that is new this week: its first reps count, not the '
        'deloads after them', () {
      final history = [
        _ex(10, [(60, 10)]),
        _ex(12, [(60, 8)]),
      ];
      final r = _engine.analyze(
        history,
        now: _d(14),
        unit: 'kg',
        deloadWeeks: [week],
      );
      expect(r.suggestion!.action, CoachAction.deload);
      expect(r.suggestion!.weight, 60);
      expect(r.suggestion!.repsMin, 8);
    });

    test('still too little history to be sure of', () {
      // The status stays: no trend, "2 of 3 sessions", low confidence.
      final r = _engine.analyze(
        [
          _ex(1, [(80, 10)]),
          _ex(5, [(80, 10)]),
        ],
        now: _d(11),
        unit: 'kg',
        deloadWeeks: [week],
      );
      expect(r.status, CoachStatus.baseline);
      final confidence = const ConfidenceModel().of(
        r,
        topSets: const [],
        now: _d(11),
      );
      expect(confidence.level, ConfidenceLevel.low);
      expect(confidence.reasons.single.code, ConfidenceReasonCode.baseline);
    });

    test('bodyweight and assisted baselines deload cleanly', () {
      final bw = [
        _ex(5, [(0, 10)]),
      ];
      final rBw = _bwAnalyze(bw, nowDay: 11, weeks: [week]);
      expect(rBw.status, CoachStatus.baseline);
      expect(rBw.suggestion!.action, CoachAction.deload);
      expect(rBw.suggestion!.weight, 0);
      expect(rBw.suggestion!.repsMin, 8);
      expect(rBw.suggestion!.reasons.single.code, CoachReasonCode.deloadWeek);

      final assistedHistory = [
        _ex(5, [(30, 10)]),
      ];
      final load = BodyLoad.of(
        LoadType.assisted,
        history: assistedHistory,
        bodyWeightKg: 80,
        unit: 'kg',
        config: _engine.config,
      )!;
      final rAst = load.reportToLogged(
        _engine.analyze(
          load.historyToEngine(assistedHistory),
          now: _d(11),
          unit: 'kg',
          equipment: load.equipment,
          deloadWeeks: [week],
        ),
      );
      expect(rAst.status, CoachStatus.baseline);
      expect(rAst.suggestion!.action, CoachAction.deload);
      expect(rAst.suggestion!.weight, 30);
      expect(rAst.suggestion!.repsMin, 8);
    });
  });

  test('the limit is what the coach asked for that day, light days and '
      'all', () {
    // Belted, with light days of many reps: they are in the learned range, so
    // the week asks for 11, and 11 is what makes it a deload.
    const equipment = CoachEquipment.stack(minWeightKg: 80);
    final history = [
      for (final (i, (w, r)) in [
        (90.0, 6),
        (80.0, 14),
        (90.0, 6),
        (80.0, 14),
        (90.0, 6),
        (85.0, 6),
        (85.0, 6),
      ].indexed)
        _ex(4 * i, [(w, r), (w, r)]),
    ];
    final week = DeloadWindow(_d(27), _d(34));
    CoachSuggestion at(int day, List<CoachExposure> h) => _engine
        .analyze(
          h,
          now: _d(day),
          unit: 'kg',
          equipment: equipment,
          deloadWeeks: [week],
        )
        .suggestion!;
    final asked = at(28, history);
    expect((asked.action, asked.weight), (CoachAction.deload, 80));
    expect(asked.repsMin, 11);
    final done = [
      ...history,
      _ex(28, [(80, 11), (80, 11)]),
    ];
    expect(at(35, done).action, CoachAction.resume);
    final more = [
      ...history,
      _ex(28, [(80, 12), (80, 11)]),
    ];
    expect(at(35, more).action, isNot(CoachAction.resume));
  });

  group('B3 · a weight that has just gone up', () {
    const stack = CoachEquipment.stack();
    final week = DeloadWindow(_d(27), _d(34));
    CoachReport at(int day, List<CoachExposure> h) => _engine.analyze(
      h,
      now: _d(day),
      unit: 'kg',
      equipment: stack,
      deloadWeeks: [week],
    );
    List<CoachExposure> logged(List<(double, int)> tops) => [
      for (final (i, (w, r)) in tops.indexed) _ex(5 * i, [(w, r), (w, r)]),
    ];

    test('has its deload at what the coach asked for, though it is close to '
        'the usual weight', () {
      final history = logged([(45, 10), (45, 10), (45, 10), (47.5, 9)]);
      final asked = at(28, history).suggestion!;
      expect(
        (asked.action, asked.weight, asked.repsMin),
        (CoachAction.deload, 42.5, 8),
      );
      final done = [
        ...history,
        _ex(28, [(42.5, 8), (42.5, 7)]),
      ];
      final after = at(35, done);
      expect(after.suggestion!.action, CoachAction.resume);
      expect(after.suggestion!.weight, 47.5);
      // And in the week the next one is light too.
      expect(at(31, done).status, CoachStatus.deloading);
    });

    test('more reps than asked, in any set, is training', () {
      final history = logged([(45, 10), (45, 10), (45, 10), (47.5, 9)]);
      for (final reps in [
        [9, 8],
        [8, 12, 16],
      ]) {
        final after = at(35, [
          ...history,
          _ex(28, [for (final r in reps) (42.5, r)]),
        ]);
        expect(
          after.suggestion!.action,
          isNot(CoachAction.resume),
          reason: '$reps',
        );
      }
    });

    test('a light day just before the week is left aside, as in the plan', () {
      final history = logged([
        (45, 10),
        (45, 10),
        (45, 10),
        (47.5, 9),
        (35, 9),
      ]);
      final asked = at(28, history).suggestion!;
      expect((asked.action, asked.weight), (CoachAction.deload, 42.5));
      final after = at(35, [
        ...history,
        _ex(28, [(42.5, 8), (42.5, 8)]),
      ]);
      expect(after.suggestion!.action, CoachAction.resume);
    });

    test('less than asked off the weight is no deload either', () {
      final history = logged([(45, 10), (45, 10), (45, 10), (47.5, 9)]);
      final after = at(35, [
        ...history,
        _ex(28, [(45, 8), (45, 8)]),
      ]);
      expect(after.suggestion!.action, isNot(CoachAction.resume));
    });

    test('is measured from the weight the plan builds on, not from an older '
        'heavier one', () {
      // Three at 40 are the new normal: the week asks for 35, and 40 for five
      // is a bad day at the usual weight.
      final history = logged([(50, 8), (50, 8), (40, 8), (40, 8), (40, 8)]);
      final asked = at(28, history).suggestion!;
      expect((asked.action, asked.weight), (CoachAction.deload, 35));
      final after = at(35, [
        ...history,
        _ex(28, [(40, 5), (40, 5)]),
      ]);
      expect(after.suggestion!.action, isNot(CoachAction.resume));
    });
  });

  group('the same weight for fewer reps means fewer than last time', () {
    // Nothing lighter to load, and the last session at the bottom of the
    // range: 9 again, with 2 in the tank, can't be done.
    const equipment = CoachEquipment.stack(minWeightKg: 80);
    final week = DeloadWindow(_d(29), _d(36));
    List<CoachExposure> lift(int sides, int lastReps) => [
      for (final (i, r) in [11, 10, 11, 10, lastReps].indexed)
        _ex(7 * i, [(80, r * sides), (80, r * sides)]),
    ];
    CoachSuggestion at(
      int day,
      List<CoachExposure> h, {
      int sides = 1,
      List<DeloadWindow> more = const [],
    }) => _engine
        .analyze(
          h,
          now: _d(day),
          unit: 'kg',
          equipment: equipment,
          deloadWeeks: [week, ...more],
          repsBothSides: sides == 2,
        )
        .suggestion!;

    test('two under the last top set, a side', () {
      for (final sides in [1, 2]) {
        final asked = at(30, lift(sides, 9), sides: sides);
        expect((asked.action, asked.weight), (CoachAction.deload, 80));
        expect((asked.repsMin, asked.repsMax), (7 * sides, 7 * sides));
      }
    });

    test('the bottom of the range when that is low enough', () {
      expect(at(30, lift(1, 11)).repsMin, 9);
      expect(at(30, lift(1, 14)).repsMin, 9);
    });

    test('a second session in the week asks for the same', () {
      final once = [
        ...lift(1, 9),
        _ex(30, [(80, 7), (80, 7)]),
      ];
      final again = at(32, once);
      expect((again.action, again.repsMin), (CoachAction.deload, 7));
      expect(at(37, once).action, CoachAction.resume);
      // And so does a second week right after.
      final next = at(37, once, more: [DeloadWindow(_d(36), _d(43))]);
      expect((next.action, next.repsMin), (CoachAction.deload, 7));
    });

    test('as many reps as last time is training', () {
      final same = [
        ...lift(1, 9),
        _ex(30, [(80, 9), (80, 8)]),
      ];
      expect(at(37, same).action, isNot(CoachAction.resume));
    });

    test('never under one rep', () {
      final heavy = [
        for (var i = 0; i < 5; i++) _ex(7 * i, [(80, 2), (80, 2)]),
      ];
      expect(at(30, heavy).repsMin, 1);
    });
  });

  test('property: whoever does what the week asks has had a deload', () {
    final rnd = Random(7);
    var heavier = 0;
    var same = 0;
    for (var n = 0; n < 3000; n++) {
      final bar = n.isEven;
      final floor = bar ? 20.0 : 80.0;
      final equipment = bar
          ? const CoachEquipment.plates(barWeightKg: 20)
          : const CoachEquipment.stack(minWeightKg: 80);
      final goal = CoachGoal.values[n % CoachGoal.values.length];
      final engine = ProgressionEngine(CoachConfig.forGoal(goal));
      final bothSides = n % 5 == 0;
      final sides = bothSides ? 2 : 1;
      final base = 5 + rnd.nextInt(9);
      final history = <CoachExposure>[];
      var day = 0;
      var working = floor + 2.5 * rnd.nextInt(12);
      final atFloor = rnd.nextBool();
      for (var i = 0; i < 2 + n % 12; i++) {
        day += 2 + rnd.nextInt(6);
        if (rnd.nextInt(3) == 0) {
          working = max(floor, working + 2.5 * (rnd.nextInt(3) - 1));
        }
        final w = atFloor ? floor + (rnd.nextInt(3) == 0 ? 2.5 : 0) : working;
        final r = max(1, base + rnd.nextInt(5) - 2) * sides;
        history.add(_ex(day, [(w, r), (w, r)]));
      }
      final week = DeloadWindow(_d(day + 1), _d(day + 8));
      CoachSuggestion at(int day, List<CoachExposure> h) => engine
          .analyze(
            h,
            now: _d(day),
            unit: 'kg',
            equipment: equipment,
            deloadWeeks: [week],
            repsBothSides: bothSides,
          )
          .suggestion!;
      final asked = at(day + 3, history);
      expect(asked.action, CoachAction.deload, reason: '#$n');
      // Without this reason the lift goes on with a deload of its own.
      final why = asked.reasons
          .where((r) => r.code == CoachReasonCode.deloadWeek)
          .firstOrNull;
      if (why != null && why.percent == null) {
        final before = history
            .lastWhere((e) => e.sets.first.weightKg >= why.weight!)
            .sets
            .first
            .reps;
        if (before > sides) {
          expect(asked.repsMin, lessThan(before), reason: '#$n');
          same++;
        }
      }
      // Two sessions can be above the floor, with no usual weight to judge by.
      if (asked.weight > floor) {
        if (history.length < 3) continue;
        heavier++;
      }
      final set = (asked.weight, asked.repsMin);
      final after = at(day + 9, [
        ...history,
        _ex(day + 3, [set, set]),
      ]);
      expect(after.action, CoachAction.resume, reason: '#$n');
    }
    expect(heavier, greaterThan(500));
    expect(same, greaterThan(500));
  });

  test('without deload weeks every answer is version 5\'s own', () {
    // [digest] was made by running this test on version 5 (bb43d76), without
    // the lines about a future week. In kg: B3 moves pounds.
    const digest = 3084521045;
    var hash = 0x811c9dc5;
    final rnd = Random(20261231);
    for (var n = 0; n < 400; n++) {
      final equipment = switch (n % 4) {
        0 => const CoachEquipment.stack(),
        1 => const CoachEquipment.plates(barWeightKg: 20),
        2 => const CoachEquipment.stack(minWeightKg: 80),
        _ => const CoachEquipment.stack(maxWeightKg: 80),
      };
      final floor = [2.5, 20.0, 80.0, 2.5][n % 4];
      final goal = CoachGoal.values[n % CoachGoal.values.length];
      final engine = ProgressionEngine(CoachConfig.forGoal(goal));
      final bothSides = rnd.nextInt(4) == 0;
      final sides = bothSides ? 2 : 1;
      final base = 5 + rnd.nextInt(9);
      var w = rnd.nextBool() ? floor : floor + 2.5 * rnd.nextInt(16);
      var day = 0;
      final history = <CoachExposure>[];
      for (var i = 0; i < 1 + rnd.nextInt(20); i++) {
        day += rnd.nextInt(14) == 0 ? 20 + rnd.nextInt(20) : 2 + rnd.nextInt(7);
        if (rnd.nextInt(3) == 0) {
          w = max(floor, w + 2.5 * (rnd.nextInt(3) - 1));
        }
        final today = rnd.nextInt(8) == 0
            ? max(floor, (w * 0.85 / 2.5).floor() * 2.5)
            : w;
        final r = max(1, base + rnd.nextInt(6) - 3) * sides;
        history.add(
          _ex(day, [
            (today, r),
            (today, max(sides, r - sides * rnd.nextInt(3))),
          ]),
        );
      }
      final now = _d(day + rnd.nextInt(12));
      String answer(List<DeloadWindow> weeks) {
        final r = engine.analyze(
          history,
          now: now,
          unit: 'kg',
          equipment: equipment,
          repsBothSides: bothSides,
          deloadWeeks: weeks,
        );
        final s = r.suggestion!;
        return [
          r.status.name,
          r.range.lo,
          r.range.hi,
          r.step,
          r.stalledSessions,
          r.trend.length,
          r.changePercent?.toStringAsFixed(6),
          r.deload?.weight,
          r.deload?.reps,
          s.action.name,
          s.weight,
          s.repsMin,
          s.repsMax,
          s.secondSetReps,
          for (final x in s.reasons) '${x.code.name} ${x.weight} ${x.reps}',
        ].join(' ');
      }

      final plain = answer(const []);
      for (final c in plain.codeUnits) {
        hash = ((hash ^ c) * 0x01000193) & 0xffffffff;
      }
      // Nor does a week that hasn't started yet change anything.
      expect(answer([DeloadWindow(_d(day + 20), _d(day + 27))]), plain);
    }
    expect(hash, digest);
  });
}
