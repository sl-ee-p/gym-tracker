import 'dart:math' as math;

import '../metrics/metrics.dart' show repsPerSide;
import '../models/analytics.dart';
import 'coach_goal.dart';
import 'coach_models.dart';
import 'deload_week.dart' show minDeloadDays;
import 'load_grid.dart';
import 'next_set.dart';
import 'readiness.dart';
import 'today_plan.dart' show calendarDaysBetween;
import 'training_block.dart';
import 'workout_context.dart';

export 'coach_goal.dart';

/// Which rules made a piece of advice. Bump it with any change that moves the
/// coach's output on purpose, in the commit that regenerates the backtest
/// reports (every report prints it) and says why in docs/COACH.md.
const int engineVersion = 6;

/// Every tunable threshold of the coach, so the backtest can try variants.
/// The defaults are the rules in docs/COACH.md.
class CoachConfig {
  const CoachConfig({
    this.baselineExposures = 3,
    this.rangeWindow = 8,
    this.rangePercentile = 0.75,
    this.defaultRange = const RepRange(8, 12, learned: false),
    this.secondSetSlack = 1,
    this.doubleStepExtraReps = 3,
    this.bigStepFraction = 0.125,
    this.bigStepExtraReps = 4,
    this.ladderWindowDays = 84,
    this.bestWindowDays = 84,
    this.newBestMargin = 0.005,
    this.stallExposures = 5,
    this.stallDays = 21,
    this.regressionWindowDays = 42,
    this.regressionDrop = 0.05,
    this.lightSessionRatio = 0.925,
    this.deloadFraction = 0.10,
    this.shortBreakDays = 14,
    this.shortBreakCut = 0.05,
    this.longBreakDays = 28,
    this.longBreakCut = 0.10,
    this.progressingLookback = 3,
    this.minRealWeightKg = 1,
    this.recentLightDays = 14,
    this.trendLength = 12,
    this.averageWindow = 3,
    this.changeLookbackDays = 28,
    this.feedbackWindow = 6,
    this.feedbackDecay = 0.75,
    this.feedbackFullCount = 3,
    this.feedbackThreshold = 1,
    this.loggedSignalWeight = 0.5,
    this.nextSet = const NextSetConfig(),
    this.rangeScale = 1,
    this.rangeMinHi,
    this.rangeMaxHi,
    this.deloadWeekStalled = 3,
    this.bodyweightRepCap = 15,
    this.context = const ContextConfig(),
  });

  /// The rules for [goal] (docs/COACH.md § 15). [CoachGoal.balanced] is the
  /// default config exactly.
  factory CoachConfig.forGoal(CoachGoal goal) => switch (goal) {
    CoachGoal.balanced => const CoachConfig(),
    CoachGoal.strength => const CoachConfig(
      rangeScale: 0.75,
      rangeMinHi: 5,
      rangeMaxHi: 8,
      doubleStepExtraReps: 2,
      deloadWeekStalled: 2,
      bodyweightRepCap: 12,
    ),
    CoachGoal.size => const CoachConfig(rangeMinHi: 10, rangeMaxHi: 15),
    CoachGoal.maintain => const CoachConfig(
      secondSetSlack: 0,
      doubleStepExtraReps: noDoubleStep,
      stallDays: 42,
      deloadWeekStalled: 0,
    ),
  };

  /// [doubleStepExtraReps] that never earns two steps.
  static const int noDoubleStep = 1 << 20;

  /// Sessions needed before trend, stall and the learned rep range apply.
  final int baselineExposures;

  /// The rep range is learned from the top sets of this many recent sessions.
  final int rangeWindow;
  final double rangePercentile;
  final RepRange defaultRange;

  /// The 2nd set must reach top-of-range minus this before weight goes up.
  final int secondSetSlack;

  /// Beating the top of the range by this many reps earns two steps.
  final int doubleStepExtraReps;

  /// A step bigger than this fraction of the weight extends the range.
  final double bigStepFraction;
  final int bigStepExtraReps;
  final int ladderWindowDays;

  /// A "new best" is compared with the best of this many days before it.
  final int bestWindowDays;
  final double newBestMargin;

  /// A stall compares the recent block of sessions with the block before
  /// it. A block spans [stallDays] (so it holds more sessions for lifts
  /// trained more often) and never fewer than [stallExposures] sessions.
  final int stallExposures;
  final int stallDays;
  final int regressionWindowDays;
  final double regressionDrop;

  /// A session whose top weight is at or below this fraction of the recent
  /// median is light: a deload if one was due, otherwise ignored.
  final double lightSessionRatio;
  final double deloadFraction;
  final int shortBreakDays;
  final double shortBreakCut;
  final int longBreakDays;
  final double longBreakCut;
  final int progressingLookback;

  /// Below this every working weight is taken as a placeholder.
  final double minRealWeightKg;

  /// No deload call within this many days of a light session.
  final int recentLightDays;
  final int trendLength;
  final int averageWindow;
  final int changeLookbackDays;

  /// Ratings counted for the calibration: the most recent this many.
  final int feedbackWindow;

  /// Each older rating counts this much less than the one after it.
  final double feedbackDecay;

  /// Fewer ratings than this count proportionally less, so one tap can't
  /// swing the rules on its own (the last rating still acts directly).
  final int feedbackFullCount;

  /// The calibration has to reach this (either way) to change the rules.
  final double feedbackThreshold;

  /// How much what was actually logged at the rated weight (top set above
  /// or below the target) adds to a rating.
  final double loggedSignalWeight;

  /// The in-workout layer ([ProgressionEngine.nextSet]).
  final NextSetConfig nextSet;

  /// The goal's rep-range bias: the range's top is scaled by [rangeScale]
  /// and kept within [rangeMinHi]..[rangeMaxHi]; its bottom then follows
  /// the learned-range rule. A top the bias leaves alone keeps its range.
  final double rangeScale;
  final int? rangeMinHi;
  final int? rangeMaxHi;

  /// Stalled main lifts that call for a deload week across lifts
  /// ([DeloadWeekPlanner.recommend]); 0 never recommends one.
  final int deloadWeekStalled;

  /// A bodyweight lift never done with added load climbs one rep at a time
  /// up to this many, then the coach suggests adding weight (docs/COACH.md
  /// § 16). Only [BodyLoad] reads it.
  final int bodyweightRepCap;

  /// What came before a lift in its workout ([ProgressionEngine.
  /// withContext]). [analyze] never reads it.
  final ContextConfig context;
}

/// The result of [ProgressionEngine]'s feedback calibration.
class _Calibration {
  const _Calibration(this.value, this.counted, this.agreeing);

  static const none = _Calibration(0, 0, 0);

  /// -2 (ease off) to 2 (push harder).
  final double value;
  final int counted;

  /// Ratings in [counted] that point the same way as [value].
  final int agreeing;
}

/// One exposure reduced to what the rules need.
class _Session {
  _Session(
    this.date,
    this.top,
    this.second,
    this.working,
    this.workoutSessionId,
  );

  final DateTime date;
  final int? workoutSessionId;

  /// [date]'s calendar day as a number, so [daysTo] is one subtraction: the
  /// comparison windows ask for it once for every pair of sessions.
  late final int _day =
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// [calendarDaysBetween] this session and [later].
  int daysTo(_Session later) => later._day - _day;

  /// First set at the heaviest non-fragment weight.
  final CoachSet top;

  /// Next non-fragment set at the top weight, if any.
  final CoachSet? second;

  /// Sets that aren't fatigue fragments.
  final List<CoachSet> working;

  double? value;

  /// Mean e1RM of the two best sets: unlike [value] it rises when the 2nd
  /// set gains reps, which is how a double progression moves.
  double? score;
  bool light = false;
  bool deload = false;

  /// For a deload inside a [DeloadWindow]: the window's end, and whether
  /// the lift was stalled or regressing before it.
  DateTime? plannedUntil;
  bool plannedAfterFlag = false;
  bool newBest = false;
  bool flagged = false;

  /// Done in the weeks of a linear block: light or heavy, and with other reps
  /// than usual, on purpose.
  bool inBlock = false;
  bool stalled = false;
  bool regressed = false;
  double regressionPercent = 0;
  int stallCount = 0;
}

/// The progressive-overload rules from docs/COACH.md as a pure function of
/// history. Stateless: deloads and layoffs are recognised from the logged
/// weights, so the result survives backup/restore and needs no schema.
class ProgressionEngine {
  const ProgressionEngine([this.config = const CoachConfig()]);

  final CoachConfig config;

