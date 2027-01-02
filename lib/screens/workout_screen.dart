import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../dialogs/save_as_template_dialog.dart';
import '../dialogs/edit_set_dialog.dart';
import '../models/exercise.dart';
import '../models/exercise_set.dart';
import '../models/feature_settings.dart';
import '../providers/coach_provider.dart';
import '../providers/workout_provider.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../providers/rest_timer_controller.dart';
import '../services/backup_service.dart';
import '../services/coach_service.dart';
import '../services/home_widget_service.dart';
import '../theme/app_theme.dart';
import '../utils/rest_duration_format.dart';
import 'customize_workout_screen.dart';
import 'templates_screen.dart';

import '../widgets/coach/coach_suggestion_row.dart';
import '../widgets/coach/readiness_check_in_card.dart';
import '../widgets/exercise_sets_card.dart';
import '../widgets/last_session_line.dart';
import '../widgets/set_input_form.dart';
import '../widgets/rest_timer_widget.dart';
import '../widgets/exercise_picker_sheet.dart';
import '../widgets/reorder_exercises_sheet.dart';
import '../widgets/workout_header_clock.dart';
import '../widgets/app_overflow_menu.dart';
import '../widgets/back_handler.dart';
import '../widgets/start_workout.dart';
import '../widgets/superset_card.dart';
import '../widgets/warmup_sheet.dart';
import '../l10n/app_localizations.dart';
import '../l10n/backup_errors.dart';
import '../l10n/l10n_format.dart';
import '../widgets/system_nav_bar_spacer.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  /// Whether the rest-timer sheet is open — nothing more. The countdown lives
  /// in RestTimerController, so this no longer says anything about whether a
  /// timer is running. Kept per-instance rather than in the controller
  /// because two WorkoutScreens can be mounted at once (the nav tab and a
  /// pushed route); a shared flag would render the overlay on both. A
  /// notifier, not setState: the whole screen is no part of opening a sheet.
  final _restTimerOpen = ValueNotifier(false);

  /// The exercise [_goTo] went to: its form scrolls into view as it opens.
  int? _goingTo;

  @override
  void dispose() {
    _restTimerOpen.dispose();
    super.dispose();
  }

  /// The exercise the set-input form targets. The first one when nothing is
  /// selected (or the selection was removed), so there is always exactly one
  /// active input form.
  static int? _selectedIn(WorkoutProvider workout) {
    final exercises = workout.getCurrentWorkoutExercises();
    return exercises.contains(workout.selectedExerciseId)
        ? workout.selectedExerciseId
        : exercises.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final showCounts = context.setting(WorkoutSettings.counts);
    final showRestButton = context.setting(WorkoutSettings.restButton);
    // For the set form, which only reads them.
    context.setting(RestSettings.superset);
    context.setting(RestSettings.afterSet);
    final showSuperset = context.setting(WorkoutSettings.supersetButton);
    return Scaffold(
      // Zero as a tab, where the shell's bar has taken the inset.
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(
        // The name moved up here when the in-body header gave its place to
        // the clock. It still matters — a workout started from a template
        // carries that template's name — so it is shown rather than dropped.
        title: Consumer<WorkoutProvider>(
          builder: (context, workoutProvider, child) => Text(
            workoutProvider.activeWorkout?.name ?? AppLocalizations.of(context).commonWorkoutUnnamed,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        actions: [
          Consumer<WorkoutProvider>(
            builder: (context, workoutProvider, child) {
              if (workoutProvider.hasActiveWorkout) {
                return AppOverflowMenu(
                  tooltip: AppLocalizations.of(context).workoutOptions,
                  items: [
                    if (workoutProvider.getCurrentWorkoutExercises().length >= 2)
                      AppMenuItem(
                        label: AppLocalizations.of(context).workoutReorderExercises,
                        icon: Icons.reorder,
                        onSelected: _showReorderExercisesSheet,
                      ),
                    // What the lifter took off the screen is still here.
                    if (!showSuperset)
                      AppMenuItem(
                        label: AppLocalizations.of(context).workoutAddSuperset,
                        icon: Icons.link,
                        onSelected: _showAddSupersetDialog,
                      ),
                    if (!showRestButton && !workoutProvider.isBackfill)
                      AppMenuItem(
                        label: AppLocalizations.of(context).restTimerTitle,
                        icon: Icons.timer_outlined,
                        onSelected: _openRestTimer,
                      ),
                    AppMenuItem(
                      label: AppLocalizations.of(context).customiseWorkoutMenu,
                      icon: Icons.tune,
                      onSelected: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const CustomizeWorkoutScreen(),
                        ),
                      ),
                    ),
                    AppMenuItem(
                      label: AppLocalizations.of(context).workoutComplete,
                      icon: Icons.check_circle_outline,
                      onSelected: _completeWorkout,
                    ),
                    AppMenuItem(
                      label: AppLocalizations.of(context).workoutCancel,
                      icon: Icons.cancel_outlined,
                      isDestructive: true,
                      onSelected: _cancelWorkout,
                    ),
                  ],
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      // Built from the workout's outline alone: which exercises, in which
      // groups. Each exercise follows its own sets, so that logging one
      // doesn't rebuild the others.
      body: Selector<WorkoutProvider, List<Object?>>(
        selector: (_, workout) => [
          workout.activeWorkout?.id,
          workout.hasActiveWorkout,
          workout.workoutStartTime,
          workout.backfillStart,
          workout.groupedWorkoutRows(),
        ],
        builder: (context, _, child) {
          final workoutProvider = context.read<WorkoutProvider>();
          if (!workoutProvider.hasActiveWorkout) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.fitness_center,
                    size: 64,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(context).workoutNoneActive,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppLocalizations.of(context).workoutNoneActiveBody,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    // No name: an unnamed workout shows a derived one
                    // (plan 3, H2), like a start from Home.
                    onPressed: () => startWorkoutWith(
                      context,
                      (workouts) => workouts.startWorkout(),
                      open: false,
                    ),
                    icon: const Icon(Icons.add),
                    label: Text(AppLocalizations.of(context).commonStartWorkout),
                  ),
                  const SizedBox(height: 12),
                  // A second, always-visible way into templates — the
                  // Dashboard's Quick Actions card is user-hideable, and this
                  // is the one screen where starting from a template belongs.
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const TemplatesScreen()),
                      );
                    },
                    icon: const Icon(Icons.playlist_add_check),
                    label: Text(AppLocalizations.of(context).workoutStartFromTemplate),
                  ),
                ],
              ),
            );
          }

          final currentWorkoutExercises = workoutProvider.getCurrentWorkoutExercises();
          // Standalone exercises as their own single-item row, grouped
          // exercises (supersets/circuits) as one contiguous multi-item row.
          final groupedRows = workoutProvider.groupedWorkoutRows();

          return Stack(
            children: [
              Column(
                children: [
                  // Workout Header
                  Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // The header's one number, and the whole title now
                        // that the workout name has moved to the AppBar. It
                        // shows elapsed workout time, or the rest countdown
                        // while a timer is running — mid-rest that is the
                        // number you actually want. It watches the timer
                        // internally, so this Consumer subtree is not
                        // rebuilt every second.
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: workoutProvider.isBackfill
                                // A past workout has no clock running: it
                                // says which day it is being logged for.
                                ? Text(
                                    AppLocalizations.of(context).workoutBackfillHeader(
                                      L10nFormat.date(workoutProvider.backfillStart!),
                                      L10nFormat.clock(workoutProvider.backfillStart!),
                                    ),
                                    style: Theme.of(context).textTheme.titleMedium,
                                  )
                                : WorkoutHeaderClock(
                                    workoutStartTime: workoutProvider.workoutStartTime,
                                    onOpenTimer: _openRestTimer,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 36,
                          height: 36,
                          child: IconButton.filledTonal(
                            onPressed: _showAddExerciseDialog,
                            tooltip: AppLocalizations.of(context).workoutAddExerciseTooltip,
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.add, size: 18),
                          ),
                        ),
                        if (showSuperset) ...[
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 36,
                            height: 36,
                            child: IconButton.filledTonal(
                              onPressed: _showAddSupersetDialog,
                              tooltip: AppLocalizations.of(context).workoutAddSupersetTooltip,
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.link, size: 18),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (showCounts) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.fitness_center,
                            size: 16,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            AppLocalizations.of(context).workoutExerciseCount(currentWorkoutExercises.length),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(width: 16),
                          Icon(
                            Icons.repeat,
                            size: 16,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Selector<WorkoutProvider, int>(
                            // Warm-ups too, but not what completes a set.
                            selector: (_, workout) => workout.currentSets
                                .where((set) => !set.continuesSet)
                                .length,
                            builder: (context, count, _) => Text(
                              AppLocalizations.of(context).workoutSetCount(count),
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              
              // Exercise List
              Expanded(
                child: currentWorkoutExercises.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                        children: [
                          if (!workoutProvider.isBackfill) const _CheckIn(),
                          // Little room: with the check-in above, the button
                          // below would end up under the Rest Timer's.
                          const SizedBox(height: 8),
                          Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_circle_outline,
                              size: 48,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              AppLocalizations.of(context).workoutEmptyTitle,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              AppLocalizations.of(context).workoutEmptyBody,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            FilledButton.icon(
                              onPressed: _showAddExerciseDialog,
                              icon: const Icon(Icons.add),
                              label: Text(AppLocalizations.of(context).workoutAddFirstExercise),
                            ),
                          ],
                        ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        // The bottom clears the Rest Timer button, so the
                        // last card's rating chips can scroll out from under
                        // it.
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                        itemCount: groupedRows.length + 1,
                        // By exercise: one removed or grouped must not hand
                        // its place, and what it keeps, to the next.
                        findChildIndexCallback: (key) {
                          final row = groupedRows
                              .indexWhere((row) => _rowKey(row) == key);
                          return row < 0 ? null : (row == 0 ? 0 : row + 1);
                        },
                        itemBuilder: (context, index) {
                          // The coach's readiness check-in, before the first
                          // set, goes under the first exercise: above it, it
                          // pushed that exercise's set form off a 360 × 640
                          // screen (plan 1, V2.1).
                          if (index == 1) {
                            if (workoutProvider.isBackfill) {
                              return const SizedBox.shrink();
                            }
                            return const _CheckIn();
                          }
                          final row = groupedRows[index == 0 ? 0 : index - 1];

                          if (row.length == 1) {
                            return _KeptAlive(
                              key: _rowKey(row),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 24),
                                child: _buildExerciseEntry(row.first),
                              ),
                            );
                          }

                          // A superset/circuit: rendered as one bordered
                          // block with its members contiguous and closer
                          // together than the gap between unrelated
                          // exercises, so the group reads as a single unit.
                          return _KeptAlive(
                            key: _rowKey(row),
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 24),
                              child: SupersetCard(
                                children: [
                                  for (var i = 0; i < row.length; i++)
                                    _buildExerciseEntry(
                                      row[i],
                                      groupPosition: i + 1,
                                      groupSize: row.length,
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
          // Rest Timer Overlay
          Positioned.fill(
            child: ValueListenableBuilder(
              valueListenable: _restTimerOpen,
              // Back and a tap beside it close it, like any sheet. The rest
              // goes on.
              builder: (context, open, child) {
                final visible = open &&
                    !context.select<WorkoutProvider, bool>(
                      (w) => w.isBackfill,
                    );
                return BackHandler(
                  enabled: visible,
                  onBack: _closeRestTimer,
                  child: visible ? child! : const SizedBox.shrink(),
                );
              },
              child: BlockSemantics(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        excludeFromSemantics: true,
                        onTap: _closeRestTimer,
                        child: ColoredBox(
                          color: Theme.of(context)
                              .colorScheme
                              .scrim
                              .withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: RepaintBoundary(
                            child: SingleChildScrollView(
                              child: Builder(
                                builder: (context) {
                                  final exercise = _restingFrom(context);
                                  return RestTimerWidget(
                                    onDismiss: _closeRestTimer,
                                    exercise: exercise,
                                    onKeep: exercise == null
                                        ? null
                                        : (rest) => _keepRest(exercise, rest),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ],
        );
        },
      ),
      // Bottom-left rather than the default endFloat: at the bottom right the
      // extended FAB sat directly over the Add Set button and the last set
      // row, which is exactly where the thumb is during a workout.
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      // A nested Consumer, not a watch at the top of build: the timer notifies
      // once a second, and the body above is a ListView of exercise cards
      // that must not rebuild at that rate.
      floatingActionButton: ListenableBuilder(
        listenable: _restTimerOpen,
        builder: (context, _) => _WithKeyboard(
        builder: (context, keyboardOpen) =>
            Consumer2<WorkoutProvider, RestTimerController>(
        builder: (context, workoutProvider, restTimer, child) {
          // Hidden while a timer is active: the header pill is then both the
          // status display and the way back into the sheet, and two competing
          // affordances would disagree about state. Hidden under the
          // keyboard too: it floats up with it, over the field being typed in.
          if (!showRestButton ||
              !workoutProvider.hasActiveWorkout ||
              workoutProvider.isBackfill ||
              _restTimerOpen.value ||
              keyboardOpen ||
              restTimer.isActive) {
            return const SizedBox.shrink();
          }
          return FloatingActionButton.extended(
            onPressed: _openRestTimer,
            icon: const Icon(Icons.timer_outlined),
            label: Text(AppLocalizations.of(context).restTimerTitle),
          );
        },
        ),
        ),
      ),
    );
  }


  static Key _rowKey(List<int> row) => ValueKey(row.join('-'));

  void _closeRestTimer() {
    if (mounted) _restTimerOpen.value = false;
  }

  void _openRestTimer() {
    if (!mounted) return;
    // The weight/reps fields are usually still focused when this fires — from
    // the FAB, from the "Start Rest Timer" SnackBar action after logging a
    // set, or from the header pill — and the keyboard would otherwise sit on
    // top of the timer. FocusManager rather than FocusScope.of(context)
    // because the SnackBar action fires from a different subtree.
    FocusManager.instance.primaryFocus?.unfocus();
    _restTimerOpen.value = true;
  }

  /// The exercise a rest is for: the one of the last set, or before any the
  /// one about to be done.
  Exercise? _restingFrom(BuildContext context) {
    final id = context.select<WorkoutProvider, int?>(
      (w) => w.lastLoggedExerciseId ?? _selectedIn(w),
    );
    return context.select<ExerciseProvider, Exercise?>(
      (e) => id == null ? null : e.getExerciseById(id),
    );
  }

  /// "Keep 02:30 for Squat" in the timer.
  Future<void> _keepRest(Exercise exercise, Duration rest) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    try {
      await context.read<ExerciseProvider>().updateExercise(
        exercise.copyWith(restSeconds: rest.inSeconds),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.commonErrorDetail('$e'))),
      );
    }
  }

  /// The rest after [set] starts by itself, for who wants it to
  /// ([RestAfterSet.start]). Also over one that is still running: that one was
  /// for the set before. Not after a warm-up, not between two exercises of a
  /// superset, and there is nothing to time in a past workout.
  void _startRestAfter(Exercise exercise, ExerciseSet set) {
    final workouts = context.read<WorkoutProvider>();
    final workoutId = workouts.activeWorkout?.id;
    if (context.read<UserProvider>().settings(RestSettings.afterSet) !=
            RestAfterSet.start ||
        set.isWarmup ||
        workoutId == null ||
        workouts.isBackfill ||
        !workouts.isLastInGroup(set.exerciseId)) {
      return;
    }
    final restTimer = context.read<RestTimerController>();
    final seconds =
        exercise.restSeconds ??
        context.read<CoachProvider>().suggestedRestAfter(
          exercise,
          sets: workouts.getSetsForExercise(set.exerciseId),
          workoutId: workoutId,
          plannedSets: workouts.plannedSetsFor(set.exerciseId),
        );
    restTimer.start(
      seconds == null
          ? restTimer.lastUsedDuration
          : Duration(seconds: seconds),
      remember: false,
    );
  }

  /// "Start rest" in the message after a set. The message outlives this
  /// screen: from another tab there is no picker to open, so the rest starts
  /// as long as the last one, and says so. Everything it needs is read now.
  VoidCallback _restAfterSet(Exercise exercise) {
    final workoutProvider = context.read<WorkoutProvider>();
    final restTimer = context.read<RestTimerController>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    return () {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
        _openRestTimer();
        return;
      }
      if (!workoutProvider.hasActiveWorkout ||
          restTimer.isRunning ||
          restTimer.isPaused) {
        return;
      }
      restTimer.start(
        switch (exercise.restSeconds) {
          null => restTimer.lastUsedDuration,
          final seconds => Duration(seconds: seconds),
        },
        remember: false,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            l10n.setRestStarted(formatRestDuration(restTimer.totalDuration)),
          ),
        ),
      );
    };
  }

  Future<void> _editSet(Exercise exercise, ExerciseSet set) async {
    final edited = await showEditSetDialog(
      context,
      exercise: exercise,
      set: set,
      among: context.read<WorkoutProvider>().getSetsForExercise(exercise.id!),
    );
    if (edited == null || !mounted) return;
    final workoutProvider = context.read<WorkoutProvider>();
    final coach = context.read<CoachProvider>();
    try {
      await workoutProvider.updateSet(edited);
      if (!set.isWarmup && edited.isWarmup) {
        await _forgetRatingIfNoWorkingSets(
          workoutProvider,
          coach,
          set.workoutSessionId,
          set.exerciseId,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).workoutSetSaveFailed('$e'))),
      );
    }
  }

  static Future<void> _forgetRatingIfNoWorkingSets(
    WorkoutProvider workoutProvider,
    CoachProvider coach,
    int workoutSessionId,
    int exerciseId,
  ) async {
    if (workoutProvider
        .getSetsForExercise(exerciseId)
        .every((other) => other.isWarmup)) {
      await coach.forgetRating(workoutSessionId, exerciseId);
    }
  }

  /// Moves the set form on to [exerciseId]: "Next" in a superset. It may run
  /// from a SnackBar, after the workout has changed.
  void _goTo(WorkoutProvider workoutProvider, int exerciseId) {
    if (!workoutProvider.getCurrentWorkoutExercises().contains(exerciseId)) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    _goingTo = exerciseId;
    workoutProvider.selectExercise(exerciseId);
  }

  /// What takes [set] back (roadmap P4-M4). It may run from a SnackBar after
  /// this screen has gone, so everything it needs is read now.
  VoidCallback _undoOf(ExerciseSet set) {
    final workoutProvider = context.read<WorkoutProvider>();
    final restTimer = context.read<RestTimerController>();
    final coach = context.read<CoachProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    return () async {
      // In a superset the form comes back from the next exercise.
      _goingTo = set.exerciseId;
      try {
        if (!await workoutProvider.undoLastSet(set.id!)) return;
      } catch (e) {
        messenger.showSnackBar(SnackBar(
          content: Text(l10n.workoutSetDeleteFailed('$e')),
        ));
        return;
      }
      // Whichever button started it: a rest begun after the set follows it.
      if (!workoutProvider.isBackfill &&
          restTimer.startedSince(set.timestamp)) {
        restTimer.stop();
      }
      if (!set.isWarmup) {
        await _forgetRatingIfNoWorkingSets(
          workoutProvider,
          coach,
          set.workoutSessionId,
          set.exerciseId,
        );
      }
    };
  }

  /// Logs a warm-up ramp for [exercise], worked out from [workingWeightKg]
  /// (the coach's target), else from its last working set in this workout (or
  /// a weight the user types).
  Future<void> _addWarmups(Exercise exercise, {double? workingWeightKg}) async {
    final workoutProvider = context.read<WorkoutProvider>();
    final lastWorking = workoutProvider
        .getSetsForExercise(exercise.id!)
        .where((set) => set.countsAsSet && set.weight != null)
        .lastOrNull;

    final sets = await showWarmupSheet(
      context,
      exercise: exercise,
      initialWorkingWeightKg: workingWeightKg ?? lastWorking?.weight,
    );
    if (sets == null || !mounted) return;

    try {
      await workoutProvider.addWarmups(exercise.id!, sets);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).workoutWarmupsFailed('$e'))),
      );
    }
  }

  Future<void> _completeWorkout() async {
    // Nothing logged: finishing would put an empty workout in the history,
    // the heatmap and the weekly goal, so offer to discard it instead.
    if (context.read<WorkoutProvider>().currentSets.isEmpty) {
      await _offerDiscardEmpty();
      return;
    }
    var saveAsTemplate = false;
    // A past workout isn't timed: Finish asks how long it took.
    final backfill = context.read<WorkoutProvider>().isBackfill;
    var minutes = 60;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(AppLocalizations.of(context).workoutComplete),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppLocalizations.of(context).workoutCompleteConfirm),
              if (backfill) ...[
                const SizedBox(height: 12),
                _MinutesField(
                  initial: '$minutes',
                  onChanged: (text) => setDialogState(
                    () => minutes = int.tryParse(text) ?? 0,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              CheckboxListTile(
                value: saveAsTemplate,
                onChanged: (value) =>
                    setDialogState(() => saveAsTemplate = value ?? false),
                title: Text(AppLocalizations.of(context).workoutCompleteSaveTemplate),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(AppLocalizations.of(context).commonCancel),
            ),
            FilledButton(
              // Not with an empty or a zero duration.
              onPressed: backfill && minutes <= 0
                  ? null
                  : () => Navigator.of(context).pop(true),
              child: Text(AppLocalizations.of(context).workoutCompleteConfirmButton),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    final progressProvider = context.read<ProgressProvider>();
    final userProvider = context.read<UserProvider>();
    final restTimer = context.read<RestTimerController>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final finished = context.read<WorkoutProvider>().activeWorkout;
    try {
      await context.read<WorkoutProvider>().completeWorkout(
            duration: backfill ? Duration(minutes: minutes) : null,
          );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.workoutFinishFailed('$e'))),
      );
      return;
    }
    // The timer is app-wide: a rest left running would ring after the
    // workout is over. So would the last set's Undo stay on offer.
    restTimer.stop();
    _closeRestTimer();
    messenger.hideCurrentSnackBar();

    // The dashboard stays mounted underneath a pushed WorkoutScreen, so
    // nothing remounts to refresh the heatmap, goal ring or achievements when
    // this pops. Refresh them here instead — a finished workout is exactly
    // when the "3 of 4 this week" number should move.
    await progressProvider.loadHeatmapData();

    // The one moment the heatmap's data actually changes, so it is also the
    // only moment the home-screen widget needs pushing. Reuses the state
    // loadHeatmapData just fetched rather than re-querying.
    unawaited(HomeWidgetService.refresh(
      workoutDays: progressProvider.workoutDates.toSet(),
      workoutsThisWeek: progressProvider.workoutsThisWeek,
      weeklyGoal: userProvider.weeklyWorkoutGoal,
      themeMode: userProvider.themeMode,
      accentLight: userProvider.accentColorLight,
      accentDark: userProvider.accentColorDark,
      highlightLight: userProvider.highlightColorLight,
      highlightDark: userProvider.highlightColorDark,
    ));

    // Not waited for: the template is asked for now, not once storage has
    // written the backup.
    final backup = _runAutoBackup(userProvider);

    if (saveAsTemplate && finished?.id != null && mounted) {
      await saveWorkoutAsTemplate(
        context,
        workoutId: finished!.id!,
        workoutName: finished.name,
        workoutCategoryId: finished.categoryId,
      );
    }
    await backup;
  }

  /// Writes the rolling backup after a workout is completed.
  ///
  /// Runs here rather than inside completeWorkout so it is off the critical
  /// path — a slow MediaStore write can no longer stall finishing a workout —
  /// and so the user's setting can be honoured and the result recorded.
  /// Failures surface once, quietly: a backup problem is worth knowing about,
  /// but not worth blocking on.
  Future<void> _runAutoBackup(UserProvider userProvider) async {
    if (!userProvider.autoBackupEnabled) return;

    final outcome = await BackupService.run();
    // Also when the lifter has left the screen meanwhile.
    if (outcome.succeeded) await userProvider.recordBackupAt(DateTime.now());
    if (!mounted) return;

    if (outcome.succeeded) {
      if (outcome.shrunk.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              backupShrankText(AppLocalizations.of(context), outcome.shrunk)),
          duration: const Duration(seconds: 10),
        ));
      }
      return;
    }

    final failure = outcome.failure;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).workoutBackupFailed),
        duration: const Duration(seconds: 8),
        // With an action, Flutter keeps a SnackBar up until dismissed.
        persist: false,
        action: SnackBarAction(
          label: AppLocalizations.of(context).commonDetails,
          onPressed: () {
            if (!mounted) return;
            showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(AppLocalizations.of(context).workoutBackupFailedTitle),
                content: SelectableText(failure == null
                    ? AppLocalizations.of(context).commonUnknownError
                    : backupFailureText(AppLocalizations.of(context), failure)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(AppLocalizations.of(context).commonOk),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _cancelWorkout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).workoutCancel),
        content: Text(AppLocalizations.of(context).workoutCancelConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).workoutKeep),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(AppLocalizations.of(context).workoutCancel),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final restTimer = context.read<RestTimerController>();
      final messenger = ScaffoldMessenger.of(context);
      await context.read<WorkoutProvider>().cancelWorkout();
      restTimer.stop();
      _closeRestTimer();
      messenger.hideCurrentSnackBar();
    }
  }

  /// Finish with no set logged: discard the workout, or keep logging.
  Future<void> _offerDiscardEmpty() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).workoutDiscardEmptyTitle),
        content: Text(AppLocalizations.of(context).workoutDiscardEmptyBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).workoutKeep),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppLocalizations.of(context).workoutDiscard),
          ),
        ],
      ),
    );
    if (discard != true || !mounted) return;
    final restTimer = context.read<RestTimerController>();
    final messenger = ScaffoldMessenger.of(context);
    await context.read<WorkoutProvider>().cancelWorkout();
    restTimer.stop();
    _closeRestTimer();
    messenger.hideCurrentSnackBar();
  }

  Future<void> _showAddExerciseDialog() async {
    final workoutProvider = context.read<WorkoutProvider>();
    final currentExerciseIds = workoutProvider.getCurrentWorkoutExercises().toSet();

    final selectedExercise = await showExercisePickerSheet(
      context,
      title: AppLocalizations.of(context).workoutAddExercise,
      excludeExerciseIds: currentExerciseIds,
      allowCreateNew: true,
    );

    if (selectedExercise != null && mounted) {
      await workoutProvider.addExerciseToWorkout(selectedExercise.id!);
      workoutProvider.selectExercise(selectedExercise.id!);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).workoutExerciseAdded(selectedExercise.name)),
          backgroundColor: context.semanticColors.success,
        ),
      );
    }
  }

  Future<void> _showReorderExercisesSheet() async {
    await showReorderExercisesSheet(context);
  }

  /// The "Add superset" header action: picks 2+ new exercises and adds them
  /// to the workout already grouped together.
  Future<void> _showAddSupersetDialog() async {
    final workoutProvider = context.read<WorkoutProvider>();
    final currentExerciseIds = workoutProvider.getCurrentWorkoutExercises().toSet();

    final selected = await showMultiExercisePickerSheet(
      context,
      title: AppLocalizations.of(context).workoutAddSuperset,
      excludeExerciseIds: currentExerciseIds,
      allowCreateNew: true,
    );

    if (selected == null || selected.length < 2 || !mounted) return;

    final exerciseIds = selected.map((exercise) => exercise.id!).toList();
    await workoutProvider.groupExercises(exerciseIds);
    workoutProvider.selectExercise(exerciseIds.first);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).workoutSupersetAdded(selected.length)),
        backgroundColor: context.semanticColors.success,
      ),
    );
  }

  /// The exercises that could join [exerciseId]'s superset: those already in
  /// it would change nothing, and archived ones cannot be picked.
  static Set<int> _groupCandidates(
    WorkoutProvider workout,
    ExerciseProvider exercises,
    int exerciseId,
  ) =>
      workout
          .getCurrentWorkoutExercises()
          .where((id) => exercises.getExerciseById(id)?.isArchived == false)
          .toSet()
        ..remove(exerciseId)
        ..removeAll(workout.groupMembersFor(exerciseId) ?? const []);

  /// "Group with…" from an existing card's overflow menu: picks other
  /// exercises already in this workout to join [exerciseId]'s group,
  /// creating one if it doesn't already have one.
  Future<void> _groupWithAnother(int exerciseId) async {
    final workoutProvider = context.read<WorkoutProvider>();
    final exercises = context.read<ExerciseProvider>();
    final selected = await showMultiExercisePickerSheet(
      context,
      title: AppLocalizations.of(context).workoutGroupWith,
      restrictToIds: _groupCandidates(workoutProvider, exercises, exerciseId),
      minSelection: 1,
    );

    if (selected == null || selected.isEmpty || !mounted) return;

    final existingGroup = workoutProvider.groupMembersFor(exerciseId) ?? [exerciseId];
    final newMemberIds = selected
        .map((exercise) => exercise.id!)
        .where((id) => !existingGroup.contains(id));
    final combinedGroup = [...existingGroup, ...newMemberIds];

    await workoutProvider.groupExercises(combinedGroup);
  }

  /// "Swap for…" from an exercise card's menu (plan 13, A1): opens the picker
  /// ranked by shared muscles, replaces the exercise in place (keeping its
  /// superset slot and template set count), and offers Undo in a SnackBar.
  Future<void> _swapExercise(Exercise oldExercise) async {
    final oldId = oldExercise.id;
    if (oldId == null) return;
    final workoutProvider = context.read<WorkoutProvider>();
    if (workoutProvider.getSetsForExercise(oldId).isNotEmpty) return;

    final currentExerciseIds =
        workoutProvider.getCurrentWorkoutExercises().toSet();
    final replacement = await showExercisePickerSheet(
      context,
      title: AppLocalizations.of(context).workoutSwapTitle(oldExercise.name),
      excludeExerciseIds: currentExerciseIds,
      allowCreateNew: true,
      similarTo: oldExercise,
    );
    if (replacement == null || replacement.id == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final SwappedExercise? swap;
    try {
      swap = await workoutProvider.swapExercise(oldId, replacement.id!);
    } catch (e) {
      debugPrint('Error swapping exercise: $e');
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
        );
      }
      return;
    }
    if (swap == null || !mounted) return;

    var undone = false;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            l10n.workoutSwapped(oldExercise.name, replacement.name),
          ),
          duration: const Duration(seconds: 6),
          // With an action, Flutter otherwise keeps it up until dismissed.
          persist: false,
          action: SnackBarAction(
            label: l10n.backupsUndo,
            onPressed: () async {
              if (undone) return;
              undone = true;
              try {
                await workoutProvider.undoSwapExercise(swap!);
              } catch (e) {
                debugPrint('Error undoing exercise swap: $e');
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
                );
              }
            },
          ),
        ),
      );
  }

  /// The set of [exerciseId] that can be undone, if the last one is its.
  static int? _undoableIn(WorkoutProvider workout, int exerciseId) {
    final set = workout.undoableSet;
    return set?.exerciseId == exerciseId ? set?.id : null;
  }

  /// One exercise's card, plus its set-input form when it is the selected
  /// exercise. Shared by both the standalone and the grouped/superset
  /// rendering in the exercise list, differing only in the group badge
  /// ([groupPosition]/[groupSize]) passed through to [ExerciseSetsCard].
  Widget _buildExerciseEntry(
    int exerciseId, {
    int? groupPosition,
    int? groupSize,
  }) {
    return Selector<WorkoutProvider, List<Object?>>(
      // What this exercise shows. The selected one shows the coach's next
      // set, and that depends on every set of the workout.
      selector: (_, workout) {
        final selected = _selectedIn(workout) == exerciseId;
        return [
          selected,
          workout.plannedSetsFor(exerciseId),
          _undoableIn(workout, exerciseId),
          ...selected
              ? workout.currentSets
              : workout.getSetsForExercise(exerciseId),
        ];
      },
      builder: (context, _, child) => Consumer<ExerciseProvider>(
      builder: (context, exerciseProvider, child) {
        final workoutProvider = context.read<WorkoutProvider>();
        final restTimer = context.read<RestTimerController>();
        final isSelected = _selectedIn(workoutProvider) == exerciseId;
        final exercise = exerciseProvider.getExerciseById(exerciseId);
        if (exercise == null) return const SizedBox.shrink();

        final sets = workoutProvider.getSetsForExercise(exerciseId);
        final nextId = workoutProvider.nextInGroup(exerciseId);
        final next =
            nextId == null ? null : exerciseProvider.getExerciseById(nextId);

        return Column(
          children: [
            // Exercise Sets Card — tap to choose which exercise the input
            // form below targets.
            ExerciseSetsCard(
              exercise: exercise,
              sets: sets,
              isActiveWorkout: true,
              isSelected: isSelected,
              groupPosition: groupPosition,
              groupSize: groupSize,
              onTap: () {
                _goingTo = null;
                workoutProvider.selectExercise(exerciseId);
              },
              onEditSet: (set) => _editSet(exercise, set),
              undoableSetId: _undoableIn(workoutProvider, exerciseId),
              onUndoSet: (set) {
                // The same offer, if it is still up.
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                _undoOf(set)();
              },
              onDeleteSet: (set) async {
                final messenger = ScaffoldMessenger.of(context);
                final l10n = AppLocalizations.of(context);
                final coach = context.read<CoachProvider>();
                try {
                  await workoutProvider.deleteSet(set.id!);
                  if (!set.isWarmup) {
                    await _forgetRatingIfNoWorkingSets(
                      workoutProvider,
                      coach,
                      set.workoutSessionId,
                      set.exerciseId,
                    );
                  }
                } catch (e) {
                  messenger.showSnackBar(SnackBar(
                    content: Text(l10n.workoutSetDeleteFailed('$e')),
                  ));
                }
              },
              onRemoveExercise: () =>
                  workoutProvider.removeExerciseFromWorkout(exerciseId),
              onGroupWith: _groupCandidates(
                workoutProvider,
                exerciseProvider,
                exerciseId,
              ).isEmpty
                  ? null
                  : () => _groupWithAnother(exerciseId),
              // The generator works from a bar: a body or an assistance
              // machine has no lighter version of itself.
              onGenerateWarmups: exercise.loadType == LoadType.external
                  ? () => _addWarmups(exercise)
                  : null,
              onSwapExercise: () => _swapExercise(exercise),
              onUngroup: groupSize != null
                  ? () => workoutProvider.ungroupExercise(exerciseId)
                  : null,
              plannedSets: workoutProvider.plannedSetsFor(exerciseId),
            ),

            // Set Input Form — only for the selected exercise, so there is
            // a single form.
            if (isSelected) ...[
              const SizedBox(height: 16),
              LastSessions(
                key: ValueKey('set-input-$exerciseId'),
                exercise: exercise,
                builder: (_, lastSessions) => SetInputForm(
                  exercise: exercise,
                  onSetAdded: (weight, reps, duration, notes, isWarmup,
                      partialReps, rpe, continuesSet) async {
                    // The record flag is persisted on the set itself, so
                    // there is nothing to hold onto here — the provider's
                    // notifyListeners repaints the badge.
                    final added = await workoutProvider.addSet(
                      exerciseId: exerciseId,
                      weight: weight,
                      reps: reps,
                      duration: duration,
                      isWarmup: isWarmup,
                      notes: notes,
                      partialReps: partialReps,
                      rpe: rpe,
                      continuesSet: continuesSet,
                    );
                    // Logging the next set is the clearest possible "yes, I
                    // saw that the rest ended". No-op in any other phase.
                    if (!context.mounted) return;
                    context.read<RestTimerController>().acknowledgeCompletion();
                    _startRestAfter(exercise, added);
                  },
                  undoLastSet: () {
                    final added = workoutProvider.undoableSet;
                    return added == null ? null : _undoOf(added);
                  },
                  // No rest offers for a past workout.
                  onRestTimerRequested:
                      workoutProvider.isBackfill ||
                              context
                                      .read<UserProvider>()
                                      .settings(RestSettings.afterSet) ==
                                  RestAfterSet.nothing
                          ? null
                          : _restAfterSet(exercise),
                  isLastInGroup: workoutProvider.isLastInGroup(exerciseId),
                  next: next == null
                      ? null
                      : (
                          name: next.name,
                          open: () => _goTo(workoutProvider, next.id!),
                        ),
                  offerNext: workoutProvider.lastLoggedExerciseId == exerciseId,
                  quickRest: workoutProvider.isBackfill
                      ? null
                      : switch (context
                          .read<UserProvider>()
                          .settings(RestSettings.superset)
                          .round()) {
                          0 => null,
                          final seconds => Duration(seconds: seconds),
                        },
                  isRestTimerActive: () =>
                      restTimer.isRunning || restTimer.isPaused,
                  suggestionBuilder: (fill) => Column(
                    children: [
                      CoachSuggestionRow(
                        exercise: exercise,
                        workoutId: workoutProvider.activeWorkout?.id,
                        workingSets: [
                          for (final set in sets)
                            if (set.countsAsSet) set,
                        ],
                        apply: fill,
                        onSetRpe: (set, rpe) async {
                          try {
                            await workoutProvider.updateSet(
                              rpe == null
                                  ? set.copyWith(clearRpe: true)
                                  : set.copyWith(rpe: rpe),
                            );
                          } catch (_) {
                            // updateSet already logged it; the chip keeps the
                            // old value, which is what is stored.
                          }
                        },
                        // External lifts only, like the menu's warm-ups; gone once
                        // some are logged, and no use for a workout already done.
                        onWarmup: exercise.loadType == LoadType.external &&
                                !workoutProvider.isBackfill &&
                                !sets.any((set) => set.isWarmup)
                            ? (kg) {
                                // The set form may hold the keyboard up.
                                FocusManager.instance.primaryFocus?.unfocus();
                                _addWarmups(exercise, workingWeightKg: kg);
                              }
                            : null,
                        plannedSets: workoutProvider.plannedSetsFor(exerciseId),
                        showRest: !workoutProvider.isBackfill,
                      ),
                      LastSessionLine(
                        exercise: exercise,
                        sessions: lastSessions,
                        nextSet: sets.where((set) => set.countsAsSet).length + 1,
                        onUse: (set) =>
                            fill(set.weight, set.reps, duration: set.duration),
                      ),
                    ],
                  ),
                  lastSet: sets.where((set) => set.countsAsSet).lastOrNull,
                  lastTime: lastSessions.firstOrNull?.sets.firstOrNull,
                  weightStep: (context, unit) =>
                      context.select<CoachProvider, double?>((coach) {
                    if (!CoachService.supports(exercise)) return null;
                    final report = coach.sessionReportFor(
                      exercise,
                      workoutProvider.activeWorkout?.id,
                    );
                    return report?.unit == unit ? report?.step : null;
                  }),
                  footer: CoachRatingRow(
                    exercise: exercise,
                    workoutId: workoutProvider.activeWorkout?.id,
                    workingSetsLogged: sets.where((set) => set.countsAsSet).length,
                  ),
                  // The floating Rest Timer button, as in the list's padding.
                  // Read, not selected: this is another widget's build, and
                  // the whole screen is built again when it changes.
                  bottomClearance: workoutProvider.isBackfill ||
                          !context
                              .read<UserProvider>()
                              .settings(WorkoutSettings.restButton)
                      ? 0
                      : 80,
                  revealOnOpen: _goingTo == exerciseId
                      ? () => context.mounted ? context.findRenderObject() : null
                      : null,
                ),
              ),
            ],
          ],
        );
      },
      ),
    );
  }
}

