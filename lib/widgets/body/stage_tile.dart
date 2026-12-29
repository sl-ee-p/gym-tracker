import 'package:material_ui/material_ui.dart';

import '../../utils/app_spacing.dart';

/// One of the four squares beside the figure: a drawing that fills up, a
/// number, what it is, and a button or two. All are the same size.
class StageTile extends StatelessWidget {
  const StageTile({
    super.key,
    required this.icon,
    required this.amount,
    required this.unit,
    required this.caption,
    required this.semanticLabel,
    required this.semanticValue,
    required this.isDone,
    required this.onTap,
    required this.actions,
  });

  final Widget icon;
  final String amount;

  /// After the amount, smaller; may be empty.
  final String unit;
  final String caption;
  final String semanticLabel;
  final String semanticValue;

  /// The target is reached.
  final bool isDone;
  final VoidCallback onTap;
  final List<StageTileAction> actions;

  static const width = 94.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final small = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: width,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow.withValues(alpha: .82),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isDone
              ? scheme.secondary
              : scheme.outlineVariant.withValues(alpha: .6),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              label: semanticLabel,
              value: semanticValue,
              child: ExcludeSemantics(
                child: InkWell(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.lg),
                  ),
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 10, 4, 2),
                    child: Column(
                      children: [
                        icon,
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text.rich(
                            TextSpan(
                              text: amount,
                              style: theme.textTheme.titleLarge,
                              children: [
                                if (unit.isNotEmpty)
                                  TextSpan(text: ' $unit', style: small),
                              ],
                            ),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(caption, maxLines: 1, style: small),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final action in actions)
                  Expanded(
                    child: IconButton(
                      onPressed: action.onPressed,
                      icon: Icon(action.icon, size: 20),
                      tooltip: action.tooltip,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minHeight: 44),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

typedef StageTileAction = ({
  IconData icon,
  String tooltip,
  VoidCallback? onPressed,
});
