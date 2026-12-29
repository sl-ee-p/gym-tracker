import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/body_math.dart';
import '../../body/body_region.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../models/body_measurement.dart';
import '../../models/weight_entry.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../utils/body_regions.dart';
import '../../utils/length_format.dart';
import '../../utils/weight_format.dart';
import '../../widgets/body/body_state.dart';
import '../../widgets/chart_axis.dart';
import 'panel_parts.dart';

/// Under the figure on Progress: the weight curve, the last five weeks, the
/// sets per muscle and the measurements logged.
class ProgressPanel extends StatelessWidget {
  const ProgressPanel({super.key, required this.state, required this.onMuscle});

  final BodyState state;
  final ValueChanged<BodyRegion> onMuscle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final body = context.watch<BodyProvider>();
    final unit = context.select<UserProvider, String>((u) => u.weightUnit);
    // Twelve weeks: long enough for a trend, short enough to see one.
    final from = addDays(state.now, -BodyProvider.historyDays);
    final weighIns = [
      for (final entry in body.weighIns)
        if (!entry.date.isBefore(from)) entry,
    ];
    // The chart has a place a day: the last of each.
    final daily = {for (final entry in weighIns) epochDay(entry.date): entry}
        .values
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.md),
        Text(
          _headline(l10n, weighIns, unit),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.md),
        PanelCard(
          title: l10n.bodyWeight,
          children: [
            if (daily.length < 2)
              PanelNote(l10n.bodyWeightEmpty)
            else ...[
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 160,
                child: _WeightChart(entries: daily, unit: unit),
              ),
              const SizedBox(height: AppSpacing.xs),
              Padding(
                padding: const EdgeInsets.only(left: 40),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final entry in [weighIns.first, weighIns.last])
                      Text(
                        L10nFormat.monthDay(entry.date),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _FiveWeeks(state: state, body: body),
        const SizedBox(height: AppSpacing.lg),
        _MuscleBars(state: state, onMuscle: onMuscle),
        const SizedBox(height: AppSpacing.lg),
        _Measures(body: body, unit: unit),
      ],
    );
  }

  static String _headline(
    AppLocalizations l10n,
    List<WeightEntry> entries,
    String unit,
  ) {
    if (entries.length < 2) return l10n.bodyProgressTitle;
    final change = entries.last.weight - entries.first.weight;
    final since = L10nFormat.monthDay(entries.first.date);
    final shown = (kgToUnit(change.abs(), unit) * 10).roundToDouble() / 10;
    if (shown == 0) return l10n.bodyProgressSteady(since);
    return l10n.bodyProgressSince(
      '${change > 0 ? '+' : '−'}${formatDecimal(shown)} $unit',
      since,
    );
  }
}

class _WeightChart extends StatelessWidget {
  const _WeightChart({required this.entries, required this.unit});

  final List<WeightEntry> entries;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final spots = [
      for (final entry in entries)
        FlSpot(epochDay(entry.date).toDouble(), kgToUnit(entry.weight, unit)),
    ];
    final values = [for (final spot in spots) spot.y];
    final axisY = computeNiceAxis(values);
    final axis = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return LineChart(
      LineChartData(
        minY: axisY.minY,
        maxY: axisY.maxY,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: axisY.interval,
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
              interval: axisY.interval,
              getTitlesWidget: (value, meta) => Text(
                formatChartAxisValue(value, interval: axisY.interval),
                style: axis,
              ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => scheme.inverseSurface,
            getTooltipItems: (touched) => [
              for (final spot in touched)
                LineTooltipItem(
                  '${formatDecimal((spot.y * 10).roundToDouble() / 10)} $unit\n'
                  '${L10nFormat.monthDay(entries[spot.spotIndex].date)}',
                  theme.textTheme.bodySmall!.copyWith(
                    color: scheme.onInverseSurface,
                  ),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            color: scheme.primary,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(
              checkToShowDot: (spot, _) => spot == spots.last,
              getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                radius: 5,
                color: scheme.secondary,
                strokeWidth: 0,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              color: scheme.primary.withValues(alpha: .12),
            ),
          ),
        ],
      ),
    );
  }
}

/// A square a day for five weeks, glowing with the sets done.
class _FiveWeeks extends StatelessWidget {
  const _FiveWeeks({required this.state, required this.body});