/// Builds again when the keyboard opens or closes. Asks the view: on the
/// Workout tab the shell's Scaffold has already taken the keyboard's height
/// out of MediaQuery.
class _WithKeyboard extends StatefulWidget {
  const _WithKeyboard({required this.builder});

  final Widget Function(BuildContext context, bool keyboardOpen) builder;

  @override
  State<_WithKeyboard> createState() => _WithKeyboardState();
}

class _WithKeyboardState extends State<_WithKeyboard>
    with WidgetsBindingObserver {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _open = View.of(context).viewInsets.bottom > 0;
  }

  @override
  void didChangeMetrics() {
    final open = View.of(context).viewInsets.bottom > 0;
    if (open != _open) setState(() => _open = open);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _open);
}

/// Keeps a row of the workout built while it is scrolled out of sight. There
/// are only a few, and building one again (the set form above all) took
/// several frames in the middle of a scroll.
class _KeptAlive extends StatefulWidget {
  const _KeptAlive({super.key, required this.child});

  final Widget child;

  @override
  State<_KeptAlive> createState() => _KeptAliveState();
}

class _KeptAliveState extends State<_KeptAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// The readiness check-in of the running workout, gone after its first set.
class _CheckIn extends StatelessWidget {
  const _CheckIn();

  @override
  Widget build(BuildContext context) {
    final (id, hasSets) = context.select<WorkoutProvider, (int?, bool)>(
      (workout) => (workout.activeWorkout?.id, workout.currentSets.isNotEmpty),
    );
    return ReadinessCheckInCard(workoutId: id, hasSets: hasSets);
  }
}

/// How long a past workout took, in the Finish dialog (plan 3, H3). Owns
/// its controller, so it outlives the dialog's closing animation.
class _MinutesField extends StatefulWidget {
  const _MinutesField({required this.initial, required this.onChanged});

  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<_MinutesField> createState() => _MinutesFieldState();
}

class _MinutesFieldState extends State<_MinutesField> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextField(
      controller: _controller,
      onChanged: widget.onChanged,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      decoration: InputDecoration(
        labelText: l10n.workoutBackfillDuration,
        suffixText: l10n.workoutBackfillMinutes,
      ),
    );
  }
}
