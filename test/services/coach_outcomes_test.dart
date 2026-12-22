// The rules of the coach guard's --outcomes report
// (tool/coach_backtest_outcomes.dart): what counts as too hard, too easy and
// a flip-flop, and where a lift came in its workout.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/confidence.dart';
import 'package:path/path.dart' as p;

import '../../tool/backtest_data.dart';
import '../../tool/coach_backtest_outcomes.dart';
import '../../tool/coach_replay.dart';

CoachSuggestion _target(
  double kg,
  int lo,
  int hi, {
  CoachAction action = CoachAction.repeat,
}) => CoachSuggestion(
  action: action,
  weight: kg,
  weightKg: kg,
  repsMin: lo,
  repsMax: hi,
);

Outcome _outcome({
  required CoachSuggestion target,
  required double lifted,
  required int reps,
  double previous = 50,
  double? rpe,
  CoachFeedback? rating,
  LoadType loadType = LoadType.external,
  String exercise = 'Bench',
  int session = 1,
}) => Outcome(
  exercise: exercise,
  date: DateTime(2026, 1, session),
  session: session,
  target: target,
  previous: CoachSet(weightKg: previous, reps: 8),
  actual: CoachSet(weightKg: lifted, reps: reps, rpe: rpe),
  place: (position: 1, sameMuscleSets: 0),
  daysSince: 7,
  confidence: const Confidence(ConfidenceLevel.high, []),
  loadType: loadType,
  rating: rating,
);

CoachFeedback _rated(
  CoachRating rating,
  double kg,
  int reps, {
  CoachAction action = CoachAction.repeat,
}) => CoachFeedback(
  date: DateTime(2026),
  action: action,
  weightKg: kg,
  repsMin: reps,
  repsMax: reps,
  rating: rating,
);

/// A backup of [sets], (exercise, workout, minute, warm-up), over exercises
/// with [muscles]. Workouts are a day apart unless [dates] says otherwise.
BacktestData _backup(
  Map<int, List<String>> muscles,
  List<(int, int, int, bool)> sets, {
  Map<int, DateTime> dates = const {},
  double Function(int workout)? weight,
}) {
  DateTime start(int w) => dates[w] ?? DateTime(2026, 1, w, 18);
  final dir = Directory.systemTemp.createTempSync('gym_app_outcomes');
  addTearDown(() => dir.deleteSync(recursive: true));
  final file = File(p.join(dir.path, 'backup.json'))
    ..writeAsStringSync(
      jsonEncode({
        'tables': {
          'user_profiles': <Object>[],
          'exercises': [
            for (final MapEntry(key: id, value: groups) in muscles.entries)
              {
                'id': id,
                'name': 'Exercise $id',
                'categoryId': 1,
                'muscleGroups': groups.join(','),
                'isWeightBased': 1,
                'isRepsBased': 1,
                'isTimeBased': 0,
              },
          ],
          'workout_sessions': [
            for (final w in {for (final s in sets) s.$2})
              {'id': w, 'date': start(w).toIso8601String(), 'isCompleted': 1},
          ],
          'exercise_sets': [
            for (final (i, (e, w, minute, warmup)) in sets.indexed)
              {
                'id': i + 1,
                'workoutSessionId': w,
                'exerciseId': e,
                'weight': weight?.call(w) ?? 50,
                'reps': 8,
                'timestamp': start(w)
                    .add(Duration(minutes: minute))
                    .toIso8601String(),
                'isWarmup': warmup ? 1 : 0,
              },
          ],
        },
      }),
    );
  return BacktestData.load(file.path);
}

