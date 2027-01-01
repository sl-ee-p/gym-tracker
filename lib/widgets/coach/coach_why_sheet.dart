import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_models.dart';
import '../../coach/confidence.dart';
import '../../coach/readiness.dart';
import '../../coach/workout_context.dart';
import '../../l10n/app_localizations.dart';
import '../../models/exercise.dart';
import '../../providers/coach_provider.dart';
import '../../screens/weight_tracking_screen.dart';
import '../../theme/numeric_text_styles.dart';
import '../../utils/app_spacing.dart';
import 'coach_goal_picker.dart';
import 'coach_sparkline.dart';
import 'coach_text.dart';
import '../app_sheet.dart';

/// "Why this suggestion": every reason the engine gave, the trend with its
/// axis, and where the rep range and weight step come from. With [live],
/// it opens on the re-planned set: its reason, the fatigue numbers behind
/// it and the suggested rest.
Future<void> showCoachWhySheet(
  BuildContext context, {
  required CoachReport report,
  required bool plateLoaded,
  Confidence? confidence,
  NextSetAdvice? live,
  int? restSeconds,
  bool ownRest = false,
  VoidCallback? onReset,
  String? exerciseName,
  ContextCalibration? contextCalibration,
  ReadinessCalibration? readinessCalibration,
}) {
  return showAppSheet<void>(
    context: context,
    builder: (context) => CoachWhySheet(
      report: report,
      plateLoaded: plateLoaded,
      confidence: confidence,
      live: live,
      restSeconds: restSeconds,
      ownRest: ownRest,
      onReset: onReset,
      exerciseName: exerciseName,
      contextCalibration: contextCalibration,
      readinessCalibration: readinessCalibration,
    ),
  );
}

/// Whether [report]'s weights are plates on a bar. A bodyweight or assisted
/// lift's weight step is learned, whatever its plate switch says.
bool isPlateLoaded(Exercise exercise, CoachReport report) =>
    exercise.usesPlateCalculator && report.loadType == LoadType.external;

class CoachWhySheet extends StatelessWidget {
  const CoachWhySheet({
    super.key,
    required this.report,
    required this.plateLoaded,
    this.confidence,
    this.live,
    this.restSeconds,
    this.ownRest = false,
    this.onReset,
    this.exerciseName,
    this.contextCalibration,
    this.readinessCalibration,
  });

  final CoachReport report;
  final bool plateLoaded;

  /// How much history stands behind [report] (docs/COACH.md § 17).
  final Confidence? confidence;
  final NextSetAdvice? live;
  final int? restSeconds;

  /// [restSeconds] is the lifter's own, not a suggestion.
  final bool ownRest;

  /// "Reset what the coach learned" for this exercise; shown when it has
  /// ratings. The sheet closes first.
  final VoidCallback? onReset;

  /// Shown above the title when opened from a multi-lift card.
  final String? exerciseName;

  /// Learned workout-order calibration; read from [CoachProvider] when null.
  final ContextCalibration? contextCalibration;

