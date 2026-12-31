import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/adaptive_energy.dart';
import '../../food/macros.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../widgets/body/body_state.dart';
import 'body_labels.dart';
import 'panel_chart.dart';
import 'panel_parts.dart';
import 'weight_note.dart';

/// What the lifter uses by their own logs, how that was worked out, and the
/// target that follows. The target changes only when they say so.
class EnergyCard extends StatelessWidget {
  const EnergyCard({super.key, required this.state});

  final BodyState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final progress = state.energySoFar;
    if (progress == null) return const SizedBox.shrink();
    final unit = context.select<UserProvider, String>((u) => u.weightUnit);
    final estimate = state.energyEstimate;
    final better = state.betterKcal;
    String kcal(num value) => formatWhole(context, (value / 10).round() * 10);
    int upTo(int value, int most) => value < most ? value : most;

    return PanelCard(
      title: l10n.energyTitle,
      children: [
        if (estimate == null) ...[
          PanelNote(l10n.energyCalibrating),
          const SizedBox(height: AppSpacing.md),
          PanelFigures([
            PanelFigure(
              value: l10n.bodySetsOf(
                upTo(progress.foodDays, neededFoodDays),
                neededFoodDays,
              ),
              label: l10n.energyFoodDays,
            ),
            PanelFigure(
              value: l10n.bodySetsOf(
                upTo(progress.weighIns, neededWeighIns),
                neededWeighIns,
              ),
              label: l10n.energyWeighIns,
            ),
          ]),
          if (progress.isEnough) ...[
            const SizedBox(height: AppSpacing.sm),
            PanelNote(l10n.energyOnMonday),
          ] else if (progress.weighIns >= neededWeighIns &&
              progress.span < neededSpan) ...[
            const SizedBox(height: AppSpacing.sm),
            PanelNote(l10n.energySpan(neededSpan - progress.span)),
          ],
        ] else ...[
          PanelFigure(
            value: '${kcal(estimate.maintenance)} kcal',
            label: l10n.energyADay,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            estimate.until == epochDay(startOfWeek(state.now))
                ? l10n.energyWhy(
                    estimate.foodDays,
                    kcal(estimate.eaten),
                    formatChange(estimate.weeklyKg, unit),
                  )
                : l10n.energyWhyUntil(
                    L10nFormat.monthDay(
                      addDays(
                        state.now,
                        estimate.until - 1 - epochDay(state.now),
                      ),
                    ),
                    estimate.foodDays,
                    kcal(estimate.eaten),
                    formatChange(estimate.weeklyKg, unit),
                  ),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (better != null) ...[
            const SizedBox(height: AppSpacing.md),
            FilledButton.tonal(
              onPressed: () => _use(context, better),
              child: Text(l10n.energyUse(formatWhole(context, better))),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          PanelNote(l10n.energyNote),
        ],
        if (state.energyWeeksSoFar.length >= neededWeeks) ...[
          const SizedBox(height: AppSpacing.lg),
          _OverTime(state: state),
        ],
      ],
    );
  }

  void _use(BuildContext context, int kcal) {
    final l10n = AppLocalizations.of(context);
    final user = context.read<UserProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final before = state.settings.macroTargets;
    final now = state.macroTargets!;
    // The lifter's own fat stays, the suggested one goes with the energy.
    var next = MacroTargets(
      kcal: kcal,
      protein: now.protein,
      fat: before?.fat ?? MacroTargets.usualFat(kcal),
    );
    if (next.kcalForCarbs < 0) {
      final protein = math.min(now.protein, kcal ~/ 4);
      final maxFat = math.max(0, (kcal - protein * 4) ~/ 9);
      next = MacroTargets(
        kcal: kcal,
        protein: protein,
        fat: math.min(MacroTargets.usualFat(kcal), maxFat),
      );
    }
    user.updateBody((b) => b.copyWith(macroTargets: () => next));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.energyUsed(formatWhole(context, kcal))),
          persist: false,
          action: SnackBarAction(
            label: l10n.backupsUndo,
            onPressed: () =>
                user.updateBody((b) => b.copyWith(macroTargets: () => before)),
          ),
        ),
      );
  }
}

/// Each Monday's estimate for up to half a year, with what was eaten.
class _OverTime extends StatelessWidget {
  const _OverTime({required this.state});

  final BodyState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    String kcal(double value) =>
        '${formatWhole(context, (value / 10).round() * 10)} kcal';
    String date(int day) =>
        L10nFormat.monthDay(addDays(state.now, day - epochDay(state.now)));
    ChartSeries line(
      String name,
      Color color,
      double Function(EnergyEstimate week) value,
    ) => ChartSeries(
      name: name,
      color: color,
      mostDays: 7,
      points: [
        for (final week in state.energyWeeksSoFar)
          (day: week.until, value: value(week)),
      ],
    );
    final series = [
      line(l10n.energyLineUsed, scheme.primary, (week) => week.maintenance),
      line(l10n.energyLineEaten, scheme.secondary, (week) => week.eaten),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.energyOverTime, style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        PanelChart(
          series: series,
          format: kcal,
          semanticLabel: [
            for (final each in series)
              l10n.bodyChartSummary(
                each.name!,
                kcal(each.points.first.value),
                date(each.points.first.day),
                kcal(each.points.last.value),
                date(each.points.last.day),
              ),
          ].join('. '),
        ),
        const SizedBox(height: AppSpacing.sm),
        PanelNote(l10n.energyOverTimeNote),
      ],
    );
  }
}
