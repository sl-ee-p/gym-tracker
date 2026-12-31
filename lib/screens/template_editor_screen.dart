import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/exercise_provider.dart';
import '../providers/workout_provider.dart';
import '../widgets/app_overflow_menu.dart';
import '../widgets/drag_proxy.dart';
import '../widgets/exercise_picker_sheet.dart';
import '../widgets/system_nav_bar_spacer.dart';
import '../l10n/app_localizations.dart';
import '../l10n/data_labels.dart';
import '../models/workout_template.dart';

class TemplateEditorScreen extends StatefulWidget {
  const TemplateEditorScreen({super.key, this.initial});

  /// The template to edit. Null creates a new one.
  final WorkoutTemplate? initial;

  @override
  State<TemplateEditorScreen> createState() => _TemplateEditorScreenState();
}

class _TemplateEditorScreenState extends State<TemplateEditorScreen> {
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();
  int? _categoryId;
  final List<int> _exerciseIds = [];
  bool _isSaving = false;

  /// exerciseId -> the anchor exerciseId of its superset/circuit group.
  /// Absent means standalone. Mirrors WorkoutProvider's in-memory group
  /// maps, but with no persisted groupOrder — a template's group member
  /// order is simply its members' relative order within [_exerciseIds].
  final Map<int, int> _exerciseGroupIds = {};

