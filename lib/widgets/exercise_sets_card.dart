import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/exercise.dart';
import '../models/exercise_set.dart';
import '../models/feature_settings.dart';
import '../providers/user_provider.dart';
import '../screens/progress_screen.dart';
import '../theme/app_theme.dart';
import '../theme/numeric_text_styles.dart';
import '../utils/app_spacing.dart';
import 'app_overflow_menu.dart';
import '../l10n/app_localizations.dart';
import '../l10n/load_format.dart';
import '../l10n/app_locale.dart';
import '../l10n/data_labels.dart';

/// Asks before [set] is deleted.
/// [among] are the exercise's sets in this workout, [set] included.
Future<bool> confirmSetDeletion(
  BuildContext context,
  ExerciseSet set,
  List<ExerciseSet> among,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.setsDeleteTitle),
      content: Text(
        set.continuesSet
            ? l10n.setsDeletePartBody(among.numberOf(set))
            : l10n.setsDeleteBody(among.numberOf(set)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          child: Text(l10n.commonDelete),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

class ExerciseSetsCard extends StatelessWidget {
  final Exercise exercise;

  /// The weight column: wider where a load reads "BW − 25 kg" (P1-M7).
  double get _weightWidth =>
      exercise.loadType == LoadType.external ? 68 : 96;
  final List<ExerciseSet> sets;
  final Function(ExerciseSet)? onDeleteSet;
  final Function(ExerciseSet)? onEditSet;

  /// "Undo set" in the menu of the set [undoableSetId], the workout's last.
  final Function(ExerciseSet)? onUndoSet;
  final int? undoableSetId;
  final VoidCallback? onRemoveExercise;
  final bool isActiveWorkout;
  final bool isSelected;
  final VoidCallback? onTap;

  /// This exercise's 1-based position within its superset/circuit group,
  /// paired with [groupSize] to render the "Superset N/size" chip. `null`
  /// (the default) means standalone — no chip, no "Remove from superset"
  /// menu item.
  final int? groupPosition;

  /// The total number of exercises in this group. `null` for a standalone
  /// exercise.
  final int? groupSize;

  /// "Group with…" in the overflow menu — always offered when
  /// [isActiveWorkout], whether or not this exercise is already grouped.
  final VoidCallback? onGroupWith;

  /// "Remove from superset" in the overflow menu — only offered when
  /// [groupSize] is non-null.
  final VoidCallback? onUngroup;

  /// "Add warm-up sets" in the overflow menu — only offered for exercises
  /// logged by weight and reps, the only ones a ramp makes sense for.
  final VoidCallback? onGenerateWarmups;

  /// "Swap for…" in the overflow menu (plan 13, A1). Active when [sets] is
  /// empty; shown disabled with an explanation once sets have been logged.
  final VoidCallback? onSwapExercise;

  /// The working sets the workout's template plans for this exercise (plan
  /// 4 T3). When set, the count chip reads "2 of 3 sets".
  final int? plannedSets;

  /// When true (the default), tapping Delete in a set's menu asks for
  /// confirmation before calling [onDeleteSet]. Pass false when the caller
  /// owns the confirmation flow (e.g. offering to delete the whole workout on
  /// its last set).
  final bool confirmDeleteSet;

  // Personal-record marking used to arrive here as a Set<int> of "sets this
  // screen just logged". It is now read off ExerciseSet.isPersonalRecord, so
  // the badge is identical in the live workout and in history, and survives
  // the screen being disposed.

  const ExerciseSetsCard({
    super.key,
    required this.exercise,
    required this.sets,
    this.onDeleteSet,
    this.confirmDeleteSet = true,
    this.onEditSet,
    this.onUndoSet,
    this.undoableSetId,
    this.onRemoveExercise,
    this.isActiveWorkout = false,
    this.isSelected = false,
    this.onTap,
    this.groupPosition,
    this.groupSize,
    this.onGroupWith,
    this.onUngroup,
    this.onGenerateWarmups,
    this.onSwapExercise,
    this.plannedSets,
  });

  @override
  Widget build(BuildContext context) {
    final weightUnit =
        context.select<UserProvider, String>((user) => user.weightUnit);
    // The setting is the workout screen's: a past workout shows them always.
    final showMuscles =
        !isActiveWorkout || context.setting(WorkoutSettings.muscles);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: isSelected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: Theme.of(context).colorScheme.primary,
                width: 2,
              ),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: when a card belongs to a superset it sits inside the
            // narrower SupersetCard and carries two status pills, so those
            // pills sit in a Wrap below the title rather than crushing the
            // name or overflowing at 360 dp / 1.3x text scale.
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exercise.name,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (exercise.muscleGroups.isNotEmpty && showMuscles) ...[
                        const SizedBox(height: 4),
                        Text(
                          muscleGroupsLabel(AppLocalizations.of(context), exercise.muscleGroups),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (groupSize == null && (sets.isNotEmpty || plannedSets != null)) ...[
                  _buildSetCountChip(context),
                ],
                if (isActiveWorkout) ...[
                  if (groupSize == null && (sets.isNotEmpty || plannedSets != null))
                    const SizedBox(width: 4),
                  AppOverflowMenu(
                    tooltip: AppLocalizations.of(context).setsExerciseOptions,
                    items: [
                      AppMenuItem(
                        label: AppLocalizations.of(context).setsSeeStats,
                        icon: Icons.trending_up,
                        onSelected: () => _openStats(context),
                      ),
                      if (onGenerateWarmups != null &&
                          exercise.isWeightBased &&
                          exercise.isRepsBased)
                        AppMenuItem(
                          label: AppLocalizations.of(context).setsAddWarmups,
                          icon: Icons.whatshot_outlined,
                          onSelected: onGenerateWarmups!,
                        ),
                      if (onSwapExercise != null)
                        AppMenuItem(
                          label: AppLocalizations.of(context).setsSwapFor,
                          subtitle: sets.isEmpty
                              ? null
                              : AppLocalizations.of(context).setsSwapHasSets,
                          icon: Icons.swap_horiz,
                          enabled: sets.isEmpty,
                          onSelected: onSwapExercise!,
                        ),
                      if (onGroupWith != null)
                        AppMenuItem(
                          label: AppLocalizations.of(context).workoutGroupWith,
                          icon: Icons.link,
                          onSelected: onGroupWith!,
                        ),
                      if (groupSize != null && onUngroup != null)
                        AppMenuItem(
                          label: AppLocalizations.of(context).setsRemoveFromSuperset,
                          icon: Icons.link_off,
                          isDestructive: true,
                          onSelected: onUngroup!,
                        ),
                      // Only ever offered when sets.isEmpty — mirrors
                      // WorkoutProvider.removeExerciseFromWorkout's own no-op
                      // guard, so this action is never offered where it would
                      // silently do nothing.
                      if (sets.isEmpty && onRemoveExercise != null)
                        AppMenuItem(
                          label: AppLocalizations.of(context).setsRemoveFromWorkout,
                          icon: Icons.remove_circle_outline,
                          isDestructive: true,
                          onSelected: () => _confirmRemoveExercise(context),
                        ),
                    ],
                  ),
                ],
              ],
            ),
            if (groupSize != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      AppLocalizations.of(context).setsSupersetPosition(groupPosition ?? 1, groupSize!),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (sets.isNotEmpty || plannedSets != null)
                    _buildSetCountChip(context),
                ],
              ),
            ],

            if (sets.isNotEmpty) ...[
              const SizedBox(height: 16),
              
              // Sets Table Header
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    SizedBox(width: 30, child: Text(AppLocalizations.of(context).setsColumnSet, style: TextStyle(fontWeight: FontWeight.w600))),
                    if (exercise.isWeightBased) ...[
                      const SizedBox(width: 16),
                      SizedBox(width: _weightWidth - 8, child: Text(AppLocalizations.of(context).setWeight, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600))),
                    ],
                    if (exercise.isRepsBased) ...[
                      const SizedBox(width: 16),
                      SizedBox(width: 50, child: Text(AppLocalizations.of(context).setsColumnReps, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600))),
                    ],
                    if (exercise.isTimeBased) ...[
                      const SizedBox(width: 16),
                      SizedBox(width: 70, child: Text(AppLocalizations.of(context).setsColumnDuration, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600))),
                    ],
                    const Spacer(),
                    if (_hasSetActions) const SizedBox(width: 40), // Space for actions
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ] else ...[
              const SizedBox(height: 16),
              Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.fitness_center_outlined,
                      size: 48,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppLocalizations.of(context).setsNone,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Outside the branches above, so it is already there when the
            // first set is logged and that one settles in too.
            _SetRows(
              key: const ValueKey('set-rows'),
              sets: sets,
              rowBuilder: (set) => _buildSetRow(context, set, weightUnit),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildSetCountChip(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        plannedSets != null
            ? AppLocalizations.of(context).setsPlannedProgress(
                sets.where((set) => set.countsAsSet).length,
                plannedSets!,
              )
            : AppLocalizations.of(context).workoutSetCount(
                sets.where((set) => !set.continuesSet).length,
              ),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildSetRow(BuildContext context, ExerciseSet set, String weightUnit) {
    final colorScheme = Theme.of(context).colorScheme;
    // Warm-ups are excluded from volume, PRs and every progress aggregate, so
    // they need to read as a different kind of row at a glance — otherwise a
    // logged warm-up looks like a working set you failed to beat.
    final warmupSide = BorderSide(color: colorScheme.tertiary, width: 3);
    // Flutter can't paint a borderRadius on a Border whose sides differ: it
    // asserts in debug and the row came out blank. So the warm-up's accent is
    // a layer of its own over a uniform outline, with its corners clipped off.
    // (Clipping a square outline instead cuts its corners away.)
    final radius = BorderRadius.circular(6);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ClipRRect(
        borderRadius: radius,
        child: Container(
      padding: EdgeInsets.fromLTRB(
        // The accent is 2 wider than the outline.
        set.isWarmup ? 14 : 12,
        8,
        12,
        8,
      ),
      decoration: BoxDecoration(
        color: set.isWarmup
            ? colorScheme.surfaceContainerLowest
            : colorScheme.surfaceContainerLow,
        borderRadius: radius,
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      foregroundDecoration: set.isWarmup
          ? BoxDecoration(border: Border(left: warmupSide))
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Set number, or a W for warm-ups — they still occupy a set
              // number in the data, but showing it invites reading them as
              // working sets. What completes a set is no set of its own.
              SizedBox(
                width: 30,
                child: Text(
                  set.isWarmup
                      ? 'W'
                      : set.continuesSet
                      ? '+'
                      : '${sets.numberOf(set)}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: set.isWarmup ? colorScheme.tertiary : null,
                  ),
                ),
              ),

              // Weight
              if (exercise.isWeightBased) ...[
                const SizedBox(width: 16),
                SizedBox(
                  width: _weightWidth,
                  // "BW − 25 kg" for a bodyweight or assisted lift (P1-M7),
                  // shrunk to stay on one line if it must.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      set.weight != null
                          ? formatLoad(
                              set.weight!,
                              unit: weightUnit,
                              type: exercise.loadType,
                              l10n: AppLocalizations.of(context),
                            )
                          : '-',
                      textAlign: TextAlign.center,
                      style: NumericTextStyles.body(color: colorScheme.onSurface),
                    ),
                  ),
                ),
              ],

              // Reps
              if (exercise.isRepsBased) ...[
                const SizedBox(width: 16),
                SizedBox(
                  width: 50,
                  // Partials ride along as a smaller, muted "+3" — visibly
                  // extra, not part of the rep count. scaleDown keeps
                  // "12 +10" inside the fixed column instead of overflowing.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                      TextSpan(
                        text: set.reps?.toString() ?? '-',
                        children: [
                          if (set.hasPartialReps)
                            TextSpan(
                              text: ' +${set.partialReps}',
                              style: NumericTextStyles.body(
                                color: colorScheme.onSurfaceVariant,
                              ).copyWith(fontSize: 12, fontWeight: FontWeight.w500),
                            ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: NumericTextStyles.body(color: colorScheme.onSurface),
                    ),
                  ),
                ),
              ],

              // Duration
              if (exercise.isTimeBased) ...[
                const SizedBox(width: 16),
                SizedBox(
                  width: 70,
                  child: Text(
                    set.duration != null ? _formatDuration(set.duration!) : '-',
                    textAlign: TextAlign.center,
                    style: NumericTextStyles.body(color: Theme.of(context).colorScheme.onSurface),
                  ),
                ),
              ],

              const Spacer(),

              // Actions — whenever the caller wired any. A past workout
              // passes Edit only; the live one passes Edit and Delete.
              if (_hasSetActions) ...[
                AppOverflowMenu(
                  tooltip: AppLocalizations.of(context).setsSetOptions,
                  iconSize: 18,
                  items: [
                    if (onEditSet != null)
                      AppMenuItem(
                        label: AppLocalizations.of(context).commonEdit,
                        icon: Icons.edit,
                        onSelected: () => onEditSet?.call(set),
                      ),
                    if (onUndoSet != null &&
                        set.id != null &&
                        set.id == undoableSetId)
                      AppMenuItem(
                        label: AppLocalizations.of(context).setsUndoSet,
                        icon: Icons.undo,
                        onSelected: () => onUndoSet?.call(set),
                      ),
                    if (onDeleteSet != null)
                      AppMenuItem(
                        label: AppLocalizations.of(context).commonDelete,
                        icon: Icons.delete,
                        isDestructive: true,
                        onSelected: () => confirmDeleteSet
                            ? _confirmDeleteSet(context, set)
                            : onDeleteSet?.call(set),
                      ),
                  ],
                ),
              ],
            ],
          ),

          // Notes — shown on their own full-width line so they are fully
          // readable instead of being truncated.
          if (set.notes != null && set.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.sticky_note_2_outlined,
                  size: 14,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    set.notes!.trim(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],

          if (set.isWarmup ||
              set.continuesSet ||
              set.isPersonalRecord ||
              set.rpe != null) ...[
            const SizedBox(height: 4),
            // Wrap, not Row: three tags can outgrow a narrow card.
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: 2,
              children: [
                if (set.isWarmup)
                  _Tag(
                    icon: Icons.whatshot_outlined,
                    label: AppLocalizations.of(context).setWarmup,
                    color: colorScheme.tertiary,
                  ),
                if (set.continuesSet)
                  _Tag(
                    icon: Icons.subdirectory_arrow_right,
                    label: _partOf(AppLocalizations.of(context), set),
                    color: colorScheme.onSurfaceVariant,
                  ),
                // Neutral colour: effort is information, not an achievement.
                if (set.rpe != null)
                  _Tag(
                    icon: Icons.speed,
                    label: AppLocalizations.of(context).setRpeValue(formatRpe(set.rpe!)),
                    color: colorScheme.onSurfaceVariant,
                  ),
                // "New best" reads as a fact, not a cheer. Deliberately not
                // using: a trophy icon, a gold/orange "achievement" color, an
                // exclamation mark, or a scale-in animation.
                //
                // Read straight off the persisted set, so it survives leaving
                // and re-entering the workout and shows up in history too —
                // it used to live in a Set<int> on WorkoutScreen's State,
                // which every nav-tab switch threw away.
                if (set.isPersonalRecord)
                  _Tag(
                    icon: Icons.trending_up,
                    label: AppLocalizations.of(context).setsNewBest,
                    color: context.semanticColors.success,
                  ),
              ],
            ),
          ],
        ],
      ),
        ),
      ),
    );
  }

  /// "Completes set 1 · 6 reps in all": with what was done of it until [set].
  String _partOf(AppLocalizations l10n, ExerciseSet set) {
    final number = sets.numberOf(set);
    final whole = sets.joined.firstWhere((parts) => parts.contains(set));
    final reps = [
      for (final part in whole.take(whole.indexOf(set) + 1)) part.reps,
    ];
    return whole.first == set || reps.contains(null)
        ? l10n.setPartOf(number)
        : l10n.setPartOfReps(number, reps.nonNulls.reduce((a, b) => a + b));
  }

  bool get _hasSetActions => onEditSet != null || onDeleteSet != null;

  Future<void> _confirmDeleteSet(BuildContext context, ExerciseSet set) async {
    if (await confirmSetDeletion(context, set, sets)) onDeleteSet?.call(set);
  }

  void _openStats(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProgressScreen(initialExerciseId: exercise.id),
      ),
    );
  }

  void _confirmRemoveExercise(BuildContext context) {
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).setsRemoveExerciseTitle),
        content: Text(AppLocalizations.of(context).setsRemoveExerciseBody(exercise.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context).commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(AppLocalizations.of(context).commonRemove),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true) {
        onRemoveExercise?.call();
      }
    });
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    
    if (minutes > 0) {
      return '$minutes:${seconds.toString().padLeft(2, '0')}';
    } else {
      return AppLocale.l10n.durationSeconds(seconds);
    }
  }
}
/// A small icon+label marker used for the per-set warm-up and personal-record
/// annotations. Kept flat and quiet — no pill background, no border — so a row
/// carrying both still reads as one line of metadata rather than two chips.
class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}

/// The set rows. One logged while the card is on screen settles in with a
/// brief fade/scale: just enough to read as "this one just dropped in", never
/// a bounce or a celebratory flourish.
///
/// The rows the card opens with don't: the page is moving already, and rows
/// that fade in behind it look like a late load.
class _SetRows extends StatefulWidget {
  const _SetRows({super.key, required this.sets, required this.rowBuilder});

  final List<ExerciseSet> sets;
  final Widget Function(ExerciseSet set) rowBuilder;

  @override
  State<_SetRows> createState() => _SetRowsState();
}

class _SetRowsState extends State<_SetRows> {
  late final Set<int?> _openedWith;

  @override
  void initState() {
    super.initState();
    _openedWith = {for (final set in widget.sets) set.id};
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final set in widget.sets)
          TweenAnimationBuilder<double>(
            key: ValueKey(set.id),
            tween: Tween(begin: _openedWith.contains(set.id) ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.scale(
                scale: 0.98 + 0.02 * t,
                // As one picture, or the letters wobble (see RestTimerWidget).
                filterQuality: t < 1 ? FilterQuality.medium : null,
                child: child,
              ),
            ),
            child: widget.rowBuilder(set),
          ),
      ],
    );
  }
}
