import 'package:material_ui/material_ui.dart';
import 'package:flutter_body_atlas/flutter_body_atlas.dart';

import '../models/exercise.dart';
import '../utils/app_spacing.dart';
import '../utils/muscle_region_mapping.dart';
import 'muscle_diagram.dart';
import '../l10n/app_localizations.dart';
import '../l10n/data_labels.dart';

/// The diagram plus the two bits of copy that only make sense next to it: what
/// the highlight colour means, and which typed muscle groups aren't drawn.
///
/// Shared by [ExerciseDetailsScreen] and the standalone Muscle Map screen, so
/// an unmatched muscle string is explained identically in both places.
class MuscleMapSection extends StatelessWidget {
  final Exercise exercise;
  final Set<Muscle> activeMuscles;
  final List<String> undrawableGroups;

  const MuscleMapSection({
    super.key,
    required this.exercise,
    required this.activeMuscles,
    required this.undrawableGroups,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (activeMuscles.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(
              exercise.muscleGroups.isEmpty
                  ? AppLocalizations.of(context).muscleMapNoGroups
                  : AppLocalizations.of(context).muscleMapNoneDrawable,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondary,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  AppLocalizations.of(context).muscleMapWorked,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),

        MuscleDiagram(
          // Another exercise opens on its own side, also when the last one was
          // turned round and both prefer the same.
          key: ValueKey(exercise.id),
          activeMuscles: activeMuscles,
          initialView: preferredViewForExercise(exercise),
        ),

        if (undrawableGroups.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            AppLocalizations.of(context).muscleMapNotShown(muscleGroupsLabel(AppLocalizations.of(context), undrawableGroups)),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
