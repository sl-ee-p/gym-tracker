import 'dart:math' as math;

import 'coach_models.dart';
import 'load_grid.dart';
import 'progression_engine.dart' show CoachConfig;
import 'today_plan.dart' show calendarDaysBetween;

/// One logged body weight, in kg.
typedef BodyWeightEntry = ({DateTime date, double kg});

/// Lets the coach steer bodyweight and assisted lifts (docs/COACH.md § 16)
/// without touching its rules: the history goes into [ProgressionEngine]
/// as *effective load* (body weight + added, or body weight − assistance),
/// and what comes out goes back to what the lifter logs.
///
/// One body weight, [bodyWeightKg], is used for the whole history: the one
/// nearest the plan's date. Per-session body weights would make a 1 kg
/// swing on the scale read as a lighter or heavier set, which the rules
/// would take for a stall, a light session or a new best. So the rules see
/// exactly the logged changes, shifted by a constant, and the step ladder
/// (learned from gaps between weights) is the logged one.
///
/// External lifts never come here, so their reports can't move.
class BodyLoad {
  const BodyLoad({
    required this.type,
    required this.bodyWeightKg,
    required this.unit,
    this.usedAddedLoad = false,
    this.repCap = 15,
  }) : assert(type != LoadType.external);

  /// The adapter for an exercise of [type] whose logged history is
  /// [history], or null when the engine should see the history as logged:
  /// an external lift, or no known body weight.
  static BodyLoad? of(
    LoadType type, {
    required List<CoachExposure> history,
    required double? bodyWeightKg,
    required String unit,
    required CoachConfig config,
    OwnReps? ownReps,
  }) {
    if (type == LoadType.external || bodyWeightKg == null) return null;
    if (bodyWeightKg <= 0) return null;
    return BodyLoad(
      type: type,
      bodyWeightKg: bodyWeightKg,
      unit: unit,
      usedAddedLoad:
          type == LoadType.bodyweight &&
          history.any((e) => e.sets.any((s) => s.weightKg >= placeholderKg)),
      // A range the lifter chose ends where they said (§ 21).
      repCap: ownReps?.hi ?? config.bodyweightRepCap,
    );
  }

  /// [logged] (oldest first) on effective load, for the rules that look
  /// across lifts: deload weeks (docs/COACH.md § 13) and the check-in
  /// calibration (§ 14). The body weight is the one at its last session, so
  /// a later weigh-in can't change a past verdict. An external lift comes
  /// back as it is; null without a body weight, as nothing can be compared.
  static List<CoachExposure>? acrossLifts(
    LoadType type,
    List<CoachExposure> logged,
    Iterable<BodyWeightEntry> bodyWeights, {
    double? fallbackKg,
  }) {
    if (type == LoadType.external || logged.isEmpty) return logged;
    final kg = bodyWeightAt(
      logged.last.date,
      bodyWeights,
      fallbackKg: fallbackKg,
    );
    if (kg == null || kg <= 0) return null;
    return BodyLoad(
      type: type,
      bodyWeightKg: kg,
      unit: 'kg',
    ).historyToEngine(logged);
  }

  /// Below this a bodyweight lift's logged weight is a placeholder for
  /// "none" (the owner logged pull-ups as 0.1 kg), as in the engine's
  /// `minRealWeightKg`.
  static const double placeholderKg = 1;

  /// The kg of [bodyWeightEntryAt], otherwise [fallbackKg].
  static double? bodyWeightAt(
    DateTime at,
    Iterable<BodyWeightEntry> entries, {
    double? fallbackKg,
    int windowDays = 14,
  }) =>
      bodyWeightEntryAt(at, entries, windowDays: windowDays)?.kg ?? fallbackKg;