  final BodyState state;
  final BodyProvider body;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final sets = List.filled(35, 0);
    for (final session in body.sessions) {
      final age = daysBetween(session.date, state.now);
      if (age < 0 || age >= 35) continue;
      sets[34 - age] += session.workingSets.values.fold(0, (a, b) => a + b);
    }
    return PanelCard(
      title: l10n.bodyFiveWeeks,
      children: [
        for (var week = 0; week < 5; week++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (var day = 0; day < 7; day++) ...[
                  if (day > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Tooltip(
                      message: l10n.bodyDaySets(
                        L10nFormat.monthDay(
                          addDays(state.now, week * 7 + day - 34),
                        ),
                        sets[week * 7 + day],
                      ),
                      triggerMode: TooltipTriggerMode.tap,
                      child: Container(
                        height: 26,
                        decoration: BoxDecoration(
                          color: Color.lerp(
                            scheme.surfaceContainerHighest,
                            scheme.secondary,
                            _glow(sets[week * 7 + day]),
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        PanelNote(l10n.bodyFiveWeeksHint),
      ],
    );
  }

  static double _glow(int sets) =>
      sets == 0 ? 0 : (.3 + .7 * sets / 20).clamp(0, 1);
}

/// The week's sets per muscle, most first. Also the way in for a screen
/// reader, which can't tap the figure.
class _MuscleBars extends StatelessWidget {
  const _MuscleBars({required this.state, required this.onMuscle});

  final BodyState state;
  final ValueChanged<BodyRegion> onMuscle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final sets = state.setsIn(GlowPeriod.week);
    final regions = [...BodyRegion.values];
    mergeSortBy(regions, (region) => -(sets[region] ?? 0));
    return PanelCard(
      title: l10n.bodySetsPerMuscle,
      children: [
        for (final region in regions)
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: () => onMuscle(region),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  SizedBox(
                    width: 124,
                    child: Text(
                      region.label(l10n),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: ((sets[region] ?? 0) / (solidWeeklySets * 2))
                            .clamp(0, 1)
                            .toDouble(),
                        minHeight: 8,
                        color: scheme.secondary,
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '${sets[region] ?? 0}',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        PanelNote(l10n.bodySetsPerMuscleHint),
      ],
    );
  }
}

/// The days something was measured or weighed, newest first.
class _Measures extends StatelessWidget {
  const _Measures({required this.body, required this.unit});

  final BodyProvider body;
  final String unit;

  static const _most = 12;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final lengthUnit = lengthUnitFor(unit);

    // Per day: the last weight and the last of each measurement there is a
    // column for. A day of others only would be an empty row.
    const shown = {
      MeasurementType.waist,
      MeasurementType.chest,
      MeasurementType.leftArm,
      MeasurementType.rightArm,
    };
    final days = <int, (DateTime, double?, Map<MeasurementType, double>)>{};
    for (final entry in body.measurements) {
      if (!shown.contains(entry.type)) continue;
      final key = epochDay(entry.date);
      final day = days[key] ?? (entry.date, null, <MeasurementType, double>{});
      days[key] = (day.$1, day.$2, {...day.$3, entry.type: entry.value});
    }
    for (final entry in body.weighIns) {
      final key = epochDay(entry.date);
      final day = days[key] ?? (entry.date, null, <MeasurementType, double>{});
      days[key] = (day.$1, entry.weight, day.$3);
    }
    final keys = days.keys.toList()..sort((a, b) => b - a);

    double? arm(Map<MeasurementType, double> m) {
      final sides = [?m[MeasurementType.leftArm], ?m[MeasurementType.rightArm]];
      return sides.isEmpty
          ? null
          : sides.reduce((a, b) => a + b) / sides.length;
    }

    String number(double? v) =>
        v == null ? '' : formatDecimal((v * 10).roundToDouble() / 10);
    String length(double? cm) =>
        number(cm == null ? null : cmToUnit(cm, lengthUnit));

    TableRow row(List<String> cells, {bool head = false}) => TableRow(
      children: [
        for (final (i, cell) in cells.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Text(
              cell,
              maxLines: 1,
              textAlign: i == 0 ? TextAlign.start : TextAlign.end,
              style: head
                  ? theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    )
                  : theme.textTheme.bodyMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
            ),
          ),
      ],
    );

    return PanelCard(
      title: l10n.bodyMeasuresTitle,
      trailing: Text(
        '$unit · $lengthUnit',
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      children: [
        if (keys.isEmpty)
          PanelNote(l10n.bodyMeasuresEmpty)
        else
          Table(
            columnWidths: const {0: FlexColumnWidth(1.35)},
            children: [
              row([
                l10n.bodyMeasuresDate,
                l10n.bodyWeight,
                l10n.measureWaist,
                l10n.measureChest,
                l10n.bodyGirthArm,
              ], head: true),
              for (final key in keys.take(_most))
                () {
                  final (date, weight, values) = days[key]!;
                  return row([
                    L10nFormat.monthDay(date),
                    number(weight == null ? null : kgToUnit(weight, unit)),
                    length(values[MeasurementType.waist]),
                    length(values[MeasurementType.chest]),
                    length(arm(values)),
                  ]);
                }(),
            ],
          ),
      ],
    );
  }
}