  /// exerciseId -> planned working sets (plan 4 T3). Absent = not set.
  final Map<int, int> _setCounts = {};

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final template = widget.initial;
    if (template == null) return;
    _nameController.text = template.name;
    _notesController.text = template.notes ?? '';
    _categoryId = template.categoryId;
    for (var i = 0; i < template.exerciseIds.length; i++) {
      final id = template.exerciseIds[i];
      if (_exerciseIds.contains(id)) continue;
      _exerciseIds.add(id);
      final anchor = i < template.exerciseGroupIds.length ? template.exerciseGroupIds[i] : null;
      if (anchor != null) _exerciseGroupIds[id] = anchor;
      final count = i < template.setCounts.length ? template.setCounts[i] : null;
      if (count != null) _setCounts[id] = count;
    }
    // A stored group can be left with one member (an exercise removed by
    // hand in an old version): show that one as standalone.
    for (final anchor in _exerciseGroupIds.values.toSet()) {
      final members = _exerciseGroupIds.entries.where((e) => e.value == anchor).map((e) => e.key).toList();
      if (members.length < 2) {
        members.forEach(_exerciseGroupIds.remove);
        continue;
      }
      // Or the anchor itself is what was removed.
      final kept = members.contains(anchor) ? anchor : members.first;
      for (final id in members) {
        _exerciseGroupIds[id] = kept;
      }
      _makeGroupContiguous(kept);
    }
  }

  /// The exercises that could join [exerciseId]'s superset: those already in
  /// it would change nothing, and archived ones cannot be picked.
  Set<int> _groupCandidates(int exerciseId) {
    final anchor = _exerciseGroupIds[exerciseId];
    final exercises = context.read<ExerciseProvider>();
    return {
      for (final id in _exerciseIds)
        if (id != exerciseId &&
            (anchor == null || _exerciseGroupIds[id] != anchor) &&
            exercises.getExerciseById(id)?.isArchived == false)
          id,
    };
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _addExercise() async {
    final selected = await showExercisePickerSheet(
      context,
      title: AppLocalizations.of(context).templateAddExercise,
      excludeExerciseIds: _exerciseIds.toSet(),
      allowCreateNew: true,
    );

    if (selected?.id != null && mounted) {
      setState(() => _exerciseIds.add(selected!.id!));
    }
  }

  /// Picks 2+ new exercises and adds them to the template already grouped
  /// together, mirroring WorkoutScreen's "Add Superset" action.
  Future<void> _addSuperset() async {
    final selected = await showMultiExercisePickerSheet(
      context,
      title: AppLocalizations.of(context).templateAddSuperset,
      excludeExerciseIds: _exerciseIds.toSet(),
      allowCreateNew: true,
    );

    if (selected == null || selected.length < 2 || !mounted) return;

    final ids = selected.map((exercise) => exercise.id!).toList();
    final anchor = ids.first;
    setState(() {
      for (final id in ids) {
        _exerciseIds.add(id);
        _exerciseGroupIds[id] = anchor;
      }
    });
  }

  /// "Group with…": picks other exercises already in the template to join
  /// [exerciseId]'s group, creating one (anchored on [exerciseId]) if it
  /// doesn't already have one.
  Future<void> _groupWithAnother(int exerciseId) async {
    final selected = await showMultiExercisePickerSheet(
      context,
      title: AppLocalizations.of(context).workoutGroupWith,
      restrictToIds: _groupCandidates(exerciseId),
      minSelection: 1,
    );

    if (selected == null || selected.isEmpty || !mounted) return;

    setState(() {
      final anchor = _exerciseGroupIds[exerciseId] ?? exerciseId;
      _exerciseGroupIds[exerciseId] = anchor;
      for (final exercise in selected) {
        final id = exercise.id!;
        final priorAnchor = _exerciseGroupIds[id];
        if (priorAnchor != null && priorAnchor != anchor) {
          _detachFromGroup(id);
        }
        _exerciseGroupIds[id] = anchor;
      }
      _makeGroupContiguous(anchor);
    });
  }

  /// Removes [exerciseId] from its current group without calling setState:
  /// dissolves a 1-member remnant or re-anchors a 2+ member remnant when
  /// [exerciseId] was the anchor.
  void _detachFromGroup(int exerciseId) {
    final anchor = _exerciseGroupIds.remove(exerciseId);
    if (anchor == null) return;
    final remaining =
        _exerciseIds.where((id) => _exerciseGroupIds[id] == anchor).toList();
    if (remaining.length == 1) {
      _exerciseGroupIds.remove(remaining.single);
    } else if (remaining.length >= 2 && anchor == exerciseId) {
      final newAnchor = remaining.first;
      for (final id in remaining) {
        _exerciseGroupIds[id] = newAnchor;
      }
    }
  }

  /// Dissolves [exerciseId]'s group membership. A group left with one
  /// remaining member is ungrouped too, and a 2+ member group whose anchor
  /// was ungrouped is re-anchored to its first remaining member.
  void _ungroup(int exerciseId) {
    setState(() => _detachFromGroup(exerciseId));
  }

  /// Removes [exerciseId] from the template entirely. If it was the anchor
  /// of a group that still has 2+ other members, the group is re-anchored
  /// to its new first member so no row is left pointing at an exercise id
  /// that no longer exists in the template.
  void _removeExercise(int exerciseId) {
    setState(() {
      final anchor = _exerciseGroupIds[exerciseId];
      _exerciseIds.remove(exerciseId);
      _exerciseGroupIds.remove(exerciseId);
      _setCounts.remove(exerciseId);

      if (anchor == null) return;
      final remaining =
          _exerciseIds.where((id) => _exerciseGroupIds[id] == anchor).toList();
      if (remaining.length == 1) {
        _exerciseGroupIds.remove(remaining.single);
      } else if (remaining.length >= 2 && anchor == exerciseId) {
        final newAnchor = remaining.first;
        for (final id in remaining) {
          _exerciseGroupIds[id] = newAnchor;
        }
      }
    });
  }

  /// Re-splices [_exerciseIds] so every member sharing [anchor] becomes
  /// contiguous, at the position of whichever member currently sits
  /// earliest — mirroring WorkoutProvider's identically-named helper.
  void _makeGroupContiguous(int anchor) {
    final members =
        _exerciseIds.where((id) => _exerciseGroupIds[id] == anchor).toList();
    if (members.length < 2) return;

    final insertAt = members.map(_exerciseIds.indexOf).reduce((a, b) => a < b ? a : b);
    _exerciseIds.removeWhere(members.contains);
    _exerciseIds.insertAll(insertAt, members);
  }

  /// The member list (in template order) of [exerciseId]'s group, or
  /// `null` if it is standalone.
  List<int>? _groupMembersFor(int exerciseId) {
    final anchor = _exerciseGroupIds[exerciseId];
    if (anchor == null) return null;
    return _exerciseIds.where((id) => _exerciseGroupIds[id] == anchor).toList();
  }

  /// Partitions [_exerciseIds] into display rows, the same shape
  /// WorkoutProvider.groupedWorkoutRows produces for the live workout
  /// screen.
  List<List<int>> _groupedRows() {
    final rows = <List<int>>[];
    final emitted = <int>{};
    for (final id in _exerciseIds) {
      final anchor = _exerciseGroupIds[id];
      if (anchor == null) {
        rows.add([id]);
        continue;
      }
      if (!emitted.add(anchor)) continue;
      rows.add(_groupMembersFor(id) ?? [id]);
    }
    return rows;
  }

  /// Moves a display row (standalone exercise or whole superset) from
  /// [oldIndex] to final index [newIndex] (`ReorderableListView.onReorderItem`
  /// convention), keeping superset members contiguous and preserving
  /// [_setCounts] and [_exerciseGroupIds] by exercise id (plan 13, A2).
  void _reorderRows(int oldIndex, int newIndex) {
    final rows = _groupedRows();
    if (oldIndex < 0 ||
        oldIndex >= rows.length ||
        newIndex < 0 ||
        newIndex >= rows.length ||
        oldIndex == newIndex) {
      return;
    }
    setState(() {
      final moved = rows.removeAt(oldIndex);
      rows.insert(newIndex, moved);
      _exerciseIds
        ..clear()
        ..addAll([for (final row in rows) ...row]);
    });
  }

  /// Moves one member inside the superset keyed by [anchor] from [oldIndex]
  /// to final index [newIndex], keeping the superset contiguous at its
  /// current position in [_exerciseIds].
  void _reorderGroupMembers(int anchor, int oldIndex, int newIndex) {
    final members = _exerciseIds
        .where((id) => _exerciseGroupIds[id] == anchor)
        .toList();
    if (oldIndex < 0 ||
        oldIndex >= members.length ||
        newIndex < 0 ||
        newIndex >= members.length ||
        oldIndex == newIndex) {
      return;
    }
    setState(() {
      final moved = members.removeAt(oldIndex);
      members.insert(newIndex, moved);
      final firstIndex = _exerciseIds.indexWhere(
        (id) => _exerciseGroupIds[id] == anchor,
      );
      _exerciseIds.removeWhere((id) => _exerciseGroupIds[id] == anchor);
      _exerciseIds.insertAll(firstIndex, members);
    });
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).templateNameRequired)),
      );
      return;
    }
    if (_exerciseIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).templateExerciseRequired)),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      // Canonicalise each group's anchor to its first member in the saved
      // order so saved rows match newly created supersets.
      final canonicalAnchor = <int, int>{};
      for (final id in _exerciseIds) {
        final anchor = _exerciseGroupIds[id];
        if (anchor != null) canonicalAnchor.putIfAbsent(anchor, () => id);
      }
      final exerciseGroupIds = [
        for (final id in _exerciseIds)
          if (_exerciseGroupIds[id] case final anchor?)
            canonicalAnchor[anchor]
          else
            null,
      ];
      final setCounts = [for (final id in _exerciseIds) _setCounts[id]];
      final notes = _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null;
      final provider = context.read<WorkoutProvider>();
      // One deleted since is shown as none, so none is what is saved.
      final categories = context.read<ExerciseProvider>().categories;
      final categoryId =
          categories.any((c) => c.id == _categoryId) ? _categoryId : null;
      final initial = widget.initial;
      if (initial != null) {
        await provider.updateTemplate(initial.edited(
          name: name,
          categoryId: categoryId,
          notes: notes,
          exerciseIds: List.of(_exerciseIds),
          exerciseGroupIds: exerciseGroupIds,
          setCounts: setCounts,
        ));
      } else {
        await provider.createTemplate(
          name: name,
          categoryId: categoryId,
          notes: notes,
          exerciseIds: _exerciseIds,
          exerciseGroupIds: exerciseGroupIds,
          setCounts: setCounts,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).templateSaveError('$e'))),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(
        title: Text(_isEditing ? AppLocalizations.of(context).templatesEdit : AppLocalizations.of(context).templatesNew),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: Text(AppLocalizations.of(context).commonSave),
          ),
        ],
      ),
      // The page itself is the reorderable list, with the fields as its header:
      // a list of its own inside a ListView can't scroll the page while a row
      // is dragged to the edge.
      body: Consumer<ExerciseProvider>(
        builder: (context, exerciseProvider, child) {
          final rows = _groupedRows();
          return ReorderableListView(
            padding: const EdgeInsets.all(16),
            buildDefaultDragHandles: false,
            proxyDecorator: cardDragProxy,
            onReorderItem: _reorderRows,
            header: _buildHeader(),
            children: [
              for (var i = 0; i < rows.length; i++)
                if (rows[i].length == 1)
                  _buildExerciseRow(
                    exerciseProvider,
                    rows[i].first,
                    key: ValueKey('row-${rows[i].first}'),
                    dragIndex: i,
                  )
                else
                  _buildSupersetRow(
                    exerciseProvider,
                    rows[i],
                    rowIndex: i,
                  ),
            ],
          );
        },
      ),
    );
  }

  /// Everything above the exercises: name, category, notes and the buttons.
  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _nameController,
          decoration: InputDecoration(
            labelText: AppLocalizations.of(context).templateName,
            border: OutlineInputBorder(),
          ),
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 16),
        Consumer<ExerciseProvider>(
          builder: (context, exerciseProvider, child) {
            final hasCategory = _categoryId != null &&
                exerciseProvider.categories
                    .any((category) => category.id == _categoryId);
            final safeCategoryId = hasCategory ? _categoryId : null;
            return DropdownButtonFormField<int?>(
              key: ValueKey('template-category-$safeCategoryId-${exerciseProvider.categories.length}'),
              initialValue: safeCategoryId,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context).templateCategory,
                border: OutlineInputBorder(),
              ),
              items: [
                DropdownMenuItem<int?>(value: null, child: Text(AppLocalizations.of(context).templateCategoryNone)),
                ...exerciseProvider.categories.map(
                  (category) => DropdownMenuItem<int?>(
                    value: category.id,
                    child: Text(categoryLabel(AppLocalizations.of(context), category.name)),
                  ),
                ),
              ],
              onChanged: (value) => setState(() => _categoryId = value),
            );
          },
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _notesController,
          decoration: InputDecoration(
            labelText: AppLocalizations.of(context).templateNotes,
            border: OutlineInputBorder(),
          ),
          maxLines: 2,
        ),
        const SizedBox(height: 24),
        // The title over the buttons: in Italian the two labels alone
        // fill a phone's width, which squeezed the title to a column.
        Text(
          AppLocalizations.of(context).navExercises,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: _addExercise,
              icon: const Icon(Icons.add),
              label: Text(AppLocalizations.of(context).workoutAddExercise),
            ),
            TextButton.icon(
              onPressed: _addSuperset,
              icon: const Icon(Icons.link),
              label: Text(AppLocalizations.of(context).workoutAddSuperset),
            ),
          ],
        ),
        if (_exerciseIds.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              AppLocalizations.of(context).templateNoExercises,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        if (_exerciseIds.length >= 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              AppLocalizations.of(context).templateReorderHint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
      ],
    );
  }

  Widget _buildSupersetRow(
    ExerciseProvider exerciseProvider,
    List<int> row, {
    required int rowIndex,
  }) {
    final anchor = _exerciseGroupIds[row.first] ?? row.first;
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      key: ValueKey('group-$anchor'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: colorScheme.secondary, width: 3),
        ),
        borderRadius: BorderRadius.circular(12),
        color: colorScheme.secondaryContainer.withValues(alpha: 0.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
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
                  AppLocalizations.of(context).workoutSuperset,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colorScheme.secondary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
          ),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            proxyDecorator: cardDragProxy,
            onReorderItem: (from, to) =>
                _reorderGroupMembers(anchor, from, to),
            children: [
              for (var m = 0; m < row.length; m++)
                _buildExerciseRow(
                  exerciseProvider,
                  row[m],
                  key: ValueKey('member-${row[m]}'),
                  dragIndex: m,
                  groupSize: row.length,
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// One exercise's row, shared by the standalone and grouped rendering.
  /// [groupSize] non-null (only for a grouped exercise) offers "Remove from
  /// superset" alongside the always-available "Group with…".
  Widget _buildExerciseRow(
    ExerciseProvider exerciseProvider,
    int exerciseId, {
    required Key key,
    required int dragIndex,
    int? groupSize,
  }) {
    return Card(
      key: key,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 8, right: 4),
        horizontalTitleGap: 8,
        minLeadingWidth: 28,
        leading: ReorderableDragStartListener(
          index: dragIndex,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Icon(
              Icons.drag_handle,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        title: Text(
          exerciseProvider.getExerciseById(exerciseId)?.name ?? AppLocalizations.of(context).templateUnknownExercise,
        ),
        subtitle: _SetCountStepper(
          count: _setCounts[exerciseId],
          onChanged: (count) => setState(() {
            if (count == null) {
              _setCounts.remove(exerciseId);
            } else {
              _setCounts[exerciseId] = count;
            }
          }),
        ),
        trailing: AppOverflowMenu(
          tooltip: AppLocalizations.of(context).exercisesOptions,
          items: [
            if (_groupCandidates(exerciseId).isNotEmpty)
              AppMenuItem(
                label: AppLocalizations.of(context).workoutGroupWith,
                icon: Icons.link,
                onSelected: () => _groupWithAnother(exerciseId),
              ),
            if (groupSize != null)
              AppMenuItem(
                label: AppLocalizations.of(context).setsRemoveFromSuperset,
                icon: Icons.link_off,
                isDestructive: true,
                onSelected: () => _ungroup(exerciseId),
              ),
            AppMenuItem(
              label: AppLocalizations.of(context).templateRemoveExercise,
              icon: Icons.close,
              isDestructive: true,
              onSelected: () => _removeExercise(exerciseId),
            ),
          ],
        ),
      ),
    );
  }
}

/// "– 3 sets +" under a template exercise (plan 4 T3). Below 1 the count is
/// cleared; from cleared, + starts at [_defaultCount].
class _SetCountStepper extends StatelessWidget {
  const _SetCountStepper({required this.count, required this.onChanged});

  static const _defaultCount = 3;
  static const _maxCount = 10;

  final int? count;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = count;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.remove_circle_outline, size: 20),
          tooltip: l10n.templateFewerSets,
          onPressed: value == null ? null : () => onChanged(value > 1 ? value - 1 : null),
        ),
        Flexible(
          child: Text(
            value == null ? l10n.templateSetCountNone : l10n.templateSetCount(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: value == null ? Theme.of(context).colorScheme.onSurfaceVariant : null,
                ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline, size: 20),
          tooltip: l10n.templateMoreSets,
          onPressed: value != null && value >= _maxCount
              ? null
              : () => onChanged(value == null ? _defaultCount : value + 1),
        ),
      ],
    );
  }
}