  /// The entry nearest [at] within [windowDays]; otherwise the latest one
  /// up to [at]; otherwise the nearest at all; null without any.
  static BodyWeightEntry? bodyWeightEntryAt(
    DateTime at,
    Iterable<BodyWeightEntry> entries, {
    int windowDays = 14,
  }) {
    BodyWeightEntry? nearest;
    BodyWeightEntry? latestBefore;
    Duration gap(BodyWeightEntry e) => e.date.difference(at).abs();
    for (final e in entries) {
      if (e.kg <= 0) continue;
      if (nearest == null || gap(e) < gap(nearest)) nearest = e;
      if (!e.date.isAfter(at) &&
          (latestBefore == null || e.date.isAfter(latestBefore.date))) {
        latestBefore = e;
      }
    }
    if (nearest != null &&
        calendarDaysBetween(nearest.date, at).abs() <= windowDays) {
      return nearest;
    }
    return latestBefore ?? nearest;
  }

  final LoadType type;
  final double bodyWeightKg;
  final String unit;

  /// A bodyweight lift that was ever logged with added load: reaching the
  /// top of the range adds weight, like any lift. Without, reps climb
  /// first, up to [repCap] (a side, when the reps count both).
  final bool usedAddedLoad;
  final int repCap;

  bool get _assisted => type == LoadType.assisted;

  /// The load grid of an effective load: a barbell's plates don't apply to
  /// body weight, so the ladder is the lifter's own logged steps, and
  /// nothing is lighter than the body with nothing added.
  CoachEquipment get equipment => _assisted
      ? CoachEquipment.stack(maxWeightKg: bodyWeightKg)
      : CoachEquipment.stack(minWeightKg: bodyWeightKg);

  /// What the engine sees for a logged weight, in kg.
  double engineKg(double loggedKg) => _assisted
      ? bodyWeightKg - loggedKg
      : bodyWeightKg + (loggedKg < placeholderKg ? 0 : loggedKg);

  /// The logged weight (added load or assistance) for an engine weight, in
  /// kg; never below 0.
  double loggedKg(double engineKg) => math.max(
    0,
    _round2(_assisted ? bodyWeightKg - engineKg : engineKg - bodyWeightKg),
  );

  double get _bodyWeightUnit =>
      _round2(unit == 'lbs' ? bodyWeightKg * coachLbsPerKg : bodyWeightKg);

  /// [loggedKg] for a display-unit weight. Unclamped: negative means the
  /// engine went past body weight (no assistance left, or below none added).
  double _loggedUnitRaw(double engineWeight) => _round2(
    _assisted ? _bodyWeightUnit - engineWeight : engineWeight - _bodyWeightUnit,
  );

  double _loggedUnit(double engineWeight) =>
      math.max(0, _loggedUnitRaw(engineWeight));

  /// [_loggedUnit] for a target. In pounds, one worked out from kilograms
  /// becomes the nearest number of [step]s: "22.05 lb" hangs on no belt.
  double _target(double engineWeight, double step) {
    final weight = _loggedUnit(engineWeight);
    if (unit != 'lbs') return weight;
    // Adding and taking off the body weight can cost a hundredth.
    if (LoadGrid.isQuarterPound(weight)) {
      return (weight * 4).roundToDouble() / 4;
    }
    return LoadGrid.nearestSteps(weight, step);
  }

  CoachSet setToEngine(CoachSet s) =>
      CoachSet(weightKg: engineKg(s.weightKg), reps: s.reps, rpe: s.rpe);

  CoachSet _setToLogged(CoachSet s) =>
      CoachSet(weightKg: loggedKg(s.weightKg), reps: s.reps, rpe: s.rpe);

  List<CoachSet> setsToEngine(List<CoachSet> sets) => [
    for (final s in sets) setToEngine(s),
  ];

  List<CoachExposure> historyToEngine(List<CoachExposure> history) => [
    for (final e in history)
      CoachExposure(
        date: e.date,
        sets: setsToEngine(e.sets),
        workoutSessionId: e.workoutSessionId,
      ),
  ];

  /// Ratings store the suggestion as shown, i.e. logged.
  List<CoachFeedback> feedbackToEngine(List<CoachFeedback> feedback) => [
    for (final f in feedback)
      CoachFeedback(
        date: f.date,
        action: f.action,
        weightKg: engineKg(f.weightKg),
        repsMin: f.repsMin,
        repsMax: f.repsMax,
        rating: f.rating,
        workoutSessionId: f.workoutSessionId,
      ),
  ];