void main() {
  group('the decision', () {
    test('agrees on lighter, the same or heavier, not on the weight', () {
      final o = _outcome(target: _target(52.5, 8, 10), lifted: 55, reps: 8);
      expect((o.suggested, o.lifted, o.agrees), (Move.up, Move.up, true));
      expect(o.exact, isFalse);
      final held = _outcome(target: _target(52.5, 8, 10), lifted: 50, reps: 8);
      expect(held.agrees, isFalse);
    });

    test('less help on an assisted lift is heavier', () {
      final o = _outcome(
        target: _target(45, 8, 10),
        lifted: 50,
        reps: 8,
        loadType: LoadType.assisted,
      );
      expect((o.suggested, o.lifted), (Move.up, Move.hold));
    });
  });

  group('too hard', () {
    bool missed(double lifted, int reps, [LoadType? type]) => _outcome(
      target: _target(50, 8, 10),
      lifted: lifted,
      reps: reps,
      loadType: type ?? LoadType.external,
    ).tooHard;

    test('is 2 reps under the bottom of the target, not 1', () {
      expect(missed(50, 7), isFalse);
      expect(missed(50, 6), isTrue);
    });

    test('counts a lighter weight, not a heavier one', () {
      expect(missed(45, 6), isTrue);
      expect(missed(55, 6), isFalse);
      expect(missed(55, 6, LoadType.assisted), isTrue);
      expect(missed(45, 6, LoadType.assisted), isFalse);
    });

    bool rated(CoachFeedback rating) => _outcome(
      target: _target(50, 8, 10),
      lifted: 50,
      reps: 8,
      rating: rating,
    ).tooHard;

    test('a rating counts when the target is as hard as the rated one', () {
      expect(rated(_rated(CoachRating.tooHard, 50, 8)), isTrue);
      expect(rated(_rated(CoachRating.tooHard, 50, 9)), isTrue);
      expect(rated(_rated(CoachRating.tooHard, 50, 10)), isFalse);
      expect(rated(_rated(CoachRating.tooHard, 45, 12)), isTrue);
      expect(rated(_rated(CoachRating.tooHard, 55, 5)), isFalse);
      expect(rated(_rated(CoachRating.tooEasy, 50, 8)), isFalse);
    });

    test('a rating of a deload never counts', () {
      expect(
        rated(_rated(CoachRating.tooHard, 50, 8, action: CoachAction.deload)),
        isFalse,
      );
    });
  });

  group('too easy', () {
    bool easy(double lifted, int reps, double? rpe) => _outcome(
      target: _target(50, 8, 10),
      lifted: lifted,
      reps: reps,
      rpe: rpe,
    ).tooEasy;

    test('is the target reached at RPE 7 or less', () {
      expect(easy(50, 8, 7), isTrue);
      expect(easy(55, 8, 7), isTrue);
      expect(easy(50, 8, 7.5), isFalse);
      expect(easy(50, 8, null), isFalse);
      expect(easy(50, 7, 7), isFalse);
      expect(easy(45, 8, 7), isFalse);
    });

    test('a rating counts when the target is as easy as the rated one', () {
      bool rated(double kg, int reps) => _outcome(
        target: _target(50, 8, 10),
        lifted: 50,
        reps: 8,
        rating: _rated(CoachRating.tooEasy, kg, reps),
      ).tooEasy;
      expect(rated(50, 7), isTrue);
      expect(rated(50, 6), isFalse);
      expect(rated(55, 5), isTrue);
      expect(rated(45, 12), isFalse);
    });
  });

  group('stability', () {
    Outcome at(int session, double target, {String exercise = 'Bench'}) =>
        _outcome(
          target: _target(target, 8, 10),
          lifted: 50,
          reps: 8,
          session: session,
          exercise: exercise,
        );

    test('is up, down and up again', () {
      expect(flipFlops([at(1, 55), at(2, 45), at(3, 55)]), isTrue);
      expect(flipFlops([at(1, 55), at(2, 50), at(3, 55)]), isFalse);
      expect(flipFlops([at(1, 45), at(2, 55), at(3, 45)]), isFalse);
    });

    test('looks at three sessions in a row of one lift', () {
      final scored = [
        at(1, 55),
        at(1, 55, exercise: 'Row'),
        at(2, 45),
        at(3, 55),
        // Session 4 isn't scored.
        at(5, 45),
        at(6, 55),
      ];
      expect(triples(scored).map((t) => [for (final o in t) o.session]), [
        [1, 2, 3],
      ]);
    });
  });

  group('the place in the workout', () {
    test('counts the working sets before the first one', () {
      final places = _backup(
        {
          1: ['Chest', 'Triceps'],
          2: ['Triceps'],
          3: ['Back'],
          4: [],
        },
        [
          (3, 1, 9, false),
          (1, 1, 0, true),
          (4, 1, 1, false),
          (1, 1, 2, false),
          (1, 1, 3, false),
          (2, 1, 5, false),
          (1, 1, 6, false),
        ],
      ).places;
      expect(places[(1, 4)], (position: 1, sameMuscleSets: 0));
      expect(places[(1, 1)], (position: 2, sameMuscleSets: 0));
      // The set of exercise 1 after it started doesn't count.
      expect(places[(1, 2)], (position: 3, sameMuscleSets: 2));
      expect(places[(1, 3)], (position: 4, sameMuscleSets: 0));
    });

    test('starts again in the next workout', () {
      final places = _backup(
        {
          1: ['Chest'],
          2: ['Chest'],
        },
        [(1, 1, 0, false), (2, 1, 3, false), (2, 2, 0, false)],
      ).places;
      expect(places[(1, 2)], (position: 2, sameMuscleSets: 1));
      expect(places[(2, 2)], (position: 1, sameMuscleSets: 0));
    });
  });

  test("a break is since the lift's own last session, scored or not", () {
    final data = _backup(
      {
        1: ['Chest'],
        2: ['Back'],
      },
      [
        for (var w = 1; w <= 8; w++) (1, w, 0, false),
        // The other lift trained in between.
        (2, 9, 0, false),
        (1, 10, 0, false),
      ],
      dates: {
        for (var w = 1; w <= 8; w++) w: DateTime(2026, 1, 1 + 3 * w, 18),
        9: DateTime(2026, 2, 5, 18),
        // An earlier hour of the day: still 14 calendar days after Jan 25.
        10: DateTime(2026, 2, 8, 7),
      },
    );
    final outcomes = replayOutcomes(
      CoachReplay(data),
      DateTime(2026),
      DateTime(2027),
    );
    final last = outcomes.scored.last;
    expect((last.exercise, last.session), ('Exercise 1', 8));
    expect(last.daysSince, 14);
    // The baseline sessions are kept apart, all of them Low.
    expect(outcomes.scored.any((o) => outcomes.baseline.contains(o)), isFalse);
    expect(outcomes.baseline, isNotEmpty);
    for (final o in outcomes.baseline) {
      expect(o.confidence.level, ConfidenceLevel.low);
      expect(
        o.confidence.reasons.map((r) => r.code),
        contains(ConfidenceReasonCode.baseline),
      );
    }
    // 14 days off is not a break yet, but 8 sessions are too few for High.
    expect(last.confidence.level, ConfidenceLevel.moderate);
    expect(
      last.confidence.reasons.single.code,
      ConfidenceReasonCode.fewSessions,
    );
    // Every session is scored or left out for one reason.
    expect(
      outcomes.scored.length +
          outcomes.baseline.length +
          outcomes.deload +
          outcomes.noTarget,
      10,
    );
  });
}