  /// [feedback] holds this exercise's ratings in any order. [prior] is the
  /// calibration to lean on while it has few: the service passes half the
  /// lifter's average over all exercises. Without either, the result is
  /// exactly the stateless rules. [deloadWeeks] are deload weeks across
  /// lifts (docs/COACH.md § 13): light sessions inside one are deloads, and
  /// while [now] is inside one every suggestion is a deload. Empty, the
  /// result is exactly the per-lift rules. With [repsBothSides] the logged
  /// reps are totals of two sides: the rules then work per side, so targets
  /// are even and one more rep means one more on each. [ownReps] is the rep
  /// range the lifter chose (§ 21): it takes the place of the learned one and
  /// of the goal's limits. Without it the result is exactly as before.
  /// [blocks] are the linear blocks this lift went through (§ 20), the one
  /// running included; without any, likewise.
  CoachReport analyze(
    List<CoachExposure> history, {
    required DateTime now,
    required String unit,
    CoachEquipment equipment = const CoachEquipment.stack(),
    List<CoachFeedback> feedback = const [],
    double prior = 0,
    List<DeloadWindow> deloadWeeks = const [],
    bool repsBothSides = false,
    OwnReps? ownReps,
    List<LinearBlock> blocks = const [],
  }) {
    final c = config;
    final own = ownReps == null
        ? null
        : RepRange.chosen(ownReps, bothSides: repsBothSides);
    double toUnit(double kg) =>
        _round2(unit == 'lbs' ? kg * coachLbsPerKg : kg);
    double toKg(double w) => unit == 'lbs' ? w / coachLbsPerKg : w;
    final sides = repsBothSides ? 2 : 1;
    int oneMore(int reps) => (reps ~/ sides + 1) * sides;

    final sessions = <_Session>[];
    final sorted = [...history]..sort((a, b) => a.date.compareTo(b.date));
    for (final e in sorted) {
      final s = _summarise(e);
      if (s != null) sessions.add(s);
    }
    _markBlocks(sessions, blocks);

    if (sessions.isEmpty) {
      return CoachReport(
        status: CoachStatus.noData,
        range: own ?? _forGoal(_defaultRange(repsBothSides)),
        step: equipment.plateLoaded
            ? LoadGrid.learn(
                usedWeights: const [],
                unit: unit,
                equipment: equipment,
              ).step
            : LoadGrid.defaultStep(unit),
        unit: unit,
        exposures: 0,
      );
    }

    // Bodyweight lifts logged with a token weight (0.1 kg) are not weight x
    // reps work the coach can steer.
    final recentMax = sessions.reversed
        .take(c.rangeWindow)
        .expand((s) => s.working)
        .map((s) => s.weightKg)
        .reduce(math.max);
    if (recentMax < c.minRealWeightKg) {
      return CoachReport(
        status: CoachStatus.unsupported,
        range: _defaultRange(repsBothSides),
        step: LoadGrid.defaultStep(unit),
        unit: unit,
        exposures: sessions.length,
      );
    }

    final usual = _learnRange(sessions, bothSides: repsBothSides);
    final range = own ?? _forGoal(usual);
    final last = sessions.last;
    final grid = _grid(sessions, unit, equipment);
    // A logged weight as a target to load. [toUnit] is what the lifter did,
    // and what a reason quotes.
    double toLoad(double kg) => _toLoad(kg, grid);

    // From the reps the lifter does: neither a goal nor a chosen range must
    // change how sets score.
    final showsOneRepMax = usual.hi <= 12 * sides;
    final repCap = showsOneRepMax ? 12 : 20;
    // A one-set session of a lift normally done for 2+ sets has no fair
    // score: its single best set would beat every normal session's average.
    final usualSets = _median([
      for (final s in sessions) s.working.length.toDouble(),
    ]);
    for (final s in sessions) {
      double? best;
      final values = <double>[];
      for (final set in s.working) {
        final v = estimateOneRepMax(
          set.weightKg,
          repsPerSide(set.reps, bothSides: repsBothSides),
          maxMeaningfulReps: repCap,
        );
        if (v != null && (best == null || v > best)) best = v;
        if (v != null) values.add(v);
      }
      s.value = best;
      values.sort((a, b) => b.compareTo(a));
      s.score = values.isEmpty || (usualSets >= 2 && values.length < 2)
          ? null
          : values.length == 1
          ? values.first
          : (values[0] + values[1]) / 2;
    }

    final (:deloadLength, :windowStart) = _replay(
      sessions,
      deloadWeeks,
      grid: grid,
      repsBothSides: repsBothSides,
      own: own,
    );
    final activeWeek = _windowOf(deloadWeeks, now);
    final calibration = _calibrate(feedback, sessions, prior);
    final easeOff = calibration.value <= -c.feedbackThreshold;
    final push = calibration.value >= c.feedbackThreshold;
    final secondSetSlack = easeOff
        ? 0
        : push
        ? c.secondSetSlack + 1
        : c.secondSetSlack;
    final doubleStepExtraReps = easeOff
        ? CoachConfig.noDoubleStep
        : push
        ? math.max(2, c.doubleStepExtraReps - 1)
        : c.doubleStepExtraReps;

    // ----- Trend -----
    // Light sessions are light on purpose: they'd read as strength lost.
    var valued = sessions.where((s) => s.value != null && !s.light).toList();
    if (valued.length < 2) {
      valued = sessions.where((s) => s.value != null).toList();
    }
    final trend = <CoachTrendPoint>[];
    for (var i = 0; i < valued.length; i++) {
      final from = math.max(0, i - c.averageWindow + 1);
      final window = valued.sublist(from, i + 1);
      final avg =
          window.map((s) => s.value!).reduce((a, b) => a + b) / window.length;
      trend.add(
        CoachTrendPoint(
          date: valued[i].date,
          valueKg: valued[i].value!,
          averageKg: avg,
        ),
      );
    }
    double? change;
    int? changeDays;
    if (trend.length >= 2) {
      final earlier = trend.lastWhere(
        (p) =>
            calendarDaysBetween(p.date, trend.last.date) >=
            c.changeLookbackDays,
        orElse: () => trend.first,
      );
      if (!identical(earlier, trend.last) && earlier.averageKg > 0) {
        change = trend.last.averageKg / earlier.averageKg - 1;
        changeDays = calendarDaysBetween(earlier.date, trend.last.date);
      }
    }
    final shownTrend = trend.length > c.trendLength
        ? trend.sublist(trend.length - c.trendLength)
        : trend;

    // ----- Suggestion -----
    final reasons = <CoachReason>[];
    CoachSuggestion make(
      CoachAction action,
      double w,
      int lo,
      int hi, {
      int? second,
    }) {
      return CoachSuggestion(
        action: action,
        weight: w,
        weightKg: toKg(w),
        repsMin: lo,
        repsMax: math.max(lo, hi),
        secondSetReps: second,
        reasons: List.unmodifiable(reasons),
      );
    }

    // What a deload week's reason says about the weight: null when nothing
    // lighter can be loaded, and only the reps go down.
    double? lighterBy(double from, double to) =>
        to < from - 0.001 ? c.deloadFraction : null;

    // The reps a deload week asks for: the bottom of the range, or fewer when
    // nothing comes off the weight.
    int weekReps(double from, double to, _Session? before) =>
        before == null || to < from - 0.001
        ? range.lo
        : _easier(range.lo, before.top.reps, sides);

    // After the lift's own deload: a step under where it was, or that same
    // weight when nothing lighter can be loaded.
    CoachSuggestion resumeUnder(double kg) {
      final pre = toLoad(kg);
      final under = grid.down(pre, pre - grid.step);
      reasons.add(
        CoachReason(
          under < pre - 0.001
              ? CoachReasonCode.deloadDone
              : CoachReasonCode.deloadWeekDone,
          weight: toUnit(kg),
        ),
      );
      return make(CoachAction.resume, under, range.lo, range.hi);
    }

    final daysSince = calendarDaysBetween(last.date, now);
    CoachStatus status;
    CoachSuggestion suggestion;
    DeloadAdvice? deload;
    var basis = last.light ? _lastNonLight(sessions, sessions.length) : last;

    if (sessions.length < c.baselineExposures) {
      // Still a baseline in a deload week: with this few sessions there is no
      // usual weight to take 10% off, so the last one for fewer reps.
      status = CoachStatus.baseline;
      if (activeWeek != null) {
        final own = _beforeWeek(sessions, activeWeek);
        final easy = _easyReps(
          sessions,
          activeWeek,
          repsBothSides: repsBothSides,
        );
        reasons.add(
          CoachReason(
            CoachReasonCode.deloadWeek,
            days: _daysLeft(now, activeWeek.end),
            weight: toUnit(own.top.weightKg),
          ),
        );
        suggestion = make(
          CoachAction.deload,
          toLoad(own.top.weightKg),
          easy,
          easy,
        );
      } else {
        reasons.add(
          CoachReason(
            CoachReasonCode.baselineSessions,
            sessions: sessions.length,
            target: c.baselineExposures,
          ),
        );
        final next = oneMore(last.top.reps);
        final reps = own == null ? next : next.clamp(own.lo, own.hi);
        suggestion = make(
          CoachAction.baseline,
          toLoad(last.top.weightKg),
          reps,
          reps,
        );
      }
    } else if (last.deload && last.plannedUntil != null) {
      // In or after a deload week across lifts.
      final pre = _preDeloadWeight(sessions);
      final preU = toUnit(pre);
      if (now.isBefore(last.plannedUntil!)) {
        status = CoachStatus.deloading;
        reasons.add(
          CoachReason(
            CoachReasonCode.deloadWeek,
            days: _daysLeft(now, last.plannedUntil!),
            weight: preU,
            percent: lighterBy(preU, toUnit(last.top.weightKg)),
          ),
        );
        final easy = weekReps(
          pre,
          last.top.weightKg,
          _lastNonLight(sessions, sessions.length),
        );
        suggestion = make(
          CoachAction.deload,
          toLoad(last.top.weightKg),
          easy,
          easy,
        );
      } else {
        status = CoachStatus.holding;
        // A stalled lift restarts a step lower, like after its own deload;
        // the others pick up where they were.
        if (last.plannedAfterFlag) {
          suggestion = resumeUnder(pre);
        } else {
          reasons.add(
            CoachReason(CoachReasonCode.deloadWeekDone, weight: preU),
          );
          suggestion = make(
            CoachAction.resume,
            toLoad(pre),
            range.lo,
            range.hi,
          );
        }
      }
    } else if (basis != null &&
        basis.flagged &&
        _restWeekBetween(deloadWeeks, last.date, now)) {
      // Not trained at all in the deload week: rest is a deload too, and
      // asking a stalled lift for another right after it makes no sense.
      status = CoachStatus.holding;
      suggestion = resumeUnder(basis.top.weightKg);
    } else if (last.deload) {
      // Mid-deload or just finished one.
      var done = 0;
      for (var i = sessions.length - 1; i >= 0 && sessions[i].deload; i--) {
        done++;
      }
      if (done < deloadLength) {
        status = CoachStatus.deloading;
        reasons.add(
          CoachReason(
            CoachReasonCode.deloadContinue,
            sessions: done,
            target: deloadLength,
          ),
        );
        suggestion = make(
          CoachAction.deload,
          toLoad(last.top.weightKg),
          range.lo,
          range.lo,
        );
      } else {
        status = CoachStatus.holding;
        suggestion = resumeUnder(_preDeloadWeight(sessions));
      }
    } else {
      // Normal double progression from the last non-light session.
      // Only a one-off light session is ignored; two in a row are the new
      // normal and the suggestion builds on them.
      final oneOffLight =
          last.light &&
          sessions.length > 1 &&
          !sessions[sessions.length - 2].light;
      final baseIndex = oneOffLight ? sessions.length - 2 : sessions.length - 1;
      final base = sessions[baseIndex < 0 ? sessions.length - 1 : baseIndex];
      basis = base;
      if (!identical(base, last)) {
        reasons.add(
          CoachReason(
            CoachReasonCode.lightSessionIgnored,
            weight: toUnit(last.top.weightKg),
          ),
        );
      }
      final done = toUnit(base.top.weightKg);
      final w = toLoad(base.top.weightKg);
      final r = base.top.reps;
      var hi = range.hi;
      final lo = range.lo;
      // A range the lifter chose ends where they said.
      if (own == null && done > 0 && grid.step / done > c.bigStepFraction) {
        hi += c.bigStepExtraReps * sides;
        reasons.add(
          CoachReason(
            CoachReasonCode.bigStepRepsFirst,
            step: grid.step,
            target: hi,
          ),
        );
      }
      final r2 = base.second?.reps;
      if (easeOff || push) {
        reasons.add(
          CoachReason(
            CoachReasonCode.feedbackAdjusted,
            sessions: calibration.counted,
            reps: calibration.agreeing,
            direction: push ? 1 : -1,
          ),
        );
      }
      // Pushing: one rep short of the top is close enough to add weight.
      final topReached = push ? r >= hi - sides : r >= hi;
      final secondTarget = hi - secondSetSlack * sides;

      if (topReached && (r2 == null || r2 >= secondTarget)) {
        reasons.add(
          CoachReason(
            CoachReasonCode.hitTopOfRange,
            weight: done,
            reps: r,
            target: hi,
          ),
        );
        final steps = r >= hi + doubleStepExtraReps * sides ? 2 : 1;
        suggestion = make(
          CoachAction.addWeight,
          grid.up(w, steps: steps),
          lo,
          range.hi,
        );
      } else if (r >= hi) {
        reasons.add(
          CoachReason(
            CoachReasonCode.secondSetShort,
            reps: r2,
            target: secondTarget,
          ),
        );
        suggestion = make(CoachAction.repeat, w, hi, hi, second: oneMore(r2!));
      } else if (r >= lo) {
        reasons.add(
          CoachReason(CoachReasonCode.climbingReps, reps: r, target: hi),
        );
        suggestion = make(CoachAction.addReps, w, oneMore(r), hi);
      } else {
        // A miss before a deload or a long break has been dealt with, and a
        // light session in between is no answer to one.
        _Session? prev;
        for (var i = sessions.indexOf(base) - 1; i >= windowStart; i--) {
          if (sessions[i].light) continue;
          prev = sessions[i];
          break;
        }
        final missedBefore =
            prev != null &&
            (toUnit(prev.top.weightKg) - done).abs() < 0.01 &&
            prev.top.reps < lo;
        final under = grid.down(w, w - grid.step);
        // A chosen range that starts above what the lifter does lately: a
        // step at a time would take weeks, so the loadable weight nearest to
        // what the last set is worth at its bottom.
        final fitting = own != null && usual.hi < lo
            ? grid.down(
                w,
                w * (1 + r / sides / 30) / (1 + lo / sides / 30) +
                    grid.step / 2 -
                    0.01,
              )
            : w;
        // Easing off: one miss is enough to step back, if anything lighter
        // can be loaded.
        if (fitting < w - 0.001) {
          reasons.add(
            CoachReason(
              CoachReasonCode.ownRangeLighter,
              weight: done,
              reps: r,
              target: lo,
            ),
          );
          suggestion = make(CoachAction.stepBack, fitting, lo, hi);
        } else if ((missedBefore || easeOff) && under < w - 0.001) {
          reasons.add(
            missedBefore
                ? CoachReason(CoachReasonCode.missedTwice, target: lo)
                : CoachReason(
                    CoachReasonCode.missedEaseOff,
                    reps: r,
                    target: lo,
                  ),
          );
          final target = math.max(lo, hi - sides);
          suggestion = make(CoachAction.stepBack, under, target, target);
        } else {
          reasons.add(
            CoachReason(CoachReasonCode.belowRange, reps: r, target: lo),
          );
          suggestion = make(CoachAction.repeat, w, lo, hi);
        }
      }

      // The rating of the session this builds on acts directly: "too easy"
      // after a hold means the weight goes up now, "too hard" after a jump
      // means it stays where it is. Under the range the reps say otherwise.
      // The rule it overrides was the last reason added; its advice no
      // longer holds, so the rating's reason replaces it.
      final rated = _ratingOf(feedback, base);
      if (rated == CoachRating.tooEasy &&
          r >= lo &&
          (suggestion.action == CoachAction.repeat ||
              suggestion.action == CoachAction.addReps)) {
        reasons
          ..removeLast()
          ..add(
            CoachReason(
              CoachReasonCode.lastRating,
              weight: done,
              reps: r,
              direction: 1,
            ),
          );
        suggestion = make(CoachAction.addWeight, grid.up(w), lo, range.hi);
      } else if (rated == CoachRating.tooHard &&
          suggestion.action == CoachAction.addWeight) {
        reasons
          ..removeLast()
          ..add(
            CoachReason(
              CoachReasonCode.lastRating,
              weight: done,
              reps: r,
              direction: -1,
            ),
          );
        suggestion = make(CoachAction.repeat, w, lo, hi);
      }

      // Hitting the top of the range means the weight should go up, not
      // that the lifter needs a deload.
      // A light session in the last two weeks means the lifter already
      // backed off; calling a deload on top of it would be noise.
      final recentLight = sessions.any(
        (s) =>
            s.light &&
            calendarDaysBetween(s.date, last.date) <= c.recentLightDays,
      );
      final flaggedNow =
          base.flagged &&
          !recentLight &&
          suggestion.action != CoachAction.addWeight;
      if (flaggedNow) {
        status = CoachStatus.stalled;
        final trigger = base.stalled
            ? CoachReason(CoachReasonCode.stalled, sessions: base.stallCount)
            : CoachReason(
                CoachReasonCode.regressed,
                percent: base.regressionPercent,
              );
        final dw = grid.down(w, w * (1 - c.deloadFraction));
        deload = DeloadAdvice(
          weight: dw,
          weightKg: toKg(dw),
          reps: range.lo,
          sessions: _deloadLengthAt(sessions, sessions.length),
          trigger: trigger,
        );
      } else {
        final recent = sessions
            .where((s) => !s.light)
            .toList()
            .reversed
            .take(c.progressingLookback);
        status = recent.any((s) => s.newBest)
            ? CoachStatus.progressing
            : CoachStatus.holding;
      }

      // A deload week across lifts has started and this lift hasn't had
      // its light session yet: the suggestion is the deload.
      if (activeWeek != null) {
        final dw = grid.down(w, w * (1 - c.deloadFraction));
        reasons
          ..clear()
          ..add(
            CoachReason(
              CoachReasonCode.deloadWeek,
              days: _daysLeft(now, activeWeek.end),
              weight: done,
              percent: lighterBy(w, dw),
            ),
          );
        final easy = weekReps(w, dw, base);
        suggestion = make(CoachAction.deload, dw, easy, easy);
        status = CoachStatus.deloading;
        deload = null;
      }
    }

    // A lift that would resume after its own deload (or an earlier week)
    // while a deload week runs deloads with the others, from the weight it
    // would resume at.
    if (activeWeek != null && suggestion.action == CoachAction.resume) {
      final from = suggestion.weight;
      final dw = grid.down(from, from * (1 - c.deloadFraction));
      reasons
        ..clear()
        ..add(
          CoachReason(
            CoachReasonCode.deloadWeek,
            days: _daysLeft(now, activeWeek.end),
            weight: from,
            percent: lighterBy(from, dw),
          ),
        );
      final easy = weekReps(from, dw, _lastNonLight(sessions, sessions.length));
      suggestion = make(CoachAction.deload, dw, easy, easy);
      status = CoachStatus.deloading;
    }

    // ----- Linear block -----
    var weekRange = range;
    if (blocks.isNotEmpty &&
        activeWeek == null &&
        status != CoachStatus.baseline) {
      final block = blocks.where((b) => b.contains(now)).firstOrNull;
      final best = _recentBest(sessions, now);
      final anchor = toLoad(last.top.weightKg);
      if (block != null && best != null && range.hi <= 12 * sides) {
        final target = _linearTarget(
          block,
          now: now,
          sessions: sessions,
          best: unit == 'lbs' ? best * coachLbsPerKg : best,
          top: range.hi ~/ sides,
          sides: sides,
          grid: grid,
          anchor: anchor,
          toUnit: toUnit,
        );
        final step = block.stepAt(now)!;
        reasons
          ..clear()
          ..add(
            CoachReason(
              CoachReasonCode.blockWeek,
              sessions: block.weekAt(now),
              target: block.weeks,
              direction: -step.easier,
            ),
          );
        if (target.short) {
          reasons.add(const CoachReason(CoachReasonCode.blockShort));
        }
        final reps = target.reps * sides;
        suggestion = make(CoachAction.repeat, target.weight, reps, reps);
        weekRange = RepRange(
          _bottomOf(target.reps) * sides,
          reps,
          learned: true,
          bothSides: repsBothSides,
          blockWeek: true,
        );
        // The block ends in a deload week of its own, and weeks that are
        // light on purpose are no stall.
        deload = null;
        if (status != CoachStatus.progressing) status = CoachStatus.holding;
      } else if (block == null &&
          best != null &&
          suggestion.action != CoachAction.deload) {
        final from = _lastNonLight(sessions, sessions.length);
        if (from != null && from.inBlock) {
          // Its last weights were for a few reps: at the lift's own, what
          // they are worth, never more than was last lifted.
          final worth = unit == 'lbs' ? best * coachLbsPerKg : best;
          final was = toLoad(from.top.weightKg);
          reasons
            ..clear()
            ..add(
              CoachReason(
                CoachReasonCode.blockDone,
                weight: toUnit(from.top.weightKg),
              ),
            );
          suggestion = make(
            CoachAction.resume,
            math.min(
              was,
              _nearest(grid, was, worth / (1 + range.hi / sides / 30)),
            ),
            range.lo,
            range.hi,
          );
          deload = null;
          status = CoachStatus.holding;
        }
      }
    }

    // ----- Layoffs -----
    final usualGap = _usualGap(sessions);
    final shortBreak = math.max(c.shortBreakDays, 2 * usualGap);
    final longBreak = math.max(c.longBreakDays, 4 * usualGap);
    // In a deload the lighter load already covers a break.
    if (status != CoachStatus.baseline &&
        status != CoachStatus.deloading &&
        daysSince > shortBreak) {
      final cut = daysSince > longBreak ? c.longBreakCut : c.shortBreakCut;
      final from = suggestion.weight;
      final under = grid.down(from, from * (1 - cut));
      final lighter = under < from - 0.001;
      reasons.add(
        CoachReason(
          CoachReasonCode.welcomeBack,
          days: daysSince,
          percent: lighter ? cut : null,
        ),
      );
      suggestion = lighter
          ? make(
              suggestion.action,
              under,
              suggestion.repsMin,
              suggestion.repsMax,
              second: suggestion.secondSetReps,
            )
          : make(CoachAction.repeat, from, range.lo, suggestion.repsMax);
      // The break was the deload; start counting afresh.
      deload = null;
      if (status == CoachStatus.stalled) status = CoachStatus.holding;
    }

    return CoachReport(
      status: status,
      suggestion: suggestion,
      deload: deload,
      range: weekRange,
      step: grid.step,
      unit: unit,
      exposures: sessions.length,
      trend: shownTrend,
      showsOneRepMax: showsOneRepMax,
      changePercent: change,
      changeDays: changeDays,
      lastTopSet: last.top,
      stalledSessions: last.light ? 0 : last.stallCount,
      calibration: calibration.value,
      feedbackCount: calibration.counted,
      basisWorkoutId: basis?.workoutSessionId,
      blocks: blocks,
      setAside: {
        for (final (i, s) in sessions.indexed)
          if (s.deload ||
              s.light &&
                  !(i > 0 && sessions[i - 1].light) &&
                  !(i + 1 < sessions.length && sessions[i + 1].light))
            s.date,
      },
    );
  }

