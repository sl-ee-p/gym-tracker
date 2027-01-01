import 'dart:math' as math;

import 'coach_models.dart';
import 'load_grid.dart';

/// Every tunable threshold of the in-workout layer, so the `--sets` mode of
/// `tool/coach_backtest.dart` can try variants. The defaults are the rules
/// in docs/COACH.md § 10.
class NextSetConfig {
  const NextSetConfig({
    this.fatigueWindow = 12,
    this.minDropSamples = 3,
    this.fallbackDrop = 1,
    this.fallbackDropHighReps = 2,
    this.highReps = 12,
    this.predictedSlack = 1,
    this.bigMiss = 4,
    this.epleySteps = false,
    this.maxDropFraction = 0.2,
    this.honestTargets = true,
    this.decideOnPrediction = true,
    this.failedHolds = true,
    this.useRpe = true,
    this.defaultRpe = 9,
    this.easyRpeGap = 2,
    this.hardRpeGap = 1,
    this.minRpeSamples = 3,
    this.setCountWindow = 8,
    this.defaultSetCount = 3,
  });

  /// The fatigue model learns from this many recent sessions.
  final int fatigueWindow;

  /// Sessions needed before a set position's drop counts as learned.
  final int minDropSamples;

  /// Drop per set without enough history: [fallbackDrop], or
  /// [fallbackDropHighReps] once the set had more than [highReps] reps.
  final double fallbackDrop;
  final double fallbackDropHighReps;
  final int highReps;

  /// Under the bottom of the range, the weight still holds while the
  /// predicted reps are at most this many short of it.
  final int predictedSlack;

  /// Missing the bottom of the range by this many reps or more takes two
  /// steps off instead of one.
  final int bigMiss;

  /// Step down to the heaviest weight where the bottom of the range is
  /// predicted (Epley), instead of a fixed one or two steps.
  final bool epleySteps;

  /// With [epleySteps], never more than about this fraction lighter.
  final double maxDropFraction;

  /// Targets are the predicted reps even when that is under the bottom of
  /// the range; off, they never ask for less than the bottom (the A3 table
  /// as first written).
  final bool honestTargets;

  /// Go lighter whenever the next set is predicted to fall under the range
  /// (by more than [predictedSlack]), even after a set inside it; off, only
  /// a set under the range can lead to a lighter weight.
  final bool decideOnPrediction;

  /// A failed set after a good one today is taken as an off set (a short
  /// rest, a lost groove): the weight holds, the rest is longer, and the
  /// target comes from the last good set. Off, it is two steps lighter.
  final bool failedHolds;
  final bool useRpe;

  /// The lifter's usual RPE when they have logged too few.
  final double defaultRpe;

  /// An RPE this far under the lifter's usual for that set is easy...
  final double easyRpeGap;

  /// ...and this far over it is hard.
  final double hardRpeGap;
  final int minRpeSamples;

  /// The usual number of sets is the median of this many recent sessions.
  final int setCountWindow;

  /// Sets assumed without any history.
  final int defaultSetCount;
}

/// Sets that count at all: weight and at least one full rep.
List<CoachSet> validSets(Iterable<CoachSet> sets) => [
  for (final s in sets)
    if (s.weightKg > 0 && s.reps >= 1) s,
];

/// What an exercise's history says about the sets within one session: the
/// typical rep drop from one set to the next at the same weight, the usual
/// RPE at each set, and the usual number of sets. Fragments (sets under
/// half the session's best reps) never count as a drop.
class FatigueModel {
  FatigueModel._(
    this._drops,
    this._rpe,
    this._overallRpe,
    this.usualSets,
    this.setsLearned,
    this._config,
    this._sides, [
    this._targetRpe,
  ]);

