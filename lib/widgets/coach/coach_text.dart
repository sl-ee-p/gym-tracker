import 'package:material_ui/material_ui.dart';

import '../../coach/coach_models.dart';
import '../../coach/confidence.dart';
import '../../coach/readiness.dart';
import '../../coach/workout_context.dart';
import '../../l10n/app_localizations.dart';
import '../../models/exercise.dart';
import '../../models/exercise_set.dart' show formatRpe;
import '../../utils/weight_format.dart';

/// Turns the engine's codes and numbers into localised text. The engine
/// never produces strings (see docs/COACH.md), so this is the one place
/// where coach wording lives.
class CoachText {
  CoachText(this.l10n, this.unit, {this.loadType = LoadType.external});

  factory CoachText.of(BuildContext context, String unit) =>
      CoachText(AppLocalizations.of(context), unit);

  /// For [report]'s unit and load type.
  factory CoachText.forReport(AppLocalizations l10n, CoachReport report) =>
      CoachText(l10n, report.unit, loadType: report.loadType);

  final AppLocalizations l10n;
  final String unit;

  /// How [weight] reads a logged weight: as is, or for a bodyweight or
  /// assisted lift as body weight plus or minus it (docs/COACH.md § 16).
  final LoadType loadType;

  /// A display-unit weight as lifted: "92.5 kg", "BW + 10 kg", "BW − 25 kg"
  /// or "BW".
  String weight(double displayWeight) => switch (loadType) {
    LoadType.external => amount(displayWeight),
    _ when displayWeight.abs() < 0.005 => l10n.coachLoadBody,
    LoadType.bodyweight => l10n.coachLoadAdded(amount(displayWeight)),
    LoadType.assisted => l10n.coachLoadAssisted(amount(displayWeight)),
  };

  /// A plain amount of weight, e.g. a step: "2.5 kg".
  String amount(double displayWeight) =>
      '${formatDecimal(displayWeight)} $unit';

  String percent(double fraction) =>
      formatDecimal((fraction.abs() * 100).roundToDouble());

  String status(CoachStatus s) => switch (s) {
    CoachStatus.baseline || CoachStatus.noData => l10n.coachStatusBaseline,
    CoachStatus.progressing => l10n.coachStatusProgressing,
    CoachStatus.holding || CoachStatus.unsupported => l10n.coachStatusHolding,
    CoachStatus.stalled => l10n.coachStatusStalled,
    CoachStatus.deloading => l10n.coachStatusDeloading,
  };

  /// "92.5 kg × 6–8" or "92.5 kg × 8".
  String suggestion(CoachSuggestion s) => l10n.coachWeightTimesReps(
    weight(s.weight),
    s.repsMin == s.repsMax
        ? '${s.repsMin}'
        : l10n.coachRepsRange(s.repsMin, s.repsMax),
  );

  /// [target] with the effort the lifter aims for on [exercise], if they set
  /// one and rate their sets.
  String atRpe(String target, Exercise exercise, {required bool rpeEnabled}) =>
      rpeEnabled && exercise.targetRpe != null
      ? l10n.coachTargetAtRpe(target, formatRpe(exercise.targetRpe!))
      : target;

  String deload(DeloadAdvice d) =>
      l10n.coachDeloadAdvice(weight(d.weight), d.reps, d.sessions);

  String? banner(CoachReport r) {
    final d = r.deload;
    if (d == null) return null;
    return d.trigger.code == CoachReasonCode.regressed
        ? l10n.coachRegressedBanner(percent(d.trigger.percent ?? 0))
        : l10n.coachStalledBanner(d.trigger.sessions ?? r.stalledSessions);
  }