  static void _markBlocks(List<_Session> sessions, List<LinearBlock> blocks) {
    if (blocks.isEmpty) return;
    for (final s in sessions) {
      s.inBlock = blocks.any((b) => b.contains(s.date));
    }
  }

  /// The best e1RM of the last [CoachConfig.regressionWindowDays] days, in
  /// kg, light sessions and deloads left out.
  double? _recentBest(List<_Session> sessions, DateTime now) {
    double? best;
    for (final s in sessions.reversed) {
      if (calendarDaysBetween(s.date, now) > config.regressionWindowDays) break;
      if (s.light || s.deload || s.value == null) continue;
      if (best == null || s.value! > best) best = s.value;
    }
    return best;
  }

  /// The loadable weight nearest to [target], measured from the working
  /// weight [from].
  static double _nearest(LoadGrid grid, double from, double target) {
    final (:under, :over) = _around(grid, from, target);
    return target - under <= over - target ? under : over;
  }

  /// The loadable weights on both sides of [target]: the same one twice where
  /// the grid ends.
  static ({double under, double over}) _around(
    LoadGrid grid,
    double from,
    double target,
  ) {
    var under = target < from ? grid.down(from, target) : from;
    while (true) {
      final next = grid.up(under);
      if (next <= under + 0.001) return (under: under, over: under);
      if (next > target) return (under: under, over: next);
      under = next;
    }
  }

