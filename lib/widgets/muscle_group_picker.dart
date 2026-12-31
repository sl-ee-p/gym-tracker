import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../body/body_light.dart';
import '../body/body_region.dart';
import '../dialogs/text_input_dialog.dart';
import '../l10n/app_localizations.dart';
import '../l10n/data_labels.dart';
import '../providers/user_provider.dart';
import '../utils/app_spacing.dart';
import '../utils/body_regions.dart';
import '../utils/muscle_region_mapping.dart';
import 'body/body_scene.dart';
import 'body/body_state.dart';
import 'body/stage_pills.dart';

/// Normalized comparison key for matching muscle group names, folding the one
/// display synonym (`quads` -> `quadriceps`) so the chip list never shows a
/// duplicate chip alongside a stored synonym. Stored strings themselves are
/// never rewritten.
String _canonicalKey(String raw) {
  final key = normalizeMuscleGroup(raw);
  return key == 'quads' ? 'quadriceps' : key;
}

/// Heat vector for [BodyScene] showing the selected [muscleGroups]: the main
/// muscle's regions glow full (1.0), secondary muscles glow softer (0.5), and
/// unselected regions stay unlit (0.0).
List<double> musclePreviewHeat(List<String> muscleGroups) {
  final counts = setCountsOf(muscleGroups, 2);
  return [
    for (final region in BodyRegion.values)
      switch (counts[region]) {
        final c? when c.direct > 0 => 1.0,
        final c? when c.indirect > 0 => 0.5,
        _ => 0.0,
      },
  ];
}

/// Whether the 3D figure should face its back to show the first known muscle
/// in [muscleGroups].
bool preferBackViewForMuscles(Iterable<String> muscleGroups) {
  for (final group in muscleGroups) {
    final regions = bodyRegionsOf([group]);
    if (regions.isEmpty) continue;
    return regions.every((r) => r.isBack);
  }
  return false;
}

/// Canonical offered muscle group name for a tapped 3D [BodyRegion], or null
/// when the region has no dedicated chip (such as [BodyRegion.shins]).
String? canonicalMuscleForRegion(BodyRegion region) => switch (region) {
  BodyRegion.chest => 'Chest',
  BodyRegion.shoulders => 'Shoulders',
  BodyRegion.rearDelts => 'Rear Delts',
  BodyRegion.traps => 'Traps',
  BodyRegion.lats => 'Lats',
  BodyRegion.lowerBack => 'Lower Back',
  BodyRegion.abs => 'Abs',
  BodyRegion.obliques => 'Obliques',
  BodyRegion.biceps => 'Biceps',
  BodyRegion.triceps => 'Triceps',
  BodyRegion.forearms => 'Forearms',
  BodyRegion.glutes => 'Glutes',
  BodyRegion.quads => 'Quadriceps',
  BodyRegion.hamstrings => 'Hamstrings',
  BodyRegion.adductors => 'Adductors',
  BodyRegion.calves => 'Calves',
  BodyRegion.shins => null,
};

/// Returns a new list with [muscle] appended when no equivalent entry is
/// already present. Existing entries keep their exact text, order and case.
List<String> addMuscleGroup(List<String> current, String muscle) {
  final targetKey = _canonicalKey(muscle);
  if (targetKey.isEmpty) return List<String>.of(current);
  if (current.any((existing) => _canonicalKey(existing) == targetKey)) {
    return List<String>.of(current);
  }
  return [...current, muscle];
}

/// Returns a new list with the entry at [index] moved to index 0 (the main
/// muscle), keeping the relative order and exact text/case of all entries.
List<String> promoteMuscleToMain(List<String> current, int index) {
  if (index <= 0 || index >= current.length) return List<String>.of(current);
  return [
    current[index],
    for (var i = 0; i < current.length; i++)
      if (i != index) current[i],
  ];
}

/// Returns a new list without the entry at [index], preserving the exact
/// text, order and case of the remaining entries.
List<String> removeMuscleAt(List<String> current, int index) {
  if (index < 0 || index >= current.length) return List<String>.of(current);
  return [
    for (var i = 0; i < current.length; i++)
      if (i != index) current[i],
  ];
}

