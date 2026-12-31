import 'package:material_ui/material_ui.dart';

/// How a row looks while it is dragged: lifted, in the card's own rounded
/// shape. The list's default is a square sheet, which shows as a pale box
/// behind the card's corners and under its [gap].
///
/// Pass it as `proxyDecorator` to a list whose rows are cards with [gap]
/// below them as margin.
Widget cardDragProxy(
  Widget child,
  int index,
  Animation<double> animation, {
  double gap = 8,
}) {
  return AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final theme = Theme.of(context);
      return Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Positioned.fill(
              bottom: gap,
              child: Material(
                // Opaque: a superset's own tint lets the rows below through.
                color: theme.colorScheme.surface,
                elevation: 6 * Curves.easeInOut.transform(animation.value),
                shape: theme.cardTheme.shape,
              ),
            ),
            child!,
          ],
        ),
      );
    },
  );
}
