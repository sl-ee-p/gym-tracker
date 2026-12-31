import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../utils/app_spacing.dart';

/// One entry in an [AppOverflowMenu].
class AppMenuItem {
  const AppMenuItem({
    required this.label,
    required this.icon,
    required this.onSelected,
    this.subtitle,
    this.isDestructive = false,
    this.enabled = true,
    this.isSelected = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onSelected;

  /// Optional second line below [label], e.g. explaining why a disabled item
  /// is currently unavailable.
  final String? subtitle;

  /// Tints the row with the error color — for delete/cancel actions.
  final bool isDestructive;

  final bool enabled;

  /// Marks the row with a trailing check, for menus that pick one option out
  /// of a set (a date range, a sort order) rather than firing an action.
  final bool isSelected;
}

/// The app's three-dot overflow menu.
///
/// Built on [MenuAnchor] rather than [PopupMenuButton] on purpose.
/// `PopupMenuButton` pushes a full-screen modal route, and that route's
/// barrier swallows every pointer event until the menu is dismissed: with a
/// menu open you cannot scroll the list behind it or tap another nav tab, and
/// the first tap anywhere is spent just closing the menu.
///
/// [MenuAnchor] uses a `TapRegion` instead of a modal barrier, and with
/// `consumeOutsideTap: false` (the default, spelled out here because the whole
/// point of this widget depends on it) an outside tap both dismisses the menu
/// *and* reaches whatever was underneath. Scrolling while it is open works for
/// the same reason.
class AppOverflowMenu extends StatelessWidget {
  const AppOverflowMenu({
    super.key,
    required this.items,
    this.icon = Icons.more_vert,
    this.tooltip,
    this.iconSize,
    this.child,
    this.enabled = true,
  });

  final List<AppMenuItem> items;
  final IconData icon;
  final String? tooltip;
  final double? iconSize;

  /// Renders a text button with this label instead of the three-dot icon.
  final Widget? child;

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return MenuAnchor(
      consumeOutsideTap: false,
      style: MenuStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      menuChildren: [
        for (final item in items)
          MenuItemButton(
            onPressed: item.enabled ? item.onSelected : null,
            leadingIcon: Icon(
              item.icon,
              size: 20,
              color: item.isDestructive ? colorScheme.error : null,
            ),
            trailingIcon: item.isSelected
                ? Icon(Icons.check, size: 18, color: colorScheme.primary)
                : null,
            child: item.subtitle == null
                ? Text(
                    item.label,
                    style: item.isDestructive
                        ? TextStyle(color: colorScheme.error)
                        : null,
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.label,
                          style: item.isDestructive
                              ? TextStyle(color: colorScheme.error)
                              : null,
                        ),
                        Text(
                          item.subtitle!,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: item.enabled
                                ? colorScheme.onSurfaceVariant
                                : colorScheme.onSurface.withValues(alpha: 0.38),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
      ],
      builder: (context, controller, _) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        if (child != null) {
          return TextButton(
            onPressed: enabled ? toggle : null,
            child: child!,
          );
        }
        return IconButton(
          icon: Icon(icon),
          iconSize: iconSize,
          tooltip: tooltip ?? AppLocalizations.of(context).commonMoreOptions,
          onPressed: enabled ? toggle : null,
        );
      },
    );
  }
}
