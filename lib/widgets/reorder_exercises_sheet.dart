import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/exercise_provider.dart';
import '../providers/workout_provider.dart';
import 'app_sheet.dart';
import 'drag_proxy.dart';

/// Opens a modal bottom sheet for reordering the active workout's exercises
/// (plan 13, A2). Supersets move as a unit, and members inside a superset can
/// be reordered in place. The workout screen itself does not drag.
Future<void> showReorderExercisesSheet(BuildContext context) {
  return showAppSheet<void>(
    context: context,
    builder: (_) => const ReorderExercisesSheet(),
  );
}

class ReorderExercisesSheet extends StatelessWidget {
  const ReorderExercisesSheet({super.key});

  Future<void> _reorderRows(
    BuildContext context,
    WorkoutProvider workouts,
    int from,
    int to,
  ) async {
    try {
      await workouts.reorderRows(from, to);
    } catch (e) {
      debugPrint('Error reordering workout rows: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).commonSaveFailed('$e')),
          ),
        );
      }
    }
  }

  Future<void> _reorderGroupMembers(
    BuildContext context,
    WorkoutProvider workouts,
    int exerciseId,
    int from,
    int to,
  ) async {
    try {
      await workouts.reorderGroupMembers(exerciseId, from, to);
    } catch (e) {
      debugPrint('Error reordering superset members: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).commonSaveFailed('$e')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Consumer2<WorkoutProvider, ExerciseProvider>(
            builder: (context, workoutProvider, exerciseProvider, _) {
              final rows = workoutProvider.groupedWorkoutRows();
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.workoutReorderExercises,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(l10n.commonDone),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.workoutReorderCoachNote,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ReorderableListView(
                      shrinkWrap: true,
                      buildDefaultDragHandles: false,
                      proxyDecorator: cardDragProxy,
                      onReorderItem: (from, to) =>
                          _reorderRows(context, workoutProvider, from, to),
                      children: [
                        for (var i = 0; i < rows.length; i++)
                          if (rows[i].length == 1)
                            _buildExerciseTile(
                              context,
                              key: ValueKey('row-${rows[i].first}'),
                              dragIndex: i,
                              exerciseId: rows[i].first,
                              workoutProvider: workoutProvider,
                              exerciseProvider: exerciseProvider,
                            )
                          else
                            _buildSupersetTile(
                              context,
                              key: ValueKey(
                                'group-${workoutProvider.groupIdFor(rows[i].first) ?? rows[i].first}',
                              ),
                              rowIndex: i,
                              members: rows[i],
                              workoutProvider: workoutProvider,
                              exerciseProvider: exerciseProvider,
                            ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildExerciseTile(
    BuildContext context, {
    required Key key,
    required int dragIndex,
    required int exerciseId,
    required WorkoutProvider workoutProvider,
    required ExerciseProvider exerciseProvider,
  }) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final exercise = exerciseProvider.getExerciseById(exerciseId);
    final setCount = workoutProvider.getSetsForExercise(exerciseId).length;

    return Card(
      key: key,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.only(left: 8, right: 12),
        horizontalTitleGap: 8,
        minLeadingWidth: 32,
        leading: ReorderableDragStartListener(
          index: dragIndex,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(
              Icons.drag_handle,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        title: Text(
          exercise?.name ?? l10n.templateUnknownExercise,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: setCount > 0
            ? Text(
                l10n.workoutSetCount(setCount),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildSupersetTile(
    BuildContext context, {
    required Key key,
    required int rowIndex,
    required List<int> members,
    required WorkoutProvider workoutProvider,
    required ExerciseProvider exerciseProvider,
  }) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: colorScheme.secondary, width: 3),
        ),
        borderRadius: BorderRadius.circular(12),
        color: colorScheme.secondaryContainer.withValues(alpha: 0.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ReorderableDragStartListener(
                index: rowIndex,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(Icons.drag_handle, color: colorScheme.secondary),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.link, size: 16, color: colorScheme.secondary),
              const SizedBox(width: 4),
              Text(
                l10n.workoutSuperset,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            proxyDecorator: cardDragProxy,
            onReorderItem: (from, to) => _reorderGroupMembers(
              context,
              workoutProvider,
              members.first,
              from,
              to,
            ),
            children: [
              for (var m = 0; m < members.length; m++)
                _buildExerciseTile(
                  context,
                  key: ValueKey('member-${members[m]}'),
                  dragIndex: m,
                  exerciseId: members[m],
                  workoutProvider: workoutProvider,
                  exerciseProvider: exerciseProvider,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
