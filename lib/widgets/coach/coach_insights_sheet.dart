import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_models.dart';
import '../../coach/deload_week.dart';
import '../../coach/today_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/data_labels.dart';
import '../../models/analytics.dart';
import '../../models/exercise.dart';
import '../../providers/coach_provider.dart';
import '../../screens/exercise_details_screen.dart';
import '../../services/coach_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import 'coach_reset.dart';
import 'coach_today.dart';

/// Shows what the coach has learned across lifts: readiness calibration,
/// per-lift rating tuning, and main-lift 4-week strength velocity.
Future<void> showCoachInsightsSheet(
  BuildContext context, {
  required CoachToday today,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => CoachInsightsSheet(today: today),
  );
}

class CoachInsightsSheet extends StatelessWidget {
  const CoachInsightsSheet({super.key, required this.today});

  final CoachToday today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final coach = context.watch<CoachProvider>();
    final calibration = coach.readinessCalibration();
    final threshold = coach.config.feedbackThreshold;

    final trained = today.trainedLifts.keys.toList();
    final reports = <int, CoachReport>{};
    for (final e in trained) {
      final r = coach.reportFor(e);
      if (r != null) reports[e.id!] = r;
    }

    final tuned = <(Exercise, CoachReport)>[
      for (final e in trained)
        if (reports[e.id!] case final r? when r.feedbackCount > 0) (e, r),
    ]..sort((a, b) => b.$2.calibration.abs().compareTo(a.$2.calibration.abs()));

    final mainIds = today.sessions == null
        ? const <int>[]
        : const DeloadWeekPlanner().mainLifts(
            today.sessions!,
            (id) =>
                today.library[id] != null &&
                CoachService.supports(today.library[id]!),
          );
    final velocity = <(Exercise, CoachReport)>[
      for (final id in mainIds)
        if (today.library[id] case final e?)
          if (reports[id] case final r? when r.changePercent != null) (e, r),
    ];

    // 4-week muscle group balance from recent sessions (includes archived
    // exercises' sets via today.muscleGroups, matching WeeklyReviewer).
    final now = CoachToday.now();
    final fourWeeksAgo = DateTime(now.year, now.month, now.day - 28);
    final byGroup = <String, ({int sets, double volume})>{};
    for (final s in today.sessions ?? const <TrainedSession>[]) {
      if (s.date.isBefore(fourWeeksAgo)) continue;
      s.workingSets.forEach((id, count) {
        final groups = today.muscleGroups[id] ?? const <String>[];
        for (final g in groups) {
          final prev = byGroup[g];
          byGroup[g] = (sets: (prev?.sets ?? 0) + count, volume: 0);
        }
      });
    }
    final balanceFlags = classifyMuscleGroupBalance(byGroup)
        .where((b) => b.status != BalanceStatus.balanced)
        .toList();

    final readinessText = calibration == null || calibration.lowDays == 0
        ? l10n.coachInsightsReadinessDefault
        : calibration.shifts
        ? l10n.coachInsightsReadinessShifts(calibration.lowDays)
        : l10n.coachInsightsReadinessStays(calibration.lowDays);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.coachInsightsTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.lg),

            // Readiness calibration
            Text(
              l10n.coachInsightsReadinessTitle,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              readinessText,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),

            const Divider(height: AppSpacing.xl),

            // Tuned lifts
            Text(
              l10n.coachInsightsCalibrationTitle,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (tuned.isEmpty)
              Text(
                l10n.coachInsightsCalibrationEmpty,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            else
              for (final (exercise, report) in tuned)
                _TunedRow(
                  exercise: exercise,
                  report: report,
                  threshold: threshold,
                ),

            const Divider(height: AppSpacing.xl),

            // Main lifts velocity
            Text(
              l10n.coachInsightsVelocityTitle,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (velocity.isEmpty)
              Text(
                l10n.coachInsightsVelocityEmpty,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            else
              for (final (exercise, report) in velocity)
                _VelocityRow(exercise: exercise, report: report),

            if (byGroup.length >= 2) ...[
              const Divider(height: AppSpacing.xl),
              Text(
                l10n.coachInsightsBalanceTitle,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (balanceFlags.isEmpty)
                Text(
                  l10n.coachInsightsBalanceBalanced,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                )
              else
                for (final b in balanceFlags)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(
                      b.status == BalanceStatus.underTrained
                          ? Icons.arrow_downward
                          : Icons.arrow_upward,
                      size: 18,
                      color: b.status == BalanceStatus.underTrained
                          ? scheme.tertiary
                          : scheme.primary,
                    ),
                    title: Text(muscleGroupLabel(l10n, b.muscleGroup)),
                    subtitle: Text(
                      b.status == BalanceStatus.underTrained
                          ? l10n.coachInsightsBalanceUnder(b.sets)
                          : l10n.coachInsightsBalanceOver(b.sets),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TunedRow extends StatelessWidget {
  const _TunedRow({
    required this.exercise,
    required this.report,
    required this.threshold,
  });

  final Exercise exercise;
  final CoachReport report;
  final double threshold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final cal = report.calibration;
    final (label, bg, fg) = cal >= threshold
        ? (
            l10n.coachInsightsCalibrationPush,
            context.semanticColors.success.withValues(alpha: 0.16),
            context.semanticColors.success,
          )
        : cal <= -threshold
        ? (
            l10n.coachInsightsCalibrationCareful,
            scheme.tertiaryContainer,
            scheme.onTertiaryContainer,
          )
        : (
            l10n.coachInsightsCalibrationStandard,
            scheme.surfaceContainerHighest,
            scheme.onSurfaceVariant,
          );
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(exercise.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(l10n.coachInsightsRatingsCount(report.feedbackCount)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm + 2,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(color: fg),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.restart_alt,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
            tooltip: l10n.coachInsightsResetTooltip,
            visualDensity: VisualDensity.compact,
            onPressed: exercise.id == null
                ? null
                : () => confirmCoachReset(
                    context,
                    exerciseId: exercise.id,
                    exerciseName: exercise.name,
                  ),
          ),
        ],
      ),
      onTap: () {
        Navigator.of(context).pop();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ExerciseDetailsScreen(exerciseId: exercise.id!),
          ),
        );
      },
    );
  }
}

class _VelocityRow extends StatelessWidget {
  const _VelocityRow({required this.exercise, required this.report});

  final Exercise exercise;
  final CoachReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final pct = ((report.changePercent ?? 0) * 100).round();
    final color = pct == 0
        ? scheme.onSurfaceVariant
        : pct > 0
        ? context.semanticColors.success
        : scheme.error;
    final delta = pct == 0
        ? '0%'
        : pct > 0
        ? '+$pct%'
        : '−${pct.abs()}%';
    final rel = report.relativeStrength;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(exercise.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: rel == null
          ? null
          : Text(l10n.coachRelativeStrength(formatDecimal(rel))),
      trailing: Text(
        delta,
        style: theme.textTheme.titleSmall?.copyWith(color: color),
      ),
      onTap: () {
        Navigator.of(context).pop();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ExerciseDetailsScreen(exerciseId: exercise.id!),
          ),
        );
      },
    );
  }
}
