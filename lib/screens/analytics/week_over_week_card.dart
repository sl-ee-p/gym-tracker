import 'package:material_ui/material_ui.dart';
import '../../models/analytics.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import '../../l10n/app_localizations.dart';
import 'analytics_common.dart';

/// This week against last, as four deltas.
class WeekOverWeekCard extends StatelessWidget {
  const WeekOverWeekCard({super.key, required this.comparison, required this.weightUnit});

  final WeekComparison comparison;
  final String weightUnit;

  @override
  Widget build(BuildContext context) {
    final current = comparison.current;
    final previous = comparison.previous;
    final l10n = AppLocalizations.of(context);
    // Against a deload week a percentage misleads: last week's figure
    // stands in for it, and the note says why.
    String? instead(String value) => comparison.acrossDeload
        ? l10n.analyticsLastWeekValue(value)
        : null;

    return AnalyticsCard(
      title: AppLocalizations.of(context).analyticsWeekVsLast,
      subtitle: AppLocalizations.of(context).analyticsMondayToSunday,
      child: Column(
        children: [
          Row(
            children: [
              _DeltaTile(
                label: AppLocalizations.of(context).analyticsWorkouts,
                value: '${current.workouts}',
                percent: comparison.percentChange((s) => s.workouts),
                insteadOfPercent: instead('${previous.workouts}'),
              ),
              _DeltaTile(
                label: AppLocalizations.of(context).detailSets,
                value: '${current.sets}',
                percent: comparison.percentChange((s) => s.sets),
                insteadOfPercent: instead('${previous.sets}'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _DeltaTile(
                label: AppLocalizations.of(context).metricVolume,
                value: formatWeight(current.volumeKg, unit: weightUnit),
                percent: comparison.percentChange((s) => s.volumeKg),
                insteadOfPercent: instead(
                    formatWeight(previous.volumeKg, unit: weightUnit)),
              ),
              _DeltaTile(
                label: AppLocalizations.of(context).metricReps,
                value: '${current.reps}',
                percent: comparison.percentChange((s) => s.reps),
                insteadOfPercent: instead('${previous.reps}'),
              ),
            ],
          ),
          if (comparison.acrossDeload) ...[
            const SizedBox(height: AppSpacing.md),
            EmptySection(
              message: comparison.currentIsDeload
                  ? l10n.analyticsThisWeekIsDeload
                  : l10n.analyticsLastWeekWasDeload,
            ),
          ],
        ],
      ),
    );
  }
}

class _DeltaTile extends StatelessWidget {
  const _DeltaTile({
    required this.label,
    required this.value,
    required this.percent,
    this.insteadOfPercent,
  });

  final String label;
  final String value;

  /// Null when last week was zero — see [WeekComparison.percentChange].
  final double? percent;

  /// Shown in place of the change when there is no fair one to show.
  final String? insteadOfPercent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final success = context.semanticColors.success;
    final rounded = percent?.round() ?? 0;

    // A change under 1% rounds to zero and reads as flat; colouring it
    // green or red would be noise.
    final (color, icon) =
        insteadOfPercent != null || percent == null || rounded == 0
        ? (theme.colorScheme.onSurfaceVariant, Icons.remove)
        : rounded > 0
            ? (success, Icons.arrow_upward)
            : (theme.colorScheme.error, Icons.arrow_downward);

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelMedium),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Row(
            children: [
              if (insteadOfPercent == null) ...[
                Icon(icon, size: 12, color: color),
                const SizedBox(width: 2),
              ],
              // Flexible: the Italian wording wraps in a half-width tile.
              Flexible(
                child: Text(
                  insteadOfPercent ?? (percent == null
                      ? AppLocalizations.of(context).analyticsNoDataLastWeek
                      : AppLocalizations.of(context).analyticsVsLastWeek(rounded.abs())),
                  style: theme.textTheme.labelSmall?.copyWith(color: color),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
