// The confidence levels (docs/COACH.md § 17), one test per rule, and the two
// helpers they read: the engine's top sets and the body weight's date.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/confidence.dart';
import 'package:gym_app/coach/progression_engine.dart';

const _model = ConfidenceModel();
final _now = DateTime(2026, 6, 30, 18);

DateTime _ago(int days) => DateTime(2026, 6, 30 - days, 9);

DatedTopSet _set(int daysAgo, double kg, int reps) =>
    (date: _ago(daysAgo), set: CoachSet(weightKg: kg, reps: reps));

/// One session a week, the last a week ago.
List<DatedTopSet> _weekly(int sessions) => [
  for (var i = sessions; i > 0; i--) _set(7 * i, 50, 8),
];

CoachReport _report({
  CoachStatus status = CoachStatus.progressing,
  CoachAction action = CoachAction.addReps,
  List<CoachReason> reasons = const [],
  int exposures = 12,
  bool suggestion = true,
  int? basisWorkoutId,
}) => CoachReport(
  basisWorkoutId: basisWorkoutId,
  status: status,
  range: const RepRange(8, 10, learned: true),
  step: 2.5,
  unit: 'kg',
  exposures: exposures,
  suggestion: suggestion
      ? CoachSuggestion(
          action: action,
          weight: 50,
          weightKg: 50,
          repsMin: 9,
          repsMax: 9,
          reasons: reasons,
        )
      : null,
);

CoachFeedback _rated(
  int daysAgo,
  CoachRating rating, {
  CoachAction action = CoachAction.addReps,
}) => CoachFeedback(
  date: _ago(daysAgo),
  action: action,
  weightKg: 50,
  repsMin: 8,
  repsMax: 8,
  rating: rating,
);

void _expect(
  Confidence c,
  ConfidenceLevel level,
  List<ConfidenceReasonCode> codes,
) {
  expect(c.reasons.map((r) => r.code), codes);
  expect(c.level, level);
}