  /// What this week of [block] asks for (docs/COACH.md § 20), with [best] and
  /// every weight in the grid's unit and the reps a side: the loadable weight
  /// nearest to the week's reps, then the reps that weight is worth. Never
  /// more than a rep better than [best], nor more than 10% (or a step) over
  /// the heaviest weight lifted before the block.
  ({double weight, int reps, bool short}) _linearTarget(
    LinearBlock block, {
    required DateTime now,
    required List<_Session> sessions,
    required double best,
    required int top,
    required int sides,
    required LoadGrid grid,
    required double anchor,
    required double Function(double) toUnit,
  }) {
    // The reps [weight] is worth on the best day.
    double worth(double weight) => 30 * (best / weight - 1);
    int asked(LinearWeek week, double weight, {double? of}) {
      final reps = math.max(3, top + week.reps);
      final fits = 30 * ((of ?? best) / weight - 1) - week.easier + 0.3;
      return math.max(3, fits.floor().clamp(reps - 2, reps + 2));
    }

    final week = block.stepAt(now)!;
    final reps = math.max(3, top + week.reps);
    final before = sessions.where((s) => s.date.isBefore(block.start));
    final heaviest = toUnit(
      (before.isEmpty ? sessions : before)
          .map((s) => s.top.weightKg)
          .reduce(math.max),
    );
    final most = math.max(heaviest * 1.10, grid.up(heaviest)) + 0.01;
    final raw = math.min(best / (1 + (reps + week.easier) / 30), most);
    final (:under, :over) = _around(grid, anchor, raw);
    bool allowed(double weight) =>
        weight <= most &&
        asked(week, weight) <= worth(weight) - week.easier + 0.3;
    var weight = over - raw < raw - under && allowed(over) ? over : under;
    while (!allowed(weight)) {
      final lighter = grid.down(weight, weight - grid.step);
      if (lighter >= weight - 0.001) break;
      weight = lighter;
    }

    // Short of what the block asked for twice running: a step lighter from
    // then on, and another for the next two. Each by the best there was before
    // it, or a good session makes the one before look bad.
    bool missed(int i) {
      final s = sessions[i];
      if (!block.contains(s.date)) return false;
      final before = _recentBest(sessions.sublist(0, i), s.date);
      return before != null &&
          s.top.reps / sides <
              asked(
                block.stepAt(s.date)!,
                toUnit(s.top.weightKg),
                of: toUnit(before),
              );
    }

    var steps = 0, running = 0;
    for (var i = 0; i < sessions.length; i++) {
      running = missed(i) ? running + 1 : 0;
      if (running == 2) {
        steps++;
        running = 0;
      }
    }
    final target = asked(week, weight);
    for (var i = 0; i < steps; i++) {
      weight = grid.down(weight, weight - grid.step);
    }
    return (weight: weight, reps: target, short: steps > 0);
  }

