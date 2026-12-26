import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Draws every scroll view in the app on whole screen pixels.
///
/// The engine rounds each line of text to a whole pixel, but not boxes,
/// borders or icons. A scroll offset is almost never a whole number of pixels,
/// so on each frame some lines rounded up and others down, and text shook by a
/// pixel against its own card in most frames of a scroll. With the content
/// always a whole number of pixels from where it started, everything in it
/// rounds the same way on every frame.
///
/// Only the drawing moves, by half a pixel at most: the scroll position itself
/// is untouched, so a slow drag still adds up.
class PixelSnappedScrollBehavior extends MaterialScrollBehavior {
  const PixelSnappedScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final controller = details.controller;
    return super.buildOverscrollIndicator(
      context,
      controller == null
          ? child
          : _PixelSnap(
              controller: controller,
              direction: details.direction,
              devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
              child: child,
            ),
      details,
    );
  }
}

class _PixelSnap extends SingleChildRenderObjectWidget {
  const _PixelSnap({
    required this.controller,
    required this.direction,
    required this.devicePixelRatio,
    super.child,
  });

  final ScrollController controller;
  final AxisDirection direction;
  final double devicePixelRatio;

  @override
  RenderPixelSnap createRenderObject(BuildContext context) =>
      RenderPixelSnap(controller, direction, devicePixelRatio);

  @override
  void updateRenderObject(BuildContext context, RenderPixelSnap renderObject) {
    renderObject
      ..controller = controller
      ..direction = direction
      ..devicePixelRatio = devicePixelRatio;
  }
}

/// Shifts its child, a scroll view, by what is missing to the nearest pixel.
@visibleForTesting
class RenderPixelSnap extends RenderProxyBox {
  RenderPixelSnap(this._controller, this._direction, this._devicePixelRatio);

  ScrollController _controller;
  set controller(ScrollController value) {
    if (identical(value, _controller)) return;
    if (attached) _controller.removeListener(markNeedsPaint);
    _controller = value;
    if (attached) _controller.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  AxisDirection _direction;
  set direction(AxisDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsPaint();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    // The viewport repaints alone when it scrolls, without its parent.
    _controller.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _controller.removeListener(markNeedsPaint);
    super.detach();
  }

  /// In screen pixels. At densities like 2.75 much of the layout falls exactly
  /// on the line between two pixels, where the float error of the moment would
  /// still pick the side. This keeps it clear of that line and is too small to
  /// see.
  static const nudge = 1 / 64;

  /// Zero when the controller drives several scroll views: which of their
  /// positions is this one's can't be told from here.
  Offset get shift {
    final positions = _controller.positions;
    if (positions.length != 1 || !positions.first.hasPixels) return Offset.zero;
    final pixels = positions.first.pixels;
    final snapped =
        (pixels * _devicePixelRatio).roundToDouble() / _devicePixelRatio;
    // Content moves against the scroll offset.
    final by = pixels - snapped;
    final clear = nudge / _devicePixelRatio;
    return switch (_direction) {
      AxisDirection.down => Offset(0, clear + by),
      AxisDirection.up => Offset(0, clear - by),
      AxisDirection.right => Offset(clear + by, 0),
      AxisDirection.left => Offset(clear - by, 0),
    };
  }

  /// It repaints on every step of a scroll; the rest of the screen needn't.
  @override
  bool get isRepaintBoundary => true;

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset + shift);
}
