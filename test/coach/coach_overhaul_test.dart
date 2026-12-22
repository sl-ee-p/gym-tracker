// Targeted tests for every mathematical bug fix and new capability added in
// the Virtual Coach overhaul (engineVersion 2). See docs/COACH_DEEP_ANALYSIS.md.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/load_grid.dart';
import 'package:gym_app/coach/plateau_advisor.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/rest.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/training_block.dart';
import 'package:gym_app/coach/weekly_review.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/services/coach_service.dart';

final _day0 = DateTime(2026, 7, 1);
DateTime _d(int day) => _day0.add(Duration(days: day));

CoachExposure _ex(int day, List<(double, int, double?)> sets) => CoachExposure(
  date: _d(day),
  sets: [
    for (final (w, r, rpe) in sets) CoachSet(weightKg: w, reps: r, rpe: rpe),
  ],
);

class _CountingService extends CoachService {
  int analyseCalls = 0;
  int deloadDetectCalls = 0;

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async {
    deloadDetectCalls++;
    return const [];
  }

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async {
    analyseCalls++;
    return CoachAnalysis(
      report: CoachReport(
        status: CoachStatus.holding,
        range: const RepRange(6, 8, learned: true),
        step: 2.5,
        unit: unit,
        exposures: 4,
        suggestion: const CoachSuggestion(
          action: CoachAction.repeat,
          weight: 80,
          weightKg: 80,
          repsMin: 6,
          repsMax: 8,
        ),
      ),
      history: [
        _ex(0, [(80, 8, null), (80, 7, null)]),
      ],
    );
  }
}