  /// Re-plans the next working set from today's sets (docs/COACH.md § 10).
  /// [report] is [analyze]'s result for the same [history] and [equipment];
  /// [today] are today's sets of the exercise in logged order, warm-ups
  /// already dropped; [rating] is today's rating, if the lifter gave one.
  /// Null before the first working set (the session suggestion applies), on
  /// deloads, and for exercises the coach doesn't steer. It never changes
  /// what [analyze] suggests for the next session. [plannedSets] is the
  /// workout template's set count, used instead of the lifter's usual, and
  /// [targetRpe] the effort they aim for, instead of the one they usually log.
  NextSetAdvice? nextSet(
    CoachReport report, {
    required List<CoachSet> today,
    required List<CoachExposure> history,
    CoachEquipment equipment = const CoachEquipment.stack(),
    CoachRating? rating,
    int? plannedSets,
    double? targetRpe,
  }) {
    final sessions = <_Session>[];
    for (final e in [...history]..sort((a, b) => a.date.compareTo(b.date))) {
      final s = _summarise(e);
      if (s != null) sessions.add(s);
    }
    if (sessions.isEmpty) return null;
    _markBlocks(sessions, report.blocks);
    return NextSetPlanner(config.nextSet).plan(
      report: report,
      today: today,
      history: history,
      grid: _grid(sessions, report.unit, equipment),
      rating: rating,
      plannedSets: plannedSets,
      targetRpe: targetRpe,
    );
  }

  /// [report] for a session that starts after today's readiness check-in
  /// (docs/COACH.md § 14). On a low day the suggestion is one step lighter
  /// on [history]'s load grid, same reps, when the lifter's low days have
  /// shown that they hurt; otherwise it stays and says why. Never heavier,
  /// never on a deload (already light), and [report] itself when the day
  /// isn't low: with no check-in nothing changes.
  CoachReport withReadiness(
    CoachReport report,
    ReadinessAdjustment adjustment, {
    required List<CoachExposure> history,
    CoachEquipment equipment = const CoachEquipment.stack(),
    ReadinessConfig readinessConfig = const ReadinessConfig(),
  }) {
    final s = report.suggestion;
    final checkIn = adjustment.checkIn;
    if (s == null ||
        s.action == CoachAction.deload ||
        report.status == CoachStatus.unsupported ||
        !ReadinessModel(readinessConfig).isLow(checkIn)) {
      return report;
    }
    final item = checkIn.lowItem;
    if (!adjustment.calibration.shifts) {
      return report.withSuggestion(
        _withReasons(s, [
          CoachReason(
            CoachReasonCode.readinessIgnored,
            item: item,
            sessions: adjustment.calibration.lowDays,
          ),
        ]),
      );
    }
    final sessions = <_Session>[];
    for (final e in [...history]..sort((a, b) => a.date.compareTo(b.date))) {
      final x = _summarise(e);
      if (x != null) sessions.add(x);
    }
    if (sessions.isEmpty) return report;
    _markBlocks(sessions, report.blocks);
    final grid = _grid(sessions, report.unit, equipment).including([s.weight]);
    final lighter = grid.down(s.weight, s.weight - grid.step);
    if (lighter <= 0 || lighter >= s.weight - 0.001) return report;
    final unit = report.unit;
    return report.withSuggestion(
      CoachSuggestion(
        action: s.action,
        weight: lighter,
        weightKg: unit == 'lbs' ? lighter / coachLbsPerKg : lighter,
        repsMin: s.repsMin,
        repsMax: s.repsMax,
        secondSetReps: s.secondSetReps,
        reasons: [
          ...s.reasons,
          CoachReason(
            CoachReasonCode.readinessLighter,
            item: item,
            weight: s.weight,
          ),
        ],
      ),
    );
  }

  /// [report], after [withReadiness], for a lift at today's place in the
  /// workout (docs/COACH.md § 19). When clearly more sets for its muscles
  /// come before it than in the session the plan builds on, and the lifter's
  /// history says that costs about a load step, the suggestion is one step
  /// lighter, same reps; one step heavier when clearly fewer do, unless
  /// something else already asks for less. Never on a deload or a baseline.
  /// [report] itself when the place is about the same.
  CoachReport withContext(
    CoachReport report,
    ContextAdjustment adjustment, {
    required List<CoachExposure> history,
    CoachEquipment equipment = const CoachEquipment.stack(),
  }) {
    final c = config.context;
    final s = report.suggestion;
    final then = adjustment.past[report.basisWorkoutId];
    if (!c.enabled ||
        s == null ||
        then == null ||
        s.action == CoachAction.deload ||
        report.status == CoachStatus.unsupported ||
        report.status == CoachStatus.baseline) {
      return report;
    }
    final now = adjustment.today;
    final more = now.weightedSets - then.weightedSets;
    if (more.abs() < c.variedSets) return report;
    CoachReport ignored() => report.withSuggestion(
      _withReasons(s, [
        CoachReason(
          CoachReasonCode.contextIgnored,
          sets: now.sameMuscleSets,
          lastSets: then.sameMuscleSets,
        ),
      ]),
    );
    final calibration = adjustment.calibration;
    if (!calibration.shifts) return ignored();

    final sessions = <_Session>[];
    for (final e in [...history]..sort((a, b) => a.date.compareTo(b.date))) {
      final x = _summarise(e);
      if (x != null) sessions.add(x);
    }
    if (sessions.isEmpty) return report;
    _markBlocks(sessions, report.blocks);
    if (more < 0 &&
        (s.reasons.any((r) => _asksForLess.contains(r.code)) ||
            _hasNothingToAdd(s, sessions, equipment))) {
      return ignored();
    }
    final grid = _grid(sessions, report.unit, equipment).including([s.weight]);
    final moved = more > 0
        ? grid.down(s.weight, s.weight - grid.step)
        : grid.up(s.weight);
    final step = (moved - s.weight).abs();
    // What today's place is worth, in the weight's own unit.
    final expected =
        (calibration.changeFor(adjustment.exerciseId) * more).abs() * s.weight;
    final worthIt = more > 0 ? c.lighterAt : c.heavierAt;
    if (moved <= 0 || step < 0.001 || expected < worthIt * step) {
      return ignored();
    }
    return report.withSuggestion(
      CoachSuggestion(
        action: s.action,
        weight: moved,
        weightKg: report.unit == 'lbs' ? moved / coachLbsPerKg : moved,
        repsMin: s.repsMin,
        repsMax: s.repsMax,
        secondSetReps: s.secondSetReps,
        reasons: [
          ...s.reasons,
          CoachReason(
            more > 0
                ? CoachReasonCode.contextLighter
                : CoachReasonCode.contextHeavier,
            sets: now.sameMuscleSets,
            lastSets: then.sameMuscleSets,
            weight: s.weight,
          ),
        ],
      ),
    );
  }

