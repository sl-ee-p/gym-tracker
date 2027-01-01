import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../dialogs/target_weight_dialog.dart';
import '../models/weight_goal.dart';
import '../providers/user_provider.dart';
import '../theme/app_theme.dart';
import '../utils/app_spacing.dart';
import '../utils/weight_format.dart';
import '../l10n/app_localizations.dart';

/// Progress towards the body-weight goal: a bar from the starting weight to
/// the target, with the distance left. Used on the Body Weight tab and as a
/// Home block.
///
/// With no goal set, [showWhenEmpty] decides between an invitation to set
/// one (the Body Weight tab) and nothing at all (the Home block — an empty
/// card on the dashboard would just be noise).
class WeightGoalCard extends StatelessWidget {
  const WeightGoalCard({super.key, this.showWhenEmpty = true});

  final bool showWhenEmpty;

  @override
  Widget build(BuildContext context) {
    final userProvider = context.watch<UserProvider>();
    final progress = userProvider.weightGoalProgress;
    final unit = userProvider.weightUnit;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    if (progress == null) {
      if (!showWhenEmpty) return const SizedBox.shrink();
      return Card(
        // The button under the words: beside them the Italian ones were left
        // a column a few letters wide.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: Text(AppLocalizations.of(context).goalNone),
              subtitle: Text(AppLocalizations.of(context).goalNoneBody),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: TextButton(
                onPressed: () => showTargetWeightDialog(context),
                child: Text(AppLocalizations.of(context).goalSet),
              ),
            ),
          ],
        ),
      );
    }

    final start = userProvider.userProfile?.targetWeightStart;
    final current = userProvider.currentWeight;
    final status = progress.reached
        ? AppLocalizations.of(context).goalReached
        : (progress.remainingKg == null
            ? AppLocalizations.of(context).goalLogWeight
            : progress.direction == WeightGoalDirection.lose
            ? AppLocalizations.of(context).goalToLose(formatWeight(progress.remainingKg!, unit: unit))
            : AppLocalizations.of(context).goalToGain(formatWeight(progress.remainingKg!, unit: unit)));

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showTargetWeightDialog(context),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    progress.reached ? Icons.check_circle : Icons.flag_outlined,
                    size: 20,
                    color: progress.reached
                        ? context.semanticColors.success
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(AppLocalizations.of(context).homeBlockWeightGoal,
                        style: theme.textTheme.titleMedium),
                  ),
                  Text(
                    formatWeight(progress.targetKg, unit: unit),
                    style: theme.textTheme.titleSmall,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (progress.fraction != null) ...[
                // The words beside it say the same.
                ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: LinearProgressIndicator(
                      value: progress.fraction,
                      minHeight: 8,
                      color: progress.reached
                          ? context.semanticColors.success
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Text(status, style: theme.textTheme.bodyMedium),
              if (start != null && current != null) ...[
                const SizedBox(height: 2),
                Text(
                  '${formatWeight(start, unit: unit)} → '
                  '${formatWeight(current, unit: unit)} → '
                  '${formatWeight(progress.targetKg, unit: unit)}',
                  style: muted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