  /// [sides] is 2 when the logged reps are totals of both sides.
  factory FatigueModel.learn(
    List<CoachExposure> history,
    NextSetConfig config, {
    int sides = 1,
  }) {
    final sorted = [...history]..sort((a, b) => a.date.compareTo(b.date));
    final recent = sorted.length > config.fatigueWindow
        ? sorted.sublist(sorted.length - config.fatigueWindow)
        : sorted;
    final drops = <int, List<double>>{};
    final rpe = <int, List<double>>{};
    final allRpe = <double>[];
    final counts = <double>[];
    for (final e in recent) {
      final sets = validSets(e.sets);
      if (sets.isEmpty) continue;
      counts.add(sets.length.toDouble());
      final maxReps = sets.map((s) => s.reps).reduce(math.max);
      bool fragment(CoachSet s) => s.reps * 2 < maxReps;
      for (var i = 0; i < sets.length; i++) {
        final s = sets[i];
        if (s.rpe != null) {
          rpe.putIfAbsent(i, () => []).add(s.rpe!);
          allRpe.add(s.rpe!);
        }
        if (i + 1 == sets.length) continue;
        final next = sets[i + 1];
        if (!fragment(s) &&
            !fragment(next) &&
            (next.weightKg - s.weightKg).abs() < 0.001) {
          drops.putIfAbsent(i, () => []).add((s.reps - next.reps).toDouble());
        }
      }
    }
    List<double?> byPosition(Map<int, List<double>> samples, int min) {
      if (samples.isEmpty) return const [];
      final last = samples.keys.reduce(math.max);
      return [
        for (var i = 0; i <= last; i++)
          (samples[i]?.length ?? 0) >= min ? _median(samples[i]!) : null,
      ];
    }

    final setCounts = counts.length > config.setCountWindow
        ? counts.sublist(counts.length - config.setCountWindow)
        : counts;
    return FatigueModel._(
      byPosition(drops, config.minDropSamples),
      byPosition(rpe, config.minRpeSamples),
      allRpe.length >= config.minRpeSamples ? _median(allRpe) : null,
      setCounts.isEmpty
          ? config.defaultSetCount
          : math.max(1, _median(setCounts).round()),
      counts.length >= config.minDropSamples,
      config,
      sides,
    );
  }

  /// Learned drop per set position (0 = set 1 to set 2), null if unknown.
  final List<double?> _drops;
  final List<double?> _rpe;
  final double? _overallRpe;
  final NextSetConfig _config;
  final int _sides;

  /// The effort the lifter aims for, in place of the one they usually log.
  final double? _targetRpe;

  /// The lifter's usual number of working sets for the exercise.
  final int usualSets;
  final bool setsLearned;

  /// This model with [sets] planned (a template's set count, plan 4 T3) in
  /// place of the learned usual. Nothing else changes.
  FatigueModel withPlannedSets(int sets) => FatigueModel._(
    _drops,
    _rpe,
    _overallRpe,
    sets,
    true,
    _config,
    _sides,
    _targetRpe,
  );

  /// This model for a lifter who aims for an effort of [rpe] on every set
  /// (docs/COACH.md § 21). Nothing else changes.
  FatigueModel withTargetRpe(double rpe) => FatigueModel._(
    _drops,
    _rpe,
    _overallRpe,
    usualSets,
    setsLearned,
    _config,
    _sides,
    rpe,
  );

  /// Reps expected to be lost from set [index] (0-based) to the next one at
  /// the same weight, after a set of [reps]. A position without enough
  /// history borrows the nearest learned one before it.
  double dropAfter(int index, int reps) {
    for (var j = math.min(index, _drops.length - 1); j >= 0; j--) {
      final d = _drops[j];
      if (d != null) return math.max(0, d);
    }
    return _sides *
        (reps > _config.highReps * _sides
            ? _config.fallbackDropHighReps
            : _config.fallbackDrop);
  }

  bool dropLearnedAt(int index) {
    for (var j = math.min(index, _drops.length - 1); j >= 0; j--) {
      if (_drops[j] != null) return true;
    }
    return false;
  }

  /// The RPE the lifter usually logs for set [index] (0-based), or the one
  /// they aim for.
  double usualRpeAt(int index) =>
      _targetRpe ??
      (index < _rpe.length ? _rpe[index] : null) ??
      _overallRpe ??
      _config.defaultRpe;

  static double _median(List<double> xs) {
    final s = [...xs]..sort();
    final m = s.length ~/ 2;
    return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
  }
}

enum _Effort { easy, normal, hard }

typedef _Target = ({double weight, int reps, int? second});