  /// A bodyweight lift never done with added load climbs in reps, and an
  /// assisted one can't go past no assistance (docs/COACH.md § 16).
  static bool _hasNothingToAdd(
    CoachSuggestion s,
    List<_Session> sessions,
    CoachEquipment equipment,
  ) {
    final floor = equipment.minWeightKg;
    if (floor > 0 && sessions.every((x) => x.top.weightKg <= floor + 0.01)) {
      return true;
    }
    final ceiling = equipment.maxWeightKg;
    return ceiling != null && s.weightKg >= ceiling - 0.01;
  }

  /// After one of these the day isn't one to add weight for coming earlier.
  static const _asksForLess = {
    // The block has its own say on how heavy the week is.
    CoachReasonCode.blockWeek,
    CoachReasonCode.belowRange,
    CoachReasonCode.missedTwice,
    CoachReasonCode.missedEaseOff,
    CoachReasonCode.welcomeBack,
    CoachReasonCode.deloadDone,
    CoachReasonCode.deloadWeekDone,
    CoachReasonCode.readinessLighter,
    CoachReasonCode.readinessIgnored,
  };

  static CoachSuggestion _withReasons(
    CoachSuggestion s,
    List<CoachReason> extra,
  ) => CoachSuggestion(
    action: s.action,
    weight: s.weight,
    weightKg: s.weightKg,
    repsMin: s.repsMin,
    repsMax: s.repsMax,
    secondSetReps: s.secondSetReps,
    reasons: [...s.reasons, ...extra],
  );

  /// The load grid of the weights used in the last
  /// [CoachConfig.ladderWindowDays] before the latest of [sessions] (sorted).
  /// Those of a linear block are left out, as if it weren't there: it goes up
  /// several steps at a time, and the step is learned from the gaps.
  LoadGrid _grid(
    List<_Session> sessions,
    String unit,
    CoachEquipment equipment,
  ) {
    double toUnit(double kg) =>
        _round2(unit == 'lbs' ? kg * coachLbsPerKg : kg);
    final own = sessions.where((s) => !s.inBlock).toList();
    final usual = own.isEmpty ? sessions : own;
    final used = [
      for (final s in usual)
        if (calendarDaysBetween(s.date, usual.last.date) <=
            config.ladderWindowDays)
          for (final set in s.working) set.weightKg,
    ];
    final grid = LoadGrid.learn(
      usedWeights: used.map(toUnit),
      unit: unit,
      equipment: equipment,
    );
    if (!_steersPounds(grid)) return grid;
    return grid.inPounds(
      pounds: used.where(LoadGrid.loggedInPounds).map(toUnit),
      converted: used.where((kg) => !LoadGrid.loggedInPounds(kg)).map(toUnit),
    );
  }

  /// Whether a target of [grid] has to be a weight that pounds can load. Not
  /// for body weight plus or minus something, where only the something is
  /// loaded: [BodyLoad] sees to that.
  static bool _steersPounds(LoadGrid grid) =>
      grid.unit == 'lbs' &&
      grid.equipment.minWeightKg == 0 &&
      grid.equipment.maxWeightKg == null;

  /// [kg], a logged weight, as a target in the unit of [grid]. The same number
  /// in kilograms; in pounds, one that was logged in kilograms becomes a
  /// weight that can be loaded ("230.46 lb" can't).
  static double _toLoad(double kg, LoadGrid grid) {
    final weight = _round2(grid.unit == 'lbs' ? kg * coachLbsPerKg : kg);
    return !_steersPounds(grid) || LoadGrid.loggedInPounds(kg)
        ? weight
        : grid.nearest(weight);
  }

  /// The rating given to [session]'s workout, if any. Deloads are never
  /// rated: an easy deload is the point of it.
  CoachRating? _ratingOf(List<CoachFeedback> feedback, _Session session) {
    for (final f in feedback.reversed) {
      if (f.action != CoachAction.deload && _rates(f, session)) {
        return f.rating;
      }
    }
    return null;
  }

  /// By workout when both know theirs (two can share a day), else by day.
  static bool _rates(CoachFeedback f, _Session s) =>
      f.workoutSessionId != null && s.workoutSessionId != null
      ? f.workoutSessionId == s.workoutSessionId
      : calendarDaysBetween(f.date, s.date) == 0;

  /// Turns the recent ratings into one number from -2 to 2. Each rating is
  /// -1/0/1, plus [CoachConfig.loggedSignalWeight] when the top set at the
  /// rated weight landed above or below the target: "too hard" with every
  /// rep made counts for less, "about right" with reps missed leans easier.
  _Calibration _calibrate(
    List<CoachFeedback> feedback,
    List<_Session> sessions,
    double prior,
  ) {
    final c = config;
    final rated = feedback.where((f) => f.action != CoachAction.deload).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final recent = rated.take(c.feedbackWindow).toList();
    if (recent.isEmpty) {
      return prior == 0
          ? _Calibration.none
          : _Calibration(prior.clamp(-2.0, 2.0), 0, 0);
    }
    var sum = 0.0;
    var weights = 0.0;
    var weight = 1.0;
    for (final f in recent) {
      var signal = f.rating.value.toDouble();
      for (final s in sessions) {
        if (!_rates(f, s)) continue;
        final atWeight =
            (s.top.weightKg - f.weightKg).abs() <=
            math.max(0.3, f.weightKg * 0.01);
        if (atWeight && s.top.reps > f.repsMax) {
          signal += c.loggedSignalWeight;
        } else if (atWeight && s.top.reps < f.repsMin) {
          signal -= c.loggedSignalWeight;
        }
        break;
      }
      sum += weight * signal;
      weights += weight;
      weight *= c.feedbackDecay;
    }
    final confidence = math.min(1.0, recent.length / c.feedbackFullCount);
    final value = (2 * (sum / weights) * confidence + prior * (1 - confidence))
        .clamp(-2.0, 2.0);
    // What the lifter tapped, not the signal: the reason quotes it to them.
    final agreeing = value == 0
        ? 0
        : recent.where((f) => f.rating.value == value.sign).length;
    return _Calibration(value, recent.length, agreeing);
  }

  /// Drops non-working sets and fatigue fragments (sets under half the
  /// session's best reps), then picks the top set.
  _Session? _summarise(CoachExposure e) {
    final sets = e.sets.where((s) => s.weightKg > 0 && s.reps >= 1).toList();
    if (sets.isEmpty) return null;
    final maxReps = sets.map((s) => s.reps).reduce(math.max);
    final working = sets.where((s) => s.reps * 2 >= maxReps).toList();
    final topWeight = working.map((s) => s.weightKg).reduce(math.max);
    final topIndex = working.indexWhere((s) => s.weightKg == topWeight);
    CoachSet? second;
    for (var i = topIndex + 1; i < working.length; i++) {
      if ((working[i].weightKg - topWeight).abs() < 0.001) {
        second = working[i];
        break;
      }
    }
    return _Session(
      e.date,
      working[topIndex],
      second,
      working,
      e.workoutSessionId,
    );
  }

  /// [range] with the goal's bias applied (see [CoachConfig.rangeScale]).
  /// When its reps are totals of two sides, the bias works on half of them
  /// and the result is doubled back.
  RepRange _forGoal(RepRange range) {
    final c = config;
    final sides = range.bothSides ? 2 : 1;
    final side = range.hi / sides;
    var target = side * c.rangeScale;
    if (c.rangeMinHi != null && target < c.rangeMinHi!) {
      target = c.rangeMinHi!.toDouble();
    }
    if (c.rangeMaxHi != null && target > c.rangeMaxHi!) {
      target = c.rangeMaxHi!.toDouble();
    }
    if (target == side) return range;
    final hi = target.round();
    final lo = _bottomOf(hi);
    if (hi * sides == range.hi) return range;
    return RepRange(
      lo * sides,
      hi * sides,
      learned: range.learned,
      usualHi: range.hi,
      bothSides: range.bothSides,
    );
  }

  /// [CoachConfig.defaultRange], on each side with [bothSides].
  RepRange _defaultRange(bool bothSides) {
    final r = config.defaultRange;
    if (!bothSides) return r;
    return RepRange(r.lo * 2, r.hi * 2, learned: false, bothSides: true);
  }