void main() {
  group('low', () {
    test('without anything to suggest', () {
      for (final status in [CoachStatus.unsupported, CoachStatus.noData]) {
        _expect(
          _model.of(
            _report(status: status, suggestion: false),
            topSets: const [],
            now: _now,
          ),
          ConfidenceLevel.low,
          [ConfidenceReasonCode.unsupported],
        );
      }
    });

    test('in the baseline, with the sessions so far', () {
      final c = _model.of(
        _report(status: CoachStatus.baseline, exposures: 2),
        topSets: _weekly(2),
        now: _now,
      );
      _expect(c, ConfidenceLevel.low, [ConfidenceReasonCode.baseline]);
      expect(c.reasons.single.sessions, 2);
    });

    test('after a break, however long the history', () {
      final c = _model.of(
        _report(
          reasons: const [CoachReason(CoachReasonCode.welcomeBack, days: 30)],
        ),
        topSets: _weekly(12),
        now: _now,
      );
      _expect(c, ConfidenceLevel.low, [ConfidenceReasonCode.welcomeBack]);
      expect(c.reasons.single.days, 30);
    });

    test('when the lift is logged differently', () {
      _expect(
        _model.of(
          _report(),
          topSets: [..._weekly(12).take(11), _set(7, 25, 8)],
          now: _now,
        ),
        ConfidenceLevel.low,
        [ConfidenceReasonCode.loggingChanged],
      );
    });
  });

  group('high and moderate', () {
    test('high is a session a week for 12 weeks', () {
      final c = _model.of(_report(), topSets: _weekly(12), now: _now);
      _expect(c, ConfidenceLevel.high, [ConfidenceReasonCode.steadyHistory]);
      expect((c.reasons.single.sessions, c.reasons.single.weeks), (12, 12));
    });

    test('fewer sessions are moderate', () {
      final c = _model.of(_report(), topSets: _weekly(11), now: _now);
      _expect(c, ConfidenceLevel.moderate, [ConfidenceReasonCode.fewSessions]);
      expect((c.reasons.single.sessions, c.reasons.single.weeks), (11, 12));
    });

    test('sessions before the window do not count', () {
      final old = [for (var i = 20; i > 0; i--) _set(84 + i, 50, 8)];
      final c = _model.of(
        _report(),
        topSets: [...old, ..._weekly(3)],
        now: _now,
      );
      expect(c.reasons.single.sessions, 3);
    });

    test('a last session over 14 days ago is moderate', () {
      List<DatedTopSet> until(int daysAgo) => [
        for (var i = 11; i >= 0; i--) _set(daysAgo + 3 * i, 50, 8),
      ];
      expect(
        _model.of(_report(), topSets: until(14), now: _now).level,
        ConfidenceLevel.high,
      );
      final c = _model.of(_report(), topSets: until(15), now: _now);
      _expect(c, ConfidenceLevel.moderate, [ConfidenceReasonCode.longGap]);
      expect(c.reasons.single.days, 15);
    });

    test('an old body weight, or the undated one of the profile', () {
      Confidence at(DateTime? date) => _model.of(
        _report(),
        topSets: _weekly(12),
        now: _now,
        bodyWeight: (date: date),
      );
      expect(at(_ago(30)).level, ConfidenceLevel.high);
      _expect(at(_ago(31)), ConfidenceLevel.moderate, [
        ConfidenceReasonCode.bodyWeightOld,
      ]);
      expect(at(_ago(31)).reasons.single.days, 31);
      _expect(at(null), ConfidenceLevel.moderate, [
        ConfidenceReasonCode.bodyWeightUndated,
      ]);
    });

    test('all the reasons of the level, and only those', () {
      _expect(
        _model.of(
          _report(),
          topSets: _weekly(5),
          now: _now,
          bodyWeight: (date: null),
        ),
        ConfidenceLevel.moderate,
        [
          ConfidenceReasonCode.fewSessions,
          ConfidenceReasonCode.bodyWeightUndated,
        ],
      );
      _expect(
        _model.of(
          _report(status: CoachStatus.baseline),
          topSets: _weekly(2),
          now: _now,
          bodyWeight: (date: null),
        ),
        ConfidenceLevel.low,
        [ConfidenceReasonCode.baseline],
      );
    });
  });

  group('a rating that disagrees', () {
    ConfidenceLevel level(
      CoachAction action,
      List<CoachFeedback> ratings, {
      List<CoachReason> reasons = const [],
    }) => _model
        .of(
          _report(action: action, reasons: reasons),
          topSets: _weekly(12),
          now: _now,
          ratings: ratings,
        )
        .level;

    test('too hard, yet more is asked; too easy, yet less is', () {
      final hard = [_rated(7, CoachRating.tooHard)];
      expect(level(CoachAction.addWeight, hard), ConfidenceLevel.moderate);
      expect(level(CoachAction.addReps, hard), ConfidenceLevel.moderate);
      expect(level(CoachAction.repeat, hard), ConfidenceLevel.high);
      expect(level(CoachAction.stepBack, hard), ConfidenceLevel.high);
      final easy = [_rated(7, CoachRating.tooEasy)];
      expect(level(CoachAction.stepBack, easy), ConfidenceLevel.moderate);
      expect(level(CoachAction.addWeight, easy), ConfidenceLevel.high);
    });

    test('the engine already followed the rating against the reps', () {
      expect(
        level(
          CoachAction.repeat,
          const [],
          reasons: const [
            CoachReason(CoachReasonCode.lastRating, direction: -1),
          ],
        ),
        ConfidenceLevel.moderate,
      );
    });

    test('of two workouts in a day, the one the plan builds on', () {
      CoachFeedback rated(int workout, CoachRating rating) => CoachFeedback(
        date: _ago(7),
        action: CoachAction.addReps,
        weightKg: 50,
        repsMin: 8,
        repsMax: 8,
        rating: rating,
        workoutSessionId: workout,
      );
      ConfidenceLevel level(int basis) => _model
          .of(
            _report(action: CoachAction.addWeight, basisWorkoutId: basis),
            topSets: _weekly(12),
            now: _now,
            ratings: [
              rated(1, CoachRating.tooHard),
              rated(2, CoachRating.right),
            ],
          )
          .level;
      expect(level(1), ConfidenceLevel.moderate);
      expect(level(2), ConfidenceLevel.high);
    });

    test('only the last session counts, and never a deload', () {
      expect(
        level(CoachAction.addWeight, [_rated(14, CoachRating.tooHard)]),
        ConfidenceLevel.high,
      );
      expect(
        level(CoachAction.addWeight, [
          _rated(7, CoachRating.tooHard, action: CoachAction.deload),
        ]),
        ConfidenceLevel.high,
      );
      expect(
        level(CoachAction.deload, [_rated(7, CoachRating.tooEasy)]),
        ConfidenceLevel.high,
      );
    });
  });

  group('logged differently', () {
    bool changed(List<(double, int)> sets) => _model.loggingChanged([
      for (final (i, (kg, reps)) in sets.indexed)
        _set(7 * (sets.length - i), kg, reps),
    ]);

    test('the weight halves or doubles and stays there', () {
      expect(changed([(40, 8), (42, 8), (20, 8), (21, 8)]), isTrue);
      expect(changed([(20, 8), (20, 9), (40, 8)]), isTrue);
    });

    test('the reps double on the same weight', () {
      expect(changed([(20, 10), (20, 11), (20, 20)]), isTrue);
      expect(changed([(20, 20), (20, 22), (22, 11)]), isTrue);
      // More weight for fewer reps is just training.
      expect(changed([(20, 20), (20, 22), (25, 11)]), isFalse);
    });

    test('progress, one odd session and a short history are not a change', () {
      expect(changed([(40, 8), (42.5, 8), (45, 8), (47.5, 8)]), isFalse);
      expect(changed([(40, 8), (40, 8), (20, 8), (40, 8)]), isFalse);
      expect(changed([(20, 8), (40, 8), (40, 8)]), isFalse);
      expect(changed([(40, 8)]), isFalse);
      expect(changed(const []), isFalse);
    });

    test('more can be asked for after the split', () {
      final sets = [
        for (final (i, kg) in [40.0, 40.0, 20.0].indexed)
          _set(7 * (3 - i), kg, 8),
      ];
      expect(_model.loggingChanged(sets), isTrue);
      expect(_model.loggingChanged(sets, after: 2), isFalse);
      expect(
        _model.loggingChanged([...sets, _set(1, 20, 8)], after: 2),
        isTrue,
      );
    });

    test('is forgotten after 8 sessions', () {
      expect(
        changed([(40, 8), (40, 8), for (var i = 0; i < 6; i++) (20, 8)]),
        isTrue,
      );
      expect(
        changed([(40, 8), (40, 8), for (var i = 0; i < 7; i++) (20, 8)]),
        isFalse,
      );
    });
  });

  // Plan 13, B3.
  group('a light day is not another way of logging', () {
    const engine = ProgressionEngine();
    Confidence of(List<double> kg, {List<DeloadWindow> weeks = const []}) {
      final history = [
        for (final (i, w) in kg.indexed)
          CoachExposure(
            date: _ago(7 * (kg.length - i)),
            sets: [
              CoachSet(weightKg: w, reps: 8),
              CoachSet(weightKg: w, reps: 8),
            ],
          ),
      ];
      return _model.of(
        engine.analyze(
          history,
          now: _now,
          unit: 'kg',
          equipment: const CoachEquipment.stack(),
          deloadWeeks: weeks,
        ),
        topSets: engine.topSets(history),
        now: _now,
      );
    }

    test('one on its own is left out, two in a row are not', () {
      expect(
        of([50, 50, 50, 50]).reasons.single.code,
        ConfidenceReasonCode.fewSessions,
      );
      final one = of([50, 50, 50, 30]);
      expect(one.level, ConfidenceLevel.moderate);
      // It is still one of the sessions.
      expect(one.reasons.single.sessions, 4);
      _expect(of([50, 50, 50, 30, 30]), ConfidenceLevel.low, [
        ConfidenceReasonCode.loggingChanged,
      ]);
    });

    test('nor is a deload week, however many days of it', () {
      final week = DeloadWindow(_ago(20), _ago(6));
      expect(
        of([50, 50, 50, 30, 30], weeks: [week]).level,
        ConfidenceLevel.moderate,
      );
    });

    test('a jump up still is one', () {
      _expect(of([20, 20, 20, 40]), ConfidenceLevel.low, [
        ConfidenceReasonCode.loggingChanged,
      ]);
    });
  });

  test('topSets are the ones the report was made from', () {
    const engine = ProgressionEngine();
    final history = [
      for (var i = 4; i > 0; i--)
        CoachExposure(
          date: _ago(7 * i),
          sets: [
            CoachSet(weightKg: 40, reps: 10),
            CoachSet(weightKg: 60.0 - i, reps: 8),
          ],
        ),
    ];
    final tops = engine.topSets(history);
    expect(tops.map((t) => t.set.weightKg), [56, 57, 58, 59]);
    expect(tops.last.date, history.last.date);
    final report = engine.analyze(
      history,
      now: _now,
      unit: 'kg',
      equipment: const CoachEquipment.stack(),
    );
    expect(tops, hasLength(report.exposures));
    expect(tops.last.set.weightKg, report.lastTopSet!.weightKg);
  });

  test('bodyWeightEntryAt is the entry bodyWeightAt takes its kg from', () {
    final entries = [
      (date: _ago(60), kg: 80.0),
      (date: _ago(20), kg: 82.0),
      (date: _ago(5), kg: 0.0),
    ];
    expect(BodyLoad.bodyWeightEntryAt(_now, entries), entries[1]);
    expect(BodyLoad.bodyWeightAt(_now, entries), 82);
    expect(BodyLoad.bodyWeightEntryAt(_now, const []), isNull);
    expect(BodyLoad.bodyWeightAt(_now, const [], fallbackKg: 75), 75);
  });
}