/// Re-plans the next working set from what the sets so far today actually
/// got (docs/COACH.md § 10). Pure and stateless: the advice for set k+1 is
/// replayed from the session plan through every set logged so far, so it
/// knows what each set was asked for and survives edits and deletes.
class NextSetPlanner {
  const NextSetPlanner([this.config = const NextSetConfig()]);

  final NextSetConfig config;

  /// [today] are today's working sets of the exercise in logged order,
  /// warm-ups already dropped. [grid] is the session's load grid from
  /// [history]. [rating] is today's rating of the plan, if any. Null when
  /// there is no set yet (the session suggestion applies), on deloads, and
  /// when the coach has no suggestion for the exercise.
  NextSetAdvice? plan({
    required CoachReport report,
    required List<CoachSet> today,
    required List<CoachExposure> history,
    required LoadGrid grid,
    CoachRating? rating,
    int? plannedSets,
    double? targetRpe,
  }) {
    final s = report.suggestion;
    if (s == null || s.action == CoachAction.deload) return null;
    final sets = validSets(today);
    if (sets.isEmpty) return null;
    final unit = report.unit;
    // Today's weights were loaded, and the plan's weight is one the session
    // rules already treat as loadable.
    final g = grid.including([
      s.weight,
      for (final x in sets) _toUnit(x.weightKg, unit),
    ]);
    // Before the range is learned it is the default 8-12, which says
    // nothing about this lift; the baseline target is a better anchor.
    final int hi = report.range.learned
        ? math.max(report.range.hi, s.repsMax)
        : s.repsMax;
    // Reps counting both sides are planned per side, like the range.
    final sides = report.range.bothSides ? 2 : 1;
    final int side = hi ~/ sides;
    final int sideLo = math.max(1, side - math.max(2, (0.2 * side).round()));
    final lo = report.range.learned ? report.range.lo : sideLo * sides;
    var learned = FatigueModel.learn(history, config, sides: sides);
    if (targetRpe != null) learned = learned.withTargetRpe(targetRpe);
    final session = _Session(
      config: config,
      model: plannedSets != null && plannedSets > 0
          ? learned.withPlannedSets(plannedSets)
          : learned,
      fromTemplate: plannedSets != null && plannedSets > 0,
      grid: g,
      unit: unit,
      lo: lo,
      hi: hi,
      sides: sides,
      planWeight: s.weight,
      rating: rating,
      cautious:
          s.action == CoachAction.stepBack ||
          s.action == CoachAction.resume ||
          s.reasons.any(
            (r) =>
                r.code == CoachReasonCode.welcomeBack ||
                r.code == CoachReasonCode.readinessLighter ||
                r.code == CoachReasonCode.contextLighter,
          ),
    );

    _Target target = (
      weight: s.weight,
      reps: s.repsMin,
      second: s.secondSetReps,
    );
    var steppedUp = false;
    late NextSetAdvice advice;
    for (var k = 0; k < sets.length; k++) {
      advice = session.advise(k, sets, target, steppedUp: steppedUp);
      steppedUp = steppedUp || advice.action == NextSetAction.stepUp;
      target = (weight: advice.weight, reps: advice.repsMin, second: null);
    }
    return advice;
  }
}

class _Session {
  _Session({
    required this.config,
    required this.model,
    required this.grid,
    required this.unit,
    required this.lo,
    required this.hi,
    required this.sides,
    required this.planWeight,
    required this.rating,
    required this.cautious,
    this.fromTemplate = false,
  });

  final NextSetConfig config;
  final FatigueModel model;

  /// [model]'s set count is the template's, not the learned usual.
  final bool fromTemplate;
  final LoadGrid grid;
  final String unit;
  final int lo;
  final int hi;

  /// 2 when reps are totals of both sides: a rep of slack, a rep more or
  /// less is then one on each side.
  final int sides;

  /// The session plan's weight, which [rating] is about.
  final double planWeight;
  final CoachRating? rating;

  /// The plan was a cautious cut (step back, after a deload, welcome back,
  /// a low readiness day, a late place in the workout).
  final bool cautious;

