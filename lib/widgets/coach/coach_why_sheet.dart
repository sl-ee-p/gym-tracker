import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_models.dart';
import '../../coach/plateau_advisor.dart';
import '../../coach/today_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../models/exercise.dart';
import '../../providers/coach_provider.dart';
import '../../providers/exercise_provider.dart';
import '../../screens/exercise_details_screen.dart';
import '../../services/coach_service.dart';
import '../../theme/numeric_text_styles.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import 'coach_goal_picker.dart';
import 'coach_sparkline.dart';
import 'coach_text.dart';

/// "Why this suggestion": every reason the engine gave, the trend with its
/// axis, and where the rep range and weight step come from. With [live],
/// it opens on the re-planned set: its reason, the fatigue numbers behind
/// it and the suggested rest.
Future<void> showCoachWhySheet(
  BuildContext context, {
  required CoachReport report,
  required bool plateLoaded,
  Exercise? exercise,
  NextSetAdvice? live,
  int? restSeconds,
  VoidCallback? onReset,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => CoachWhySheet(
      report: report,
      plateLoaded: plateLoaded,
      exercise: exercise,
      live: live,
      restSeconds: restSeconds,
      onReset: onReset,
    ),
  );
}

class CoachWhySheet extends StatelessWidget {
  const CoachWhySheet({
    super.key,
    required this.report,
    required this.plateLoaded,
    this.exercise,
    this.live,
    this.restSeconds,
    this.onReset,
  });

  final CoachReport report;
  final bool plateLoaded;
  final Exercise? exercise;
  final NextSetAdvice? live;
  final int? restSeconds;

  /// "Reset what the coach learned" for this exercise; shown when it has
  /// ratings. The sheet closes first.
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final text = CoachText.forReport(l10n, report);
    final s = report.suggestion;
    final reasons = [
      ...?s?.reasons.where((r) => !CoachText.isFeedback(r)),
      if (report.deload != null) report.deload!.trigger,
    ];
    final feedbackReasons = [...?s?.reasons.where(CoachText.isFeedback)];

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
                  text: l10n.coachRestWhy(CoachText.restTime(restSeconds!)),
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
              Text(l10n.coachLearnedTitle, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              for (final r in feedbackReasons) _ReasonLine(r, text: text),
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
            if (report.rpeAdjusted) ...[
              const SizedBox(height: AppSpacing.sm),
              _FactLine(
                icon: Icons.speed,
                text: l10n.coachWhyRpeAdjusted,
              ),
            ],
            if (report.bodyWeightWeeklyRate != null &&
                report.bodyWeightWeeklyRate! <= -0.005) ...[
              const SizedBox(height: AppSpacing.sm),
              _FactLine(
                icon: Icons.monitor_weight_outlined,
                text: l10n.coachWhyCuttingContext(
                  formatDecimal(
                    (report.bodyWeightWeeklyRate!.abs() * 1000).round() / 10,
                  ),
                ),
              ),
            ],
            if (report.status == CoachStatus.stalled && exercise != null)
              _PlateauSection(exercise: exercise!, report: report),
          ],
        ),
      ),
    );
  }

  static IconData _iconFor(CoachReasonCode code) => switch (code) {
    CoachReasonCode.hitTopOfRange ||
    CoachReasonCode.rpeEasyProgress => Icons.trending_up,
    CoachReasonCode.climbingReps ||
    CoachReasonCode.secondSetShort ||
    CoachReasonCode.bigStepRepsFirst => Icons.add_circle_outline,
    CoachReasonCode.belowRange ||
    CoachReasonCode.missedTwice ||
    CoachReasonCode.missedEaseOff => Icons.south_east,
    CoachReasonCode.stalled ||
    CoachReasonCode.regressed => Icons.pause_circle_outline,
    CoachReasonCode.deloadContinue ||
    CoachReasonCode.deloadDone ||
    CoachReasonCode.deloadWeek ||
    CoachReasonCode.deloadWeekDone => Icons.battery_charging_full,
    CoachReasonCode.welcomeBack => Icons.waving_hand_outlined,
    CoachReasonCode.lightSessionIgnored => Icons.filter_alt_outlined,
    CoachReasonCode.baselineSessions => Icons.flag_outlined,
    CoachReasonCode.feedbackAdjusted ||
    CoachReasonCode.lastRating => Icons.tune,
    CoachReasonCode.readinessLighter ||
    CoachReasonCode.readinessIgnored => Icons.bedtime_outlined,
    CoachReasonCode.preFatigued => Icons.battery_alert_outlined,
    CoachReasonCode.bodyweightMoreReps => Icons.add_circle_outline,
    CoachReasonCode.bodyweightAddLoad => Icons.trending_up,
    CoachReasonCode.assistanceDone => Icons.emoji_events_outlined,
  };
}

class _PlateauSection extends StatelessWidget {
  const _PlateauSection({required this.exercise, required this.report});

  final Exercise exercise;
  final CoachReport report;

  @override
  Widget build(BuildContext context) {
    final exId = exercise.id;
    if (exId == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final exercises =
        Provider.of<ExerciseProvider?>(context)?.activeExercises ?? const [];
    final sessions =
        Provider.of<CoachProvider?>(context)?.recentSessions() ?? const [];
    final now = DateTime.now();
    final lastDate = <int, DateTime>{};
    for (final s in sessions) {
      for (final id in s.exerciseIds) {
        final prev = lastDate[id];
        if (prev == null || s.date.isAfter(prev)) lastDate[id] = s.date;
      }
    }
    final advice = const PlateauAdvisor().advise(
      exerciseId: exId,
      muscleGroups: exercise.muscleGroups,
      currentRange: report.range,
      repsBothSides: exercise.repsBothSides,
      library: [
        for (final e in exercises)
          if (e.id != null && CoachService.supports(e))
            PlateauCandidate(
              id: e.id!,
              name: e.name,
              muscleGroups: e.muscleGroups,
              daysSinceTrained: lastDate[e.id!] == null
                  ? null
                  : calendarDaysBetween(lastDate[e.id!]!, now),
            ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: AppSpacing.xl),
        Text(l10n.coachPlateauTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.coachPlateauPivot(advice.pivotLo, advice.pivotHi),
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (advice.swaps.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.coachPlateauSwaps,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final swap in advice.swaps)
                ActionChip(
                  avatar: const Icon(Icons.swap_horiz, size: 16),
                  label: Text(swap.name),
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            ExerciseDetailsScreen(exerciseId: swap.id),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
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
