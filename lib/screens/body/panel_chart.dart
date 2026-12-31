import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n_format.dart';
import '../../widgets/chart_axis.dart';

/// A value on a calendar day (`epochDay`).
typedef DayValue = ({int day, double value});

/// One curve, or one cloud of dots, of a [PanelChart].
class ChartSeries {
  const ChartSeries({
    required this.points,
    required this.color,
    this.name,
    this.isFaint = false,
    this.mostDays,
  });

  /// Oldest first.
  final List<DayValue> points;
  final Color color;

  /// In the tooltip, and in the legend when there is more than one.
  final String? name;

  /// The raw values behind a trend: small dots without a line.
  final bool isFaint;

  /// Days between two points before the line breaks; null for never.
  final int? mostDays;

  bool _breaksAfter(int i) =>
      mostDays != null && points[i + 1].day - points[i].day > mostDays!;

  /// The points, with a hole where the line breaks.
  List<FlSpot> get _spots => [
    for (final (i, point) in points.indexed) ...[
      FlSpot(point.day.toDouble(), point.value),
      if (i < points.length - 1 && _breaksAfter(i)) FlSpot.nullSpot,
    ],
  ];

  /// The days with a break on both sides: a line would not show them.
  Set<double> get _alone => {
    for (final (i, point) in points.indexed)
      if ((i == 0 || _breaksAfter(i - 1)) &&
          (i == points.length - 1 || _breaksAfter(i)))
        point.day.toDouble(),
  };
}

/// Values over days, with the first and the last day under them.
class PanelChart extends StatelessWidget {
  const PanelChart({
    super.key,
    required this.series,
    required this.format,
    required this.semanticLabel,
    this.height = 160,
  });

  final List<ChartSeries> series;

  /// A value with its unit, for the tooltip.
  final String Function(double value) format;

  /// What a screen reader says instead of the picture.
  final String semanticLabel;
  final double height;

  static DateTime _date(int day) {
    final utc = DateTime.fromMillisecondsSinceEpoch(
      day * Duration.millisecondsPerDay,
      isUtc: true,
    );
    return DateTime(utc.year, utc.month, utc.day);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final axis = computeNiceAxis([
      for (final each in series)
        for (final point in each.points) point.value,
    ]);
    final days = [
      for (final each in series)
        for (final point in each.points) point.day,
    ]..sort();
    final curves = series.where((each) => !each.isFaint).length;
    final named = [
      for (final each in series)
        if (each.name != null) each,
    ];

    // Both on one day: no two dates to tell apart.
    final isOneDay = days.first == days.last;
    String dateOf(int day) => _date(days.last).year == _date(days.first).year
        ? L10nFormat.monthDay(_date(day))
        : L10nFormat.date(_date(day));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: semanticLabel,
          excludeSemantics: true,
          child: SizedBox(
            height: height,
            child: LineChart(
              LineChartData(
                minX: days.first - (isOneDay ? 1 : 0),
                maxX: days.last + (isOneDay ? 1 : 0),
                minY: axis.minY,
                maxY: axis.maxY,
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: axis.interval,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: scheme.outlineVariant.withValues(alpha: .5),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  bottomTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      interval: axis.interval,
                      getTitlesWidget: (value, meta) => Text(
                        formatChartAxisValue(
                          value,
                          interval: axis.interval,
                          abbreviateThousands: true,
                        ),
                        style: small,
                      ),
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => scheme.inverseSurface,
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipItems: (touched) => [
                      for (final (i, spot) in touched.indexed)
                        LineTooltipItem(
                          [
                            if (i == 0) dateOf(spot.x.round()),
                            [
                              ?series[spot.barIndex].name,
                              format(spot.y),
                            ].join(' '),
                          ].join('\n'),
                          theme.textTheme.bodySmall!.copyWith(
                            color: scheme.onInverseSurface,
                          ),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  for (final each in series)
                    LineChartBarData(
                      spots: each._spots,
                      color: each.isFaint ? Colors.transparent : each.color,
                      barWidth: each.isFaint ? 0 : 3,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        checkToShowDot: (spot, bar) =>
                            each.isFaint ||
                            spot == bar.spots.last ||
                            each._alone.contains(spot.x),
                        getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                          radius: each.isFaint ? 2 : 5,
                          color: each.color,
                          strokeWidth: 0,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: !each.isFaint && curves == 1,
                        color: each.color.withValues(alpha: .12),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(left: 40),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(dateOf(days.first), style: small),
              if (!isOneDay) Text(dateOf(days.last), style: small),
            ],
          ),
        ),
        if (named.length > 1)
          Padding(
            padding: const EdgeInsets.only(left: 40, top: 6),
            child: Wrap(
              spacing: 16,
              children: [
                for (final each in named)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: each.isFaint ? 4 : 12,
                        height: each.isFaint ? 4 : 3,
                        decoration: BoxDecoration(
                          color: each.color,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(each.name!, style: small),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
