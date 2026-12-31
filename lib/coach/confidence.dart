import 'dart:math' as math;

import 'coach_models.dart';
import 'today_plan.dart' show calendarDaysBetween;

/// How far the history behind a suggestion carries it (docs/COACH.md § 17).
enum ConfidenceLevel { high, moderate, low }

/// Why a [Confidence] is what it is. Like the engine, codes and not text.
enum ConfidenceReasonCode {
  /// The coach doesn't steer this lift, or has nothing logged for it.
  unsupported,

  /// Still collecting the first sessions.
  baseline,

  /// The suggestion was cut after a break.
  welcomeBack,

  /// The logged numbers jumped as if they began to mean something else: the
  /// load type or "both sides" changed.
  loggingChanged,

  /// Few sessions in the window.
  fewSessions,

  /// The last session is a while ago, though not yet a break.
  longGap,

  /// The body weight a bodyweight lift is worked out on is old.
  bodyWeightOld,

  /// ... or has no date: it is the profile's.
  bodyWeightUndated,

  /// The lifter's recent rating says the opposite of the rule.
  ratingDisagrees,

  /// Nothing against it: enough recent sessions.
  steadyHistory,
}

class ConfidenceReason {
  const ConfidenceReason(this.code, {this.sessions, this.days, this.weeks});

  final ConfidenceReasonCode code;
  final int? sessions;
  final int? days;

  /// The window [sessions] were counted in.
  final int? weeks;
}

/// A level and what set it: only the reasons of that level, so a Low says
/// why it is low and not everything that also speaks against it.
class Confidence {
  const Confidence(this.level, this.reasons);

  final ConfidenceLevel level;
  final List<ConfidenceReason> reasons;
}

/// The thresholds, set on the outcomes report (tool/coach_backtest.dart
/// --outcomes, "By confidence level"): when the levels stop ordering there,
/// these move, not the wording.
class ConfidenceConfig {
  const ConfidenceConfig({
    this.windowDays = 84,
    this.highSessions = 12,
    this.highDaysSince = 14,
    this.bodyWeightDays = 30,
    this.jumpWindow = 8,
    this.weightJump = 1.5,
    this.repsJump = 1.7,
    this.sameWeight = 0.15,
  });

  /// High needs [highSessions] in this many days (weekly, without a miss),
  /// the last of them at most [highDaysSince] days ago.
  final int windowDays;
  final int highSessions;
  final int highDaysSince;

  /// A body weight older than this is old.
  final int bodyWeightDays;

  /// "Logged differently" looks at this many sessions, like the rep range:
  /// every top set since some session at [weightJump] times the weight of
  /// all before it (or the reverse), or at [repsJump] times the reps on a
  /// weight within [sameWeight].
  final int jumpWindow;
  final double weightJump;
  final double repsJump;
  final double sameWeight;
}

/// Rates a [CoachReport] from what it was built on. Output only: neither
/// ProgressionEngine nor the next set ever reads it.
class ConfidenceModel {
  const ConfidenceModel([this.config = const ConfidenceConfig()]);

  final ConfidenceConfig config;