  CoachReason _reasonToLogged(CoachReason r) => r.weight == null
      ? r
      : CoachReason(
          r.code,
          weight: _loggedUnit(r.weight!),
          step: r.step,
          reps: r.reps,
          target: r.target,
          sessions: r.sessions,
          days: r.days,
          percent: r.percent,
          direction: r.direction,
          item: r.item,
          sets: r.sets,
          lastSets: r.lastSets,
        );

  /// [report] (from the engine, on effective load) as the lifter logs it.
  /// The trend stays on effective load: it is a strength estimate, and
  /// body weight is part of what is lifted.
  CoachReport reportToLogged(CoachReport report) {
    final d = report.deload;
    final top = report.lastTopSet;
    return CoachReport(
      status: report.status,
      range: report.range,
      step: report.step,
      unit: report.unit,
      exposures: report.exposures,
      suggestion: report.suggestion == null
          ? null
          : _suggestionToLogged(
              report.suggestion!,
              top,
              sides: report.range.bothSides ? 2 : 1,
              step: report.step,
            ),
      deload: d == null
          ? null
          : DeloadAdvice(
              weight: _target(d.weight, report.step),
              weightKg: unit == 'lbs'
                  ? _target(d.weight, report.step) / coachLbsPerKg
                  : loggedKg(d.weightKg),
              reps: d.reps,
              sessions: d.sessions,
              trigger: _reasonToLogged(d.trigger),
            ),
      trend: report.trend,
      showsOneRepMax: report.showsOneRepMax,
      changePercent: report.changePercent,
      changeDays: report.changeDays,
      lastTopSet: top == null ? null : _setToLogged(top),
      stalledSessions: report.stalledSessions,
      calibration: report.calibration,
      feedbackCount: report.feedbackCount,
      loadType: type,
      basisWorkoutId: report.basisWorkoutId,
      setAside: report.setAside,
      blocks: report.blocks,
    );
  }

  CoachSuggestion _suggestionToLogged(
    CoachSuggestion s,
    CoachSet? top, {
    required int sides,
    required double step,
  }) {
    final reasons = [for (final r in s.reasons) _reasonToLogged(r)];
    var action = s.action;
    var weight = _target(s.weight, step);
    var repsMin = s.repsMin;
    var repsMax = s.repsMax;
    final raw = _loggedUnitRaw(s.weight);

    if (s.action == CoachAction.addWeight) {
      final climbs = type == LoadType.bodyweight && !usedAddedLoad;
      // A break, a low day or a late place in the workout took the step back
      // off: that is not the day for a new rep record either, so the
      // engine's own range stands.
      final easedOff = s.reasons.any(
        (r) =>
            r.code == CoachReasonCode.welcomeBack ||
            r.code == CoachReasonCode.readinessLighter ||
            r.code == CoachReasonCode.contextLighter,
      );
      // With "one more rep" next to them, these would say to add weight.
      bool saysAddWeight(CoachReason r) =>
          r.code == CoachReasonCode.hitTopOfRange ||
          r.code == CoachReasonCode.lastRating;
      if (climbs && easedOff) {
        final reps =
            s.reasons
                .where((r) => r.code == CoachReasonCode.hitTopOfRange)
                .firstOrNull
                ?.reps ??
            top?.reps ??
            s.repsMax;
        if (raw <= 0.001 || reps < repCap * sides) {
          action = CoachAction.repeat;
          weight = 0;
          reasons.removeWhere(saysAddWeight);
          for (var i = 0; i < reasons.length; i++) {
            final r = reasons[i];
            if (r.code == CoachReasonCode.welcomeBack && r.percent != null) {
              reasons[i] = CoachReason(
                CoachReasonCode.welcomeBack,
                days: r.days,
              );
            }
          }
        }
      } else if (climbs) {
        // The reps the rule saw at the top of the range.
        final reps =
            s.reasons
                .where((r) => r.code == CoachReasonCode.hitTopOfRange)
                .firstOrNull
                ?.reps ??
            top?.reps ??
            s.repsMax;
        final cap = repCap * sides;
        if (reps < cap) {
          final next = (reps ~/ sides + 1) * sides;
          action = CoachAction.addReps;
          weight = _target(_engineUnitOf(top), step);
          repsMin = next;
          repsMax = next;
          reasons
            ..removeWhere(saysAddWeight)
            ..add(
              CoachReason(
                CoachReasonCode.bodyweightMoreReps,
                reps: reps,
                target: next,
                sessions: cap,
              ),
            );
        } else {
          reasons.add(
            CoachReason(
              CoachReasonCode.bodyweightAddLoad,
              reps: reps,
              target: cap,
            ),
          );
        }
      } else if (_assisted && raw <= 0.001) {
        reasons.add(
          CoachReason(
            CoachReasonCode.assistanceDone,
            weight: top == null ? null : _loggedUnit(_engineUnitOf(top)),
          ),
        );
      }
    }
    return CoachSuggestion(
      action: action,
      weight: weight,
      weightKg: unit == 'lbs' ? weight / coachLbsPerKg : weight,
      repsMin: repsMin,
      repsMax: repsMax,
      secondSetReps: s.secondSetReps,
      reasons: reasons,
    );
  }

