import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../body/body_math.dart';
import '../../body/body_region.dart';
import '../../body/muscle_balance.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import '../../widgets/body/body_state.dart';
import 'panel_parts.dart';

/// Muscles that work against each other, with the sets of each over a month.
/// Nothing at all in a month without any.
class BalanceCard extends StatelessWidget {
  const BalanceCard({super.key, required this.state, required this.onShow});

  final BodyState state;

  /// Turns the figure to the muscle with fewer.
  final ValueChanged<BodyRegion> onShow;

  static (String, String) _names(AppLocalizations l, MusclePair pair) =>
      switch (pair) {
        MusclePair.chestAndBack => (l.regionChest, l.balanceBack),
        MusclePair.quadsAndHamstrings => (l.regionQuads, l.regionHamstrings),
        MusclePair.shoulders => (l.balanceShoulders, l.regionRearDelts),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sets = state.effectiveIn(GlowPeriod.month);
    final pairs = [
      for (final pair in MusclePair.values) PairSets.of(pair, sets),
    ];
    final most = pairs.fold(
      0.0,
      (most, each) => math.max(most, math.max(each.first, each.second)),
    );
    if (most == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: PanelCard(
        title: l10n.balanceTitle,
        children: [
          for (final each in pairs) _pair(context, each, most),
          const SizedBox(height: AppSpacing.sm),
          PanelNote(l10n.balanceNote),
        ],
      ),
    );
  }

  Widget _pair(BuildContext context, PairSets each, double most) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (first, second) = _names(l10n, each.pair);
    final less = each.isUneven
        ? l10n.balanceLess(each.fewer == each.pair.first ? first : second)
        : null;
    Widget bar(String name, double sets) => Row(
      children: [
        SizedBox(
          width: 124,
          child: Text(name, style: theme.textTheme.bodyMedium),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: sets / most,
              minHeight: 8,
              color: scheme.secondary,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            formatDecimal(sets),
            textAlign: TextAlign.end,
            style: theme.textTheme.titleSmall,
          ),
        ),
      ],
    );
    void show() => onShow(each.fewer);
    return Semantics(
      button: true,
      label: [
        l10n.balanceSemantics(
          first,
          formatDecimal(each.first),
          second,
          formatDecimal(each.second),
        ),
        ?less,
      ].join('. '),
      onTapHint: l10n.balanceShow,
      excludeSemantics: true,
      onTap: show,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: show,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              bar(first, each.first),
              const SizedBox(height: AppSpacing.xs),
              bar(second, each.second),
              if (less != null) ...[
                const SizedBox(height: AppSpacing.xs),
                PanelNote(less),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
