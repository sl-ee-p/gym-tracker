import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// Groups the exercises of a superset or circuit in one bordered block so the
/// live workout and Workout Details render them identically.
class SupersetCard extends StatelessWidget {
  const SupersetCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(12);
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: colors.secondaryContainer.withValues(alpha: 0.2),
          borderRadius: radius,
        ),
        foregroundDecoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: colors.secondary, width: 3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.link, size: 16, color: colors.secondary),
                  const SizedBox(width: 4),
                  Text(
                    AppLocalizations.of(context).workoutSuperset,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            for (var i = 0; i < children.length; i++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: i == children.length - 1 ? 0 : 8,
                ),
                // Each on its own for a screen reader: otherwise the words of
                // one become the whole block's, and a swipe skips another.
                child: Semantics(container: true, child: children[i]),
              ),
          ],
        ),
      ),
    );
  }
}