  String reason(CoachReason r) {
    final w = r.weight == null ? '' : weight(r.weight!);
    final reps = r.reps ?? 0;
    final target = r.target ?? 0;
    return switch (r.code) {
      CoachReasonCode.baselineSessions => l10n.coachReasonBaselineSessions,
      CoachReasonCode.hitTopOfRange => l10n.coachReasonHitTopOfRange(w, reps),
      CoachReasonCode.secondSetShort => l10n.coachReasonSecondSetShort(target),
      CoachReasonCode.climbingReps => l10n.coachReasonClimbingReps(
        reps,
        target,
      ),
      CoachReasonCode.belowRange => l10n.coachReasonBelowRange(reps, target),
      CoachReasonCode.missedTwice => l10n.coachReasonMissedTwice(target),
      CoachReasonCode.blockWeek => switch (r.direction ?? 0) {
        < 0 => l10n.coachReasonBlockLight(r.sessions ?? 0, target),
        0 => l10n.coachReasonBlockBest(r.sessions ?? 0, target),
        _ => l10n.coachReasonBlockPeak(r.sessions ?? 0, target),
      },
      CoachReasonCode.blockShort => l10n.coachReasonBlockShort,
      CoachReasonCode.blockDone => l10n.coachReasonBlockDone(w),
      CoachReasonCode.ownRangeLighter => l10n.coachReasonOwnRangeLighter(
        w,
        reps,
        target,
      ),
      CoachReasonCode.missedEaseOff => l10n.coachReasonMissedEaseOff(
        reps,
        target,
      ),
      CoachReasonCode.bigStepRepsFirst => l10n.coachReasonBigStepRepsFirst(
        amount(r.step ?? 0),
        target,
      ),
      CoachReasonCode.stalled => l10n.coachReasonStalled(r.sessions ?? 0),
      CoachReasonCode.regressed => l10n.coachReasonRegressed(
        percent(r.percent ?? 0),
      ),
      CoachReasonCode.deloadContinue => l10n.coachReasonDeloadContinue(
        r.sessions ?? 0,
        target,
      ),
      CoachReasonCode.deloadDone => l10n.coachReasonDeloadDone(w),
      CoachReasonCode.deloadWeek =>
        r.percent == null
            ? l10n.coachReasonDeloadWeekReps(r.days ?? 0)
            : l10n.coachReasonDeloadWeek(r.days ?? 0),
      CoachReasonCode.deloadWeekDone => l10n.coachReasonDeloadWeekDone(w),
      CoachReasonCode.lightSessionIgnored =>
        l10n.coachReasonLightSessionIgnored(w),
      CoachReasonCode.welcomeBack =>
        r.percent == null
            ? l10n.coachReasonWelcomeBackReps(r.days ?? 0)
            : l10n.coachReasonWelcomeBack(r.days ?? 0, percent(r.percent!)),
      CoachReasonCode.feedbackAdjusted => _feedback(r),
      CoachReasonCode.lastRating =>
        (r.direction ?? 0) > 0
            ? l10n.coachReasonLastTooEasy(w, reps)
            : l10n.coachReasonLastTooHard(w, reps),
      CoachReasonCode.readinessLighter => switch (r.item) {
        ReadinessItem.sleep => l10n.coachReasonReadinessSleep,
        ReadinessItem.soreness => l10n.coachReasonReadinessSoreness,
        ReadinessItem.energy => l10n.coachReasonReadinessEnergy,
        null => l10n.coachReasonReadinessSeveral,
      },
      CoachReasonCode.readinessIgnored => l10n.coachReasonReadinessIgnored(
        r.sessions ?? 0,
      ),
      CoachReasonCode.bodyweightMoreReps => l10n.coachReasonBodyweightMoreReps(
        reps,
        target,
        r.sessions ?? 0,
      ),
      CoachReasonCode.bodyweightAddLoad => l10n.coachReasonBodyweightAddLoad(
        reps,
        target,
      ),
      CoachReasonCode.assistanceDone => l10n.coachReasonAssistanceDone,
      CoachReasonCode.contextLighter => l10n.coachReasonContextLighter(
        r.sets ?? 0,
        r.lastSets ?? 0,
      ),
      CoachReasonCode.contextHeavier => l10n.coachReasonContextHeavier(
        r.sets ?? 0,
        r.lastSets ?? 0,
      ),
      CoachReasonCode.contextIgnored => l10n.coachReasonContextIgnored(
        r.sets ?? 0,
        r.lastSets ?? 0,
      ),
    };
  }

  String confidenceLevel(ConfidenceLevel level) => switch (level) {
    ConfidenceLevel.high => l10n.coachConfidenceHigh,
    ConfidenceLevel.moderate => l10n.coachConfidenceModerate,
    ConfidenceLevel.low => l10n.coachConfidenceLow,
  };

  /// "Moderate confidence: 8 sessions in the last 12 weeks; last trained 20
  /// days ago".
  String confidence(Confidence c) => l10n.coachConfidenceLine(
    confidenceLevel(c.level),
    c.reasons.map(_confidenceReason).join('; '),
  );

