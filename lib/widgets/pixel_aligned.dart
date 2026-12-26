import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Draws its child on whole screen pixels wherever its parents have moved it:
/// a page sliding in, a sheet coming up.
///
/// The engine rounds text to whole pixels but not boxes, so text shakes
/// against its card while both move by fractions of one (see
/// `PixelSnappedScrollBehavior`, which does this for scrolling).
class PixelAligned extends SingleChildRenderObjectWidget {
  const PixelAligned({super.key, super.child});

  @override
  RenderPixelAligned createRenderObject(BuildContext context) =>
      RenderPixelAligned(MediaQuery.devicePixelRatioOf(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPixelAligned renderObject,
  ) {
    renderObject.devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
  }
}

/// Has no layer of its own, so that it paints again whenever a parent moves.
@visibleForTesting
class RenderPixelAligned extends RenderProxyBox {
  RenderPixelAligned(this._devicePixelRatio);

  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  /// In screen pixels: clear of the line between two pixels, as in
  /// `RenderPixelSnap`.
  static const nudge = 1 / 64;

  /// What is missing to the nearest pixel. Zero under a scale or rotation,
  /// where whole pixels mean nothing.
  Offset get shift {
    final at = MatrixUtils.getAsTranslation(getTransformTo(null));
    if (at == null) return Offset.zero;
    double missing(double at) {
      final pixels = at * _devicePixelRatio;
      return (pixels.roundToDouble() - pixels + nudge) / _devicePixelRatio;
    }

    return Offset(missing(at.dx), missing(at.dy));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset + shift);
}

/// Android's own page transition, on whole pixels and with live pages.
///
/// `material_ui` slides a picture of each page, taken as the transition
/// starts. What a page shows once its data has loaded, a few milliseconds
/// later, only appeared when the slide was over, half a second on. Flutter's
/// own Material library doesn't do that.
class SteadyPageTransitionsBuilder extends PageTransitionsBuilder {
  const SteadyPageTransitionsBuilder();

  static const _android = PredictiveBackPageTransitionsBuilder(
    allowSnapshotting: false,
  );

  @override
  Duration get transitionDuration => _android.transitionDuration;

  @override
  Duration get reverseTransitionDuration => _android.reverseTransitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _android.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _android.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    PixelAligned(child: child),
  );
}
