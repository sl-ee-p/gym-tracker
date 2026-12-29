import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import '../../coach/coach_models.dart' show DeloadWindow;
import '../../coach/deload_week.dart' show isDeloadWeek;
import '../../models/analytics.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import '../../widgets/chart_axis.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import 'analytics_common.dart';
import 'week_over_week_card.dart';

/// Horizontal bounds for an index-based line chart with [pointCount] points.
///
/// A private copy of progress_screen.dart's identical helper: Dart's `_`
/// privacy is per-file, so that one isn't reachable from here, and the logic
/// is a two-liner not worth promoting to a shared file for.
({double minX, double maxX}) _trendXBounds(int pointCount) {
  if (pointCount <= 1) return (minX: -0.5, maxX: 0.5);
  return (minX: 0, maxX: (pointCount - 1).toDouble());
}

/// What the long-term trend chart plots.
enum _TrendMetric {
  workouts('Workouts'),
  sets('Sets'),
  volume('Volume');

  const _TrendMetric(this.label);
  final String label;
}

/// Multi-week/month line chart of volume, workouts or sets — the long-term
/// counterpart to [WeekOverWeekCard]'s single this-week-vs-last comparison.
///
/// Regrouping on a granularity toggle is cheap and pure ([groupWorkoutTotals]
/// does no I/O), so this holds its own local UI state rather than triggering
/// a reload for every toggle.
class TrainingTrendCard extends StatefulWidget {
  const TrainingTrendCard({
    super.key,
    required this.totals,
    required this.weightUnit,
    this.deloadWeeks = const [],
  });

  final List<WorkoutTotal> totals;

  /// Marked on the weekly chart: a dip there was planned. A month holds
  /// other weeks too, so its points stay plain.
  final List<DeloadWindow> deloadWeeks;
  final String weightUnit;

  @override
  State<TrainingTrendCard> createState() => _TrainingTrendCardState();
}

class _TrainingTrendCardState extends State<TrainingTrendCard> {
  TrendGranularity _granularity = TrendGranularity.week;
  _TrendMetric _metric = _TrendMetric.volume;

  @override
  Widget build(BuildContext context) {
    if (widget.totals.isEmpty) {
      return AnalyticsCard(
        title: AppLocalizations.of(context).analyticsTrend,
        child: EmptySection(
          message: AppLocalizations.of(context).analyticsTrendEmpty,
        ),
      );
    }

    final theme = Theme.of(context);
    final points = groupWorkoutTotals(widget.totals, _granularity);
    final deload = [
      for (final point in points)
        _granularity == TrendGranularity.week &&
            isDeloadWeek(point.periodStart, widget.deloadWeeks),
    ];
    final spots = [
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), _metricValue(points[i])),
    ];
    final axis = computeNiceAxis(spots.map((s) => s.y).toList(),
        startAtZero: true, wholeNumbers: _metric != _TrendMetric.volume);
    final xBounds = _trendXBounds(points.length);
    final xLabelStep = points.length <= 6 ? 1 : (points.length / 6).ceil();
    final primary = theme.colorScheme.primary;

    return AnalyticsCard(
      title: AppLocalizations.of(context).analyticsTrend,
      subtitle: _granularity == TrendGranularity.week
          ? AppLocalizations.of(context).analyticsByWeek
          : AppLocalizations.of(context).analyticsByMonth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<_TrendMetric>(
                  initialValue: _metric,
                  isDense: true,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(context).progressMetric,
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final option in _TrendMetric.values)
                      DropdownMenuItem(
                          value: option, child: Text(switch (option) {
                            _TrendMetric.workouts => AppLocalizations.of(context).analyticsWorkouts,
                            _TrendMetric.sets => AppLocalizations.of(context).detailSets,
                            _TrendMetric.volume => AppLocalizations.of(context).metricVolume,
                          })),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _metric = value);
                  },
                ),
              ),
              SizedBox(width: AppSpacing.md),
              SegmentedButton<TrendGranularity>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                      value: TrendGranularity.week, label: Text(AppLocalizations.of(context).analyticsWeek)),
                  ButtonSegment(
                      value: TrendGranularity.month, label: Text(AppLocalizations.of(context).analyticsMonth)),
                ],
                selected: {_granularity},
                onSelectionChanged: (selection) =>
                    setState(() => _granularity = selection.first),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                minX: xBounds.minX,
                maxX: xBounds.maxX,
                minY: axis.minY,
                maxY: axis.maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: axis.interval,
                ),
                borderData: FlBorderData(show: false),
                lineTouchData: LineTouchData(
                  enabled: true,
                  handleBuiltInTouches: true,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) =>
                        theme.colorScheme.inverseSurface,
                    getTooltipItems: (touchedSpots) => touchedSpots.map((spot) {
                      final index =
                          spot.x.round().clamp(0, points.length - 1);
                      final point = points[index];
                      return LineTooltipItem(
                        '${_bucketLabel(point.periodStart)}'
                        '${deload[index] ? ' · ${AppLocalizations.of(context).coachDeloadWeekTitle}' : ''}\n'
                        '${_formatMetricValue(point)}',
                        TextStyle(
                          color: theme.colorScheme.onInverseSurface,
                          fontSize: 12,
                        ),
                      );
                    }).toList(),
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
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
                        final index = value.round();
                        if (!shouldShowChartXLabel(
                            index, points.length, xLabelStep)) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            _bucketLabel(points[index].periodStart),
                            style: theme.textTheme.labelSmall,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    // Straight segments, not a spline — see the identical
                    // note on the per-exercise chart in progress_screen.dart.
                    isCurved: false,
                    color: primary,
                    barWidth: 3,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, bar, index) =>
                          FlDotCirclePainter(
                        radius: spots.length <= 20 ? 4 : 2.5,
                        color: deload[index]
                            ? theme.colorScheme.surface
                            : primary,
                        strokeWidth: deload[index] ? 2 : 1.5,
                        strokeColor: deload[index]
                            ? primary
                            : theme.colorScheme.surface,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      color: primary.withValues(alpha: 0.2),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (deload.contains(true)) ...[
            const SizedBox(height: AppSpacing.sm),
            LegendChip(
              label: AppLocalizations.of(context).coachDeloadWeekTitle,
              color: primary,
              hollow: true,
            ),
          ],
        ],
      ),
    );
  }

  double _metricValue(TrendPoint point) => switch (_metric) {
        _TrendMetric.workouts => point.workouts.toDouble(),
        _TrendMetric.sets => point.sets.toDouble(),
        _TrendMetric.volume => kgToUnit(point.volumeKg, widget.weightUnit),
      };

  String _formatMetricValue(TrendPoint point) => switch (_metric) {
        _TrendMetric.workouts =>
          AppLocalizations.of(context).analyticsWorkoutCount(point.workouts),
        _TrendMetric.sets => AppLocalizations.of(context).workoutSetCount(point.sets),
        _TrendMetric.volume => formatWeight(point.volumeKg,
            unit: widget.weightUnit),
      };

  String _bucketLabel(DateTime periodStart) {
    if (_granularity == TrendGranularity.week) {
      return '${periodStart.day}/${periodStart.month}';
    }
    return L10nFormat.monthYearShort(periodStart);
  }
}
