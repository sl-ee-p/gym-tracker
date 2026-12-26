import 'package:material_ui/material_ui.dart';

import 'pixel_aligned.dart';

/// Every bottom sheet in the app: with a handle, and steady while it slides.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: true,
    builder: (context) => PixelAligned(child: Builder(builder: builder)),
  );
}
