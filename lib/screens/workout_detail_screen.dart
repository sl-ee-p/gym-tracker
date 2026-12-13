import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../dialogs/edit_set_dialog.dart';
import '../dialogs/save_as_template_dialog.dart';
import '../models/exercise.dart';
import '../models/workout_session.dart';
import '../models/exercise_set.dart';
import '../providers/workout_provider.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../utils/weight_format.dart';
import '../widgets/exercise_sets_card.dart';
import 'workout_screen.dart';
import '../utils/app_date.dart';
import '../widgets/system_nav_bar_spacer.dart';
import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';

class WorkoutDetailScreen extends StatefulWidget {
  final WorkoutSession workout;
  
  const WorkoutDetailScreen({
    super.key,
    required this.workout,
  });

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {

  /// The display unit for every weight this screen renders. Stored weights
  /// are always kg; formatWeight converts before formatting.
  String get weightUnit => context.watch<UserProvider>().weightUnit;

  List<ExerciseSet> _workoutSets = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadWorkoutDetails();
  }

  Future<void> _loadWorkoutDetails() async {
    if (widget.workout.id == null) return;
    
    try {
      final workoutProvider = context.read<WorkoutProvider>();
      final sets = await workoutProvider.getWorkoutSets(widget.workout.id!);
      
      setState(() {
        _workoutSets = sets;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading workout details: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(
        title: Text(widget.workout.name ?? AppLocalizations.of(context).detailTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.replay),
            tooltip: _workoutSets.isEmpty ? AppLocalizations.of(context).detailNothingToRepeat : AppLocalizations.of(context).detailRepeat,
            onPressed: _isLoading || _workoutSets.isEmpty
                ? null
                : () => repeatPastWorkout(context, widget.workout),
          ),
          IconButton(
            icon: const Icon(Icons.bookmark_add_outlined),
            tooltip: AppLocalizations.of(context).detailSaveAsTemplate,
            onPressed: _isLoading || _workoutSets.isEmpty
                ? null
                : () => saveWorkoutAsTemplate(
                      context,
                      workoutId: widget.workout.id!,
                      workoutName: widget.workout.name,
                      workoutCategoryId: widget.workout.categoryId,
                    ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Workout Header Card
                  _buildWorkoutHeaderCard(),
                  
                  const SizedBox(height: 16),
                  
                  // Exercises
                  if (_workoutSets.isNotEmpty) ...[
                    Text(
                      AppLocalizations.of(context).navExercises,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    
                    ..._buildExerciseGroups(),
                  ] else ...[
                    Center(
                      child: Column(
                        children: [
                          const SizedBox(height: 40),
                          Icon(
                            Icons.fitness_center_outlined,
                            size: 48,
                            color: Theme.of(context).colorScheme.outline,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            AppLocalizations.of(context).detailNoExercises,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildWorkoutHeaderCard() {
    final stats = _calculateWorkoutStats();
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date and Duration
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).detailDate,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatDate(widget.workout.date),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
                if (widget.workout.duration != null)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocalizations.of(context).setsColumnDuration,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatDuration(widget.workout.duration!),
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            
            const SizedBox(height: 16),
            
            // Stats Grid
            Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    AppLocalizations.of(context).navExercises,
                    stats['exercises'].toString(),
                    Icons.fitness_center,
                  ),
                ),
                Expanded(
                  child: _buildStatItem(
                    AppLocalizations.of(context).detailSets,
                    stats['sets'].toString(),
                    Icons.repeat,
                  ),
                ),
                if (stats['volume'] > 0)
                  Expanded(
                    child: _buildStatItem(
                      AppLocalizations.of(context).metricVolume,
                      formatWeight(stats['volume'] as double, unit: weightUnit),
                      Icons.scale,
                    ),
                  ),
              ],
            ),
            
            // Notes (if any)
            if (widget.workout.notes != null && widget.workout.notes!.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context).detailNotes,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                widget.workout.notes!,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
  
  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildExerciseGroups() {
    // Group sets by exercise
    final exerciseGroups = <int, List<ExerciseSet>>{};
    for (final set in _workoutSets) {
      exerciseGroups.putIfAbsent(set.exerciseId, () => []).add(set);
    }
    
    return exerciseGroups.entries.map((entry) {
      final exerciseId = entry.key;
      final sets = entry.value;
      
      return Consumer<ExerciseProvider>(
        builder: (context, exerciseProvider, child) {
          final exercise = exerciseProvider.getExerciseById(exerciseId);
          if (exercise == null) {
            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  AppLocalizations.of(context).detailUnknownExercise(exerciseId),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            );
          }
          
          // Sort sets by set number
          sets.sort((a, b) => a.setNumber.compareTo(b.setNumber));
          
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: ExerciseSetsCard(
              exercise: exercise,
              sets: sets,
              // A past workout: sets can be corrected, but not added,
              // deleted or regrouped.
              isActiveWorkout: false,
              onEditSet: (set) => _editSet(exercise, set),
            ),
          );
        },
      );
    }).toList();
  }

  Future<void> _editSet(Exercise exercise, ExerciseSet set) async {
    final edited =
        await showEditSetDialog(context, exercise: exercise, set: set);
    if (edited == null || !mounted) return;

    final progressProvider = context.read<ProgressProvider>();
    try {
      await context.read<WorkoutProvider>().updateSet(edited);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).detailSaveSetError('$e'))),
      );
      return;
    }

    // This screen holds its own copy of the sets, and an edit can move the
    // record badges on other sets too — reload rather than patch.
    await _loadWorkoutDetails();
    // A past set feeds every chart, total and the achievements feed.
    await progressProvider.loadAllProgressData();
  }

  Map<String, dynamic> _calculateWorkoutStats() {
    final exerciseIds = <int>{};
    double totalVolume = 0;
    
    for (final set in _workoutSets) {
      exerciseIds.add(set.exerciseId);
      // Warm-ups excluded, as in every other volume figure — otherwise this
      // header disagreed with the history list and the PDF for one workout.
      if (!set.isWarmup) totalVolume += set.volume ?? 0;
    }
    
    return {
      'exercises': exerciseIds.length,
      'sets': _workoutSets.length,
      'volume': totalVolume,
    };
  }

  String _formatDate(DateTime date) {
    // daysBetween, not today.difference(entryDate).inDays: two local
    // midnights are 23 or 25 hours apart across a DST transition, so the
    // truncating division silently reported "Yesterday" for today.
    final difference = daysBetween(date, DateTime.now());

    if (difference == 0) {
      return AppLocalizations.of(context).dateTodayAt(_formatTime(date));
    } else if (difference == 1) {
      return AppLocalizations.of(context).dateYesterdayAt(_formatTime(date));
    } else {
      return AppLocalizations.of(context).dateAt(L10nFormat.dayMonthYear(date), _formatTime(date));
    }
  }
  
  String _formatTime(DateTime date) {
    return L10nFormat.clock(date);
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    
    if (hours > 0) {
      return AppLocalizations.of(context).durationHoursMinutes(hours, minutes);
    } else {
      return AppLocalizations.of(context).durationMinutes(minutes);
    }
  }
}

/// Starts a new workout pre-filled with [sourceWorkout]'s exercises. Blocks
/// (rather than discarding) if a different workout is already active — an
/// in-progress workout with already-logged sets must never be silently
/// destroyed by an unrelated "repeat this old workout" action — and offers
/// a non-destructive shortcut to the active workout instead.
Future<void> repeatPastWorkout(
  BuildContext context,
  WorkoutSession sourceWorkout,
) async {
  if (sourceWorkout.id == null) return;

  final workoutProvider = context.read<WorkoutProvider>();

  if (workoutProvider.hasActiveWorkout) {
    final activeWorkout = workoutProvider.activeWorkout!;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).detailAlreadyActive),
        content: Text(
          activeWorkout.name == null
              ? AppLocalizations.of(context).detailAlreadyActiveBody
              : AppLocalizations.of(context).detailAlreadyActiveNamed(activeWorkout.name!),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).commonOk),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WorkoutScreen()),
              );
            },
            child: Text(AppLocalizations.of(context).detailGoToActive),
          ),
        ],
      ),
    );
    return;
  }

  // Confirm before duplicating. duplicateWorkout -> startWorkout inserts a
  // real workout_sessions row immediately, so a mis-tap on the replay icon
  // silently created a persisted in-progress workout — which then blocked
  // every other repeat and template action until it was found and cancelled.
  final exerciseNames =
      await _exerciseNamesForWorkout(context, sourceWorkout.id!);
  if (!context.mounted) return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(AppLocalizations.of(context).detailRepeatTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            sourceWorkout.name == null
                ? AppLocalizations.of(context).detailRepeatBody
                : AppLocalizations.of(context).detailRepeatNamed(sourceWorkout.name!),
          ),
          if (exerciseNames.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              exerciseNames.join(' · '),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context).detailRepeatNote,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(AppLocalizations.of(context).commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(AppLocalizations.of(context).commonStartWorkout),
        ),
      ],
    ),
  );

  if (confirmed != true || !context.mounted) return;

  try {
    await workoutProvider.duplicateWorkout(sourceWorkout.id!);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).detailRepeatError('$e'))),
      );
    }
    return;
  }

  if (context.mounted) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const WorkoutScreen()),
    );
  }
}
/// Names of the distinct exercises in [workoutId], in the order
/// [WorkoutProvider.duplicateWorkout] will add them, for the repeat
/// confirmation dialog. Returns an empty list if anything goes wrong — the
/// dialog degrades to its headline question rather than failing.
Future<List<String>> _exerciseNamesForWorkout(
  BuildContext context,
  int workoutId,
) async {
  try {
    final workoutProvider = context.read<WorkoutProvider>();
    final exerciseProvider = context.read<ExerciseProvider>();
    final deleted = AppLocalizations.of(context).commonDeletedExercise;
    final sets = await workoutProvider.getWorkoutSets(workoutId);
    // Same ordering duplicateWorkout uses: getWorkoutSets returns
    // "exerciseId, setNumber" order, which is not the order exercises were
    // actually performed in, and the dialog should list what will happen.
    final ordered = [...sets]..sort((a, b) {
        final byTime = a.timestamp.compareTo(b.timestamp);
        return byTime != 0 ? byTime : (a.id ?? 0).compareTo(b.id ?? 0);
      });
    final seen = <int>{};
    return [
      for (final set in ordered)
        if (seen.add(set.exerciseId))
          exerciseProvider.getExerciseById(set.exerciseId)?.name ?? deleted,
    ];
  } catch (e) {
    debugPrint('Could not list exercises for repeat confirmation: $e');
    return const [];
  }
}