  RepRange _learnRange(List<_Session> sessions, {required bool bothSides}) {
    final c = config;
    if (sessions.length < c.baselineExposures) return _defaultRange(bothSides);
    // The reps of a linear block are the block's, not the lifter's.
    final own = sessions.any((s) => s.inBlock)
        ? sessions.where((s) => !s.inBlock).toList()
        : sessions;
    if (own.length < c.baselineExposures) return _defaultRange(bothSides);
    final recent = own.length > c.rangeWindow
        ? own.sublist(own.length - c.rangeWindow)
        : own;
    final reps = [
      for (final s in recent)
        math.max(1, repsPerSide(s.top.reps, bothSides: bothSides)),
    ]..sort();
    final int rank = (c.rangePercentile * reps.length).ceil().clamp(
      1,
      reps.length,
    );
    final hi = reps[rank - 1];
    final lo = _bottomOf(hi);
    final sides = bothSides ? 2 : 1;
    return RepRange(
      lo * sides,
      hi * sides,
      learned: true,
      bothSides: bothSides,
    );
  }

  /// The bottom of a rep range that ends at [hi], on one side.
  static int _bottomOf(int hi) =>
      math.max(1, hi - math.max(2, (0.2 * hi).round()));

  /// The reps of a deload with the same weight as before: [lo], and at least
  /// two a side under the last set of [reps], or "2–3 in the tank" and "fewer
  /// reps" wouldn't be true.
  static int _easier(int lo, int reps, int sides) =>
      math.max(sides, math.min(lo, reps - 2 * sides));

  /// The reps a deload in [week] asks for after [sessions]: the bottom of the
  /// range or, while there is none yet, of the lift's own reps.
  int _easyReps(
    List<_Session> sessions,
    DeloadWindow week, {
    required bool repsBothSides,
  }) {
    if (sessions.length >= config.baselineExposures) {
      return _forGoal(_learnRange(sessions, bothSides: repsBothSides)).lo;
    }
    final reps = _beforeWeek(sessions, week).top.reps;
    return _bottomOf(math.max(1, repsPerSide(reps, bothSides: repsBothSides))) *
        (repsBothSides ? 2 : 1);
  }

  /// Whether session [i], in [week], was no more than a deload there asks for:
  /// [CoachConfig.deloadFraction] under the weight the plan built on, for the
  /// reps of [_easyReps], or the lightest there is for those of [_easier].
  /// More, in any set, is training.
  bool _asAsked(
    List<_Session> sessions,
    int i,
    DeloadWindow week, {
    required LoadGrid grid,
    required bool repsBothSides,
    required RepRange? own,
  }) {
    // As [analyze] builds on them: a one-off light session is left aside, two
    // in a row are the new normal.
    final last = sessions[i - 1];
    final from = last.deload
        ? _lastNonLight(sessions, i)
        : last.light && i > 1 && !sessions[i - 2].light
        ? sessions[i - 2]
        : last;
    if (from == null) return false;
    final weight = _toLoad(from.top.weightKg, grid);
    final asked = grid.down(weight, weight * (1 - config.deloadFraction));
    // When the lifter chose their range isn't known, so what either would
    // have asked for counts as easy.
    final easy = math.max(
      own?.lo ?? 0,
      _easyReps(sessions.sublist(0, i), week, repsBothSides: repsBothSides),
    );
    final s = sessions[i];
    return _toLoad(s.top.weightKg, grid) <= asked + 0.001 &&
        s.working.map((set) => set.reps).reduce(math.max) <=
            (asked < weight - 0.001
                ? easy
                : _easier(easy, from.top.reps, repsBothSides ? 2 : 1));
  }

  /// Whether [s] is a light session beside [before]: its top weight is well
  /// under theirs. With a range of the lifter's [own], and around a linear
  /// block, less weight can be what was asked for, so there the top set must
  /// be worth less too, its reps counted ([sides] is 2 when they count both).
  bool _isLight(
    _Session s,
    List<_Session> before, {
    required RepRange? own,
    required int sides,
  }) {
    bool under(double Function(_Session) of) =>
        of(s) <= config.lightSessionRatio * _median(before.map(of).toList());
    if (!under((x) => x.top.weightKg)) return false;
    if (own == null && !s.inBlock && !before.any((x) => x.inBlock)) return true;
    return under((x) => x.top.weightKg * (1 + x.top.reps / sides / 30));
  }

  /// The last of [sessions] before [week]. When the lift is new this week,
  /// its first: the ones after it were deloads already.
  static _Session _beforeWeek(List<_Session> sessions, DeloadWindow week) =>
      sessions.lastWhere(
        (s) => !week.contains(s.date),
        orElse: () => sessions.first,
      );

  /// Walks history oldest-first, marking light sessions, deloads, new bests,
  /// stalls and regressions. Returns the deload length in force at the end
  /// and the index where the last comparison window starts.
  ({int deloadLength, int windowStart}) _replay(
    List<_Session> sessions,
    List<DeloadWindow> deloadWeeks, {
    required LoadGrid grid,
    required bool repsBothSides,
    required RepRange? own,
  }) {
    final c = config;
    var start = 0; // first index of the current comparison window
    // Its sessions with a score that aren't light. They are in date order, so
    // what is recent is read from the end and not looked for among them all.
    final window = <_Session>[];
    var breakStart = 0; // first index after the last long break
    var deloadDone = 0;
    var deloadLength = 1;
    for (var i = 0; i < sessions.length; i++) {
      final s = sessions[i];
      // A break long enough to earn a "welcome back" cut also acts as a
      // deload: the comparison window starts again after it.
      if (i > 0 &&
          sessions[i - 1].daysTo(s) >
              math.max(
                c.shortBreakDays,
                2 * _usualGap(sessions.sublist(0, i)),
              )) {
        start = i;
        window.clear();
        breakStart = i;
        deloadDone = 0;
      } else if (i > 0 &&
          _restWeekBetween(deloadWeeks, sessions[i - 1].date, s.date)) {
        // Rested through a deload week, the lift starts afresh as well.
        start = i;
        window.clear();
        deloadDone = 0;
      }

      // Inside a deload week across lifts, a session is compared with the
      // ones before the week only, so its 2nd light session is light too, and
      // with no other deload, so a second week soon after sees the usual
      // weight. Outside one, only with the ones since the last long break:
      // coming back lighter is what the coach asked for, not a light session.
      final week = _windowOf(deloadWeeks, s.date);
      final from = week == null ? breakStart : 0;
      final before = [
        for (var j = i - 1; j >= from && (week != null || j >= i - 8); j--)
          if (week == null ||
              (!sessions[j].deload && !week.contains(sessions[j].date)))
            sessions[j],
      ].take(4).toList();
      if (before.length >= 2 &&
          (_isLight(s, before, own: own, sides: repsBothSides ? 2 : 1) ||
              // In a deload week also what the coach asked for that day. The
              // usual weight is behind a lift that has just gone up, and
              // there may be nothing lighter to load (body weight, an empty
              // bar): then it's the reps that say it was easy.
              week != null &&
                  _asAsked(
                    sessions,
                    i,
                    week,
                    grid: grid,
                    repsBothSides: repsBothSides,
                    own: own,
                  ))) {
        s.light = true;
        final prev = i > 0 ? sessions[i - 1] : null;
        // Inside a deload week every light session is a deload, due or
        // not, and the window restarts after it.
        if (week != null) {
          s.deload = true;
          s.plannedUntil = week.end;
          s.plannedAfterFlag =
              prev != null && prev.deload && prev.plannedUntil == week.end
              ? prev.plannedAfterFlag
              : _lastNonLight(sessions, i)?.flagged ?? false;
          start = i + 1;
          window.clear();
          continue;
        }
        final continuing =
            prev != null && prev.deload && deloadDone < deloadLength;
        final due = _lastNonLight(sessions, i)?.flagged ?? false;
        if (continuing || (due && !(prev?.deload ?? false))) {
          if (!continuing) {
            deloadDone = 0;
            deloadLength = _deloadLengthAt(sessions, i);
          }
          s.deload = true;
          deloadDone++;
          if (deloadDone >= deloadLength) {
            start = i + 1;
            window.clear();
          }
        }
        continue;
      }

      double? priorBest;
      for (final p in window.reversed) {
        if (p.daysTo(s) > c.bestWindowDays) break;
        if (priorBest == null || p.score! > priorBest) priorBest = p.score;
      }
      // The first session of a window is the baseline: neither a best nor
      // a step towards a stall.
      final baseline = priorBest == null;
      s.newBest =
          !baseline &&
          s.score != null &&
          s.score! > priorBest * (1 + c.newBestMargin);
      final prevCounted = _lastNonLight(sessions, i);
      final prevInWindow =
          prevCounted != null && sessions.indexOf(prevCounted) >= start;
      s.stallCount = s.newBest || baseline
          ? 0
          : (prevInWindow ? prevCounted.stallCount : 0) + 1;
      // Stall: the recent block is no better than the block before it.
      final scoredBefore = window.length;
      if (s.score != null) {
        window.add(s);
        final block = math.max(
          c.stallExposures,
          window.reversed.takeWhile((p) => p.daysTo(s) < c.stallDays).length,
        );
        if (window.length >= 2 * block) {
          double best(int from, int to) =>
              window.sublist(from, to).map((p) => p.score!).reduce(math.max);
          final middle = window.length - block;
          // A new best now beats a better one that has aged out of the window.
          s.stalled =
              !s.newBest &&
              best(middle, window.length) <=
                  best(middle - block, middle) * (1 + c.newBestMargin);
        }
      }

      // Regression: this and the previous counted session both clearly
      // below the best of the weeks before them.
      if (prevInWindow && s.score != null && prevCounted.score != null) {
        _Session? ref;
        for (final p in window.take(scoredBefore).toList().reversed) {
          if (p.daysTo(prevCounted) > c.regressionWindowDays) break;
          if (identical(p, prevCounted)) continue;
          // The first of equals, as reading from the start would find.
          if (ref == null || p.score! >= ref.score!) ref = p;
        }
        // Regression means doing worse at the same weight. Lighter sessions
        // score lower by design, and a failed attempt at a heavier weight is
        // handled by the rep rules.
        final refWeight = ref?.top.weightKg ?? 0;
        final otherWeight =
            (s.top.weightKg - refWeight).abs() > 0.001 ||
            (prevCounted.top.weightKg - refWeight).abs() > 0.001;
        if (ref != null && !otherWeight) {
          final worst = math.max(s.score!, prevCounted.score!);
          final drop = 1 - worst / ref.score!;
          if (drop >= c.regressionDrop) {
            s.regressed = true;
            s.regressionPercent = drop;
          }
        }
      }
      s.flagged = s.stalled || s.regressed;
    }
    return (deloadLength: deloadLength, windowStart: start);
  }