  /// [report] with the plan the lifter was shown, on effective load: where
  /// the reps climb first, that is body weight and one more rep, not the step
  /// the engine asked for. [ProgressionEngine.nextSet] compares today's sets
  /// with it.
  CoachReport planAsShown(CoachReport report) {
    final s = report.suggestion;
    if (s == null) return report;
    final shown = _suggestionToLogged(
      s,
      report.lastTopSet,
      sides: report.range.bothSides ? 2 : 1,
      step: report.step,
    );
    final weight = _round2(
      _assisted
          ? _bodyWeightUnit - shown.weight
          : _bodyWeightUnit + shown.weight,
    );
    if (shown.action == s.action) {
      // The same plan, on a weight that pounds can load.
      return unit != 'lbs' || weight == s.weight
          ? report
          : report.withSuggestion(
              CoachSuggestion(
                action: s.action,
                weight: weight,
                weightKg: weight / coachLbsPerKg,
                repsMin: s.repsMin,
                repsMax: s.repsMax,
                secondSetReps: s.secondSetReps,
                reasons: s.reasons,
              ),
            );
    }
    return report.withSuggestion(
      CoachSuggestion(
        action: shown.action,
        weight: weight,
        weightKg: unit == 'lbs' ? weight / coachLbsPerKg : weight,
        repsMin: shown.repsMin,
        repsMax: shown.repsMax,
        secondSetReps: shown.secondSetReps,
        // None of a cautious cut: undoing one mid-session adds weight.
        reasons: const [],
      ),
    );
  }

  /// [top]'s engine weight in the display unit (body weight when unknown).
  double _engineUnitOf(CoachSet? top) {
    final kg = top?.weightKg ?? bodyWeightKg;
    return _round2(unit == 'lbs' ? kg * coachLbsPerKg : kg);
  }

  /// [advice] (from [ProgressionEngine.nextSet] on effective load) as the
  /// lifter logs it, on the plan's [step].
  NextSetAdvice adviceToLogged(NextSetAdvice advice, {double? step}) {
    // Held, it is what hangs there already.
    final weight = advice.action == NextSetAction.hold
        ? _loggedUnit(advice.weight)
        : _target(advice.weight, step ?? LoadGrid.defaultStep(unit));
    return NextSetAdvice(
      setNumber: advice.setNumber,
      action: advice.action,
      weight: weight,
      weightKg: unit == 'lbs' ? weight / coachLbsPerKg : weight,
      repsMin: advice.repsMin,
      repsMax: advice.repsMax,
      rest: advice.rest,
      plannedSets: advice.plannedSets,
      plannedByTemplate: advice.plannedByTemplate,
      typicalDrop: advice.typicalDrop,
      dropLearned: advice.dropLearned,
      reasons: [
        for (final r in advice.reasons)
          r.weight == null
              ? r
              : SetReason(
                  r.code,
                  weight: _loggedUnit(r.weight!),
                  step: r.step,
                  reps: r.reps,
                  target: r.target,
                  sets: r.sets,
                ),
      ],
    );
  }

  static double _round2(double v) => (v * 100).roundToDouble() / 100;
}
