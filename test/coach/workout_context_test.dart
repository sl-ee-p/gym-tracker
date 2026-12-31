// The workout context (docs/COACH.md § 19): where a lift came in its workout,
// what earlier same-muscle sets have cost the lifter, and the one-step shift
// of the session plan. At about the same place as before, the report is
// untouched.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/workout_context.dart';

const _bench = 1, _incline = 2, _pushdown = 3, _squat = 4, _plank = 5;
const _muscles = {
  _bench: ['Chest', 'Triceps', 'Shoulders'],
  _incline: ['Chest', 'Triceps', 'Shoulders'],
  _pushdown: ['Triceps'],
  _squat: ['Quadriceps', 'Glutes'],
  _plank: <String>[],
};

final _day0 = DateTime(2026, 7, 1);
DateTime _d(int day) => _day0.add(Duration(days: day));

CoachExposure _ex(int day, List<(double, int)> sets) => CoachExposure(
  date: _d(day),
  sets: [for (final (w, r) in sets) CoachSet(weightKg: w, reps: r)],
  workoutSessionId: day,
);

/// Weekly, 85 → 87.5 → 90 kg with the top set at 8: progressing.
final _climb = [
  _ex(0, [(85, 8), (85, 7)]),
  _ex(7, [(87.5, 8), (87.5, 7)]),
  _ex(14, [(90, 8), (90, 7)]),
];

const _engine = ProgressionEngine();
final _now = _d(21).add(const Duration(hours: 18));

CoachReport _report([
  List<CoachExposure>? history,
  CoachEquipment equipment = const CoachEquipment.stack(),
]) => _engine.analyze(
  history ?? _climb,
  now: _now,
  unit: 'kg',
  equipment: equipment,
);

WorkoutContext _after(double sets) => WorkoutContext(
  position: sets == 0 ? 1 : 3,
  sameMuscleSets: sets.round(),
  weightedSets: sets,
);

/// 1% of e1RM a set: a 2.5 kg step at 90 kg is worth 2.8 of them.
const _costs = ContextCalibration(
  changePerSet: -0.01,
  certainty: 5,
  varied: 30,
  shifts: true,
);

ContextAdjustment _adjust(
  double today,
  double then, {
  ContextCalibration calibration = _costs,
  List<CoachExposure>? history,
}) => ContextAdjustment(
  exerciseId: _bench,
  today: _after(today),
  past: {for (final e in history ?? _climb) e.workoutSessionId!: _after(then)},
  calibration: calibration,
);

CoachSuggestion _shift(
  double today,
  double then, {
  ContextCalibration calibration = _costs,
  List<CoachExposure>? history,
  CoachReport? report,
  CoachEquipment equipment = const CoachEquipment.stack(),
}) => _engine
    .withContext(
      report ?? _report(history, equipment),
      _adjust(today, then, calibration: calibration, history: history),
      history: history ?? _climb,
      equipment: equipment,
    )
    .suggestion!;

ContextSession _session(int day, double sets, double kg, {int lift = _bench}) =>
    ContextSession(
      exerciseId: lift,
      date: _d(day),
      sets: [CoachSet(weightKg: kg, reps: 8)],
      context: _after(sets),
    );

