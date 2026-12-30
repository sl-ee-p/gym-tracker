import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/body_math.dart';
import '../../body/body_region.dart';
import '../../body/muscle_recovery.dart';
import '../../body/training_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_spacing.dart';
import '../../utils/body_regions.dart';
import '../../utils/weight_format.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/body/body_state.dart';
import '../exercise_details_screen.dart';

/// What a muscle does, how to feel it, this week's sets and the exercises
/// that train it.
Future<void> showMuscleSheet(BuildContext context, BodyRegion region) =>
    showAppSheet<void>(
      context: context,
      builder: (_) => _MuscleSheet(region: region),
    );

class _MuscleSheet extends StatelessWidget {
  const _MuscleSheet({required this.region});

  final BodyRegion region;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final state = BodyState.of(context);
    final count = state.setsIn(GlowPeriod.week)[region] ?? const SetCount();
    final sets = count.effective;
    final last = state.lastWorked(region);
    final priority = state.settings.priorities.contains(region);
    // The ones done lately first.
    final exercises = [
      for (final exercise in state.library.values)
        if (!exercise.isArchived &&
            bodyRegionsOf(exercise.muscleGroups).contains(region))
          exercise,
    ];
    exercises.sort((a, b) {
      final x = state.lastDone[a.id], y = state.lastDone[b.id];
      if (x != null && y != null && x != y) return y.compareTo(x);
      if ((x == null) != (y == null)) return x == null ? 1 : -1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .72,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(region.label(l10n), style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            Text(region.role(l10n), style: theme.textTheme.bodyLarge),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                SizedBox.square(
                  dimension: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: (sets / solidWeeklySets).clamp(0, 1).toDouble(),
                        strokeWidth: 4,
                        color: scheme.secondary,
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                      Text(
                        formatDecimal(sets),
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Text(
                    [
                      if (count.total == 0)
                        l10n.bodyMuscleSets(0)
                      else
                        l10n.volumeSplit(count.direct, count.indirect),
                      switch (VolumeZone.of(sets)) {
                        VolumeZone.little => l10n.volumeLittle(solidWeeklySets),
                        VolumeZone.some => l10n.volumeSome(solidWeeklySets),
                        VolumeZone.solid => l10n.bodyMuscleSetsGood,
                        VolumeZone.plenty => l10n.volumePlenty(
                          2 * solidWeeklySets,
                        ),
                      },
                    ].join(' '),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
            if (last != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.recoveryTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                [
                  switch (RecoveryStage.of(state.fatigue(region))) {
                    RecoveryStage.recovered => l10n.recoveryDone,
                    RecoveryStage.recovering => l10n.recoveryUnderway,
                    RecoveryStage.tired => l10n.recoveryTired,
                  },
                  l10n.recoverySince(
                    math.max(0, state.now.difference(last).inHours),
                  ),
                ].join(' '),
                style: theme.textTheme.bodyMedium,
              ),
              Text(
                l10n.recoveryNote,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            Text(l10n.bodyMuscleFeel, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(region.cue(l10n), style: theme.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.xl),
            Text(l10n.bodyMuscleExercises, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            if (exercises.isEmpty)
              Text(
                l10n.bodyMuscleNoExercises,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            else
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final exercise in exercises.take(10))
                    ActionChip(
                      label: Text(exercise.name),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              ExerciseDetailsScreen(exerciseId: exercise.id!),
                        ),
                      ),
                    ),
                ],
              ),
            if (prioritizableRegions.contains(region) || priority) ...[
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: double.infinity,
                child: priority
                    ? OutlinedButton.icon(
                        onPressed: () => _toggle(context, priority),
                        icon: const Icon(Icons.star),
                        label: Text(l10n.bodyMusclePriorityOn),
                      )
                    : FilledButton.icon(
                        onPressed: () => _toggle(context, priority),
                        icon: const Icon(Icons.star_border),
                        label: Text(l10n.bodyMusclePriority),
                      ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.bodyMusclePriorityHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _toggle(BuildContext context, bool on) =>
      context.read<UserProvider>().updateBody(
        (b) => b.copyWith(
          priorities: on
              ? ({...b.priorities}..remove(region))
              : {...b.priorities, region},
        ),
      );
}
