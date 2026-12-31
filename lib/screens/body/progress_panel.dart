import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/body_math.dart';
import '../../body/body_region.dart';
import '../../body/weight_trend.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../models/body_measurement.dart';
import '../../models/daily_habits.dart';
import '../../models/habit_definition.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../utils/body_regions.dart';
import '../../utils/length_format.dart';
import '../../utils/weight_format.dart';
import '../../widgets/body/body_state.dart';
import 'body_labels.dart';
import 'balance_card.dart';
import 'girths_card.dart';
import 'habit_trends_card.dart';
import 'panel_chart.dart';
import 'panel_parts.dart';
import 'patterns_card.dart';
import 'weight_note.dart';

/// Under the figure on Progress: the weight curve, the last five weeks, the
/// sets per muscle and the measurements logged.
class ProgressPanel extends StatelessWidget {
  const ProgressPanel({
    super.key,
    required this.state,
    required this.onMuscle,
    required this.onShow,
  });

  final BodyState state;
  final ValueChanged<BodyRegion> onMuscle;

  /// Turns the figure to a muscle, without its sheet.
  final ValueChanged<BodyRegion> onShow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final body = context.watch<BodyProvider>();
    final unit = context.select<UserProvider, String>((u) => u.weightUnit);
    // Twelve weeks: long enough for a trend, short enough to see one. The
    // trend itself comes from every weigh-in, or it would start anew each day.
    final from = epochDay(state.now) - BodyProvider.historyDays;
    List<DayValue> recent(List<DayWeight> days) => [
      for (final each in days)
        if (each.day >= from) (day: each.day, value: kgToUnit(each.kg, unit)),
    ];
    final weighed = recent(body.dailyWeights);
    final trend = recent(body.weightTrend);
    final scheme = Theme.of(context).colorScheme;
    String weight(double value) => '${formatTenth(value)} $unit';
    String date(int day) =>
        L10nFormat.monthDay(addDays(state.now, day - epochDay(state.now)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.md),
        Text(
          _headline(l10n, trend, unit, date),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.md),
        PanelCard(
          title: l10n.bodyWeight,
          children: [
            if (trend.length < 2)
              PanelNote(l10n.bodyWeightEmpty)
            else ...[
              const SizedBox(height: AppSpacing.sm),
              PanelChart(
                format: weight,
                semanticLabel: l10n.bodyChartSummary(
                  l10n.bodyWeight,
                  weight(trend.first.value),
                  date(trend.first.day),
                  weight(trend.last.value),
                  date(trend.last.day),
                ),
                series: [
                  ChartSeries(
                    points: weighed,
                    color: scheme.onSurfaceVariant,
                    name: l10n.bodyWeighed,
                    isFaint: true,
                  ),
                  ChartSeries(
                    points: trend,
                    color: scheme.primary,
                    name: l10n.bodyTrend,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              WeightRateNote(state: state, unit: unit),
              const SizedBox(height: AppSpacing.sm),
              PanelNote(l10n.bodyTrendHint),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        GirthsCard(state: state),
        const SizedBox(height: AppSpacing.lg),
        _FiveWeeks(state: state, body: body),
        const SizedBox(height: AppSpacing.lg),
        HabitTrendsCard(state: state),
        PatternsCard(state: state),
        const SizedBox(height: AppSpacing.lg),
        _MuscleBars(state: state, onMuscle: onMuscle),
        BalanceCard(state: state, onShow: onShow),
        const SizedBox(height: AppSpacing.lg),
        _Measures(body: body, unit: unit),
      ],
    );
  }

  static String _headline(
    AppLocalizations l10n,
    List<DayValue> trend,
    String unit,
    String Function(int day) date,
  ) {
    if (trend.length < 2) return l10n.bodyProgressTitle;
    // The points are in the unit already.
    final change = trend.last.value - trend.first.value;
    final shown = (change.abs() * 10).roundToDouble() / 10;
    final since = date(trend.first.day);
    if (shown == 0) return l10n.bodyProgressSteady(since);
    return l10n.bodyProgressSince(
      '${change > 0 ? '+' : '−'}${formatDecimal(shown)} $unit',
      since,
    );
  }
}

/// What the squares of the last five weeks glow with.
enum _Glow { sets, habits, sleep, protein }

/// A square a day for five weeks: the sets done, or how much of the habits,
/// the sleep or the protein was reached, on the same grid to compare.
class _FiveWeeks extends StatefulWidget {
  const _FiveWeeks({required this.state, required this.body});

  final BodyState state;
  final BodyProvider body;

  @override
  State<_FiveWeeks> createState() => _FiveWeeksState();
}

class _FiveWeeksState extends State<_FiveWeeks> {
  _Glow _glow = _Glow.sets;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    final sets = List.filled(35, 0);
    for (final session in widget.body.sessions) {
      final age = daysBetween(session.date, state.now);
      if (age < 0 || age >= 35) continue;
      sets[34 - age] += session.workingSets.values.fold(0, (a, b) => a + b);
    }
    final sleep = HabitDefinition.ofCore(Habit.sleep);
    final sleepHabit =
        state.habitList.where((habit) => habit.isSameAs(sleep)).firstOrNull ??
        sleep;
    final format = HabitFormat(context, state.settings);

    /// How bright a day is, 0 to 1, and what it says.
    (double, String) of(int index) {
      final day = addDays(state.now, index - 34);
      final date = L10nFormat.monthDay(day);
      switch (_glow) {
        case _Glow.sets:
          final count = sets[index];
          return (
            count == 0 ? 0 : (.3 + .7 * count / 20).clamp(0, 1),
            l10n.bodyDaySets(date, count),
          );
        case _Glow.habits:
          final habits = state.habitList;
          final done = habits.isEmpty
              ? 0.0
              : habits.fold(
                      0.0,
                      (sum, h) => sum + state.habitProgress(h, day),
                    ) /
                    habits.length;
          return (done, '$date: ${(done * 100).round()}%');
        case _Glow.sleep:
          final hours = state.habitValue(sleepHabit, day);
          return (
            state.habitProgress(sleepHabit, day),
            '$date: ${hours == 0 ? l10n.habitNotLogged : format.full(sleepHabit, hours)}',
          );
        case _Glow.protein:
          final grams = widget.body.macrosOn(day).protein;
          return (
            (grams / state.proteinTarget).clamp(0, 1),
            '$date: ${l10n.foodGrams(formatWhole(context, grams))}',
          );
      }
    }

    return PanelCard(
      title: l10n.bodyFiveWeeks,
      children: [
        ChoiceChips<_Glow>(
          choices: {
            _Glow.sets: l10n.scoreSets,
            _Glow.habits: l10n.habitsTitle,
            _Glow.sleep: l10n.bodyHabitSleep,
            if (!state.isMinor) _Glow.protein: l10n.macroProtein,
          },
          isSelected: (glow) => glow == _glow,
          onTap: (glow) => setState(() => _glow = glow),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (var week = 0; week < 5; week++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (var day = 0; day < 7; day++) ...[
                  if (day > 0) const SizedBox(width: 6),
                  Expanded(
                    child: () {
                      final (glow, message) = of(week * 7 + day);
                      return Tooltip(
                        message: message,
                        triggerMode: TooltipTriggerMode.tap,
                        child: Container(
                          height: 26,
                          decoration: BoxDecoration(
                            color: Color.lerp(
                              scheme.surfaceContainerHighest,
                              scheme.secondary,
                              glow,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      );
                    }(),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        PanelNote(
          _glow == _Glow.sets
              ? l10n.bodyFiveWeeksHint
              : l10n.bodyFiveWeeksHabits,
        ),
      ],
    );
  }
}

/// The week's sets per muscle, most first. Also the way in for a screen
/// reader, which can't tap the figure.
class _MuscleBars extends StatefulWidget {
  const _MuscleBars({required this.state, required this.onMuscle});

  final BodyState state;
  final ValueChanged<BodyRegion> onMuscle;

  @override
  State<_MuscleBars> createState() => _MuscleBarsState();
}

class _MuscleBarsState extends State<_MuscleBars> {
  /// Every set whole, as Analytics and the coach's review count.
  bool _whole = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final counts = widget.state.setsIn(GlowPeriod.week);
    double setsOf(BodyRegion region) {
      final count = counts[region] ?? const SetCount();
      return _whole ? count.total.toDouble() : count.effective;
    }

    final regions = [...BodyRegion.values];
    mergeSortBy(regions, (region) => -setsOf(region));
    return PanelCard(
      title: l10n.bodySetsPerMuscle,
      children: [
        ChoiceChips<bool>(
          choices: {false: l10n.volumeHalf, true: l10n.volumeWhole},
          isSelected: (whole) => whole == _whole,
          onTap: (whole) => setState(() => _whole = whole),
        ),
        for (final region in regions)
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: () => widget.onMuscle(region),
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
                    child: ExcludeSemantics(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (setsOf(region) / (solidWeeklySets * 2))
                              .clamp(0, 1)
                              .toDouble(),
                          minHeight: 8,
                          color: scheme.secondary,
                          backgroundColor: scheme.surfaceContainerHighest,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text(
                      formatDecimal(setsOf(region)),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        PanelNote(_whole ? l10n.bodySetsPerMuscleHint : l10n.volumeHalfHint),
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