void main() {
  group('the place in the workout', () {
    test('first: nothing before it', () {
      final c = WorkoutContext.of(_bench, [_bench, _bench, _incline], _muscles);
      expect((c.position, c.sameMuscleSets, c.weightedSets), (1, 0, 0));
    });

    test('earlier sets count by the share of the lift they trained', () {
      final logged = [_squat, _squat, _pushdown, _pushdown, _pushdown, _bench];
      final bench = WorkoutContext.of(_bench, logged, _muscles);
      expect(bench.position, 3);
      expect(bench.sameMuscleSets, 3, reason: 'squats share nothing');
      expect(bench.weightedSets, closeTo(1, 1e-9), reason: 'a third each');
      final pushdown = WorkoutContext.of(_pushdown, [
        _bench,
        _bench,
        _pushdown,
      ], _muscles);
      expect(pushdown.weightedSets, 2, reason: 'all of its only muscle');
    });

    test('in a superset, only the sets before it started', () {
      final logged = [_incline, _bench, _incline, _bench, _incline, _bench];
      final all = WorkoutContext.ofWorkout(logged, _muscles);
      expect(all[_incline]!.sameMuscleSets, 0);
      expect(all[_bench]!.sameMuscleSets, 1);
    });

    test('a lift not started yet comes after everything so far', () {
      final c = WorkoutContext.of(_bench, [_incline, _incline], _muscles);
      expect((c.position, c.sameMuscleSets), (2, 2));
    });

    test('no muscle groups, or none known: its position only', () {
      for (final id in [_plank, 99]) {
        final c = WorkoutContext.of(id, [_bench, _squat], _muscles);
        expect((c.position, c.sameMuscleSets, c.weightedSets), (3, 0, 0));
      }
    });
  });

  group('calibration', () {
    const model = ContextModel();

    /// [n] weekly sessions, every other one after 4 sets that each cost
    /// [cost], on a lift that gains 0.5% a week.
    List<ContextSession> alternating(int n, double cost, {int lift = _bench}) =>
        [
          for (var i = 0; i < n; i++)
            _session(
              7 * i,
              i.isOdd ? 4 : 0,
              100 * pow(1.005, i) * (i.isOdd ? 1 - 4 * cost : 1),
              lift: lift,
            ),
        ];

    test('finds what a set costs, whatever the lifter gains', () {
      final c = model.calibrate(model.effects(alternating(20, 0.01)));
      expect(c.changePerSet, closeTo(-0.01, 0.001));
      expect(c.shifts, isTrue);
      expect(c.varied, greaterThan(12));
    });

    test('always the same order: nothing to learn, no shift', () {
      final c = model.calibrate(
        model.effects([
          for (var i = 0; i < 30; i++) _session(7 * i, 4, 100.0 + i % 3),
        ]),
      );
      expect((c.varied, c.shifts), (0, false));
    });

    test('too few sessions in another order: no shift yet', () {
      final c = model.calibrate(model.effects(alternating(8, 0.01)));
      expect(c.shifts, isFalse);
    });

    test('no cost, or noise larger than it: no shift', () {
      expect(
        model.calibrate(model.effects(alternating(30, 0))).shifts,
        isFalse,
      );
      final rnd = Random(3);
      final noisy = [
        for (var i = 0; i < 30; i++)
          _session(
            7 * i,
            i.isOdd ? 4 : 0,
            100 * (0.92 + rnd.nextDouble() * 0.16),
          ),
      ];
      expect(model.calibrate(model.effects(noisy)).shifts, isFalse);
    });

    test('earlier work that made the lifter stronger never shifts', () {
      final c = model.calibrate(model.effects(alternating(30, -0.01)));
      expect(c.shifts, isFalse);
      expect(c.changeFor(_bench), 0);
    });

    test('a lift leans on the others until it has its own say', () {
      final c = model.calibrate(
        model.effects([
          ...alternating(24, 0.02),
          ...alternating(24, 0, lift: _squat),
        ]),
      );
      expect(c.changeFor(_bench), lessThan(c.changePerSet));
      expect(c.changeFor(_squat), greaterThan(c.changePerSet));
      expect(c.changeFor(_pushdown), c.changePerSet, reason: 'never seen');
    });

    test('nothing at all', () {
      final empty = model.calibrate(const []);
      expect(empty.shifts, isFalse);
      expect(empty.workouts, 0);
      expect(empty.learnedChangePerSet, isNull);
      expect(model.effects([_session(0, 0, 100)]), isEmpty);
    });

    test('output-only stats: workout count and threshold boundary', () {
      // 11 varied sessions (below minVaried = 12): no learned figure yet.
      final below = model.calibrate(model.effects(alternating(12, 0.01)));
      expect(below.varied, 11);
      expect(below.workouts, 11);
      expect(below.shifts, isFalse);
      expect(below.learnedChangePerSet, isNull);

      // 12 varied sessions (exact minVaried): learned figure appears.
      final at = model.calibrate(model.effects(alternating(13, 0.01)));
      expect(at.varied, 12);
      expect(at.workouts, 12);
      expect(at.shifts, isTrue);
      expect(at.learnedChangePerSet, closeTo(-0.01, 0.001));

      // Two lifts on the same workout dates count one workout per date.
      final sharedDates = model.calibrate(
        model.effects([
          ...alternating(8, 0.01, lift: _bench),
          ...alternating(8, 0.01, lift: _incline),
        ]),
      );
      expect(sharedDates.varied, 14);
      expect(sharedDates.workouts, 7);
      expect(sharedDates.shifts, isTrue);
      expect(sharedDates.learnedChangePerSet, closeTo(-0.01, 0.001));

      // Positive slope (stronger later) never exposes a learned cost.
      final positive = model.calibrate(model.effects(alternating(20, -0.01)));
      expect(positive.shifts, isFalse);
      expect(positive.learnedChangePerSet, isNull);

      // Noisy data below minCertainty exposes no learned cost.
      final rnd = Random(3);
      final noisy = model.calibrate(
        model.effects([
          for (var i = 0; i < 30; i++)
            _session(
              7 * i,
              i.isOdd ? 4 : 0,
              100 * (0.92 + rnd.nextDouble() * 0.16),
            ),
        ]),
      );
      expect(noisy.varied, greaterThanOrEqualTo(12));
      expect(noisy.shifts, isFalse);
      expect(noisy.learnedChangePerSet, isNull);
    });

    test('both-sides reps count per side', () {
      ContextSession s(int day, int reps) => ContextSession(
        exerciseId: _bench,
        date: _d(day),
        sets: [CoachSet(weightKg: 30, reps: reps)],
        context: _after(0),
        repsBothSides: true,
      );
      final e = model.effects([s(0, 16), s(7, 20)]).single;
      expect(e.change, closeTo((1 + 10 / 30) / (1 + 8 / 30) - 1, 1e-9));
    });

    test('a light session or a deload week is no comparison', () {
      final history = [
        for (var i = 0; i < 6; i++)
          _ex(7 * i, [(i == 4 ? 70 : 90, 8), (i == 4 ? 70 : 90, 8)]),
      ];
      final kept = _engine.contextSessions(
        exerciseId: _bench,
        history: history,
        contexts: {for (final e in history) e.workoutSessionId!: _after(0)},
        deloadWeeks: [DeloadWindow(_d(35), _d(42))],
      );
      expect([for (final s in kept) s.date], [_d(0), _d(7), _d(14), _d(21)]);
    });
  });

  group('withContext', () {
    test('about the same place: the report itself', () {
      final r = _report();
      for (final (today, then) in [(0.0, 0.0), (6.0, 6.0), (4.0, 3.0)]) {
        final out = _engine.withContext(
          r,
          _adjust(today, then),
          history: _climb,
        );
        expect(identical(out, r), isTrue, reason: '$today after $then');
      }
    });

    test(
      'later than last time: one step lighter, same reps, with the sets',
      () {
        final plan = _report().suggestion!;
        final s = _shift(6, 0);
        expect(s.weight, plan.weight - 2.5);
        expect(s.weightKg, plan.weightKg - 2.5);
        expect((s.repsMin, s.repsMax), (plan.repsMin, plan.repsMax));
        expect(s.action, plan.action);
        final why = s.reasons.last;
        expect(why.code, CoachReasonCode.contextLighter);
        expect((why.sets, why.lastSets, why.weight), (6, 0, plan.weight));
      },
    );

    test('earlier than last time: one step heavier', () {
      final s = _shift(0, 6);
      expect(s.weight, _report().suggestion!.weight + 2.5);
      expect(s.reasons.last.code, CoachReasonCode.contextHeavier);
    });

    test('lighter from half a step, heavier only from a whole one', () {
      // 2 sets are worth 1.9 kg at the plan's 92.5.
      expect(_shift(2, 0).reasons.last.code, CoachReasonCode.contextLighter);
      expect(_shift(0, 2).reasons.last.code, CoachReasonCode.contextIgnored);
      expect(_shift(0, 2).weight, _report().suggestion!.weight);
    });

    test('a history that says too little: the plan stays, with the reason', () {
      final s = _shift(6, 0, calibration: const ContextCalibration());
      expect(s.weight, _report().suggestion!.weight);
      expect(s.reasons.last.code, CoachReasonCode.contextIgnored);
      expect((s.reasons.last.sets, s.reasons.last.lastSets), (6, 0));
    });

    test('switched off, or the past place unknown: untouched', () {
      final r = _report();
      const off = ProgressionEngine(
        CoachConfig(context: ContextConfig(enabled: false)),
      );
      expect(
        identical(off.withContext(r, _adjust(6, 0), history: _climb), r),
        isTrue,
      );
      final unknown = ContextAdjustment(
        exerciseId: _bench,
        today: _after(6),
        past: const {},
        calibration: _costs,
      );
      expect(
        identical(_engine.withContext(r, unknown, history: _climb), r),
        isTrue,
      );
    });

    test('compared with the session the plan builds on, not a light one', () {
      final history = [
        ..._climb,
        _ex(18, [(70, 8), (70, 8)]),
      ];
      final r = _report(history);
      expect(r.basisWorkoutId, 14);
      final out = _engine.withContext(
        r,
        ContextAdjustment(
          exerciseId: _bench,
          today: _after(6),
          past: {14: _after(6), 18: _after(0)},
          calibration: _costs,
        ),
        history: history,
      );
      expect(identical(out, r), isTrue);
    });

    test('a deload and a baseline are left alone', () {
      final stalled = [
        for (var i = 0; i < 10; i++) _ex(7 * i, [(90, 8), (90, 6)]),
      ];
      final deload = _engine.analyze(
        stalled,
        now: _d(66).add(const Duration(hours: 18)),
        unit: 'kg',
        deloadWeeks: [DeloadWindow(_d(66), _d(73))],
      );
      expect(deload.suggestion!.action, CoachAction.deload);
      final baseline = _report(_climb.take(2).toList());
      expect(baseline.status, CoachStatus.baseline);
      for (final (r, history) in [
        (deload, stalled),
        (baseline, _climb.take(2).toList()),
      ]) {
        for (final (today, then) in [(6.0, 0.0), (0.0, 6.0)]) {
          final out = _engine.withContext(
            r,
            _adjust(today, then, history: history),
            history: history,
          );
          expect(identical(out, r), isTrue, reason: r.status.name);
        }
      }
    });

    test('never heavier right after a missed target or a break', () {
      final missed = [
        ..._climb,
        _ex(18, [(92.5, 3), (92.5, 3)]),
      ];
      expect(
        _report(missed).suggestion!.reasons.last.code,
        CoachReasonCode.belowRange,
      );
      expect(
        _shift(0, 6, history: missed).weight,
        _report(missed).suggestion!.weight,
      );
      final back = _engine.analyze(
        _climb,
        now: _d(60).add(const Duration(hours: 18)),
        unit: 'kg',
      );
      expect(back.suggestion!.reasons.last.code, CoachReasonCode.welcomeBack);
      expect(_shift(0, 6, report: back).weight, back.suggestion!.weight);
      expect(
        _shift(6, 0, report: back).weight,
        lessThan(back.suggestion!.weight),
      );
    });

    test('with a low day: two steps lighter at most, never heavier', () {
      final plan = _report();
      final low = _engine.withReadiness(
        plan,
        ReadinessAdjustment(
          checkIn: ReadinessCheckIn(
            date: _now,
            sleep: 1,
            soreness: 1,
            energy: 1,
          ),
          calibration: const ReadinessCalibration(belief: 1, lowDays: 0),
        ),
        history: _climb,
      );
      final w = plan.suggestion!.weight;
      expect(low.suggestion!.weight, w - 2.5);
      expect(_shift(12, 0, report: low).weight, w - 5);
      expect(_shift(0, 12, report: low).weight, w - 2.5);
    });

    test('an assisted lift: later means more help, down to none', () {
      final logged = [
        for (var i = 0; i < 4; i++) _ex(5 * i, [(20, 8), (20, 8)]),
      ];
      final load = BodyLoad.of(
        LoadType.assisted,
        history: logged,
        bodyWeightKg: 80,
        unit: 'kg',
        config: const CoachConfig(),
      )!;
      final history = load.historyToEngine(logged);
      final r = _report(history, load.equipment);
      CoachSuggestion logs(double today, double then) => load
          .reportToLogged(
            _engine.withContext(
              r,
              _adjust(today, then, history: history),
              history: history,
              equipment: load.equipment,
            ),
          )
          .suggestion!;
      final plan = load.reportToLogged(r).suggestion!;
      expect(logs(6, 0).weight, greaterThan(plan.weight));
      expect(logs(6, 0).reasons.last.sets, 6);
      expect(logs(0, 6).weight, lessThan(plan.weight));

      // Nothing to take away once there is no assistance.
      final unassisted = _engine.withContext(
        r.withSuggestion(
          const CoachSuggestion(
            action: CoachAction.addReps,
            weight: 80,
            weightKg: 80,
            repsMin: 8,
            repsMax: 10,
          ),
        ),
        _adjust(0, 6, history: history),
        history: history,
        equipment: load.equipment,
      );
      expect(unassisted.suggestion!.weight, 80);
    });

    test(
      'a bodyweight lift without a belt gets no weight for coming first',
      () {
        final logged = [
          for (var i = 0; i < 4; i++) _ex(5 * i, [(0, 8), (0, 8)]),
        ];
        final load = BodyLoad.of(
          LoadType.bodyweight,
          history: logged,
          bodyWeightKg: 80,
          unit: 'kg',
          config: const CoachConfig(),
        )!;
        final history = load.historyToEngine(logged);
        for (final (today, then) in [(0.0, 6.0), (6.0, 0.0)]) {
          final s = load
              .reportToLogged(
                _engine.withContext(
                  _report(history, load.equipment),
                  _adjust(today, then, history: history),
                  history: history,
                  equipment: load.equipment,
                ),
              )
              .suggestion!;
          expect(s.weight, 0, reason: '$today after $then');
        }
      },
    );

    test('the next set is re-planned from the lighter target', () {
      final r = _engine.withContext(_report(), _adjust(6, 0), history: _climb);
      final next = _engine.nextSet(
        r,
        today: [
          CoachSet(
            weightKg: r.suggestion!.weightKg,
            reps: r.suggestion!.repsMin,
          ),
        ],
        history: _climb,
      )!;
      expect(next.weight, r.suggestion!.weight);
    });

    test('200 random histories: equal place changes nothing, more earlier '
        'work is never heavier, two steps at most', () {
      final rnd = Random(20261223);
      for (var n = 0; n < 200; n++) {
        final step = [1.0, 2.0, 2.5, 5.0][rnd.nextInt(4)];
        var kg = 20.0 + step * rnd.nextInt(20);
        var day = 0;
        final history = <CoachExposure>[];
        for (var i = 0; i < 3 + rnd.nextInt(12); i++) {
          day += 3 + rnd.nextInt(6);
          final reps = 4 + rnd.nextInt(8);
          history.add(_ex(day, [(kg, reps), (kg, max(1, reps - 1))]));
          kg = max(step, kg + step * (rnd.nextInt(3) - 1));
        }
        final now = _d(day + 1 + rnd.nextInt(20));
        final plan = _engine.analyze(history, now: now, unit: 'kg');
        final calibration = ContextCalibration(
          changePerSet: -rnd.nextDouble() * 0.03,
          shifts: true,
        );
        final then = rnd.nextInt(8).toDouble();
        double? last;
        for (var today = 0.0; today <= 12; today++) {
          final out = _engine.withContext(
            plan,
            _adjust(today, then, calibration: calibration, history: history),
            history: history,
          );
          final w = out.suggestion!.weight;
          if (today == then) expect(identical(out, plan), isTrue);
          if (last != null) expect(w, lessThanOrEqualTo(last), reason: '#$n');
          expect(
            (w - plan.suggestion!.weight).abs(),
            lessThanOrEqualTo(2 * plan.step + 0.01),
            reason: '#$n',
          );
          last = w;
        }
      }
    });
  });
}