  String _confidenceReason(ConfidenceReason r) {
    final days = r.days ?? 0;
    return switch (r.code) {
      ConfidenceReasonCode.unsupported => l10n.coachConfidenceUnsupported,
      ConfidenceReasonCode.baseline => l10n.coachConfidenceBaseline(
        r.sessions ?? 0,
      ),
      ConfidenceReasonCode.welcomeBack => l10n.coachConfidenceWelcomeBack(days),
      ConfidenceReasonCode.loggingChanged => l10n.coachConfidenceLoggingChanged,
      ConfidenceReasonCode.fewSessions || ConfidenceReasonCode.steadyHistory =>
        l10n.coachConfidenceSessions(r.sessions ?? 0, r.weeks ?? 0),
      ConfidenceReasonCode.longGap => l10n.coachConfidenceLongGap(days),
      ConfidenceReasonCode.bodyWeightOld => l10n.coachConfidenceBodyWeightOld(
        days,
      ),
      ConfidenceReasonCode.bodyWeightUndated =>
        l10n.coachConfidenceBodyWeightUndated,
      ConfidenceReasonCode.ratingDisagrees =>
        l10n.coachConfidenceRatingDisagrees,
    };
  }

  /// Today's check-in reason, if it touched the session plan.
  static CoachReason? readinessReason(CoachSuggestion s) => s.reasons
      .where(
        (r) =>
            r.code == CoachReasonCode.readinessLighter ||
            r.code == CoachReasonCode.readinessIgnored,
      )
      .firstOrNull;

  /// The sets done before the lift today moved its target.
  static bool isContextShift(CoachReason r) =>
      r.code == CoachReasonCode.contextLighter ||
      r.code == CoachReasonCode.contextHeavier;

  String _feedback(CoachReason r) {
    final harder = (r.direction ?? 0) > 0;
    final sessions = r.sessions ?? 0;
    if (sessions == 0) {
      return harder ? l10n.coachReasonPriorHarder : l10n.coachReasonPriorEasier;
    }
    final agreeing = r.reps ?? 0;
    if (agreeing == 0) {
      return harder
          ? l10n.coachReasonLoggedHarder
          : l10n.coachReasonLoggedEasier;
    }
    return harder
        ? l10n.coachReasonFeedbackHarder(agreeing, sessions)
        : l10n.coachReasonFeedbackEasier(agreeing, sessions);
  }

  /// Reasons that come from the lifter's ratings rather than the log.
  static bool isFeedback(CoachReason r) =>
      r.code == CoachReasonCode.feedbackAdjusted ||
      r.code == CoachReasonCode.lastRating;

  /// The Why sheet's summary of the ratings: none yet, or how many and
  /// which way they lean.
  String learned(CoachReport report) {
    final count = report.feedbackCount;
    if (count == 0) return l10n.coachLearnedNone;
    final adjusted = report.suggestion?.reasons
        .where((r) => r.code == CoachReasonCode.feedbackAdjusted)
        .firstOrNull;
    return switch (adjusted?.direction) {
      1 => l10n.coachLearnedPush(count),
      -1 => l10n.coachLearnedCareful(count),
      _ => l10n.coachLearnedStandard(count),
    };
  }

  /// What earlier same-muscle sets have cost this lifter across workouts, or
  /// null when the history doesn't carry a figure yet.
  String? contextLearned(ContextCalibration c) {
    final change = c.learnedChangePerSet;
    if (change == null) return null;
    final tenths = (change.abs() * 1000).round();
    if (tenths == 0) return null;
    return l10n.coachLearnedContext(formatDecimal(tenths / 10), c.workouts);
  }

  /// What low readiness days have shown in this lifter's lifts, or null
  /// without enough measured low days.
  String? readinessLearned(ReadinessCalibration c) {
    final change = c.meanChange;
    if (change == null || c.measuredLowDays <= 0) return null;
    final tenths = (change * 1000).round();
    if (tenths == 0) {
      return l10n.coachLearnedReadinessSame(c.measuredLowDays);
    }
    final pct = formatDecimal(tenths.abs() / 10);
    return tenths < 0
        ? l10n.coachLearnedReadinessLess(pct, c.measuredLowDays)
        : l10n.coachLearnedReadinessMore(pct, c.measuredLowDays);
  }

