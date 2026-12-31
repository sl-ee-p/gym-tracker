import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../models/analytics.dart';
import '../../models/exercise.dart';
import '../../providers/exercise_provider.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import '../../widgets/chart_axis.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/data_labels.dart';
import 'analytics_common.dart';

/// Stacked weekly bars, one segment per muscle group.
class MuscleGroupVolumeCard extends StatelessWidget {
  const MuscleGroupVolumeCard({
    super.key,
    required this.weeks,
    required this.weightUnit,
  });

  final List<MuscleGroupWeek> weeks;
  final String weightUnit;

  @override
  Widget build(BuildContext context) {
    if (weeks.isEmpty) {
      return AnalyticsCard(
        title: AppLocalizations.of(context).analyticsVolumeByGroup,
        child: EmptySection(
          message: AppLocalizations.of(context).analyticsWeightedEmpty,
        ),
      );
    }

    // Rank groups by total volume so the legend and the stack order agree, and
    // so the colour a group gets is stable across the whole card.
    final totals = <String, double>{};
    for (final week in weeks) {
      week.volumeByGroup.forEach((group, volume) {
        totals[group] = (totals[group] ?? 0) + volume;
      });
    }
    final groups = totals.keys.toList()
      ..sort((a, b) => totals[b]!.compareTo(totals[a]!));
    final palette = _groupPalette(context, groups.length);

    // A shared nice axis rather than fl_chart's automatic ticks, which packed
    // the side of the chart with numbers.
    final weekTotals = [
      for (final week in weeks)
        kgToUnit(week.volumeByGroup.values.fold(0.0, (a, b) => a + b),
            weightUnit),
    ];
    if (weekTotals.every((v) => v <= 0)) {
      return AnalyticsCard(
        title: AppLocalizations.of(context).analyticsVolumeByGroup,
        child: EmptySection(
          message: AppLocalizations.of(context).analyticsWeightedEmpty,
        ),
      );
    }
    final axis = computeNiceAxis(weekTotals, startAtZero: true);

    return AnalyticsCard(
      title: AppLocalizations.of(context).analyticsVolumeByGroup,
      subtitle: context.select<ExerciseProvider, bool>((p) => p.exercises
              .any((e) => e.loadType != LoadType.external))
          ? '${AppLocalizations.of(context).analyticsWeeksCovered} '
              '${AppLocalizations.of(context).analyticsVolumeByGroupBody} '
              '${AppLocalizations.of(context).analyticsBodyweightBySets}'
          : '${AppLocalizations.of(context).analyticsWeeksCovered} '
              '${AppLocalizations.of(context).analyticsVolumeByGroupBody}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                minY: 0,
                maxY: axis.maxY,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) =>
                        Theme.of(context).colorScheme.inverseSurface,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final week = weeks[group.x.toInt()];
                      final total =
                          week.volumeByGroup.values.fold(0.0, (a, b) => a + b);
                      return BarTooltipItem(
                        '${_weekLabel(week.weekStart)}\n'
                        '${formatWeight(total, unit: weightUnit)}',
                        TextStyle(
                          color:
                              Theme.of(context).colorScheme.onInverseSurface,
                          fontSize: 12,
                        ),
                      );
                    },
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: axis.interval,
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      interval: axis.interval,
                      getTitlesWidget: (value, meta) => Text(
                        formatChartAxisValue(
                          value,
                          interval: axis.interval,
                          abbreviateThousands: true,
                        ),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < 0 || index >= weeks.length) {
                          return const SizedBox.shrink();
                        }
                        // Every other label, so they don't collide at 12 weeks.
                        if (weeks.length > 6 && index.isOdd) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            _weekLabel(weeks[index].weekStart),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < weeks.length; i++)
                    _stackedBar(i, weeks[i], groups, palette),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              for (var i = 0; i < groups.length; i++)
                LegendChip(label: muscleGroupLabel(AppLocalizations.of(context), groups[i]), color: palette[i]),
            ],
          ),
        ],
      ),
    );
  }

  BarChartGroupData _stackedBar(
    int index,
    MuscleGroupWeek week,
    List<String> groups,
    List<Color> palette,
  ) {
    // fl_chart stacks by cumulative from/to ranges rather than by segment
    // height, so this walks a running total.
    final items = <BarChartRodStackItem>[];
    var running = 0.0;
    for (var i = 0; i < groups.length; i++) {
      final volume = week.volumeByGroup[groups[i]];
      if (volume == null || volume <= 0) continue;
      final from = kgToUnit(running, weightUnit);
      running += volume;
      items.add(BarChartRodStackItem(
          from, kgToUnit(running, weightUnit), palette[i]));
    }

    return BarChartGroupData(
      x: index,
      barRods: [
        BarChartRodData(
          toY: kgToUnit(running, weightUnit),
          width: 14,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
          rodStackItems: items,
          color: Colors.transparent,
        ),
      ],
    );
  }

  /// Evenly spaced hues at a fixed saturation and lightness, tuned per
  /// brightness. Generated rather than a fixed list so an unusual set of
  /// muscle-group tags still gets distinguishable colours.
  List<Color> _groupPalette(BuildContext context, int count) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return [
      for (var i = 0; i < count; i++)
        HSLColor.fromAHSL(
          1,
          (200 + i * (360 / (count == 0 ? 1 : count))) % 360,
          isDark ? 0.45 : 0.55,
          isDark ? 0.62 : 0.48,
        ).toColor(),
    ];
  }

  String _weekLabel(DateTime weekStart) =>
      '${weekStart.day}/${weekStart.month}';
}