/// Parses comma-separated free text from the "Other…" dialog and appends any
/// new entries to [current]. If a typed name matches a canonical English name
/// or its localized label in [l10n], it resolves to the canonical English name;
/// otherwise the trimmed text is kept verbatim.
List<String> parseAndAddCustomMuscles(
  List<String> current,
  String input,
  AppLocalizations l10n,
) {
  final byLabel = <String, String>{
    for (final canonical in knownMuscleGroups) ...{
      normalizeMuscleGroup(canonical): canonical,
      normalizeMuscleGroup(muscleGroupLabel(l10n, canonical)): canonical,
    },
  };
  var next = List<String>.of(current);
  for (final raw in input.split(',')) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    final resolved = byLabel[normalizeMuscleGroup(trimmed)] ?? trimmed;
    next = addMuscleGroup(next, resolved);
  }
  return next;
}

/// The position in [selected] of the muscle its sets count whole for, as
/// [setCountsOf] picks it: the first the figure knows. With only words of the
/// lifter's own, the first of them; -1 when there is none.
int mainMuscleIndex(List<String> selected) {
  final known = selected.indexWhere((g) => bodyRegionsOf([g]).isNotEmpty);
  return known >= 0 ? known : selected.indexWhere((g) => g.trim().isNotEmpty);
}

/// The position in [selected] of the entry a tap on [region] takes out: the
/// muscle itself, or else a wider group that lights it ("Back" for the lats).
/// -1 when the region is unlit.
int entryLighting(BodyRegion region, List<String> selected) {
  final canonical = canonicalMuscleForRegion(region);
  final own = canonical == null
      ? -1
      : selected.indexWhere(
          (entry) => _canonicalKey(entry) == _canonicalKey(canonical),
        );
  return own >= 0
      ? own
      : selected.lastIndexWhere((g) => bodyRegionsOf([g]).contains(region));
}

/// Selected muscle entries that do not map onto any 3D [BodyRegion], trimmed
/// and de-duplicated in selection order.
List<String> unmapped3dMuscleGroups(List<String> selected) {
  final seen = <String>{};
  final result = <String>[];
  for (final group in selected) {
    final key = normalizeMuscleGroup(group);
    if (key.isEmpty || !seen.add(key)) continue;
    if (bodyRegionsOf([group]).isEmpty) result.add(group.trim());
  }
  return result;
}

/// Tappable muscle-group picker with localized chips, a "Main" indicator and
/// promotion control, an "Other…" custom entry dialog, and a live 3D figure.
class MuscleGroupPicker extends StatefulWidget {
  const MuscleGroupPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  @override
  State<MuscleGroupPicker> createState() => _MuscleGroupPickerState();
}

class _MuscleGroupPickerState extends State<MuscleGroupPicker> {
  final _scene = BodySceneController();

  @override
  void initState() {
    super.initState();
    if (preferBackViewForMuscles(widget.selected)) {
      _scene.turnTo(BodySceneController.back);
    }
  }

  @override
  void dispose() {
    _scene.dispose();
    super.dispose();
  }

  void _turnFor(Iterable<String> groups) {
    if (bodyRegionsOf(groups).isEmpty) return;
    _scene.turnTo(
      preferBackViewForMuscles(groups)
          ? BodySceneController.back
          : BodySceneController.front,
    );
  }

  void _addMuscle(String canonical) {
    final next = addMuscleGroup(widget.selected, canonical);
    widget.onChanged(next);
    _turnFor([canonical]);
  }

  void _makeMain(int index) {
    final promoted = widget.selected[index];
    final next = promoteMuscleToMain(widget.selected, index);
    widget.onChanged(next);
    _turnFor([promoted]);
  }

  void _removeAt(int index) {
    final wasMain = index == mainMuscleIndex(widget.selected);
    final next = removeMuscleAt(widget.selected, index);
    widget.onChanged(next);
    if (wasMain && next.isNotEmpty) {
      _turnFor(next);
    }
  }

  void _toggleRegion(BodyRegion region) {
    final lit = entryLighting(region, widget.selected);
    if (lit >= 0) return _removeAt(lit);
    final canonical = canonicalMuscleForRegion(region);
    if (canonical != null) _addMuscle(canonical);
  }

