import 'dart:math' as math;

import 'coach_models.dart';
import 'progression_engine.dart' show CoachConfig;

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
  }) {
    if (type == LoadType.external || bodyWeightKg == null) return null;
    final recent = history.length > 12
        ? history.sublist(history.length - 12)
        : history;
    return BodyLoad(
      type: type,
      bodyWeightKg: bodyWeightKg,
      unit: unit,
      usedAddedLoad:
          type == LoadType.bodyweight &&
          recent.any((e) => e.sets.any((s) => s.weightKg >= placeholderKg)),
      repCap: config.bodyweightRepCap,
    );
  }

  /// Below this a bodyweight lift's logged weight is a placeholder for
  /// "none" (the owner logged pull-ups as 0.1 kg), as in the engine's
  /// `minRealWeightKg`.
  static const double placeholderKg = 1;

  /// The entry nearest [at] within [windowDays]; otherwise the latest one
  /// up to [at]; otherwise the nearest at all; otherwise [fallbackKg].
  static double? bodyWeightAt(
    DateTime at,
    Iterable<BodyWeightEntry> entries, {
    double? fallbackKg,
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
    if (nearest != null && gap(nearest) <= Duration(days: windowDays)) {
      return nearest.kg;
    }
    return latestBefore?.kg ?? nearest?.kg ?? fallbackKg;
  }

  /// Weekly fractional body-weight change around [at] (e.g. -0.006 = losing
  /// 0.6% BW/week), comparing weigh-ins in the last 10 days against those
  /// 14–42 days earlier. Null without entries spanning at least 14 days.
  static double? weeklyWeightChangeFraction(
    DateTime at,
    Iterable<BodyWeightEntry> entries,
  ) {
    final valid = [
      for (final e in entries)
        if (e.kg > 0 && !e.date.isAfter(at)) e,
    ]..sort((a, b) => a.date.compareTo(b.date));
    if (valid.length < 2) return null;

    final recentCut = at.subtract(const Duration(days: 10));
    final recent = [
      for (final e in valid)
        if (!e.date.isBefore(recentCut)) e,
    ];
    if (recent.isEmpty) return null;

    final oldFrom = at.subtract(const Duration(days: 42));
    final oldTo = at.subtract(const Duration(days: 14));
    final older = [
      for (final e in valid)
        if (!e.date.isBefore(oldFrom) && !e.date.isAfter(oldTo)) e,
    ];
    if (older.isEmpty) return null;

    double meanKg(List<BodyWeightEntry> xs) =>
        xs.map((e) => e.kg).reduce((a, b) => a + b) / xs.length;
    double meanMs(List<BodyWeightEntry> xs) =>
        xs
            .map((e) => e.date.millisecondsSinceEpoch.toDouble())
            .reduce((a, b) => a + b) /
        xs.length;

    final days = (meanMs(recent) - meanMs(older)) / Duration.millisecondsPerDay;
    if (days < 14) return null;
    final oldAvg = meanKg(older);
    if (oldAvg <= 0) return null;
    final totalFraction = (meanKg(recent) - oldAvg) / oldAvg;
    return totalFraction / (days / 7.0);
  }

  final LoadType type;
  final double bodyWeightKg;
  final String unit;

  /// A bodyweight lift that was ever logged with added load: reaching the
  /// top of the range adds weight, like any lift. Without, reps climb
  /// first, up to [repCap].
  final bool usedAddedLoad;
  final int repCap;

  bool get _assisted => type == LoadType.assisted;

  /// Minimum loadable effective weight in the display unit: body weight for
  /// bodyweight lifts (cannot strip below 0 added load), 0 for assisted lifts.
  double get minEngineWeightUnit => _assisted ? 0 : _bodyWeightUnit;

  /// What the engine sees for a logged weight, in kg. Never negative.
  double engineKg(double loggedKg) => _assisted
      ? math.max(0.0, bodyWeightKg - loggedKg)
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
              bothSides: report.range.bothSides,
            ),
      deload: d == null
          ? null
          : DeloadAdvice(
              weight: _loggedUnit(d.weight),
              weightKg: loggedKg(d.weightKg),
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
      rpeAdjusted: report.rpeAdjusted,
      relativeStrength: report.relativeStrength,
      bodyWeightWeeklyRate: report.bodyWeightWeeklyRate,
    );
  }

  CoachSuggestion _suggestionToLogged(
    CoachSuggestion s,
    CoachSet? top, {
    bool bothSides = false,
  }) {
    final reasons = [for (final r in s.reasons) _reasonToLogged(r)];
    var action = s.action;
    var weight = _loggedUnit(s.weight);
    var repsMin = s.repsMin;
    var repsMax = s.repsMax;
    final raw = _loggedUnitRaw(s.weight);
    final sides = bothSides ? 2 : 1;
    final effectiveCap = repCap * sides;

    final wasReduced = s.reasons.any(
      (r) =>
          r.code == CoachReasonCode.welcomeBack ||
          r.code == CoachReasonCode.readinessLighter ||
          r.code == CoachReasonCode.preFatigued,
    );
    if (s.action == CoachAction.addWeight && !wasReduced) {
      if (type == LoadType.bodyweight && !usedAddedLoad) {
        final trigger = s.reasons
            .where(
              (r) =>
                  r.code == CoachReasonCode.hitTopOfRange ||
                  r.code == CoachReasonCode.rpeEasyProgress,
            )
            .firstOrNull;
        // The reps the rule saw at the top of the range (or easy RPE top).
        final reps = trigger?.reps ?? top?.reps ?? s.repsMax;
        if (reps < effectiveCap) {
          final nextReps = bothSides
              ? math.min(effectiveCap, reps.isEven ? reps + 2 : reps + 1)
              : reps + 1;
          action = CoachAction.addReps;
          weight = trigger?.weight != null
              ? _loggedUnit(trigger!.weight!)
              : _loggedUnit(_engineUnitOf(top));
          repsMin = nextReps;
          repsMax = nextReps;
          // Replace the contradictory "Time to add weight" / easy-RPE weight
          // bump reason with the rep-ladder reason.
          reasons.removeWhere(
            (r) =>
                r.code == CoachReasonCode.hitTopOfRange ||
                r.code == CoachReasonCode.rpeEasyProgress,
          );
          reasons.add(
            CoachReason(
              CoachReasonCode.bodyweightMoreReps,
              reps: reps,
              target: nextReps,
              sessions: effectiveCap,
            ),
          );
        } else {
          reasons.add(
            CoachReason(
              CoachReasonCode.bodyweightAddLoad,
              reps: reps,
              target: effectiveCap,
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

  /// [top]'s engine weight in the display unit (body weight when unknown).
  double _engineUnitOf(CoachSet? top) {
    final kg = top?.weightKg ?? bodyWeightKg;
    return _round2(unit == 'lbs' ? kg * coachLbsPerKg : kg);
  }

  /// [advice] (from [ProgressionEngine.nextSet] on effective load) as the
  /// lifter logs it.
  NextSetAdvice adviceToLogged(NextSetAdvice advice) {
    final weight = _loggedUnit(advice.weight);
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
