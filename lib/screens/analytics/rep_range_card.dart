import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/analytics.dart';
import '../../utils/app_spacing.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/enum_labels.dart';
import 'analytics_common.dart';

/// Sets and volume grouped into strength/hypertrophy/endurance rep ranges.
class RepRangeBreakdownCard extends StatelessWidget {
  const RepRangeBreakdownCard({
    super.key,
    required this.breakdown,
    this.deloadShare = DeloadShare.none,
  });

  final List<RepRangeSummary> breakdown;

  /// How much of the range the figures leave out as deload weeks.
  final DeloadShare deloadShare;

  @override
  Widget build(BuildContext context) {
    // Every band is present in the data even when empty (see
    // AnalyticsService.repRangeBreakdown); only the populated ones belong on
    // the chart and legend.
    final entries = [
      for (final summary in breakdown)
        if (summary.sets > 0) summary,
    ];

    if (entries.isEmpty) {
      return AnalyticsCard(
        title: AppLocalizations.of(context).analyticsFocus,
        child: EmptySection(message: deloadShare == DeloadShare.all
              ? AppLocalizations.of(context).analyticsOnlyDeload
              : AppLocalizations.of(context).analyticsFocusEmpty),
      );
    }

    final totalSets = entries.fold(0, (a, b) => a + b.sets);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colors = [
      for (var i = 0; i < entries.length; i++)
        HSLColor.fromAHSL(
          1,
          (20 + i * (360 / entries.length)) % 360,
          isDark ? 0.42 : 0.52,
          isDark ? 0.60 : 0.50,
        ).toColor(),
    ];

    return AnalyticsCard(
      title: AppLocalizations.of(context).analyticsFocus,
      subtitle: deloadShare == DeloadShare.none
          ? AppLocalizations.of(context).analyticsFocusBody
          : '${AppLocalizations.of(context).analyticsFocusBody}. '
              '${AppLocalizations.of(context).analyticsDeloadLeftOut}',
      child: Row(
        children: [
          SizedBox(
            width: 130,
            height: 130,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 34,
                sections: [
                  for (var i = 0; i < entries.length; i++)
                    PieChartSectionData(
                      value: entries[i].sets.toDouble(),
                      color: colors[i],
                      radius: 26,
                      title: entries[i].sets / totalSets >= 0.08
                          ? '${(entries[i].sets / totalSets * 100).round()}%'
                          : '',
                      titleStyle: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < entries.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: colors[i], shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${entries[i].band.localizedLabel(AppLocalizations.of(context))} · '
                            '${entries[i].band.localizedRangeLabel(AppLocalizations.of(context))}',
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium,
                          ),
                        ),
                        Text(
                          AppLocalizations.of(context).workoutSetCount(entries[i].sets),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
