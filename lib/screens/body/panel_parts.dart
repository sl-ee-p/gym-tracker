import 'package:material_ui/material_ui.dart';

import '../../utils/app_spacing.dart';

/// A card of the Body screen: a title, something beside it, and the rest.
class PanelCard extends StatelessWidget {
  const PanelCard({
    super.key,
    this.title,
    this.trailing,
    required this.children,
  });

  final String? title;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title case final title?) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (trailing case final trailing?) ...[
                  const SizedBox(width: AppSpacing.sm),
                  trailing,
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          ...children,
        ],
      ),
    ),
  );
}

/// The small print of a card.
class PanelNote extends StatelessWidget {
  const PanelNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// A number with what it is under it; a row of them shares the width.
class PanelFigure extends StatelessWidget {
  const PanelFigure({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The number with its name, not three numbers and then three names.
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: theme.textTheme.headlineSmall),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class PanelFigures extends StatelessWidget {
  const PanelFigures(this.figures, {super.key, this.perRow});

  final List<PanelFigure> figures;

  /// In rows of this many, under one another; null for a single row.
  final int? perRow;

  @override
  Widget build(BuildContext context) {
    final perRow = this.perRow ?? figures.length;
    return Column(
      children: [
        for (var from = 0; from < figures.length; from += perRow) ...[
          if (from > 0) const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = from; i < from + perRow; i++) ...[
                if (i > from) const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: i < figures.length ? figures[i] : const SizedBox(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// One choice out of a few, as chips that wrap: Italian words don't fit a
/// row of equal segments on a small phone.
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({
    super.key,
    required this.choices,
    required this.isSelected,
    required this.onTap,
  });

  final Map<T, String> choices;
  final bool Function(T) isSelected;
  final ValueChanged<T> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: AppSpacing.sm,
      children: [
        for (final MapEntry(key: value, value: label) in choices.entries)
          ChoiceChip(
            label: Text(label),
            selected: isSelected(value),
            labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: isSelected(value)
                  ? scheme.onSecondaryContainer
                  : scheme.onSurfaceVariant,
            ),
            onSelected: (_) => onTap(value),
          ),
      ],
    );
  }
}
