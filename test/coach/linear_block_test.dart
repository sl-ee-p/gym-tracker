// Linear training blocks (docs/COACH.md § 20, plan 13 G2): what each week
// asks for, its limits, and what the weeks leave behind in the history once
// the block is over. Without a block every answer is as before:
// engine_v6_test.dart holds a digest of those, and the coach guard its reports.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/training_block.dart';
import 'package:gym_app/coach/workout_context.dart';

const _engine = ProgressionEngine();
final _start = DateTime(2026, 7, 6); // a Monday

DateTime _d(int day, [int hour = 18]) =>
    DateTime(_start.year, _start.month, _start.day + day, hour);

CoachExposure _ex(int day, List<(double, int)> sets) => CoachExposure(
  date: _d(day),
  sets: [for (final (w, r) in sets) CoachSet(weightKg: w, reps: r)],
  workoutSessionId: 1000 + day,
);

/// Twice a week for five weeks before the block: 95 kg for 8 and 7, on a
/// machine that goes up by 2.5 (a usual range of 6–8, a best of 120.3).
List<CoachExposure> _before() => [
  for (var day = -35; day < 0; day += 7) ...[
    _ex(day, [(92.5, 8), (92.5, 8)]),
    _ex(day + 3, [(95, 8), (95, 7)]),
  ],
  _ex(-1, [(95, 8), (95, 7)]),
];

/// [_before], and then still 95 for 8 and 7 twice a week until [day], whatever
/// the block asks: no break, and nothing new about the lifter's strength.
List<CoachExposure> _until(int day) => [
  ..._before(),
  for (var d = 0; d < day; d++)
    if (d % 7 == 0 || d % 7 == 3) _ex(d, [(95, 8), (95, 7)]),
];

LinearBlock _block([int weeks = 5]) =>
    LinearBlock.of(TrainingBlock(_start, weeks, linear: true));

CoachReport _plan(
  List<CoachExposure> history,
  int day, {
  int weeks = 5,
  LinearBlock? block,
  bool none = false,
  OwnReps? own,
  bool bothSides = false,
  String unit = 'kg',
}) {
  final b = block ?? _block(weeks);
  final deload = DeloadWindow(b.end, b.end.add(const Duration(days: 7)));
  return _engine.analyze(
    history,
    now: _d(day),
    unit: unit,
    blocks: none ? const [] : [b],
    ownReps: own,
    repsBothSides: bothSides,
    deloadWeeks: [if (block == null && !_d(day).isBefore(deload.start)) deload],
  );
}

typedef _Done = ({int day, CoachSuggestion asked, int reps});

/// Trains on Mondays and Thursdays as the coach says, from the block's first
/// day on, with a best of [best] kg: as many reps as it allows, up to what was
/// asked.
List<_Done> _follow({
  required double best,
  int weeks = 5,
  int after = 2,
  List<CoachExposure>? history,
}) {
  final past = [...history ?? _before()];
  final done = <_Done>[];
  for (var week = 0; week < weeks + after; week++) {
    for (final day in [7 * week, 7 * week + 3]) {
      final s = _plan(past, day, weeks: weeks).suggestion!;
      final can = (30 * (best / s.weightKg - 1) + 0.3).floor();
      final reps = max(1, min(can, s.repsMax));
      past.add(_ex(day, [(s.weightKg, reps), (s.weightKg, max(1, reps - 1))]));
      done.add((day: day, asked: s, reps: reps));
    }
  }
  return done;
}

String _text(CoachSuggestion s) => '${s.weight} x ${s.repsMin}';

