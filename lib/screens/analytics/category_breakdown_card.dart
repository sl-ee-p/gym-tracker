import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/data_labels.dart';
import 'analytics_common.dart';

/// Where the training went, as a share of total volume per category.
class CategoryBreakdownCard extends StatelessWidget {
  const CategoryBreakdownCard({
    super.key,
    required this.volumeByCategory,
    required this.weightUnit,
  });

  final Map<String, double> volumeByCategory;
  final String weightUnit;

  @override
  Widget build(BuildContext context) {
    final total = volumeByCategory.values.fold(0.0, (a, b) => a + b);
    if (volumeByCategory.isEmpty || total <= 0) {
      return AnalyticsCard(
        title: AppLocalizations.of(context).analyticsVolumeSplit,
        child: EmptySection(message: AppLocalizations.of(context).analyticsVolumeSplitEmpty),
      );
    }

    final entries = volumeByCategory.entries.where((e) => e.value > 0).toList();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colors = [
      for (var i = 0; i < entries.length; i++)
        HSLColor.fromAHSL(
          1,
          (150 + i * (360 / entries.length)) % 360,
          isDark ? 0.42 : 0.52,
          isDark ? 0.60 : 0.50,
        ).toColor(),
    ];

    return AnalyticsCard(
      title: AppLocalizations.of(context).analyticsVolumeSplit,
      subtitle: AppLocalizations.of(context).analyticsVolumeSplitBody,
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
                      value: entries[i].value,
                      color: colors[i],
                      radius: 26,
                      // Percentages only, and only when the slice is big
                      // enough to hold the text — the legend carries the rest.
                      title: entries[i].value / total >= 0.08
                          ? '${(entries[i].value / total * 100).round()}%'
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
                            categoryLabel(AppLocalizations.of(context), entries[i].key),
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium,
                          ),
                        ),
                        Text(
                          formatWeight(entries[i].value, unit: weightUnit),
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
