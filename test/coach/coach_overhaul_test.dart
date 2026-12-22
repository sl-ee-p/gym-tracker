// Targeted tests for every mathematical bug fix and new capability added in
// the Virtual Coach overhaul (engineVersion 2). See docs/COACH_DEEP_ANALYSIS.md.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/load_grid.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';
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
}