void main() {
  group('the weeks', () {
    test('ask what the owner agreed to', () {
      List<String> first(int weeks) => [
        for (final x in _follow(best: 125, weeks: weeks, after: 0))
          if (x.day % 7 == 0) _text(x.asked),
      ];
      expect(first(4).take(3), ['87.5 x 10', '95.0 x 8', '102.5 x 6']);
      expect(first(5).take(4), [
        '87.5 x 10',
        '95.0 x 8',
        '100.0 x 6',
        '102.5 x 6',
      ]);
      expect(first(6).take(5), [
        '87.5 x 10',
        '90.0 x 9',
        '95.0 x 8',
        '100.0 x 6',
        '102.5 x 6',
      ]);
    });

    test('say which week it is', () {
      CoachReason why(int day) =>
          _plan(_until(day), day).suggestion!.reasons.single;
      for (final (day, week, direction) in [
        (0, 1, -1),
        (6, 1, -1),
        (7, 2, 0),
        (14, 3, 0),
        (21, 4, 1),
        (27, 4, 1),
      ]) {
        final r = why(day);
        expect(r.code, CoachReasonCode.blockWeek);
        expect((r.sessions, r.target, r.direction), (week, 5, direction));
      }
      // Then its deload week, as in any block.
      final last = _plan(_until(28), 28).suggestion!;
      expect(last.action, CoachAction.deload);
      expect(last.reasons.single.code, CoachReasonCode.deloadWeek);
    });

    test('carry their own reps into the workout', () {
      final history = _until(21);
      final report = _plan(history, 21);
      expect(report.range.blockWeek, isTrue);
      expect(report.range.hi, 6);
      // Six reps are all that was asked: no "under your range", no lighter.
      final next = _engine.nextSet(
        report,
        today: const [CoachSet(weightKg: 102.5, reps: 6)],
        history: history,
      )!;
      expect(next.weight, 102.5);
      expect(next.action, isNot(NextSetAction.stepDown));
    });
  });

  group('the limits', () {
    test('never more than a rep better than the best, nor 10% over the '
        'heaviest before the block', () {
      final rnd = Random(7);
      for (var n = 0; n < 400; n++) {
        final kg = 20 + 2.5 * rnd.nextInt(60);
        final reps = 4 + rnd.nextInt(8);
        final step = [1.0, 2.5, 5.0, 10.0][rnd.nextInt(4)];
        final history = [
          for (var i = 0; i < 10; i++)
            _ex(-35 + 3 * i, [
              (kg + step * (i % 3), reps),
              (kg + step * (i % 3), max(1, reps - rnd.nextInt(3))),
            ]),
        ];
        final sets = history.expand((x) => x.sets);
        final heaviest = sets.map((s) => s.weightKg).reduce(max);
        final best = sets
            .map((s) => s.weightKg * (1 + s.reps / 30))
            .reduce(max);
        for (final weeks in [4, 5, 6]) {
          for (var day = 0; day < 7 * (weeks - 1); day += 7) {
            final report = _plan(history, day, weeks: weeks);
            final s = report.suggestion!;
            if (!report.range.blockWeek) continue;
            final why = '$kg x $reps step $step: $weeks, $day: ${_text(s)}';
            expect(s.repsMin, greaterThanOrEqualTo(3), reason: why);
            expect(
              s.weight,
              lessThanOrEqualTo(
                max(heaviest * 1.1, heaviest + report.step) + 0.02,
              ),
              reason: why,
            );
            // Three reps are the least it asks for, however heavy the
            // lightest weight is.
            if (s.repsMin > 3) {
              expect(
                s.repsMin,
                lessThanOrEqualTo(30 * (best / s.weight - 1) + 1.31),
                reason: why,
              );
            }
          }
        }
      }
    });

    test('the nearest weight, unless it is too much for the week', () {
      // Steps of 10: the light week is worth 35, and 40 would be all out.
      final coarse = [
        _ex(-32, [(10, 8), (10, 8)]),
        _ex(-29, [(20, 8), (20, 8)]),
        _ex(-26, [(30, 8), (30, 8)]),
        for (var day = -23; day < 0; day += 4) _ex(day, [(40, 6), (40, 6)]),
      ];
      final report = _plan(coarse, 0);
      expect(report.step, 10);
      expect(report.suggestion!.weight, 30);
    });

    test('a light session says nothing about the best', () {
      final history = [
        for (var day = -35; day < 0; day += 3) _ex(day, [(95, 8), (95, 7)]),
        // Worth more than 95 x 8, if it counted.
        _ex(-1, [(87.5, 12), (87.5, 12)]),
      ];
      expect(_engine.lightSessionDates(history), [_d(-1)]);
      expect(_text(_plan(history, 0).suggestion!), '87.5 x 10');
    });

    test('a lift done for more than 12 reps stays as it is', () {
      final high = [
        for (var i = 0; i < 10; i++) _ex(-35 + 3 * i, [(22, 16), (22, 15)]),
      ];
      final report = _plan(high, 0), plain = _plan(high, 0, none: true);
      expect(report.range.blockWeek, isFalse);
      expect(_text(report.suggestion!), _text(plain.suggestion!));
      expect(
        report.suggestion!.reasons.map((r) => r.code),
        plain.suggestion!.reasons.map((r) => r.code),
      );
    });

    test('a side of a lift whose reps count both', () {
      final both = [
        for (var i = 0; i < 16; i++) _ex(-35 + 3 * i, [(40, 16), (40, 14)]),
      ];
      final s = _plan(both, 14, bothSides: true).suggestion!;
      expect(s.repsMin.isEven, isTrue);
      expect(s.repsMin, inInclusiveRange(10, 14));
      expect(s.weight, greaterThan(40));
    });

    test("the top of the lifter's own range is the one that counts", () {
      final s = _plan(_until(7), 7, own: (lo: 4, hi: 5)).suggestion!;
      expect(s.repsMin, lessThanOrEqualTo(6));
      expect(s.weight, greaterThan(97));
    });

    test('pounds get weights that pounds can load', () {
      for (var day = 0; day < 28; day += 7) {
        final s = _plan(_until(day), day, unit: 'lbs').suggestion!;
        expect(s.weight % 2.5, 0, reason: '${s.weight}');
      }
    });
  });

  group('doing it', () {
    test('two sessions short in a row make the rest a step lighter', () {
      final done = _follow(best: 112, after: 0);
      final at = done.indexWhere(
        (x) => x.asked.reasons.any((r) => r.code == CoachReasonCode.blockShort),
      );
      expect(at, greaterThan(1));
      expect(done[at - 1].reps, lessThan(done[at - 1].asked.repsMin));
      expect(done[at - 2].reps, lessThan(done[at - 2].asked.repsMin));
      // It stays said, and lighter, to the end of the weeks.
      for (final x in done.skip(at).where((x) => x.day < 28)) {
        expect(
          x.asked.reasons.map((r) => r.code),
          contains(CoachReasonCode.blockShort),
        );
      }
    });

    test('coming earlier in the workout adds no weight of its own', () {
      const calibration = ContextCalibration(
        changePerSet: -0.03,
        certainty: 5,
        varied: 20,
        workouts: 30,
        shifts: true,
      );
      WorkoutContext after(double sets) => WorkoutContext(
        position: sets == 0 ? 1 : 3,
        sameMuscleSets: sets.round(),
        weightedSets: sets,
      );
      CoachSuggestion shift({required bool none}) {
        final history = _until(7);
        return _engine
            .withContext(
              _plan(history, 7, none: none),
              ContextAdjustment(
                exerciseId: 1,
                today: after(0),
                past: {for (final x in history) x.workoutSessionId!: after(6)},
                calibration: calibration,
              ),
              history: history,
            )
            .suggestion!;
      }

      expect(
        shift(none: true).reasons.map((r) => r.code),
        contains(CoachReasonCode.contextHeavier),
      );
      expect(_text(shift(none: false)), '95.0 x 8');
    });

    test('doing all of it is never called short', () {
      for (final x in _follow(best: 130)) {
        expect(
          x.asked.reasons.map((r) => r.code),
          isNot(contains(CoachReasonCode.blockShort)),
        );
      }
    });

    test('a break in the middle is a break', () {
      final history = [
        ..._before(),
        _ex(0, [(87.5, 10), (87.5, 9)]),
      ];
      final s = _plan(history, 21).suggestion!;
      expect(s.reasons.map((r) => r.code), [
        CoachReasonCode.blockWeek,
        CoachReasonCode.welcomeBack,
      ]);
      expect(s.weight, lessThan(102.5));
    });

    test('no stall and no deload are called in it', () {
      // No progress for weeks: stalled, without the block.
      final flat = [
        for (var i = 0; i < 14; i++) _ex(-49 + 3 * i, [(95, 7), (95, 5)]),
      ];
      expect(_plan(flat, 0, none: true).status, CoachStatus.stalled);
      final report = _plan(flat, 0);
      expect(report.status, CoachStatus.holding);
      expect(report.deload, isNull);
      expect(report.range.blockWeek, isTrue);
    });
  });

  group('the light and the heavy weeks are on purpose', () {
    final weeks = [
      _ex(0, [(85, 10), (85, 10)]),
      _ex(3, [(85, 10), (85, 10)]),
    ];

    test('a light first week is no light session', () {
      final history = [..._before(), ...weeks];
      expect(_engine.lightSessionDates(history), isNotEmpty);
      expect(_engine.lightSessionDates(history, blocks: [_block()]), isEmpty);
    });

    test('nor is going back to the usual weights after a heavy one', () {
      final history = [
        ..._before(),
        for (final day in [14, 17, 21, 24]) _ex(day, [(107.5, 4), (107.5, 4)]),
        _ex(35, [(95, 8), (95, 8)]),
      ];
      expect(_engine.lightSessionDates(history), isNotEmpty);
      expect(_engine.lightSessionDates(history, blocks: [_block()]), isEmpty);
    });

    test('a really light session in it is one', () {
      final history = [
        ..._before(),
        _ex(7, [(70, 8), (70, 8)]),
      ];
      expect(_engine.lightSessionDates(history, blocks: [_block()]), [_d(7)]);
    });

    test('their weights teach nothing about the step', () {
      final done = _follow(best: 130);
      // 87.5, 95, 100: gaps of 5 and more, on a machine that goes up by 2.5.
      expect(_text(done[6].asked), '102.5 x 6');
      final history = [
        ..._before(),
        for (final x in done.take(7))
          _ex(x.day, [(x.asked.weight, x.reps), (x.asked.weight, x.reps)]),
      ];
      final report = _plan(history, 24);
      expect((report.step, report.suggestion!.weight), (2.5, 102.5));
      // Nor to what shifts the plan afterwards: one step is 2.5 there too.
      final low = _engine.withReadiness(
        report,
        ReadinessAdjustment(
          checkIn: ReadinessCheckIn(
            date: _d(24),
            sleep: 1,
            soreness: 1,
            energy: 1,
          ),
          calibration: const ReadinessCalibration(belief: 1, lowDays: 0),
        ),
        history: history,
      );
      expect(low.suggestion!.weight, 100);
    });

    test('their reps teach nothing about the usual ones', () {
      final done = _follow(best: 125);
      final after = done.firstWhere((x) => x.day == 35).asked;
      expect((after.repsMin, after.repsMax), (6, 8));
    });
  });

  group('after it', () {
    test('the strength goes back to the usual reps', () {
      final done = _follow(best: 125);
      final after = done.firstWhere((x) => x.day == 35).asked;
      expect(after.action, CoachAction.resume);
      expect(after.reasons.single.code, CoachReasonCode.blockDone);
      expect(after.reasons.single.weight, 102.5);
      // 102.5 x 6 is worth 97.1 x 8; before the block it was 95 x 8.
      expect(after.weight, 97.5);
      // From the next one on, as always.
      final next = done.firstWhere((x) => x.day == 38).asked;
      expect(
        next.reasons.map((r) => r.code),
        isNot(contains(CoachReasonCode.blockDone)),
      );
    });

    test('also when it was ended early', () {
      final history = [
        ..._before(),
        _ex(14, [(100, 6), (100, 6)]),
      ];
      final ended = LinearBlock(_start, 5, _d(16, 0));
      final s = _plan(history, 17, block: ended).suggestion!;
      expect(s.reasons.single.code, CoachReasonCode.blockDone);
      expect((s.repsMin, s.repsMax), (6, 8));
      expect(s.weight, lessThan(100));
      expect(s.weight, greaterThanOrEqualTo(95));
    });
  });

  test('added load and assistance go by what is really lifted', () {
    List<CoachExposure> lift(double kg, int day) => [
      for (var d = -35; d < day; d += 3) _ex(d, [(kg, 8), (kg, 7)]),
    ];
    CoachSuggestion ask(LoadType type, double kg, int day) {
      final history = lift(kg, day);
      final load = BodyLoad.of(
        type,
        history: history,
        bodyWeightKg: 80,
        unit: 'kg',
        config: _engine.config,
      )!;
      return load
          .reportToLogged(
            _engine.analyze(
              load.historyToEngine(history),
              now: _d(day),
              unit: 'kg',
              equipment: load.equipment,
              blocks: [_block()],
            ),
          )
          .suggestion!;
    }

    expect(ask(LoadType.bodyweight, 10, 0).weight, lessThan(10));
    expect(ask(LoadType.bodyweight, 10, 21).weight, greaterThan(10));
    // More help in the light week, less in the heavy one.
    expect(ask(LoadType.assisted, 30, 0).weight, greaterThan(30));
    expect(ask(LoadType.assisted, 30, 21).weight, lessThan(30));
  });

  test('the linear weeks of a block end where its deload week starts', () {
    for (final weeks in TrainingBlock.lengths) {
      final block = _block(weeks);
      expect(LinearBlock.plan[weeks], hasLength(weeks - 1));
      expect(block.weekAt(_d(-1)), isNull);
      expect(block.weekAt(_d(0, 0)), 1);
      expect(block.weekAt(_d(7 * (weeks - 1) - 1, 23)), weeks - 1);
      expect(block.weekAt(_d(7 * (weeks - 1), 0)), isNull);
    }
  });
}