  Future<void> _addCustomMuscle() async {
    final l10n = AppLocalizations.of(context);
    final input = await showTextInputDialog(
      context,
      title: l10n.exerciseFormMuscleOtherTitle,
      initial: '',
      hint: l10n.exerciseFormMuscleOtherHint,
    );
    if (input == null || input.trim().isEmpty || !mounted) return;
    final beforeLen = widget.selected.length;
    final next = parseAndAddCustomMuscles(widget.selected, input, l10n);
    if (next.length == beforeLen) return;
    widget.onChanged(next);
    _turnFor(next.skip(beforeLen));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final user = context.watch<UserProvider>();
    final shape = BodyState.shapeOf(context);
    final light = user.body.light ?? BodyLight.at(DateTime.now());

    final selectedKeys = {
      for (final entry in widget.selected) _canonicalKey(entry),
    };
    final visibleSelected = [
      for (var i = 0; i < widget.selected.length; i++)
        if (widget.selected[i].trim().isNotEmpty) (i, widget.selected[i]),
    ];
    final main = mainMuscleIndex(widget.selected);
    final unmapped = unmapped3dMuscleGroups(widget.selected);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.exerciseMuscleGroups, style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.exerciseFormMusclesOrder,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (visibleSelected.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final (index, stored) in visibleSelected)
                _buildSelectedChip(
                  context,
                  index: index,
                  stored: stored,
                  isMain: index == main,
                  canBeMain: _canBeMain(stored),
                ),
            ],
          ),
          if (visibleSelected.any((e) => e.$1 != main && _canBeMain(e.$2))) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.exerciseFormMuscleTapToMakeMain,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
        const SizedBox(height: AppSpacing.md),
        Card(
          clipBehavior: Clip.antiAlias,
          margin: EdgeInsets.zero,
          child: SizedBox(
            height: 220,
            child: Stack(
              children: [
                Positioned.fill(
                  child: BodyScene(
                    shape: shape,
                    controller: _scene,
                    light: light,
                    heat: musclePreviewHeat(widget.selected),
                    background: scheme.surfaceContainerLow,
                    onTapRegion: _toggleRegion,
                    semanticLabel: l10n.exerciseFormFigureLabel,
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 48),
                  ),
                ),
                Positioned(
                  left: AppSpacing.sm,
                  right: AppSpacing.sm,
                  bottom: AppSpacing.xs,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ValueListenableBuilder<double>(
                        valueListenable: _scene.facing,
                        builder: (context, facing, _) => StagePills<double>(
                          choices: {
                            BodySceneController.front: l10n.bodyViewFront,
                            BodySceneController.back: l10n.bodyViewBack,
                          },
                          selected: facing == BodySceneController.back
                              ? BodySceneController.back
                              : BodySceneController.front,
                          onSelected: _scene.turnTo,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (unmapped.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.muscleMapNotShown(muscleGroupsLabel(l10n, unmapped)),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final canonical in knownMuscleGroups)
              if (!selectedKeys.contains(_canonicalKey(canonical)))
                ActionChip(
                  key: ValueKey('offer-muscle-$canonical'),
                  label: Text(muscleGroupLabel(l10n, canonical)),
                  onPressed: () => _addMuscle(canonical),
                ),
            ActionChip(
              key: const ValueKey('muscle-other-chip'),
              avatar: const Icon(Icons.add, size: 18),
              label: Text(l10n.exerciseFormMuscleOther),
              onPressed: _addCustomMuscle,
            ),
          ],
        ),
      ],
    );
  }

  /// A word the figure doesn't know can't take the place of one it does: no
  /// set would count for it.
  bool _canBeMain(String stored) =>
      bodyRegionsOf([stored]).isNotEmpty ||
      bodyRegionsOf(widget.selected).isEmpty;

  Widget _buildSelectedChip(
    BuildContext context, {
    required int index,
    required String stored,
    required bool isMain,
    required bool canBeMain,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final label = muscleGroupLabel(l10n, stored).trim();

    if (isMain) {
      return Chip(
        key: ValueKey('selected-muscle-$index'),
        avatar: Icon(
          Icons.star_rounded,
          size: 18,
          color: scheme.onSecondaryContainer,
        ),
        backgroundColor: scheme.secondaryContainer,
        deleteIconColor: scheme.onSecondaryContainer,
        deleteButtonTooltipMessage: l10n.exerciseFormMuscleRemove(label),
        onDeleted: () => _removeAt(index),
        label: Semantics(
          label: l10n.exerciseFormMuscleMainSemantics(label),
          excludeSemantics: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.secondary.withValues(alpha: 0.18),
                  shape: const StadiumBorder(),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  child: Text(
                    l10n.exerciseFormMuscleMain,
                    maxLines: 1,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return InputChip(
      key: ValueKey('selected-muscle-$index'),
      selected: true,
      selectedColor: scheme.primaryContainer,
      tooltip: canBeMain ? l10n.exerciseFormMuscleMakeMain(label) : null,
      onPressed: canBeMain ? () => _makeMain(index) : null,
      onDeleted: () => _removeAt(index),
      deleteIconColor: scheme.onPrimaryContainer,
      deleteButtonTooltipMessage: l10n.exerciseFormMuscleRemove(label),
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelLarge?.copyWith(
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}
