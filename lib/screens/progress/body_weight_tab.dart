import '../weight_tracking_screen.dart';
import '../../l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/user_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/weight_format.dart';
import '../../widgets/chart_axis.dart';
import '../../widgets/weight_goal_card.dart';
import '../body/weight_note.dart';
import '../../l10n/l10n_format.dart';
import 'progress_charts.dart';
import '../../widgets/loading_indicator.dart';

class WeightProgressTab extends StatefulWidget {
  const WeightProgressTab({super.key});

  @override
  State<WeightProgressTab> createState() => _WeightProgressTabState();
}

class _WeightProgressTabState extends State<WeightProgressTab> {

  /// The display unit for every weight this screen renders. Stored weights
  /// are always kg; formatWeight converts before formatting.
  String get weightUnit => context.watch<UserProvider>().weightUnit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProgressProvider>().loadWeightProgress();
    });
  }

  // The Weight tab became the Coach tab, so logging a weight starts here.
  // A button above the content rather than a FAB, which covered the latest
  // entry whenever the page was too short to scroll.
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: () async {
                final progress = context.read<ProgressProvider>();
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const WeightTrackingScreen(),
                  ),
                );
                progress.loadWeightProgress();
              },
              icon: const Icon(Icons.monitor_weight),
              label: Text(AppLocalizations.of(context).progressLogWeight),
            ),
          ),
        ),
        Expanded(child: _buildContent(context)),
      ],
    );
  }

  Widget _buildContent(BuildContext context) {
    return Consumer<ProgressProvider>(
      builder: (context, progressProvider, child) {
        if (progressProvider.weightError != null) {
          return ChartLoadError(
            message: progressProvider.weightError!,
            onRetry: progressProvider.loadWeightProgress,
          );
        }

        // Loaded once, what is there stays up while it loads again.
        if (!progressProvider.weightLoaded) return const LoadingIndicator();

        final weightData = progressProvider.weightProgressData;

        if (weightData.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.monitor_weight,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.of(context).progressNoWeight,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  AppLocalizations.of(context).progressNoWeightBody,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          );
        }

        final trend = progressProvider.calculateWeightTrend();
        String change() => formatChange(
            (trend['change'] as double).abs(), weightUnit).replaceFirst('+', '');
        final weekly = progressProvider.weeklyWeightChange;
        // As on the Body screen, not for under 18s.
        final weeklyPercent =
            weekly == null ||
                context.watch<UserProvider>().body.isMinorIn(DateTime.now().year)
            ? null
            : weekly / (weightData.last['trend'] as double) * 100;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const WeightGoalCard(),
              const SizedBox(height: 16),

              // Weight Trend Card
              if (trend['trend'] != 'insufficient_data')
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocalizations.of(context).progressWeightTrend,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              trend['trend'] == 'increasing' 
                                  ? Icons.trending_up
                                  : trend['trend'] == 'decreasing'
                                      ? Icons.trending_down
                                      : Icons.trending_flat,
                              color: trend['trend'] == 'increasing'
                                  ? Theme.of(context).colorScheme.tertiary
                                  : trend['trend'] == 'decreasing'
                                      ? context.semanticColors.success
                                      : Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              switch (trend['trend']) {
                                'increasing' => AppLocalizations.of(context).progressTrendUp(change()),
                                'decreasing' => AppLocalizations.of(context).progressTrendDown(change()),
                                _ => AppLocalizations.of(context).progressTrendStable(change()),
                              },
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ],
                        ),
                        if (weeklyPercent != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            AppLocalizations.of(context).bodyRate(
                              formatChange(weekly!, weightUnit),
                              formatSigned(weeklyPercent),
                            ),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              
              const SizedBox(height: 16),
              
              // Weight Chart
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).progressWeightHistory,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 220,
                        child: _buildWeightChart(context, weightData),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppLocalizations.of(context).bodyTrendHint,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 16),
              
              // Recent Weight Entries
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).progressRecentEntries,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      RecentEntriesList(
                        key: ObjectKey(weightData),
                        ascendingData: weightData,
                        itemBuilder: (context, entry) {
                          final date = entry['date'] as DateTime;
                          final weight = entry['weight'] as double;
                          final notes = entry['notes'] as String?;

                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(_formatDate(date)),
                            subtitle: notes != null && notes.isNotEmpty ? Text(notes) : null,
                            trailing:
                                Text(formatWeight(weight, unit: weightUnit)),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatDate(DateTime date) => L10nFormat.date(date);

  Widget _buildWeightChart(
    BuildContext context,
    List<Map<String, dynamic>> weightData,
  ) {
    // Capture once during build() so fl_chart's tooltip callback never calls
    // context.watch() outside build().
    final unit = weightUnit;
    // Body-weight entries are stored in kg like everything else; plot in the
    // display unit so this chart and WeightTrackingScreen agree.
    final spots = <FlSpot>[];
    final trend = <FlSpot>[];
    for (var i = 0; i < weightData.length; i++) {
      final kg = (weightData[i]['weight'] as num?)?.toDouble() ?? 0;
      spots.add(FlSpot(i.toDouble(), kgToUnit(kg, unit)));
      trend.add(FlSpot(
          i.toDouble(), kgToUnit(weightData[i]['trend'] as double, unit)));
    }

    // The goal joins the axis range, so its line is on the chart even while
    // the target is still well below (or above) every logged weight.
    final targetKg = context.watch<UserProvider>().targetWeight;
    final target = targetKg == null ? null : kgToUnit(targetKg, unit);
    final axis = computeNiceAxis([
      ...spots.map((s) => s.y),
      ...trend.map((s) => s.y),
      ?target,
    ]);
    final xBounds = computeXBounds(spots.length);
    final xLabelStep = weightData.length <= 5 ? 1 : (weightData.length / 5).ceil();
    final secondary = Theme.of(context).colorScheme.secondary;

    return LineChart(
      LineChartData(
        minX: xBounds.minX,
        maxX: xBounds.maxX,
        minY: axis.minY,
        maxY: axis.maxY,
        // Same dashed style as the weekly-goal line on the Analytics tab.
        extraLinesData: target == null
            ? null
            : ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(
                    y: target,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    strokeWidth: 1.5,
                    dashArray: const [6, 4],
                    label: HorizontalLineLabel(
                      show: true,
                      alignment: Alignment.topRight,
                      style: Theme.of(context).textTheme.labelSmall,
                      labelResolver: (_) => AppLocalizations.of(context).progressGoalLine,
                    ),
                  ),
                ],
              ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: axis.interval,
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: buildLineTouchData(
          context,
          tooltipBuilder: (index) {
            final date = weightData[index]['date'] as DateTime;
            final weight = (weightData[index]['weight'] as num).toDouble();
            final note = weightData[index]['notes'] as String?;
            final smooth = weightData[index]['trend'] as double;
            return TooltipContent(
              header: L10nFormat.date(date),
              value:
                  '${formatWeight(weight, unit: unit)}\n'
                  '${AppLocalizations.of(context).bodyTrend} '
                  '${formatTenth(kgToUnit(smooth, unit))} $unit',
              note: note,
            );
          },
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 42,
              interval: axis.interval,
              getTitlesWidget: (value, meta) => Text(
                formatChartAxisValue(value, interval: axis.interval),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: xLabelStep.toDouble(),
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (!shouldShowChartXLabel(
                    index, weightData.length, xLabelStep)) {
                  return const SizedBox.shrink();
                }

                final date = weightData[index]['date'] as DateTime;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${date.day}/${date.month}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            // The trend is the line; the weigh-ins are the dots around it.
            spots: trend,
            // See the note on the exercise chart: a spline through sparse
            // points invents maxima and minima the data doesn't contain.
            isCurved: false,
            color: secondary,
            barWidth: 3,
            // No dots, so no tooltip of its own.
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: secondary.withValues(alpha: 0.2),
            ),
          ),
          LineChartBarData(
            spots: spots,
            color: Colors.transparent,
            barWidth: 0,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, bar, index) =>
                  FlDotCirclePainter(
                radius: spots.length <= 20 ? 3.5 : 2.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                strokeWidth: 1.5,
                strokeColor: Theme.of(context).colorScheme.surface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