  /// The dates of [history]'s light sessions (the rule [analyze] uses) that
  /// could belong to a deload week across lifts: none of the sessions they
  /// are compared with sits behind a break, because the weeks of ramping
  /// back after a layoff are light too and are not a deload.
  /// [ownReps] and [blocks] as in [analyze].
  List<DateTime> lightSessionDates(
    List<CoachExposure> history, {
    bool repsBothSides = false,
    OwnReps? ownReps,
    List<LinearBlock> blocks = const [],
  }) {
    final c = config;
    final own = ownReps == null
        ? null
        : RepRange.chosen(ownReps, bothSides: repsBothSides);
    final sessions = <_Session>[];
    final sorted = [...history]..sort((a, b) => a.date.compareTo(b.date));
    for (final e in sorted) {
      final s = _summarise(e);
      if (s != null) sessions.add(s);
    }
    _markBlocks(sessions, blocks);
    final dates = <DateTime>[];
    for (var i = 1; i < sessions.length; i++) {
      final compared = [for (var j = i - 1; j >= 0 && j >= i - 8; j--) j]
          .take(4)
          .toList();
      if (compared.length < 2) continue;
      if (!_isLight(
        sessions[i],
        [for (final j in compared) sessions[j]],
        own: own,
        sides: repsBothSides ? 2 : 1,
      )) {
        continue;
      }
      final breakDays = math.max(
        c.shortBreakDays,
        2 * _usualGap(sessions.sublist(0, i)),
      );
      var afterBreak = false;
      for (var j = compared.last; j < i; j++) {
        if (sessions[j].daysTo(sessions[j + 1]) > breakDays) {
          afterBreak = true;
        }
      }
      if (!afterBreak) dates.add(sessions[i].date);
    }
    return dates;
  }

  /// The sessions of one lift's [history] whose strength can be compared
  /// across [contexts] (by workout id): not the light ones, nor any in
  /// [deloadWeeks].
  List<ContextSession> contextSessions({
    required int exerciseId,
    required List<CoachExposure> history,
    required Map<int, WorkoutContext> contexts,
    List<DeloadWindow> deloadWeeks = const [],
    bool repsBothSides = false,
    OwnReps? ownReps,
    List<LinearBlock> blocks = const [],
  }) {
    final light = lightSessionDates(
      history,
      repsBothSides: repsBothSides,
      ownReps: ownReps,
      blocks: blocks,
    ).toSet();
    return [
      for (final e in history)
        if (contexts[e.workoutSessionId] case final context?)
          if (!light.contains(e.date) && _windowOf(deloadWeeks, e.date) == null)
            ContextSession(
              exerciseId: exerciseId,
              date: e.date,
              sets: e.sets,
              context: context,
              repsBothSides: repsBothSides,
            ),
    ];
  }

  /// One lift's [history] for [ReadinessModel.performances]: without what
  /// was lifted in [deloadWeeks], and its light sessions marked.
  List<ReadinessSession> readinessSessions({
    required int exerciseId,
    required List<CoachExposure> history,
    List<DeloadWindow> deloadWeeks = const [],
    bool repsBothSides = false,
    OwnReps? ownReps,
    List<LinearBlock> blocks = const [],
  }) {
    final light = lightSessionDates(
      history,
      repsBothSides: repsBothSides,
      ownReps: ownReps,
      blocks: blocks,
    ).toSet();
    return [
      for (final e in history)
        if (_windowOf(deloadWeeks, e.date) == null)
          ReadinessSession(
            workoutId: e.workoutSessionId!,
            exerciseId: exerciseId,
            date: e.date,
            sets: e.sets,
            repsBothSides: repsBothSides,
            light: light.contains(e.date),
          ),
    ];
  }

  /// The top set of every session of [history] that counts as one, oldest
  /// first, as [analyze] sees them.
  List<DatedTopSet> topSets(List<CoachExposure> history) => [
    for (final e in [...history]..sort((a, b) => a.date.compareTo(b.date)))
      if (_summarise(e) case final s?) (date: s.date, set: s.top),
  ];

  static DeloadWindow? _windowOf(List<DeloadWindow> windows, DateTime d) {
    for (final w in windows) {
      if (w.contains(d)) return w;
    }
    return null;
  }

  /// Whether a deload week of at least [minDeloadDays] days (one ended early
  /// is shorter) went by whole between two dates, neither in it.
  static bool _restWeekBetween(
    List<DeloadWindow> windows,
    DateTime from,
    DateTime to,
  ) => windows.any(
    (w) =>
        from.isBefore(w.start) &&
        !to.isBefore(w.end) &&
        calendarDaysBetween(w.start, w.end) >= minDeloadDays,
  );

  /// Days of a deload week left after today; [end] is the first day after
  /// the week.
  static int _daysLeft(DateTime now, DateTime end) =>
      math.max(0, calendarDaysBetween(now, end) - 1);

  /// One deload session for exercises trained about weekly or less, two for
  /// anything more frequent: roughly a week either way.
  int _deloadLengthAt(List<_Session> sessions, int index) {
    if (index == 0) return 1;
    final ref = sessions[index - 1].date;
    var count = 0;
    for (
      var j = index - 1;
      j >= 0 && calendarDaysBetween(sessions[j].date, ref) < 28;
      j--
    ) {
      count++;
    }
    return count > 4 ? 2 : 1;
  }

  double _preDeloadWeight(List<_Session> sessions) {
    for (var i = sessions.length - 1; i >= 0; i--) {
      if (!sessions[i].light) return sessions[i].top.weightKg;
    }
    return sessions.first.top.weightKg;
  }

  _Session? _lastNonLight(List<_Session> sessions, int before) {
    for (var j = before - 1; j >= 0; j--) {
      if (!sessions[j].light) return sessions[j];
    }
    return null;
  }

  /// Median days between the last few sessions.
  int _usualGap(List<_Session> sessions) {
    final gaps = <double>[
      for (var i = math.max(1, sessions.length - 8); i < sessions.length; i++)
        sessions[i - 1].daysTo(sessions[i]).toDouble(),
    ];
    return gaps.isEmpty ? 0 : _median(gaps).round();
  }

  static double _median(List<double> xs) {
    final s = [...xs]..sort();
    final m = s.length ~/ 2;
    return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
  }

  static double _round2(double v) => (v * 100).roundToDouble() / 100;
}