  /// The advice for the set after today's (0-based) [k]th of [sets], which
  /// was asked for [target].
  NextSetAdvice advise(
    int k,
    List<CoachSet> sets,
    _Target target, {
    required bool steppedUp,
  }) {
    final set = sets[k];
    final w0 = _toUnit(set.weightKg, unit);
    final a = set.reps;
    // What this set was asked for, if it was done at the advised weight.
    final planned = (w0 - target.weight).abs() < 0.01 ? target.reps : null;
    final missed = planned != null && a < planned - sides;
    final effort = _effort(k, set);
    final drop = model.dropAfter(k, a);
    final p = _whole(a - drop - (effort == _Effort.hard ? sides : 0));
    final reasons = <SetReason>[
      if (k + 1 >= model.usualSets)
        SetReason(SetReasonCode.plannedSetsDone, sets: model.usualSets),
    ];

    NextSetAdvice make(
      NextSetAction action,
      double w,
      int repsMin,
      int? repsMax,
      NextSetRest rest,
    ) => NextSetAdvice(
      setNumber: k + 2,
      action: action,
      weight: w,
      weightKg: unit == 'lbs' ? w / coachLbsPerKg : w,
      repsMin: repsMin,
      repsMax: repsMax,
      rest: rest,
      plannedSets: model.usualSets,
      plannedByTemplate: fromTemplate,
      typicalDrop: drop,
      dropLearned: model.dropLearnedAt(k),
      reasons: List.unmodifiable(reasons),
    );

    // Never ask again, at the same weight, for what was just missed by
    // more than a rep.
    int held(int reps) =>
        math.max(sides, missed ? math.min(reps, planned - sides) : reps);

    NextSetAdvice lighter(int steps) {
      final w = _lighter(w0, p, steps);
      if (w == null) {
        return make(NextSetAction.hold, w0, held(p), null, NextSetRest.long);
      }
      reasons.add(
        SetReason(SetReasonCode.setStepDown, weight: w, step: _round2(w0 - w)),
      );
      final at = _repsAt(w0, p, w);
      final reps = config.honestTargets
          ? math.max(sides, math.min(at, hi))
          : at.clamp(lo, hi);
      return make(NextSetAction.stepDown, w, reps, hi, NextSetRest.long);
    }

    final tooHard = SetReason(
      SetReasonCode.setTooHard,
      reps: a,
      target: planned ?? lo,
    );
    final bigMiss = a <= lo - config.bigMiss * sides;
    if (_isFailed(k, set)) {
      reasons
        ..add(tooHard)
        ..add(SetReason(SetReasonCode.setFailed, reps: a));
      final good = config.failedHolds ? _lastGood(sets, k) : null;
      if (good != null) {
        final (j, g) = good;
        final pj = _whole(g.reps - model.dropAfter(j, g.reps));
        final wg = _toUnit(g.weightKg, unit);
        final at = math.min(_repsAt(wg, pj, w0), hi);
        // A jump that was too big is not an off set: back to what worked.
        if (wg < w0 - 0.001 && at < lo - config.predictedSlack * sides) {
          reasons.add(
            SetReason(
              SetReasonCode.setStepDown,
              weight: wg,
              step: _round2(w0 - wg),
            ),
          );
          final reps = math.max(sides, math.min(pj, hi));
          return make(NextSetAction.stepDown, wg, reps, hi, NextSetRest.long);
        }
        final t = config.honestTargets ? at : math.max(lo, at);
        return make(NextSetAction.hold, w0, held(t), null, NextSetRest.long);
      }
      return lighter(2);
    }
    if (a < lo) {
      reasons.add(tooHard);
      if (p >= lo - config.predictedSlack * sides) {
        return make(NextSetAction.hold, w0, held(p), null, NextSetRest.long);
      }
      return lighter(bigMiss || effort == _Effort.hard ? 2 : 1);
    }
    if (missed) reasons.add(tooHard);

    if (a >= hi && effort == _Effort.easy) {
      reasons.add(SetReason(SetReasonCode.setFeltEasy, reps: a, target: hi));
      // Weight only goes up mid-session to undo a cautious cut, once.
      final up = cautious && !steppedUp ? grid.up(w0) : w0;
      if (up > w0 + 0.001) {
        reasons.add(SetReason(SetReasonCode.setStepUp, weight: up));
        return make(NextSetAction.stepUp, up, lo, hi, NextSetRest.normal);
      }
      return make(NextSetAction.hold, w0, held(hi), null, NextSetRest.short);
    }

    final hard = effort == _Effort.hard;
    var t = config.honestTargets ? p : math.max(lo, p);
    final second = target.second;
    if (k == 0 && second != null && planned != null && a >= planned) {
      t = held(math.max(t, second));
      reasons.add(SetReason(SetReasonCode.setOnPlan, target: t));
      return make(
        NextSetAction.hold,
        w0,
        t,
        null,
        hard ? NextSetRest.long : NextSetRest.normal,
      );
    }
    if (config.decideOnPrediction && p < lo - config.predictedSlack * sides) {
      if (!missed) {
        reasons.add(
          SetReason(
            SetReasonCode.setFatigueExpected,
            reps: a,
            target: math.max(sides, p),
          ),
        );
      }
      return lighter(1);
    }
    t = held(t);
    reasons.add(
      SetReason(
        hard ? SetReasonCode.setFeltHard : SetReasonCode.setFatigueExpected,
        reps: a,
        target: t,
      ),
    );
    return make(
      NextSetAction.hold,
      w0,
      t,
      null,
      hard || missed ? NextSetRest.long : NextSetRest.normal,
    );
  }

