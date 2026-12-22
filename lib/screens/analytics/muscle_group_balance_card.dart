import 'package:material_ui/material_ui.dart';
import '../../models/analytics.dart';
import '../../utils/app_spacing.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/data_labels.dart';
import 'analytics_common.dart';

/// Which muscle groups are getting disproportionately little (or much) work
/// relative to the rest, as a ranked list rather than a chart — this is a
/// status judgement per group, not a data series.
class MuscleGroupBalanceCard extends StatelessWidget {
  const MuscleGroupBalanceCard({
    super.key,
    required this.balances,
    this.deloadShare = DeloadShare.none,
  });

  final List<MuscleGroupBalance> balances;

  /// How much of the range the figures leave out as deload weeks.
  final DeloadShare deloadShare;

  @override
  Widget build(BuildContext context) {
    if (balances.isEmpty) {
      return AnalyticsCard(
        title: AppLocalizations.of(context).analyticsBalance,
        child: EmptySection(
          message: deloadShare == DeloadShare.all
              ? AppLocalizations.of(context).analyticsOnlyDeload
              : AppLocalizations.of(context).analyticsBalanceEmpty,
        ),
      );
    }

    final theme = Theme.of(context);
    final underTrained = [
      for (final b in balances)
        if (b.status == BalanceStatus.underTrained) b,
    ];
    final summary = underTrained.isEmpty
        ? AppLocalizations.of(context).analyticsBalanced
        : AppLocalizations.of(context).analyticsUnderTrained(muscleGroupsLabel(AppLocalizations.of(context), underTrained.map((b) => b.muscleGroup)));

    return AnalyticsCard(
      title: AppLocalizations.of(context).analyticsBalance,
      subtitle: deloadShare == DeloadShare.none
          ? AppLocalizations.of(context).analyticsBalanceBody
          : '${AppLocalizations.of(context).analyticsBalanceBody}. '
              '${AppLocalizations.of(context).analyticsDeloadLeftOut}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            summary,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: underTrained.isEmpty
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.error,
              fontWeight: underTrained.isEmpty ? null : FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final balance in balances)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _MuscleGroupBalanceRow(balance: balance),
            ),
        ],
      ),
    );
  }
}

class _MuscleGroupBalanceRow extends StatelessWidget {
  const _MuscleGroupBalanceRow({required this.balance});

  final MuscleGroupBalance balance;

  /// The meter's full-width value. Ratios beyond this still show as a full
  /// bar rather than being clipped out of view.
  static const _maxRatio = 2.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUnder = balance.status == BalanceStatus.underTrained;
    // No "warning" tone exists in this theme (only error/success), so an
    // over-trained group gets the same neutral treatment as a balanced one —
    // only under-trained is flagged.
    final color =
        isUnder ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant;
    final fraction = (balance.ratioToAverage / _maxRatio).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(muscleGroupLabel(AppLocalizations.of(context), balance.muscleGroup), style: theme.textTheme.bodyMedium),
            ),
            Text(
              AppLocalizations.of(context).workoutSetCount(balance.sets),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: Stack(
            children: [
              Container(
                height: 6,
                color: theme.colorScheme.surfaceContainerHighest,
              ),
              FractionallySizedBox(
                widthFactor: fraction,
                child: Container(height: 6, color: color),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
