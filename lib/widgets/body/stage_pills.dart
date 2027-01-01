import 'package:material_ui/material_ui.dart';

import '../../utils/app_spacing.dart';

/// A small segmented control for use over the stage: a pill per choice, in
/// the colours of the app's chips.
class StagePills<T> extends StatelessWidget {
  const StagePills({
    super.key,
    required this.choices,
    required this.selected,
    required this.onSelected,
    this.icons = const {},
    this.spoken = const {},
  });

  final Map<T, String> choices;
  final T selected;

  /// Shown instead of a choice's words, where they don't fit.
  final Map<T, IconData> icons;

  /// What a screen reader says instead, where the words are cut short:
  /// "7 g" in Italian is seven grams.
  final Map<T, String> spoken;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerLow.withValues(alpha: .86),
        shape: StadiumBorder(
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .6)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final MapEntry(key: value, value: label) in choices.entries)
              Semantics(
                label: icons.containsKey(value) ? label : null,
                button: true,
                selected: value == selected,
                inMutuallyExclusiveGroup: true,
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => onSelected(value),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 40,
                    constraints: const BoxConstraints(minWidth: 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                      color: value == selected
                          ? scheme.secondaryContainer
                          : scheme.secondaryContainer.withValues(alpha: 0),
                      shape: const StadiumBorder(),
                    ),
                    child: icons[value] != null
                        ? Tooltip(
                            message: label,
                            excludeFromSemantics: true,
                            child: Icon(
                              icons[value],
                              size: 20,
                              color: value == selected
                                  ? scheme.onSecondaryContainer
                                  : scheme.onSurfaceVariant,
                            ),
                          )
                        : Text(
                            label,
                            semanticsLabel: spoken[value],
                            maxLines: 1,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: value == selected
                                  ? scheme.onSecondaryContainer
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
