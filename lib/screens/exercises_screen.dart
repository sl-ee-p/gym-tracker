import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/exercise_provider.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../dialogs/exercise_form_dialog.dart';
import '../widgets/app_overflow_menu.dart';
import 'exercise_details_screen.dart';
import 'muscle_map_screen.dart';
import '../l10n/app_localizations.dart';
import '../l10n/backup_errors.dart';
import '../l10n/data_labels.dart';
import '../l10n/enum_labels.dart';
import '../models/exercise.dart';
import '../widgets/exercise_picker_sheet.dart';
import '../widgets/system_nav_bar_spacer.dart';
import 'settings/restore_flow.dart';
import '../widgets/loading_indicator.dart';

class ExercisesScreen extends StatefulWidget {
  const ExercisesScreen({super.key});

  @override
  State<ExercisesScreen> createState() => _ExercisesScreenState();
}

class _ExercisesScreenState extends State<ExercisesScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Resync the visible text field if the user switched tabs away and back
    // while an ExerciseProvider search filter was still active.
    final query = context.read<ExerciseProvider>().searchQuery;
    if (query.isNotEmpty) _searchController.text = query;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Zero as a tab, where the shell's bar has taken the inset.
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).navExercises),
        actions: [
          IconButton(
            icon: const Icon(Icons.accessibility_new),
            tooltip: AppLocalizations.of(context).exercisesMuscleMap,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MuscleMapScreen()),
              );
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(
            MediaQuery.textScalerOf(context).scale(16) * 2.5 + 88,
          ),
          child: Column(
            children: [
              // Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Consumer<ExerciseProvider>(
                  builder: (context, exerciseProvider, child) {
                    return TextField(
                      controller: _searchController,
                      onChanged: exerciseProvider.setSearchQuery,
                      decoration: InputDecoration(
                        hintText: AppLocalizations.of(context).exercisesSearchHint,
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: exerciseProvider.searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                tooltip: AppLocalizations.of(context).historyClearSearch,
                                onPressed: () {
                                  _searchController.clear();
                                  exerciseProvider.setSearchQuery('');
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              
              // Category Filter
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(14) + 26,
                child: Consumer<ExerciseProvider>(
                  builder: (context, exerciseProvider, child) {
                    // "Archived" sits next to "All", and only once
                    // something is archived (plan 2, S3).
                    final archivedChip = exerciseProvider.showArchived ||
                        exerciseProvider.archivedExercises.isNotEmpty;
                    final firstCategory = archivedChip ? 2 : 1;
                    return ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: exerciseProvider.categories.length + firstCategory,
                      itemBuilder: (context, index) {
                        if (archivedChip && index == 1) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              avatar: const Icon(Icons.inventory_2_outlined, size: 18),
                              label: Text(AppLocalizations.of(context).exercisesFilterArchived),
                              selected: exerciseProvider.showArchived,
                              onSelected: exerciseProvider.setShowArchived,
                            ),
                          );
                        }
                        if (index == 0) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(AppLocalizations.of(context).exercisesFilterAll),
                              // Not selected inside Archived, so a tap
                              // leaves it (P1-M7).
                              selected: exerciseProvider.selectedCategoryId == null &&
                                  !exerciseProvider.showArchived,
                              onSelected: (selected) {
                                if (selected) {
                                  exerciseProvider.setSelectedCategory(null);
                                  exerciseProvider.setShowArchived(false);
                                }
                              },
                            ),
                          );
                        }
                        
                        final category = exerciseProvider.categories[index - firstCategory];
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(categoryLabel(AppLocalizations.of(context), category.name)),
                            selected: exerciseProvider.selectedCategoryId == category.id,
                            onSelected: (selected) {
                              exerciseProvider.setSelectedCategory(
                                selected ? category.id : null,
                              );
                            },
                            backgroundColor: Color(category.colorValue).withValues(alpha: 0.1),
                            selectedColor: Color(category.colorValue).withValues(alpha: 0.3),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
      body: Consumer<ExerciseProvider>(
        builder: (context, exerciseProvider, child) {
          if (exerciseProvider.isLoading && exerciseProvider.exercises.isEmpty) {
            return const LoadingIndicator();
          }

          final exercises = exerciseProvider.filteredExercises;
          
          if (exercises.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.search_off,
                    size: 64,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(context).exercisesNoneFound,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    exerciseProvider.searchQuery.isNotEmpty 
                        ? AppLocalizations.of(context).exercisesNoneFoundFiltered
                        : exerciseProvider.showArchived
                            ? AppLocalizations.of(context).exercisesNoneArchived
                            : AppLocalizations.of(context).exercisesNoneYet,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (exerciseProvider.searchQuery.isNotEmpty || 
                      exerciseProvider.selectedCategoryId != null) ...[
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () {
                        _searchController.clear();
                        exerciseProvider.clearFilters();
                      },
                      child: Text(AppLocalizations.of(context).exercisesClearFilters),
                    ),
                  ],
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: exercises.length,
            itemBuilder: (context, index) {
              final exercise = exercises[index];
              final category = exerciseProvider.getCategoryById(exercise.categoryId);
              
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: category != null 
                        ? Color(category.colorValue).withValues(alpha: 0.2)
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.fitness_center,
                      color: category != null 
                          ? Color(category.colorValue)
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  title: Text(exercise.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (category != null) Text(categoryLabel(AppLocalizations.of(context), category.name)),
                      if (exercise.muscleGroups.isNotEmpty)
                        Text(
                          muscleGroupsLabel(AppLocalizations.of(context), exercise.muscleGroups),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(
                          exercise.isFavorite ? Icons.star : Icons.star_border,
                          color: exercise.isFavorite
                              ? Theme.of(context).colorScheme.secondary
                              : Theme.of(context).colorScheme.outline,
                        ),
                        tooltip: exercise.isFavorite ? AppLocalizations.of(context).exercisesUnfavorite : AppLocalizations.of(context).exercisesFavorite,
                        onPressed: () => context
                            .read<ExerciseProvider>()
                            .setFavorite(exercise.id!, !exercise.isFavorite),
                      ),
                      AppOverflowMenu(
                        tooltip: AppLocalizations.of(context).exercisesOptions,
                        items: [
                          if (exercise.isArchived)
                            AppMenuItem(
                              label: AppLocalizations.of(context).exercisesUnarchive,
                              icon: Icons.unarchive_outlined,
                              onSelected: () => context
                                  .read<ExerciseProvider>()
                                  .unarchive(exercise.id!),
                            )
                          else ...[
                            AppMenuItem(
                              label: AppLocalizations.of(context).commonEdit,
                              icon: Icons.edit,
                              onSelected: () => _editExercise(exercise.id!),
                            ),
                            AppMenuItem(
                              label: AppLocalizations.of(context).exercisesMergeInto,
                              icon: Icons.merge_type,
                              onSelected: () => _mergeExercise(exercise),
                            ),
                            AppMenuItem(
                              label: AppLocalizations.of(context).commonDelete,
                              icon: Icons.delete,
                              isDestructive: true,
                              onSelected: () => _deleteExercise(exercise.id!),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                  onTap: () => _viewExerciseDetails(exercise.id!),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addExercise,
        icon: const Icon(Icons.add),
        label: Text(AppLocalizations.of(context).exercisesAdd),
      ),
    );
  }

  void _viewExerciseDetails(int exerciseId) {
    // The id, not the row: ExerciseDetailsScreen re-reads it from the provider
    // on every build so an edit made there repaints its own muscle diagram.
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ExerciseDetailsScreen(exerciseId: exerciseId),
      ),
    );
  }

  void _editExercise(int exerciseId) async {
    final exerciseProvider = context.read<ExerciseProvider>();
    final exercise = exerciseProvider.getExerciseById(exerciseId);
    
    if (exercise == null) return;
    
    await showDialog<Exercise>(
      context: context,
      builder: (context) => ExerciseFormDialog(exercise: exercise),
    );
  }

  void _deleteExercise(int exerciseId) async {
    final exerciseProvider = context.read<ExerciseProvider>();
    final sets = await exerciseProvider.countSets(exerciseId);
    if (!mounted) return;
    if (sets > 0) return _archiveExercise(exerciseId, sets);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).exercisesDeleteTitle),
        content: Text(AppLocalizations.of(context).exercisesDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(AppLocalizations.of(context).commonDelete),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      WorkoutProvider? workouts;
      UserProvider? user;
      try {
        workouts = context.read<WorkoutProvider>();
      } on ProviderNotFoundException {
        workouts = null;
      }
      try {
        user = context.read<UserProvider>();
      } on ProviderNotFoundException {
        user = null;
      }
      try {
        await exerciseProvider.deleteExercise(exerciseId);
        await workouts?.loadActiveWorkout();
        await workouts?.loadTemplates();
        if (user?.lastProgressExerciseId == exerciseId) {
          await user!.updateLastProgressExercise(null);
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(AppLocalizations.of(context).exercisesDeleteFailed('$e')),
        ));
      }
    }
  }

  /// An exercise with sets is archived, not deleted (plan 2, S3): its
  /// history keeps its name, and it can come back from the Archived filter.
  Future<void> _archiveExercise(int exerciseId, int sets) async {
    final exerciseProvider = context.read<ExerciseProvider>();
    final name = exerciseProvider.getExerciseById(exerciseId)?.name ?? '';
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.exercisesArchiveTitle(name)),
        content: Text(l10n.exercisesArchiveBody(sets)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.exercisesArchive),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    WorkoutProvider? workouts;
    try {
      workouts = context.read<WorkoutProvider>();
    } on ProviderNotFoundException {
      workouts = null;
    }
    try {
      await exerciseProvider.deleteOrArchive(exerciseId);
      await workouts?.loadActiveWorkout();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.exercisesDeleteFailed('$e'))),
      );
      return;
    }
    messenger.showSnackBar(SnackBar(
      content: Text(l10n.exercisesArchived(name)),
      // With an action, Flutter keeps a SnackBar up until dismissed.
      persist: false,
      action: SnackBarAction(
        label: l10n.backupsUndo,
        onPressed: () => exerciseProvider.unarchive(exerciseId),
      ),
    ));
  }

  /// Moves [source]'s whole history into another exercise, then deletes it
  /// (plan 2, S4): for duplicates like "Lat Pulley" and "Lat Pulldown".
  Future<void> _mergeExercise(Exercise source) async {
    final l10n = AppLocalizations.of(context);
    final exerciseProvider = context.read<ExerciseProvider>();
    final target = await showExercisePickerSheet(
      context,
      title: l10n.exercisesMergeIntoTitle(source.name),
      excludeExerciseIds: {source.id!},
    );
    if (target == null || !mounted) return;
    final counts = await exerciseProvider.mergeCounts(source.id!);
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.exercisesMergeConfirmTitle(source.name, target.name)),
        content: Text([
          l10n.exercisesMergeMoves(counts.sets),
          if (counts.templates > 0) l10n.exercisesMergeTemplates(counts.templates),
          if (counts.ratings > 0) l10n.exercisesMergeRatings(counts.ratings),
          ?mergeLoadTypeWarning(l10n, source, target),
          l10n.exercisesMergeEnd(source.name),
        ].join(' ')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.exercisesMerge),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    // Even if the lifter leaves the screen meanwhile.
    final reload = providerReloader(context);
    try {
      await exerciseProvider.merge(source.id!, target.id!);
      await reload();
      messenger.showSnackBar(SnackBar(
        content: Text(l10n.exercisesMerged(source.name, target.name)),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text(l10n.exercisesMergeFailed(dataErrorText(l10n, e))),
      ));
    }
  }

  void _addExercise() async {
    await showDialog<Exercise>(
      context: context,
      builder: (context) => const ExerciseFormDialog(),
    );
  }
}

/// The merge confirmation's warning when [source] and [target] read a logged
/// weight differently (audit I4): the sets move with their numbers as they
/// are, so a bodyweight lift's 0 kg would become a 0 kg load. Null when the
/// load types match.
String? mergeLoadTypeWarning(
  AppLocalizations l10n,
  Exercise source,
  Exercise target,
) {
  if (source.loadType == target.loadType) return null;
  return l10n.exercisesMergeLoadTypes(
    source.name,
    target.name,
    source.loadType.localizedLabel(l10n),
    target.loadType.localizedLabel(l10n),
    source.loadType.weightFieldLabel(l10n).toLowerCase(),
    target.loadType.weightFieldLabel(l10n).toLowerCase(),
  );
}