  /// Learned low-day calibration; read from [CoachProvider] when null.
  final ReadinessCalibration? readinessCalibration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final text = CoachText.forReport(l10n, report);
    final s = report.suggestion;
    final needsBodyWeight =
        report.status == CoachStatus.unsupported &&
        report.loadType != LoadType.external;
    final reasons = [
      ...?s?.reasons.where((r) => !CoachText.isFeedback(r)),
      if (report.deload != null) report.deload!.trigger,
    ];
    final feedbackReasons = [...?s?.reasons.where(CoachText.isFeedback)];
    final coach = s == null ? null : Provider.of<CoachProvider?>(context);
    final contextCal = s == null
        ? null
        : contextCalibration ?? coach?.contextCalibration;
    final readinessCal = s == null
        ? null
        : readinessCalibration ?? coach?.readinessCalibration();
    final contextLine = contextCal == null
        ? null
        : text.contextLearned(contextCal);
    final readinessLine = readinessCal == null
        ? null
        : text.readinessLearned(readinessCal);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (exerciseName != null) ...[
              Text(
                exerciseName!,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            if (needsBodyWeight) ...[
              Text(l10n.coachWhyTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.coachUnsupportedBodyWeight,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton.tonalIcon(
                onPressed: () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) => const WeightTrackingScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.monitor_weight),
                label: Text(l10n.progressLogWeight),
              ),
            ] else ...[
            if (live != null) ...[
              Text(l10n.coachWhySetTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              Text(
                text.nextSet(live!),
                style: NumericTextStyles.title(color: scheme.primary),
              ),
              const SizedBox(height: AppSpacing.lg),
              _Line(icon: Icons.auto_graph, text: text.setHeadline(live!)),
              for (final (code, line) in text.setDetails(live!))
                _Line(
                  icon: switch (code) {
                    SetReasonCode.setStepUp => Icons.north_east,
                    SetReasonCode.plannedSetsDone => Icons.flag_outlined,
                    _ => Icons.south_east,
                  },
                  text: line,
                ),
              _Line(icon: Icons.trending_down, text: text.fatigue(live!)),
              _Line(
                icon: Icons.repeat,
                text: live!.plannedByTemplate
                    ? l10n.coachTemplateSets(live!.plannedSets)
                    : l10n.coachUsualSets(live!.plannedSets),
              ),
              if (restSeconds != null)
                _Line(
                  icon: Icons.timer_outlined,
                  text: ownRest
                      ? l10n.coachRestOwnWhy(CoachText.restTime(restSeconds!))
                      : l10n.coachRestWhy(CoachText.restTime(restSeconds!)),
                ),
              const Divider(height: AppSpacing.xl),
            ],
            Text(
              live != null ? l10n.coachSessionPlanTitle : l10n.coachWhyTitle,
              style: live != null
                  ? theme.textTheme.titleMedium
                  : theme.textTheme.titleLarge,
            ),
            if (s != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                text.suggestion(s),
                style: NumericTextStyles.title(color: scheme.primary),
              ),
              if (s.secondSetReps != null)
                Text(
                  l10n.coachSecondSet(s.secondSetReps!),
                  style: theme.textTheme.bodyMedium,
                ),
            ],
            const SizedBox(height: AppSpacing.lg),
            for (final r in reasons) _ReasonLine(r, text: text),
            if (s != null) ...[
              if (confidence != null)
                _Line(
                  icon: confidenceIcon(confidence!.level),
                  text: text.confidence(confidence!),
                ),
              Text(l10n.coachLearnedTitle, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              for (final r in feedbackReasons) _ReasonLine(r, text: text),
              if (contextLine != null)
                _Line(icon: Icons.format_list_numbered, text: contextLine),
              if (readinessLine != null)
                _Line(icon: Icons.bedtime_outlined, text: readinessLine),
              Text(
                text.learned(report),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (onReset != null && report.feedbackCount > 0)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () {
                      Navigator.of(context).pop();
                      onReset!();
                    },
                    icon: const Icon(Icons.restart_alt, size: 18),
                    label: Text(l10n.coachResetTitle),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
            ],
            if (report.deload != null) ...[
              Text(
                text.deload(report.deload!),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            if (report.trend.length >= 2) ...[
              Text(
                report.showsOneRepMax
                    ? l10n.coachTrendOneRepMax(report.trend.length)
                    : l10n.coachTrendIndex(report.trend.length),
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 160,
                child: CoachSparkline(
                  points: report.trend,
                  unit: report.unit,
                  compact: false,
                  showValues: report.showsOneRepMax,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.coachTrendAverage,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            _FactLine(
              icon: Icons.straighten,
              text: coachRangeText(context, report.range),
            ),
            const SizedBox(height: AppSpacing.sm),
            _FactLine(
              icon: Icons.fitness_center,
              text: plateLoaded
                  ? l10n.coachWeightStepPlates(text.amount(report.step))
                  : l10n.coachWeightStepLearned(text.amount(report.step)),
            ),
            ],
          ],
        ),
      ),
    );
  }

  static IconData _iconFor(CoachReasonCode code) => switch (code) {
    CoachReasonCode.hitTopOfRange => Icons.trending_up,
    CoachReasonCode.climbingReps ||
    CoachReasonCode.secondSetShort ||
    CoachReasonCode.bigStepRepsFirst => Icons.add_circle_outline,
    CoachReasonCode.belowRange ||
    CoachReasonCode.missedTwice ||
    CoachReasonCode.ownRangeLighter ||
    CoachReasonCode.missedEaseOff => Icons.south_east,
    CoachReasonCode.stalled ||
    CoachReasonCode.regressed => Icons.pause_circle_outline,
    CoachReasonCode.deloadContinue ||
    CoachReasonCode.deloadDone ||
    CoachReasonCode.deloadWeek ||
    CoachReasonCode.deloadWeekDone => Icons.battery_charging_full,
    CoachReasonCode.welcomeBack => Icons.waving_hand_outlined,
    CoachReasonCode.lightSessionIgnored => Icons.filter_alt_outlined,
    CoachReasonCode.blockWeek ||
    CoachReasonCode.blockShort ||
    CoachReasonCode.blockDone ||
    CoachReasonCode.baselineSessions => Icons.flag_outlined,
    CoachReasonCode.feedbackAdjusted ||
    CoachReasonCode.lastRating => Icons.tune,
    CoachReasonCode.readinessLighter ||
    CoachReasonCode.readinessIgnored => Icons.bedtime_outlined,
    CoachReasonCode.bodyweightMoreReps => Icons.add_circle_outline,
    CoachReasonCode.bodyweightAddLoad => Icons.trending_up,
    CoachReasonCode.assistanceDone => Icons.emoji_events_outlined,
    CoachReasonCode.contextLighter ||
    CoachReasonCode.contextHeavier ||
    CoachReasonCode.contextIgnored => Icons.format_list_numbered,
  };
}

class _ReasonLine extends StatelessWidget {
  const _ReasonLine(this.reason, {required this.text});

  final CoachReason reason;
  final CoachText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              CoachWhySheet._iconFor(reason.code),
              size: 18,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(text.reason(reason), style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// A reason-style line for the live set.
class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: theme.colorScheme.primary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _FactLine extends StatelessWidget {
  const _FactLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
