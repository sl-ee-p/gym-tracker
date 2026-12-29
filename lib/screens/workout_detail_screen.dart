import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../coach/coach_models.dart';
import '../dialogs/edit_set_dialog.dart';
import '../dialogs/save_as_template_dialog.dart';
import '../dialogs/text_input_dialog.dart';
import '../models/exercise.dart';
import '../models/workout_session.dart';
import '../models/exercise_set.dart';
import '../providers/coach_provider.dart';
import '../providers/workout_provider.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../services/coach_service.dart';
import '../services/home_widget_service.dart';
import '../services/workout_repository.dart';
import '../utils/weight_format.dart';
import '../widgets/app_overflow_menu.dart';
import '../widgets/exercise_sets_card.dart';
import 'exercise_details_screen.dart';
import 'workout_screen.dart';
import '../utils/app_date.dart';
import '../utils/workout_span.dart';
import '../widgets/system_nav_bar_spacer.dart';
import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';
import '../l10n/workout_title.dart';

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
  /// The workout as edited here (rename, date, notes).
  late WorkoutSession _workout = widget.workout;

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
    if (_workout.id == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final workoutProvider = context.read<WorkoutProvider>();
      final sets = await workoutProvider.getWorkoutSets(_workout.id!);

      if (!mounted) return;
      setState(() {
        _workoutSets = sets;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading workout details: $e');
      if (!mounted) return;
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
        title: Text(_isLoading
            ? (_workout.name ?? AppLocalizations.of(context).detailTitle)
            : workoutDisplayName(AppLocalizations.of(context),
                workoutNamerOf(context), _workout, _workoutSets)),
        actions: [
          IconButton(
            icon: const Icon(Icons.replay),
            tooltip: _workoutSets.isEmpty ? AppLocalizations.of(context).detailNothingToRepeat : AppLocalizations.of(context).detailRepeat,
            onPressed: _isLoading || _workoutSets.isEmpty
                ? null
                : () => repeatPastWorkout(context, _workout),
          ),
          IconButton(
            icon: const Icon(Icons.bookmark_add_outlined),
            tooltip: AppLocalizations.of(context).detailSaveAsTemplate,
            onPressed: _isLoading || _workoutSets.isEmpty
                ? null
                : () => saveWorkoutAsTemplate(
                      context,
                      workoutId: _workout.id!,
                      workoutName: _workout.name,
                      workoutCategoryId: _workout.categoryId,
                    ),
          ),
          AppOverflowMenu(
            tooltip: AppLocalizations.of(context).detailOptions,
            enabled: !_isLoading,
            items: [
              AppMenuItem(
                label: AppLocalizations.of(context).detailRename,
                icon: Icons.edit_outlined,
                onSelected: _rename,
              ),
              AppMenuItem(
                label: AppLocalizations.of(context).detailChangeDate,
                icon: Icons.event_outlined,
                onSelected: _changeDate,
              ),
              AppMenuItem(
                label: AppLocalizations.of(context).detailEditNotes,
                icon: Icons.notes,
                onSelected: _editNotes,
              ),
              AppMenuItem(
                label: AppLocalizations.of(context).detailDelete,
                icon: Icons.delete_outline,
                isDestructive: true,
                onSelected: _delete,
              ),
            ],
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

                  if (_workout.isCompleted && _workoutSets.isNotEmpty)
                    _buildCoachDebriefCard(context),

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

  /// Post-workout coach summary: lists lifts from this workout that are ready
  /// to move up next session or are currently stalled. Null-safe on
  /// [CoachProvider] so standalone tests without a coach keep working.
  Widget _buildCoachDebriefCard(BuildContext context) {
    final coach = Provider.of<CoachProvider?>(context);
    if (coach == null || !coach.enabled) return const SizedBox.shrink();
    final exerciseProvider = context.read<ExerciseProvider>();
    final seen = <int>{};
    final readyUp = <Exercise>[];
    final stalled = <Exercise>[];
    for (final set in _workoutSets) {
      if (set.isWarmup || !seen.add(set.exerciseId)) continue;
      final exercise = exerciseProvider.getExerciseById(set.exerciseId);
      if (exercise == null || !CoachService.supports(exercise)) continue;
      final report = coach.reportFor(exercise);
      if (report == null) continue;
      if (report.suggestion?.action == CoachAction.addWeight) {
        readyUp.add(exercise);
      } else if (report.status == CoachStatus.stalled) {
        stalled.add(exercise);
      }
    }
    if (readyUp.isEmpty && stalled.isEmpty) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    Widget chipGroup(String label, List<Exercise> exercises, Color chipBg,
        Color chipFg) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final ex in exercises)
                ActionChip(
                  backgroundColor: chipBg,
                  labelStyle:
                      theme.textTheme.labelMedium?.copyWith(color: chipFg),
                  label: Text(ex.name),
                  onPressed: ex.id == null
                      ? null
                      : () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  ExerciseDetailsScreen(exerciseId: ex.id!),
                            ),
                          ),
                ),
            ],
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome, size: 18, color: cs.primary),
                  const SizedBox(width: 8),
                  Text(
                    l10n.coachDebriefTitle,
                    style: theme.textTheme.titleSmall,
                  ),
                ],
              ),
              if (readyUp.isNotEmpty) ...[
                const SizedBox(height: 10),
                chipGroup(
                  l10n.coachDebriefReadyUp,
                  readyUp,
                  cs.primaryContainer,
                  cs.onPrimaryContainer,
                ),
              ],
              if (stalled.isNotEmpty) ...[
                const SizedBox(height: 10),
                chipGroup(
                  l10n.coachDebriefStalled,
                  stalled,
                  cs.tertiaryContainer,
                  cs.onTertiaryContainer,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Refreshes derived data (Progress, Coach, Home Widget) after a historical
  /// workout is moved or deleted, WITHOUT calling `workoutProvider.initialize()`
  /// (which would reload the active workout from DB and wipe any standalone
  /// zero-set exercises the user added to an in-progress session).
  /// Read synchronously before awaiting: Delete's Undo runs after pop.
  Future<void> Function() _reloader() {
    final user = context.read<UserProvider>();
    final progress = context.read<ProgressProvider>();
    final coach = Provider.of<CoachProvider?>(context, listen: false);
    return () async {
      coach?.reset();
      await progress.loadAllProgressData(
        exerciseId: progress.selectedExerciseId,
      );
      unawaited(HomeWidgetService.refresh(
        workoutDays: progress.workoutDates.toSet(),
        workoutsThisWeek: progress.workoutsThisWeek,
        weeklyGoal: user.weeklyWorkoutGoal,
        themeMode: user.themeMode,
        accentLight: user.accentColorLight,
        accentDark: user.accentColorDark,
        highlightLight: user.highlightColorLight,
        highlightDark: user.highlightColorDark,
      ));
    };
  }

  Future<void> _rename() async {
    final l10n = AppLocalizations.of(context);
    final name = await showTextInputDialog(
      context,
      title: l10n.detailRename,
      initial: _workout.name ?? '',
      hint: _derivedName(),
    );
    if (name == null || !mounted) return;
    final renamed = name.isEmpty
        ? _workout.copyWith(clearName: true)
        : _workout.copyWith(name: name);
    if (await _save(renamed) && mounted) setState(() => _workout = renamed);
  }

  Future<void> _editNotes() async {
    final l10n = AppLocalizations.of(context);
    final notes = await showTextInputDialog(
      context,
      title: l10n.detailEditNotes,
      initial: _workout.notes ?? '',
      maxLines: 6,
    );
    if (notes == null || !mounted) return;
    final edited = notes.isEmpty
        ? _workout.copyWith(clearNotes: true)
        : _workout.copyWith(notes: notes);
    if (await _save(edited) && mounted) setState(() => _workout = edited);
  }

  /// Saves [workout]; false (and a message) when it couldn't.
  Future<bool> _save(WorkoutSession workout) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      await context.read<WorkoutProvider>().updateWorkout(workout);
      return true;
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
      );
      return false;
    }
  }

  /// A date, then a time. The sets move with the workout.
  Future<void> _changeDate() async {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _workout.date.isAfter(now) ? now : _workout.date,
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: l10n.detailChangeDate,
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_workout.date),
    );
    if (time == null || !mounted) return;
    final date = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    if (date.isAfter(now)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.detailDateInFuture)),
      );
      return;
    }
    // The sets move with the start, so the last one must stay in the past.
    if (date.add(workoutSpan(_workout, _workoutSets)).isAfter(now)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.detailDateEndsInFuture)),
      );
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final reload = _reloader();
    final WorkoutSession moved;
    try {
      moved = await context.read<WorkoutProvider>().moveWorkout(_workout, date);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _workout = moved);
    await _loadWorkoutDetails();
    await reload();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final workouts = context.read<WorkoutProvider>();
    final rows = await workouts.workoutRows(_workout.id!);
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.detailDeleteTitle),
        content: Text(l10n.detailDeleteBody(rows.sets.length, rows.records)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final reload = _reloader();
    final WorkoutRows deleted;
    try {
      deleted = await workouts.deleteFromHistory(_workout.id!);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
      );
      return;
    }
    if (mounted) Navigator.of(context).pop();
    await reload();
    messenger.showSnackBar(SnackBar(
      content: Text(l10n.detailDeleted),
      duration: const Duration(seconds: 8),
      // With an action, Flutter keeps a SnackBar up until dismissed.
      persist: false,
      action: SnackBarAction(
        label: l10n.backupsUndo,
        onPressed: () async {
          try {
            await workouts.restoreDeletedWorkout(deleted);
            await reload();
          } catch (e) {
            messenger.showSnackBar(
              SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
            );
          }
        },
      ),
    ));
  }

  /// The name the workout shows without a stored one (plan 3, H2): the
  /// Rename field's hint.
  String _derivedName() => workoutDisplayName(
        AppLocalizations.of(context),
        workoutNamerFor(
          templates: context.read<WorkoutProvider>().templates,
          exercises: context.read<ExerciseProvider>().exercises,
          categories: context.read<ExerciseProvider>().categories,
        ),
        _workout.copyWith(clearName: true),
        _workoutSets,
      );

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
                        _formatDate(_workout.date),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
                if (_workout.duration != null)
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
                          _formatDuration(_workout.duration!),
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
            if (_workout.notes != null && _workout.notes!.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context).detailNotes,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                _workout.notes!,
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
    // Group sets by exercise in chronological first-appearance order (by
    // earliest set timestamp, then id), rather than arbitrary exerciseId order.
    final chronological = [..._workoutSets]..sort((a, b) {
        final byTime = a.timestamp.compareTo(b.timestamp);
        return byTime != 0 ? byTime : (a.id ?? 0).compareTo(b.id ?? 0);
      });
    final exerciseGroups = <int, List<ExerciseSet>>{};
    for (final set in chronological) {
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
    await progressProvider.loadAllProgressData(
      exerciseId: progressProvider.selectedExerciseId,
    );
  }

  Map<String, dynamic> _calculateWorkoutStats() {
    final exerciseIds = <int>{};
    double totalVolume = 0;
    final loadTypes = {
      for (final e in context.read<ExerciseProvider>().exercises)
        if (e.id != null) e.id!: e.loadType,
    };
    
    for (final set in _workoutSets) {
      exerciseIds.add(set.exerciseId);
      // Warm-ups excluded, as in every other volume figure — otherwise this
      // header disagreed with the history list and the PDF for one workout.
      if (!set.isWarmup) {
        totalVolume +=
            set.volumeFor(loadTypes[set.exerciseId] ?? LoadType.external);
      }
    }
    
    return {
      'exercises': exerciseIds.length,
      // Working sets, as Analytics counts them (P2-M3, D2).
      'sets': _workoutSets.where((s) => !s.isWarmup).length,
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