  /// The most specific reason, for the one-line summary under a suggestion.
  /// "Welcome back" wins because it changes the weight the most.
  String? headlineReason(CoachSuggestion s) {
    if (s.reasons.isEmpty) return null;
    final back = s.reasons
        .where((r) => r.code == CoachReasonCode.welcomeBack)
        .firstOrNull;
    final rated = s.reasons
        .where((r) => r.code == CoachReasonCode.lastRating)
        .firstOrNull;
    return reason(back ?? rated ?? s.reasons.last);
  }

  /// "27.5 kg × 6–8", "27.5 kg × 7+" or "27.5 kg × 8".
  String nextSet(NextSetAdvice a) => l10n.coachWeightTimesReps(
    weight(a.weight),
    a.repsMax == null
        ? l10n.coachRepsAtLeast(a.repsMin)
        : a.repsMax! <= a.repsMin
        ? '${a.repsMin}'
        : l10n.coachRepsRange(a.repsMin, a.repsMax!),
  );

  /// The one-line reason under the live target: why the next set is what
  /// it is, worded for the action it led to.
  String setHeadline(NextSetAdvice a) {
    final set = a.setNumber - 1;
    SetReason? find(SetReasonCode code) =>
        a.reasons.where((r) => r.code == code).firstOrNull;
    final lighter = a.action == NextSetAction.stepDown;
    final failed = find(SetReasonCode.setFailed);
    if (failed != null) {
      return lighter
          ? l10n.coachSetFailedLighter(set, failed.reps ?? 0)
          : l10n.coachSetFailedHold(set, failed.reps ?? 0);
    }
    final short = find(SetReasonCode.setTooHard);
    if (short != null) {
      return lighter
          ? l10n.coachSetShortLighter(set, short.reps ?? 0, short.target ?? 0)
          : l10n.coachSetShortHold(set, short.reps ?? 0, short.target ?? 0);
    }
    if (a.action == NextSetAction.stepUp) return l10n.coachSetStepUp(set);
    if (find(SetReasonCode.setFeltEasy) != null) {
      return l10n.coachSetFeltEasy(set);
    }
    if (find(SetReasonCode.setFeltHard) != null) {
      return l10n.coachSetFeltHard(set);
    }
    final fatigue = find(SetReasonCode.setFatigueExpected);
    if (fatigue != null) {
      return lighter
          ? l10n.coachSetFatigueLighter(fatigue.target ?? 0)
          : l10n.coachSetFatigue(set, fatigue.reps ?? 0);
    }
    return l10n.coachSetOnPlan(set);
  }

  /// The Why sheet's extra lines for the live set, with the code each came
  /// from: the weight change and the usual set count, when they apply.
  List<(SetReasonCode, String)> setDetails(NextSetAdvice a) => [
    for (final r in a.reasons)
      if (r.code == SetReasonCode.setStepDown)
        (
          r.code,
          l10n.coachSetStepDownWhy(amount(r.step ?? 0), weight(r.weight ?? 0)),
        )
      else if (r.code == SetReasonCode.setStepUp)
        (r.code, l10n.coachSetStepUpWhy(weight(r.weight ?? 0)))
      else if (r.code == SetReasonCode.plannedSetsDone)
        (
          r.code,
          a.plannedByTemplate
              ? l10n.coachSetsDoneTemplateWhy(r.sets ?? a.plannedSets)
              : l10n.coachSetsDoneWhy(r.sets ?? a.plannedSets),
        ),
  ];

  /// "You usually lose about 1.5 reps from one set to the next."
  String fatigue(NextSetAdvice a) {
    final drop = a.typicalDrop;
    final count = (drop - 1).abs() < 0.001 ? 1 : 2;
    final text = formatDecimal(drop);
    return a.dropLearned
        ? l10n.coachFatigueLearned(count, text)
        : l10n.coachFatigueDefault(count, text);
  }

  /// A rest as "2:30".
  static String restTime(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// Bars, like a signal: the level reads without its colour.
IconData confidenceIcon(ConfidenceLevel level) => switch (level) {
  ConfidenceLevel.high => Icons.signal_cellular_alt,
  ConfidenceLevel.moderate => Icons.signal_cellular_alt_2_bar,
  ConfidenceLevel.low => Icons.signal_cellular_alt_1_bar,
};