  /// [topSets] are the lift's sessions up to [now], oldest first
  /// (ProgressionEngine.topSets), [ratings] its ratings, both in the space
  /// [report] was made in. [bodyWeight] is set only for a bodyweight or
  /// assisted lift; its date is null when it is the profile's.
  Confidence of(
    CoachReport report, {
    required List<DatedTopSet> topSets,
    required DateTime now,
    List<CoachFeedback> ratings = const [],
    ({DateTime? date})? bodyWeight,
  }) {
    final c = config;
    final low = <ConfidenceReason>[
      if (report.status == CoachStatus.unsupported ||
          report.status == CoachStatus.noData ||
          report.suggestion == null)
        const ConfidenceReason(ConfidenceReasonCode.unsupported),
      if (report.status == CoachStatus.baseline)
        ConfidenceReason(
          ConfidenceReasonCode.baseline,
          sessions: report.exposures,
        ),
      for (final r in report.suggestion?.reasons ?? const <CoachReason>[])
        if (r.code == CoachReasonCode.welcomeBack)
          ConfidenceReason(ConfidenceReasonCode.welcomeBack, days: r.days),
      // A light day is light on purpose, not another way of logging.
      if (loggingChanged([
        for (final s in topSets)
          if (!report.setAside.contains(s.date)) s,
      ]))
        const ConfidenceReason(ConfidenceReasonCode.loggingChanged),
    ];
    if (low.isNotEmpty) return Confidence(ConfidenceLevel.low, low);

    final recent = topSets
        .where((s) => calendarDaysBetween(s.date, now) <= c.windowDays)
        .length;
    final since = topSets.isEmpty
        ? 0
        : calendarDaysBetween(topSets.last.date, now);
    final weighed = bodyWeight?.date;
    final moderate = <ConfidenceReason>[
      if (recent < c.highSessions)
        ConfidenceReason(
          ConfidenceReasonCode.fewSessions,
          sessions: recent,
          weeks: c.windowDays ~/ 7,
        ),
      if (since > c.highDaysSince)
        ConfidenceReason(ConfidenceReasonCode.longGap, days: since),
      if (bodyWeight != null && weighed == null)
        const ConfidenceReason(ConfidenceReasonCode.bodyWeightUndated),
      if (weighed != null &&
          calendarDaysBetween(weighed, now).abs() > c.bodyWeightDays)
        ConfidenceReason(
          ConfidenceReasonCode.bodyWeightOld,
          days: calendarDaysBetween(weighed, now).abs(),
        ),
      if (_ratingDisagrees(report, topSets, ratings))
        const ConfidenceReason(ConfidenceReasonCode.ratingDisagrees),
    ];
    if (moderate.isNotEmpty) {
      return Confidence(ConfidenceLevel.moderate, moderate);
    }
    return Confidence(ConfidenceLevel.high, [
      ConfidenceReason(
        ConfidenceReasonCode.steadyHistory,
        sessions: recent,
        weeks: c.windowDays ~/ 7,
      ),
    ]);
  }

  /// The last session's rating turned the rule around (the engine then
  /// says [CoachReasonCode.lastRating]), or still points the other way.
  bool _ratingDisagrees(
    CoachReport report,
    List<DatedTopSet> topSets,
    List<CoachFeedback> ratings,
  ) {
    final s = report.suggestion!;
    if (s.reasons.any((r) => r.code == CoachReasonCode.lastRating)) return true;
    if (topSets.isEmpty || s.action == CoachAction.deload) return false;
    // By the workout the plan builds on when both are known: two can share a
    // day, and the last one may have been a light one left aside.
    final basis = report.basisWorkoutId;
    final last = ratings
        .where(
          (r) =>
              r.action != CoachAction.deload &&
              (r.workoutSessionId != null && basis != null
                  ? r.workoutSessionId == basis
                  : calendarDaysBetween(r.date, topSets.last.date) == 0),
        )
        .lastOrNull;
    return switch (last?.rating) {
      CoachRating.tooHard =>
        s.action == CoachAction.addWeight || s.action == CoachAction.addReps,
      CoachRating.tooEasy => s.action == CoachAction.stepBack,
      _ => false,
    };
  }

  /// Whether the logged numbers of the last sessions split in two blocks
  /// that can't be the same way of logging. A change of load type or "both
  /// sides" isn't dated anywhere, but this is what it does to a history.
  /// Two sessions must come before the split, and [after] from it on: one odd
  /// one is not a change.
  bool loggingChanged(List<DatedTopSet> topSets, {int after = 1}) {
    final c = config;
    final recent = topSets.length > c.jumpWindow
        ? topSets.sublist(topSets.length - c.jumpWindow)
        : topSets;
    for (var i = 2; i <= recent.length - after; i++) {
      final before = recent.sublist(0, i);
      final since = recent.sublist(i);
      final kg = (_span(before, _kg), _span(since, _kg));
      if (_apart(kg.$1, kg.$2, c.weightJump)) return true;
      final sameWeight =
          math.max(kg.$1.hi, kg.$2.hi) <=
          math.min(kg.$1.lo, kg.$2.lo) * (1 + c.sameWeight);
      if (sameWeight &&
          _apart(_span(before, _reps), _span(since, _reps), c.repsJump)) {
        return true;
      }
    }
    return false;
  }

  static double _kg(DatedTopSet s) => s.set.weightKg;
  static double _reps(DatedTopSet s) => s.set.reps.toDouble();

  static ({double lo, double hi}) _span(
    List<DatedTopSet> sets,
    double Function(DatedTopSet) value,
  ) {
    final values = sets.map(value);
    return (lo: values.reduce(math.min), hi: values.reduce(math.max));
  }

  static bool _apart(
    ({double lo, double hi}) a,
    ({double lo, double hi}) b,
    double ratio,
  ) => b.lo >= a.hi * ratio || a.lo >= b.hi * ratio;
}