  /// The last set before [k] that didn't fail, with its index.
  (int, CoachSet)? _lastGood(List<CoachSet> sets, int k) {
    for (var j = k - 1; j >= 0; j--) {
      if (!_isFailed(j, sets[j])) return (j, sets[j]);
    }
    return null;
  }

  /// Under half the bottom of the range, or far under it and hard.
  bool _isFailed(int k, CoachSet set) =>
      2 * set.reps < lo ||
      (_effort(k, set) == _Effort.hard &&
          set.reps <= lo - config.bigMiss * sides);

  /// RPE against the lifter's own usual for that set: someone who always
  /// logs 10 isn't grinding when they log 10. Without an RPE, today's
  /// rating stands in, for the first set and any other at the weight it
  /// rated.
  _Effort _effort(int k, CoachSet set) {
    final rpe = config.useRpe ? set.rpe : null;
    if (rpe == null) {
      final aboutThis =
          k == 0 || (_toUnit(set.weightKg, unit) - planWeight).abs() < 0.01;
      if (!aboutThis) return _Effort.normal;
      return switch (rating) {
        CoachRating.tooEasy => _Effort.easy,
        CoachRating.tooHard => _Effort.hard,
        _ => _Effort.normal,
      };
    }
    final usual = model.usualRpeAt(k);
    if (rpe <= usual - config.easyRpeGap) return _Effort.easy;
    if (rpe >= usual + config.hardRpeGap) return _Effort.hard;
    return _Effort.normal;
  }

  /// A loadable weight [steps] steps under [w0] (with [NextSetConfig.
  /// epleySteps], as many as the bottom of the range needs), or fewer steps
  /// when the grid ends first. Null when nothing is lighter (an empty bar,
  /// the lightest dumbbell).
  double? _lighter(double w0, int p, int steps) {
    var n = steps;
    if (config.epleySteps) {
      final ideal = w0 * (1 + p / sides / 30) / (1 + lo / sides / 30);
      final needed = ((w0 - ideal) / grid.step - 1e-9).ceil();
      final most = math.max(
        steps,
        (w0 * config.maxDropFraction / grid.step + 1e-9).floor(),
      );
      n = needed.clamp(steps, most);
    }
    for (; n >= 1; n--) {
      final w = grid.down(w0, w0 - n * grid.step);
      if (w > 0 && w < w0 - 0.001) return w;
    }
    return null;
  }

  /// Reps the lifter can do at [w] when they could do [p] at [w0] (Epley,
  /// on each side).
  int _repsAt(double w0, int p, double w) =>
      _roundDown(30 * (w0 * (1 + p / sides / 30) / w - 1)) * sides;

  /// [reps] as a target: whole, and the same on both sides.
  int _whole(double reps) => _roundDown(reps / sides) * sides;
}

/// Nearest whole rep, ties going to the lower one.
int _roundDown(double x) => (x - 0.5 - 1e-9).ceil();

double _toUnit(double kg, String unit) =>
    _round2(unit == 'lbs' ? kg * coachLbsPerKg : kg);

double _round2(double v) => (v * 100).roundToDouble() / 100;
