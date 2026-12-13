import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/analytics.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_spacing.dart';
import '../../widgets/chart_axis.dart';
import '../../l10n/app_localizations.dart';
import 'analytics_common.dart';

/// Adherence to the weekly workout goal: a bar per week, coloured by whether
/// it met the goal, against a dashed reference line at the goal itself.
class ConsistencyCard extends StatelessWidget {
  const ConsistencyCard({super.key, required this.weeks});

  final List<WeeklyAdherence> weeks;

  @override
  Widget build(BuildContext context) {
    if (weeks.isEmpty) {
      return AnalyticsCard(
        title: AppLocalizations.of(context).analyticsConsistency,
        child: EmptySection(
          message: AppLocalizations.of(context).analyticsConsistencyEmpty,
        ),
      );
    }

    final theme = Theme.of(context);
    final success = context.semanticColors.success;
    final goal = weeks.first.goal;
    final rate = weeks.adherenceRate;
    final streak = weeks.currentStreak;

    final axis = computeNiceAxis(
      [
        for (final week in weeks) week.workouts.toDouble(),
        goal.toDouble(),
      ],
      startAtZero: true,
    );
    final xLabelStep = weeks.length <= 8 ? 1 : (weeks.length / 8).ceil();

    return AnalyticsCard(
      title: AppLocalizations.of(context).analyticsConsistency,
      subtitle: AppLocalizations.of(context).analyticsConsistencyBody(goal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  rate == null
                      ? AppLocalizations.of(context).analyticsNoData
                      : AppLocalizations.of(context).analyticsWeeksMet(weeks.metCount, weeks.length, (rate * 100).round()),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              // Never a "0-week" or broken-streak message — matching this
              // app's existing achievement philosophy (see Achievement):
              // this is additive good news only, silent otherwise.
              if (streak >= 1) _StreakChip(streak: streak),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 180,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                minY: 0,
                maxY: axis.maxY,
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: goal.toDouble(),
                      color: theme.colorScheme.onSurfaceVariant,
                      strokeWidth: 1.5,
                      dashArray: const [6, 4],
                    ),
                  ],
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) =>
                        theme.colorScheme.inverseSurface,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final week = weeks[group.x.toInt()];
                      return BarTooltipItem(
                        '${_weekLabel(week.weekStart)}\n'
                        '${AppLocalizations.of(context).analyticsOfGoal(week.workouts, week.goal)}',
                        TextStyle(
                          color: theme.colorScheme.onInverseSurface,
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
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      interval: axis.interval,
                      getTitlesWidget: (value, meta) => Text(
                        value.toStringAsFixed(0),
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: xLabelStep.toDouble(),
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < 0 || index >= weeks.length) {
                          return const SizedBox.shrink();
                        }
                        final isBoundary = index == weeks.length - 1;
                        if (!isBoundary && index % xLabelStep != 0) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            _weekLabel(weeks[index].weekStart),
                            style: theme.textTheme.labelSmall,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < weeks.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: weeks[i].workouts.toDouble(),
                          width: weeks.length > 20 ? 6 : 14,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(3)),
                          // A missed week is drawn neutrally, not in the
                          // error colour — the same anti-punitive stance
                          // WorkoutHeatmapCard takes: nothing here reads as
                          // broken.
                          color: weeks[i].metGoal
                              ? success
                              : theme.colorScheme.surfaceContainerHighest,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _weekLabel(DateTime weekStart) =>
      '${weekStart.day}/${weekStart.month}';
}

class _StreakChip extends StatelessWidget {
  const _StreakChip({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Chip(
      avatar:
          Icon(Icons.local_fire_department, size: 16, color: colors.success),
      label: Text(AppLocalizations.of(context).analyticsStreak(streak)),
      labelStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: colors.onSuccessContainer,
          ),
      backgroundColor: colors.successContainer,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }
}
