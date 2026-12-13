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
              ),
              _DeltaTile(
                label: AppLocalizations.of(context).detailSets,
                value: '${current.sets}',
                percent: comparison.percentChange((s) => s.sets),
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
              ),
              _DeltaTile(
                label: AppLocalizations.of(context).metricReps,
                value: '${current.reps}',
                percent: comparison.percentChange((s) => s.reps),
              ),
            ],
          ),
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
  });

  final String label;
  final String value;

  /// Null when last week was zero — see [WeekComparison.percentChange].
  final double? percent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final success = context.semanticColors.success;
    final rounded = percent?.round() ?? 0;

    // A change under 1% rounds to zero and reads as flat; colouring it
    // green or red would be noise.
    final (color, icon) = percent == null || rounded == 0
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
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 2),
              // Flexible: the Italian wording wraps in a half-width tile.
              Flexible(
                child: Text(
                  percent == null
                      ? AppLocalizations.of(context).analyticsNoDataLastWeek
                      : AppLocalizations.of(context).analyticsVsLastWeek(rounded.abs()),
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