void main() {
  const engine = ProgressionEngine();

  group('BUG-01: Readiness calibration breaks self-fulfilling prophecy', () {
    test('compliant lifter rating low-day shifts "too easy" disables shifts', () {
      const model = ReadinessModel();
      // Lifter obeyed a -4.2% readiness cut on 4 low days and rated every one
      // "too easy": belief must go negative so shifts turn off.
      final cal = model.calibrate([
        for (var i = 0; i < 4; i++)
          ReadinessOutcome(
            checkIn: ReadinessCheckIn(
              date: _d(i * 7),
              sleep: 1,
              soreness: 2,
              energy: 2,
            ),
            performance: -0.042,
            ratings: const [CoachRating.tooEasy],
          ),
      ]);
      expect(cal.lowDays, 4);
      expect(cal.belief, lessThan(0));
      expect(cal.shifts, isFalse);
    });

    test('RPE-adjusted performance sees lighter easy set as strong', () {
      const model = ReadinessModel();
      final perf = model.performance(2, [
        ReadinessSession(
          workoutId: 1,
          exerciseId: 1,
          date: _d(0),
          sets: const [CoachSet(weightKg: 60, reps: 8, rpe: 9.5)],
        ),
        ReadinessSession(
          workoutId: 2,
          exerciseId: 1,
          date: _d(7),
          sets: const [CoachSet(weightKg: 57.5, reps: 8, rpe: 7.0)],
        ),
      ]);
      expect(perf, greaterThan(0));
    });
  });

  group('BUG-03: repsBothSides per-side e1RM and even rep progression', () {
    test('high-rep unilateral lift (11/side = 22 total) still has e1RM and trend', () {
      final history = [
        _ex(0, [(20, 22, null), (20, 20, null)]),
        _ex(7, [(22, 22, null), (22, 20, null)]),
        _ex(14, [(24, 22, null), (24, 20, null)]),
      ];
      final r = engine.analyze(
        history,
        now: _d(17),
        unit: 'kg',
        repsBothSides: true,
      );
      expect(r.showsOneRepMax, isTrue);
      expect(r.trend, hasLength(3));
      // 24 kg × 11 per side = 24 * (1 + 11/30)
      expect(r.trend.last.valueKg, closeTo(24 * (1 + 11 / 30), 1e-6));
      expect(r.changePercent, greaterThan(0));
    });

    test('climbing reps on a both-sides lift steps by 2 (even total)', () {
      final history = [
        _ex(0, [(20, 16, null), (20, 14, null)]),
        _ex(7, [(20, 16, null), (20, 16, null)]),
        _ex(14, [(22, 14, null), (22, 14, null)]),
      ];
      final r = engine.analyze(
        history,
        now: _d(17),
        unit: 'kg',
        repsBothSides: true,
      );
      expect(r.suggestion!.action, CoachAction.addReps);
      expect(r.suggestion!.repsMin, 16); // +2 (1 per side), not 15
    });
  });

  group('BUG-04 & BUG-05: BodyLoad floor, NextSet, readiness and welcomeBack', () {
    test('bodyweight lift at 0 added kg never produces phantom step-down in nextSet', () {
      final logged = [
        for (var i = 0; i < 4; i++) _ex(i * 7, [(0, 10, null), (0, 9, null)]),
      ];
      final load = BodyLoad.of(
        LoadType.bodyweight,
        history: logged,
        bodyWeightKg: 80,
        unit: 'kg',
        config: const CoachConfig(),
      )!;
      final engineHistory = load.historyToEngine(logged);
      final engineReport = engine.analyze(
        engineHistory,
        now: _d(24),
        unit: 'kg',
        minWeight: load.minEngineWeightUnit,
      );
      // Set 1 struggled: 4 reps at BW (below lo=8).
      final advice = engine.nextSet(
        engineReport,
        today: load.setsToEngine(const [CoachSet(weightKg: 0, reps: 4)]),
        history: engineHistory,
        minWeight: load.minEngineWeightUnit,
      )!;
      final out = load.adviceToLogged(advice);
      // Must hold BW (never claim stepDown while staying at BW) and lower reps.
      expect(out.action, NextSetAction.hold);
      expect(out.weight, 0);
      expect(out.repsMin, lessThan(4));
    });

    test('bodyweight lift at 0 added kg does not emit phantom readinessLighter', () {
      // 2nd set is short so engine plans repeat at BW (80 kg), not addWeight.
      final logged = [
        for (var i = 0; i < 4; i++) _ex(i * 7, [(0, 9, null), (0, 6, null)]),
      ];
      final load = BodyLoad.of(
        LoadType.bodyweight,
        history: logged,
        bodyWeightKg: 80,
        unit: 'kg',
        config: const CoachConfig(),
      )!;
      final engineHistory = load.historyToEngine(logged);
      final engineReport = engine.analyze(
        engineHistory,
        now: _d(24),
        unit: 'kg',
        minWeight: load.minEngineWeightUnit,
      );
      final shifted = engine.withReadiness(
        engineReport,
        ReadinessAdjustment(
          checkIn: ReadinessCheckIn(
            date: _d(24),
            sleep: 1,
            soreness: 2,
            energy: 2,
          ),
          calibration: const ReadinessCalibration(belief: 1, lowDays: 0),
        ),
        history: engineHistory,
        minWeight: load.minEngineWeightUnit,
      );
      expect(
        shifted.suggestion!.reasons.map((r) => r.code),
        isNot(contains(CoachReasonCode.readinessLighter)),
      );
    });

    test('bodyweight rep-ladder replaces hitTopOfRange and skips welcomeBack PR', () {
      final logged = [
        for (var i = 0; i < 4; i++) _ex(i * 7, [(0, 10, null), (0, 10, null)]),
      ];
      final load = BodyLoad.of(
        LoadType.bodyweight,
        history: logged,
        bodyWeightKg: 80,
        unit: 'kg',
        config: const CoachConfig(),
      )!;
      final normal = load.reportToLogged(
        engine.analyze(
          load.historyToEngine(logged),
          now: _d(24),
          unit: 'kg',
          minWeight: load.minEngineWeightUnit,
        ),
      );
      expect(
        normal.suggestion!.reasons.map((r) => r.code),
        isNot(contains(CoachReasonCode.hitTopOfRange)),
      );
      expect(
        normal.suggestion!.reasons.map((r) => r.code),
        contains(CoachReasonCode.bodyweightMoreReps),
      );

      // After a 25-day layoff, welcomeBack must NOT become a rep PR (11 reps).
      final afterBreak = load.reportToLogged(
        engine.analyze(
          load.historyToEngine(logged),
          now: _d(46),
          unit: 'kg',
          minWeight: load.minEngineWeightUnit,
        ),
      );
      expect(afterBreak.suggestion!.repsMin, lessThanOrEqualTo(10));
      expect(
        afterBreak.suggestion!.reasons.map((r) => r.code),
        contains(CoachReasonCode.welcomeBack),
      );
    });
  });

  group('BUG-06, BUG-09, BUG-13, BUG-18: Layoffs, stalls and trend', () {
    test('obeying a welcomeBack -10% cut is not rejected as lightSessionIgnored', () {
      final history = [
        for (var i = 0; i < 5; i++) _ex(i * 7, [(100, 8, null), (100, 7, null)]),
        // 35-day layoff, lifter follows -10% welcome back: 90 kg × 7.
        _ex(63, [(90, 7, null), (90, 6, null)]),
      ];
      final r = engine.analyze(history, now: _d(66), unit: 'kg');
      expect(
        r.suggestion!.reasons.map((x) => x.code),
        isNot(contains(CoachReasonCode.lightSessionIgnored)),
      );
      expect(r.suggestion!.weight, 90);
    });

    test('stalled never triggers with stallCount == 0', () {
      // Every 10 days: Day 0 peak (120) ages past 84-day bestWindowDays while
      // Day 90 (115) beats Days 10..80 (110).
      final history = [
        _ex(0, [(100, 10, null), (100, 10, null)]),
        for (var i = 1; i <= 8; i++)
          _ex(i * 10, [(90, 8, null), (90, 8, null)]),
        _ex(90, [(95, 8, null), (95, 8, null)]),
      ];
      final r = engine.analyze(history, now: _d(93), unit: 'kg');
      expect(r.status, isNot(CoachStatus.stalled));
      expect(r.deload, isNull);
    });

    test('deload session does not drag down the 4-week trend', () {
      final history = [
        for (var i = 0; i < 6; i++)
          _ex(i * 7, [(80.0 + i * 2.5, 8, null), (80.0 + i * 2.5, 7, null)]),
        // Planned deload week light session
        _ex(42, [(82.5, 6, null), (82.5, 6, null)]),
      ];
      final r = engine.analyze(
        history,
        now: _d(45),
        unit: 'kg',
        deloadWeeks: [DeloadWindow(_d(40), _d(47))],
      );
      expect(r.changePercent, greaterThan(0));
    });

    test('per-lift deloading is not double-cut by welcomeBack', () {
      final history = [
        for (var i = 0; i < 14; i++)
          _ex(i * 3, [(90, 8, null), (90, 6, null)]),
        _ex(42, [(80, 6, null), (80, 6, null)]),
      ];
      final r = engine.analyze(history, now: _d(70), unit: 'kg');
      expect(r.status, CoachStatus.deloading);
      expect(r.suggestion!.weight, 80); // Not cut again to 72.5
    });
  });

  group('BUG-07 & BUG-17: NextSetPlanner rating scoping and _lastGood clamps', () {
    test('set-1 "too hard" rating does not cascade onto lighter adapted set 2', () {
      final history = [
        for (var i = 0; i < 5; i++)
          _ex(i * 7, [(80, 8, null), (80, 8, null), (80, 7, null)]),
      ];
      final report = engine.analyze(history, now: _d(31), unit: 'kg');
      // Plan is 82.5 × 6-8. Set 1 missed at 82.5 × 5, rated tooHard -> steps
      // down to 77.5. Set 2 hits 77.5 × 8 comfortably (no RPE).
      final advice = engine.nextSet(
        report,
        today: const [
          CoachSet(weightKg: 82.5, reps: 5),
          CoachSet(weightKg: 77.5, reps: 8),
        ],
        history: history,
        rating: CoachRating.tooHard,
      )!;
      expect(
        advice.reasons.map((r) => r.code),
        isNot(contains(SetReasonCode.setFeltHard)),
      );
      expect(advice.rest, NextSetRest.normal);
    });

    test('failed set at much lighter weight clamps _lastGood reps to hi', () {
      final history = [
        for (var i = 0; i < 5; i++)
          _ex(i * 7, [(100, 10, null), (100, 9, null)]),
      ];
      final report = engine.analyze(history, now: _d(31), unit: 'kg');
      final advice = engine.nextSet(
        report,
        today: const [
          CoachSet(weightKg: 100, reps: 10),
          CoachSet(weightKg: 40, reps: 2),
        ],
        history: history,
      )!;
      expect(advice.repsMin, lessThanOrEqualTo(report.range.hi));
    });
  });

  group('BUG-10, BUG-11, BUG-26: WeeklyReviewer and DeloadWeekPlanner', () {
    test('1x/week Thursday muscle group does not trigger false Wednesday nudge', () {
      const muscles = {
        1: ['Chest'],
        2: ['Quads', 'Glutes'],
      };
      var id = 1;
      TrainedSession s(int m, int d, Map<int, int> sets) => TrainedSession(
        date: DateTime(2026, m, d, 18),
        name: null,
        workingSets: sets,
        workoutId: id++,
      );
      final sessions = [
        for (final mon in [
          DateTime(2026, 11, 9),
          DateTime(2026, 11, 16),
          DateTime(2026, 11, 23),
          DateTime(2026, 11, 30),
        ]) ...[
          s(mon.month, mon.day, {1: 12}), // Monday Chest
          s(mon.month, mon.day + 3, {2: 12}), // Thursday Legs
        ],
        s(12, 7, {1: 12}), // This Monday Chest done
      ];
      // Wednesday 9 Dec: before usual Thursday Leg Day -> no false nudge!
      final wed = const WeeklyReviewer().review(
        sessions: sessions,
        muscleGroups: muscles,
        now: DateTime(2026, 12, 9, 20),
      );
      expect(wed.suggestions, isEmpty);

      // Friday 11 Dec: Thursday Leg Day was actually skipped -> nudge fires!
      final fri = const WeeklyReviewer().review(
        sessions: sessions,
        muscleGroups: muscles,
        now: DateTime(2026, 12, 11, 20),
      );
      expect(fri.suggestions.single.kind, ReviewSuggestionKind.volumeBehind);
    });

    test('deload week is excluded from usual volume baseline', () {
      const muscles = {1: ['Chest']};
      var id = 1;
      TrainedSession s(int m, int d, int sets) => TrainedSession(
        date: DateTime(2026, m, d, 18),
        name: null,
        workingSets: {1: sets},
        workoutId: id++,
      );
      final sessions = [
        s(11, 9, 12),
        s(11, 16, 12),
        s(11, 23, 12),
        s(11, 30, 6), // Deload week: half sets
      ];
      final review = const WeeklyReviewer().review(
        sessions: sessions,
        muscleGroups: muscles,
        now: DateTime(2026, 12, 11, 18),
        deloadWeeks: [DeloadWindow(DateTime(2026, 11, 30), DateTime(2026, 12, 7))],
      );
      expect(review.groups.single.usual, 12);
    });

    test('mid-week Wed-Tue deload week is detected by rolling 7-day window', () {
      const planner = DeloadWeekPlanner();
      DateTime d(int day) => DateTime(2026, 6, day, 18);
      // 10 lifts trained; 4 are light across Wed Jun 3..Mon Jun 8 (2 in week 1,
      // 2 in week 2) -> neither Mon-Sun calendar week hits 3 lifts, but rolling
      // 7-day window [Jun 3, Jun 10) hits 4/10 = 40%!
      final detected = planner.detect(
        lightDates: {
          1: [d(3)],
          2: [d(5)],
          3: [d(8)],
          4: [d(9)],
        },
        sessionDates: {
          1: [d(3)],
          2: [d(5)],
          3: [d(8)],
          4: [d(9)],
          for (var id = 5; id <= 10; id++) id: [d(4)],
        },
      );
      expect(detected, [DeloadWindow(DateTime(2026, 6, 3), DateTime(2026, 6, 10))]);
    });
  });

  group('New capabilities: RPE-aware scoring, TrainingBlock phases, CoachProvider perf', () {
    test('RPE-adjusted e1RM recognizes progress when same weight×reps gets easier', () {
      final history = [
        _ex(0, [(100, 8, 10.0), (100, 8, 10.0)]),
        _ex(7, [(100, 8, 9.0), (100, 8, 9.5)]),
        _ex(14, [(100, 8, 8.0), (100, 8, 8.5)]),
        _ex(21, [(100, 8, 7.5), (100, 8, 8.0)]),
      ];
      final r = engine.analyze(history, now: _d(24), unit: 'kg');
      expect(r.rpeAdjusted, isTrue);
      expect(r.status, CoachStatus.progressing);
      // 3-session moving average rose ~4.8% purely from RPE dropping 10 -> 7.5.
      expect(r.changePercent, greaterThan(0.04));
    });

    test('TrainingBlock phases drive Strength peaking and Size volume push', () {
      final block = TrainingBlock.startingOn(DateTime(2026, 12, 1), 5);
      expect(block.phaseAt(DateTime(2026, 12, 2)), BlockPhase.accumulation);
      expect(block.phaseAt(DateTime(2026, 12, 10)), BlockPhase.intensification);
      expect(block.phaseAt(DateTime(2026, 12, 22)), BlockPhase.peaking);
      expect(block.phaseAt(DateTime(2026, 12, 29)), BlockPhase.deload);
      expect(block.repTopOffsetAt(DateTime(2026, 12, 22), CoachGoal.strength), -1);
      expect(block.setDeltaAt(DateTime(2026, 12, 22), CoachGoal.size), 1);
    });

    test('CoachProvider skips redundant DB reloads when historyVersion is unchanged', () async {
      final service = _CountingService();
      final provider = CoachProvider(service: service);
      addTearDown(provider.dispose);
      final ex = Exercise(id: 1, name: 'Bench Press', categoryId: 1);

      provider.update(
        unit: 'kg',
        defaultBarWeightKg: 20,
        historyVersion: 1,
      );
      provider.reportFor(ex);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(service.analyseCalls, 1);
      expect(service.deloadDetectCalls, 1);

      // Simulate 5 sets logged during an active workout (historyVersion still 1):
      for (var i = 0; i < 5; i++) {
        provider.update(
          unit: 'kg',
          defaultBarWeightKg: 20,
          historyVersion: 1,
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(service.analyseCalls, 1);
      expect(service.deloadDetectCalls, 1);

      // Workout finishes -> historyVersion increments -> reloads once.
      provider.update(
        unit: 'kg',
        defaultBarWeightKg: 20,
        historyVersion: 2,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(service.analyseCalls, 2);
      expect(service.deloadDetectCalls, 2);
    });

    test('LoadGrid expands snap steps to commercial 7.5 kg / 10 kg stacks', () {
      expect(LoadGrid.learnStep([20, 27.5, 35, 42.5], 'kg'), 7.5);
      expect(LoadGrid.learnStep([40, 50, 60, 70], 'kg'), 10);
      expect(LoadGrid.learnStep([30, 45, 60, 75], 'lbs'), 15);
    });
  });

  group('Round 2: Pre-fatigue, RPE-gated progression, cutting patience, exact 1RM', () {
    test('withPreFatigue drops 1 step at >= 6 same-muscle sets and never stacks', () {
      final history = [
        for (var i = 0; i < 4; i++) _ex(i * 7, [(80, 8, null), (80, 6, null)]),
      ];
      final base = engine.analyze(history, now: _d(24), unit: 'kg');
      expect(base.suggestion!.weight, 80);

      // Below threshold (5 sets): unchanged.
      final below = engine.withPreFatigue(
        base,
        sameMuscleSets: 5,
        history: history,
      );
      expect(below.suggestion!.weight, 80);

      // At threshold (6 sets): 1 grid step lighter with preFatigued reason.
      final fatigued = engine.withPreFatigue(
        base,
        sameMuscleSets: 6,
        history: history,
      );
      expect(fatigued.suggestion!.weight, 77.5);
      expect(
        fatigued.suggestion!.reasons.map((r) => r.code),
        contains(CoachReasonCode.preFatigued),
      );

      // Does not stack on readinessLighter.
      final alreadyLighter = engine.withReadiness(
        base,
        ReadinessAdjustment(
          checkIn: ReadinessCheckIn(
            date: _d(24),
            sleep: 1,
            soreness: 2,
            energy: 2,
          ),
          calibration: const ReadinessCalibration(belief: 1, lowDays: 0),
        ),
        history: history,
      );
      expect(alreadyLighter.suggestion!.weight, 77.5);
      final noDoubleCut = engine.withPreFatigue(
        alreadyLighter,
        sameMuscleSets: 9,
        history: history,
      );
      expect(noDoubleCut.suggestion!.weight, 77.5);
      expect(
        noDoubleCut.suggestion!.reasons.map((r) => r.code),
        isNot(contains(CoachReasonCode.preFatigued)),
      );

      // Respects minWeight floor (e.g. BW at 80 kg).
      final floored = engine.withPreFatigue(
        base,
        sameMuscleSets: 8,
        history: history,
        minWeight: 80,
      );
      expect(floored.suggestion!.weight, 80);
    });

    test('RPE <= 7 one rep shy of range top earns early addWeight (rpeEasyProgress)', () {
      final history = [
        _ex(0, [(80, 8, 9.0), (80, 8, 9.5)]),
        _ex(7, [(80, 8, 9.0), (80, 7, 9.5)]),
        _ex(14, [(82.5, 7, 6.5), (82.5, 7, 7.0)]),
      ];
      final r = engine.analyze(history, now: _d(17), unit: 'kg');
      expect(r.suggestion!.action, CoachAction.addWeight);
      expect(r.suggestion!.weight, 85);
      expect(
        r.suggestion!.reasons.map((x) => x.code),
        contains(CoachReasonCode.rpeEasyProgress),
      );
    });

    test('cutting (>= 0.5% BW/wk loss) extends stall patience by 50%', () {
      // Weight drops from 85 kg to 82 kg over 35 days (~ -0.7% / wk).
      final rate = BodyLoad.weeklyWeightChangeFraction(_d(35), [
        (date: _d(0), kg: 85.0),
        (date: _d(7), kg: 84.4),
        (date: _d(14), kg: 83.8),
        (date: _d(28), kg: 82.6),
        (date: _d(35), kg: 82.0),
      ]);
      expect(rate, isNotNull);
      expect(rate!, lessThan(-0.005));

      // Flat performance for 45 days (10 sessions every 5 days): with normal
      // stallExposures = 5 & stallDays = 21, two full 5-session blocks are
      // flat -> stalled. Cutting extends both by 50% (8 exposures / 32 days)
      // so maintaining strength during a deficit stays holding.
      final flat = [
        for (var i = 0; i < 10; i++) _ex(i * 5, [(100, 8, null), (100, 6, null)]),
      ];
      final normal = engine.analyze(flat, now: _d(47), unit: 'kg');
      final cutting = engine.analyze(
        flat,
        now: _d(47),
        unit: 'kg',
        bodyWeightWeeklyRate: rate,
      );
      expect(normal.status, CoachStatus.stalled);
      expect(cutting.status, CoachStatus.holding);
      expect(cutting.bodyWeightWeeklyRate, rate);
    });

    test('exact 1RM for true 1-rep max (no Epley +3.3% inflation) and honest changeDays', () {
      final history = [
        _ex(0, [(100, 1, null)]),
        _ex(7, [(102.5, 1, null)]),
        _ex(14, [(105, 1, null)]),
      ];
      final r = engine.analyze(history, now: _d(16), unit: 'kg');
      expect(r.trend.first.valueKg, closeTo(100.0, 1e-6));
      expect(r.trend.last.valueKg, closeTo(105.0, 1e-6));
      expect(r.changeDays, 14);
    });

    test('two workouts on the same day match feedback by workoutSessionId', () {
      final morning = CoachExposure(
        date: DateTime(2026, 7, 22, 8, 0),
        workoutSessionId: 101,
        sets: const [CoachSet(weightKg: 80, reps: 8), CoachSet(weightKg: 80, reps: 7)],
      );
      final evening = CoachExposure(
        date: DateTime(2026, 7, 22, 18, 0),
        workoutSessionId: 102,
        sets: const [CoachSet(weightKg: 80, reps: 8), CoachSet(weightKg: 80, reps: 8)],
      );
      final history = [
        _ex(0, [(80, 8, null), (80, 7, null)]),
        _ex(7, [(80, 8, null), (80, 7, null)]),
        _ex(14, [(80, 8, null), (80, 7, null)]),
        morning,
        evening,
      ];
      // Feedback is ONLY on morning session 101 ("tooHard"). Evening session
      // 102 must NOT inherit morning's tooHard rating as lastRating!
      final r = engine.analyze(
        history,
        now: DateTime(2026, 7, 25, 10, 0),
        unit: 'kg',
        feedback: [
          CoachFeedback(
            date: DateTime(2026, 7, 22, 8, 30),
            workoutSessionId: 101,
            action: CoachAction.repeat,
            weightKg: 80,
            repsMin: 6,
            repsMax: 8,
            rating: CoachRating.tooHard,
          ),
        ],
      );
      // Evening hit 8,8 cleanly with no tooHard rating -> should addWeight.
      expect(r.suggestion!.action, CoachAction.addWeight);
    });
  });

  group('Round 2: PlateauAdvisor & Superset Rest', () {
    test('PlateauAdvisor pivots rep range and ranks fresh same-primary swaps first', () {
      const advisor = PlateauAdvisor();
      final library = const [
        PlateauCandidate(id: 1, name: 'Bench Press', muscleGroups: ['Chest', 'Triceps']),
        PlateauCandidate(
          id: 2,
          name: 'Incline Dumbbell Press',
          muscleGroups: ['Chest', 'Shoulders', 'Triceps'],
          daysSinceTrained: 3,
        ),
        PlateauCandidate(
          id: 3,
          name: 'Weighted Dips',
          muscleGroups: ['Chest', 'Triceps'],
          daysSinceTrained: null, // fresh
        ),
        PlateauCandidate(
          id: 4,
          name: 'Barbell Row',
          muscleGroups: ['Back', 'Biceps'],
          daysSinceTrained: null,
        ),
      ];
      final advice = advisor.advise(
        exerciseId: 1,
        muscleGroups: const ['Chest', 'Triceps'],
        currentRange: const RepRange(6, 8, learned: true),
        library: library,
      );
      expect(advice.pivotLo, 10);
      expect(advice.pivotHi, 12);
      expect(advice.swaps.map((s) => s.id), [3, 2]); // Weighted Dips first, Row excluded

      // High-rep unilateral lift pivots to 6-8 per side => 12-16 total.
      final uni = advisor.advise(
        exerciseId: 10,
        muscleGroups: const ['Quadriceps'],
        currentRange: const RepRange(24, 30, learned: true),
        library: const [],
        repsBothSides: true,
      );
      expect(uni.pivotLo, 12);
      expect(uni.pivotHi, 16);
    });

    test('supersetRestSeconds halves rest for antagonist pairs and trims 15s for agonist', () {
      expect(isAntagonistPair(['Chest', 'Triceps'], ['Back', 'Biceps']), isTrue);
      expect(isAntagonistPair(['Chest', 'Triceps'], ['Chest', 'Shoulders']), isFalse);

      // Compound normal = 150s -> antagonist halves to 75s.
      expect(
        supersetRestSeconds(
          NextSetRest.normal,
          compound: true,
          exerciseMuscles: const ['Chest'],
          nextPartnerMuscles: const ['Back'],
        ),
        75,
      );
      // Compound normal = 150s -> agonist trims 15s to 135s.
      expect(
        supersetRestSeconds(
          NextSetRest.normal,
          compound: true,
          exerciseMuscles: const ['Chest', 'Triceps'],
          nextPartnerMuscles: const ['Chest', 'Shoulders'],
        ),
        135,
      );
      // Isolation short = 60s -> antagonist halves to 30s; agonist clamps at 60s.
      expect(
        supersetRestSeconds(
          NextSetRest.short,
          compound: false,
          exerciseMuscles: const ['Biceps'],
          nextPartnerMuscles: const ['Triceps'],
        ),
        30,
      );
      expect(
        supersetRestSeconds(
          NextSetRest.short,
          compound: false,
          exerciseMuscles: const ['Biceps'],
          nextPartnerMuscles: const ['Biceps', 'Forearms'],
        ),
        60,
      );
    });
  });

  group('Round 3: BodyLoad/NextSet/Readiness/WeeklyReview/BlockSummary fixes', () {
    test('BodyLoad handles preFatigued, rpeEasyProgress, and repsBothSides cleanly', () {
      // 1) Easy RPE one rep shy of top on BW lift converts to bodyweightMoreReps
      // and removes rpeEasyProgress (no contradictory weight-bump reason).
      final loggedRpe = [
        _ex(0, [(0, 10, 9.0), (0, 10, 9.5)]),
        _ex(7, [(0, 10, 9.0), (0, 9, 9.5)]),
        _ex(14, [(0, 9, 6.5), (0, 9, 7.0)]),
      ];
      final load = BodyLoad.of(
        LoadType.bodyweight,
        history: loggedRpe,
        bodyWeightKg: 80,
        unit: 'kg',
        config: const CoachConfig(),
      )!;
      final engReport = engine.analyze(
        load.historyToEngine(loggedRpe),
        now: _d(17),
        unit: 'kg',
        minWeight: load.minEngineWeightUnit,
      );
      expect(engReport.suggestion!.action, CoachAction.addWeight);
      expect(
        engReport.suggestion!.reasons.map((r) => r.code),
        contains(CoachReasonCode.rpeEasyProgress),
      );
      final outRpe = load.reportToLogged(engReport);
      expect(outRpe.suggestion!.action, CoachAction.addReps);
      expect(outRpe.suggestion!.weight, 0);
      expect(outRpe.suggestion!.repsMin, 10);
      expect(
        outRpe.suggestion!.reasons.map((r) => r.code),
        isNot(contains(CoachReasonCode.rpeEasyProgress)),
      );
      expect(
        outRpe.suggestion!.reasons.map((r) => r.code),
        contains(CoachReasonCode.bodyweightMoreReps),
      );

      // 2) Pre-fatigued BW lift must NOT turn into a rep PR.
      final fatigued = engine.withPreFatigue(
        engReport,
        sameMuscleSets: 7,
        history: load.historyToEngine(loggedRpe),
        minWeight: load.minEngineWeightUnit,
      );
      final outFatigued = load.reportToLogged(fatigued);
      expect(outFatigued.suggestion!.weight, 0);
      expect(
        outFatigued.suggestion!.reasons.map((r) => r.code),
        contains(CoachReasonCode.preFatigued),
      );
      expect(
        outFatigued.suggestion!.reasons.map((r) => r.code),
        isNot(contains(CoachReasonCode.bodyweightMoreReps)),
      );

      // 3) Both-sides BW lift (e.g. pistol squats, 20 total = 10/side) steps
      // by +2 to 22 total (not 21) and uses 30 (15/side) as repCap.
      final uniLogged = [
        for (var i = 0; i < 4; i++) _ex(i * 7, [(0, 20, null), (0, 20, null)]),
      ];
      final uniLoad = BodyLoad.of(
        LoadType.bodyweight,
        history: uniLogged,
        bodyWeightKg: 80,
        unit: 'kg',
        config: const CoachConfig(),
      )!;
      final uniOut = uniLoad.reportToLogged(
        engine.analyze(
          uniLoad.historyToEngine(uniLogged),
          now: _d(24),
          unit: 'kg',
          repsBothSides: true,
          minWeight: uniLoad.minEngineWeightUnit,
        ),
      );
      expect(uniOut.suggestion!.action, CoachAction.addReps);
      expect(uniOut.suggestion!.repsMin, 22);
      expect(uniOut.suggestion!.repsMin.isEven, isTrue);
    });

    test('NextSetPlanner allows stepUp after readinessLighter/preFatigued & honors setDelta on free workouts', () {
      final history = [
        for (var i = 0; i < 4; i++)
          _ex(i * 7, [(80, 8, 9.0), (80, 8, 9.0), (80, 7, 9.5)]),
      ];
      final base = engine.analyze(history, now: _d(24), unit: 'kg');
      final fatigued = engine.withPreFatigue(
        base,
        sameMuscleSets: 7,
        history: history,
      );
      expect(fatigued.suggestion!.weight, 80); // 82.5 -> 80

      // Set 1 hits top of range (8) easily at RPE 6.5 -> steps back up to 82.5!
      final stepUp = engine.nextSet(
        fatigued,
        today: const [CoachSet(weightKg: 80, reps: 8, rpe: 6.5)],
        history: history,
        setDelta: 1, // Size peaking +1 set even with plannedSets == null
      )!;
      expect(stepUp.action, NextSetAction.stepUp);
      expect(stepUp.weight, 82.5);
      expect(stepUp.plannedSets, 4); // usual 3 + setDelta 1
    });

    test('NextSetPlanner keeps even totals for repsBothSides lifts', () {
      final history = [
        for (var i = 0; i < 4; i++)
          _ex(i * 7, [(20, 20, null), (20, 18, null), (20, 18, null)]),
      ];
      final report = engine.analyze(
        history,
        now: _d(24),
        unit: 'kg',
        repsBothSides: true,
      );
      final advice = engine.nextSet(
        report,
        today: const [CoachSet(weightKg: 20, reps: 18)],
        history: history,
        repsBothSides: true,
      )!;
      expect(advice.repsMin.isEven, isTrue);
    });

    test('ReadinessModel uses exact 1RM at 1 rep and calendarDaysBetween lookback', () {
      const model = ReadinessModel();
      // 100 x 1 (true 1RM = 100) -> 100 x 2 (Epley = 106.67) = +6.67%,
      // whereas old buggy Epley at 1 rep gave 103.33 -> +3.23%.
      final perf = model.performance(2, [
        ReadinessSession(
          workoutId: 1,
          exerciseId: 1,
          date: DateTime(2026, 7, 1, 21, 0),
          sets: const [CoachSet(weightKg: 100, reps: 1)],
        ),
        ReadinessSession(
          workoutId: 2,
          exerciseId: 1,
          // Exactly 42 calendar days later, even though 42d + 1h earlier/later
          date: DateTime(2026, 8, 12, 22, 30),
          sets: const [CoachSet(weightKg: 100, reps: 2)],
        ),
      ]);
      expect(perf, isNotNull);
      expect(perf!, closeTo(2 / 30, 1e-6));
    });

    test('WeeklyReviewer prefers non-deload workout when suggesting a repeat', () {
      const muscles = {1: ['Chest']};
      TrainedSession s(int id, DateTime date, int sets) => TrainedSession(
        date: date,
        name: null,
        workingSets: {1: sets},
        workoutId: id,
      );
      final normalWorkout = s(10, DateTime(2026, 11, 23, 18), 10);
      final deloadWorkout = s(11, DateTime(2026, 11, 30, 18), 6);
      final review = const WeeklyReviewer().review(
        sessions: [
          s(8, DateTime(2026, 11, 9, 18), 10),
          s(9, DateTime(2026, 11, 16, 18), 10),
          normalWorkout,
          deloadWorkout,
        ],
        muscleGroups: muscles,
        now: DateTime(2026, 12, 12, 18), // Saturday, 0 sets done this week
        deloadWeeks: [
          DeloadWindow(DateTime(2026, 11, 30), DateTime(2026, 12, 7)),
        ],
      );
      expect(review.suggestions, isNotEmpty);
      expect(review.suggestions.first.workoutId, 10); // Not deload workout 11!
    });

    test('TrainingBlock.justFinishedAt and summarize recap the completed block', () {
      final block = TrainingBlock.startingOn(DateTime(2026, 11, 2), 4);
      // 4 weeks: Nov 2 .. Nov 30 (end = Nov 30 midnight).
      expect(block.justFinishedAt(DateTime(2026, 11, 29, 23)), isFalse);
      expect(block.justFinishedAt(DateTime(2026, 11, 30, 9)), isTrue);
      expect(block.justFinishedAt(DateTime(2026, 12, 6, 20)), isTrue);
      expect(block.justFinishedAt(DateTime(2026, 12, 7, 0)), isFalse);

      final summary = block.summarize(
        sessions: [
          TrainedSession(date: DateTime(2026, 11, 1), name: null, workingSets: {1: 10}),
          TrainedSession(date: DateTime(2026, 11, 4), name: null, workingSets: {1: 8, 2: 6}),
          TrainedSession(date: DateTime(2026, 11, 11), name: null, workingSets: {1: 9}),
          TrainedSession(date: DateTime(2026, 12, 1), name: null, workingSets: {1: 10}),
        ],
        records: [
          WeekRecord(date: DateTime(2026, 11, 1), exerciseId: 1, weightKg: 80, reps: 8),
          WeekRecord(date: DateTime(2026, 11, 11), exerciseId: 1, weightKg: 85, reps: 8),
          WeekRecord(date: DateTime(2026, 12, 1), exerciseId: 1, weightKg: 90, reps: 8),
        ],
      );
      expect(summary.weeks, 4);
      expect(summary.workouts, 2);
      expect(summary.workingSets, 23);
      expect(summary.records, 1);
    });
  });
}
