import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../dialogs/exercise_form_dialog.dart';
import '../models/exercise.dart';
import '../providers/coach_provider.dart';
import '../providers/exercise_provider.dart';
import '../utils/app_spacing.dart';
import '../utils/muscle_region_mapping.dart';
import '../widgets/bodyweight_hint_card.dart';
import '../widgets/coach/coach_card.dart';
import '../widgets/muscle_map_section.dart';
import '../widgets/system_nav_bar_spacer.dart';
import '../l10n/app_localizations.dart';
import '../l10n/data_labels.dart';

/// Everything known about one exercise, including the muscle map.
///
/// A full screen rather than the `AlertDialog` this replaced: an anatomical
/// figure plus its front/back toggle does not fit in a dialog alongside the
/// instructions and type chips, and every other "details of one thing" surface
/// in the app (see [WorkoutDetailScreen]) is already a screen.
///
/// Takes an id, not an [Exercise], and reads the row live from
/// [ExerciseProvider]: editing the muscle groups from the app-bar action has to
/// repaint the diagram underneath without a round trip through the caller.
class ExerciseDetailsScreen extends StatelessWidget {
  final int exerciseId;

  const ExerciseDetailsScreen({super.key, required this.exerciseId});

  Future<void> _editExercise(BuildContext context, Exercise exercise) async {
    await showDialog<Exercise>(
      context: context,
      builder: (context) => ExerciseFormDialog(exercise: exercise),
    );
    // No setState and no result handling: this screen watches the provider, so
    // a successful save has already repainted it.
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ExerciseProvider>(
      builder: (context, exerciseProvider, child) {
        final exercise = exerciseProvider.getExerciseById(exerciseId);

        // Deleting the exercise from another surface while this screen is on
        // the stack is reachable, so it gets a real empty state rather than a
        // null-assertion crash.
        if (exercise == null) {
          return Scaffold(
            appBar: AppBar(title: Text(AppLocalizations.of(context).progressTabExercise)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.do_not_disturb_on_outlined,
                      size: 64,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      AppLocalizations.of(context).exerciseDeleted,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final theme = Theme.of(context);
        final activeMuscles = musclesForExercise(exercise);
        final undrawable = undrawableMuscleGroups(exercise);

        return Scaffold(
          bottomNavigationBar: const SystemNavBarSpacer(),
          appBar: AppBar(
            title: Text(exercise.name),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit),
                tooltip: AppLocalizations.of(context).exerciseEditTooltip,
                onPressed: () => _editExercise(context, exercise),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              BodyweightHintCard(
                key: ValueKey('bodyweightHint-${exercise.id}-${exercise.loadType.name}'),
                exercise: exercise,
              ),
              if (context.select<CoachProvider, bool>((c) => c.enabled)) ...[
                CoachCard(exercise: exercise),
                const SizedBox(height: AppSpacing.xl),
              ],

              if (exercise.instructions?.trim().isNotEmpty ?? false) ...[
                _SectionHeader(AppLocalizations.of(context).exerciseInstructions),
                const SizedBox(height: AppSpacing.sm),
                Text(exercise.instructions!, style: theme.textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.lg),
              ],

              if (exercise.muscleGroups.isNotEmpty) ...[
                _SectionHeader(AppLocalizations.of(context).exerciseMuscleGroups),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  muscleGroupsLabel(AppLocalizations.of(context), exercise.muscleGroups),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              _SectionHeader(AppLocalizations.of(context).exerciseFormType),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  if (exercise.isWeightBased) Chip(label: Text(AppLocalizations.of(context).exerciseFormWeightBased)),
                  if (exercise.isRepsBased) Chip(label: Text(AppLocalizations.of(context).exerciseFormRepsBased)),
                  if (exercise.isTimeBased) Chip(label: Text(AppLocalizations.of(context).exerciseFormTimeBased)),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),

              _SectionHeader(AppLocalizations.of(context).muscleMapTitle),
              const SizedBox(height: AppSpacing.sm),
              MuscleMapSection(
                exercise: exercise,
                activeMuscles: activeMuscles,
                undrawableGroups: undrawable,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;

  const _SectionHeader(this.label);

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context)
          .textTheme
          .titleSmall
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }
}
