import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../utils/app_spacing.dart';

/// − and + around the size of one step ("±2.5 kg"), under a number field
/// (roadmap P4-M3). A null callback greys its button out.
class ValueStepper extends StatelessWidget {
  const ValueStepper({
    super.key,
    required this.field,
    required this.amount,
    required this.onLess,
    required this.onMore,
  });

  /// What it steps and by how much, for screen readers: "Weight", "2.5 kg".
  final String field;
  final String amount;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          IconButton(
            onPressed: onLess,
            icon: const Icon(Icons.remove),
            tooltip: l10n.setStepLess(field, amount),
          ),
          Expanded(
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('±$amount', style: theme.textTheme.labelLarge),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onMore,
            icon: const Icon(Icons.add),
            tooltip: l10n.setStepMore(field, amount),
          ),
        ],
      ),
    );
  }
}
