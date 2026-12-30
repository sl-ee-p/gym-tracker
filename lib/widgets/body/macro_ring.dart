import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../food/macros.dart';

/// Protein in the colour of a reached target, carbs in the app's accent.
extension MacroColor on Macro {
  Color of(ColorScheme scheme) => switch (this) {
    Macro.protein => scheme.secondary,
    Macro.carbs => scheme.primary,
    Macro.fat => scheme.tertiary,
  };
}

/// The day's macros as a plate: a third of the rim each, filling clockwise
/// up to its target. All of it is the protein's when that is the only one
/// shown.
class MacroRing extends StatelessWidget {
  const MacroRing({
    super.key,
    required this.progress,
    required this.size,
    this.isProteinOnly = false,
    this.child,
  });

  /// 0 to 1 of each target.
  final Map<Macro, double> progress;
  final double size;
  final bool isProteinOnly;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final macros = isProteinOnly ? const [Macro.protein] : Macro.values;
    return TweenAnimationBuilder<List<double>>(
      // Another number of parts is another ring.
      key: ValueKey(isProteinOnly),
      tween: _FillTween([for (final macro in macros) progress[macro] ?? 0]),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, fill, child) => CustomPaint(
        painter: _RingPainter(
          fill: fill,
          colors: [for (final macro in macros) macro.of(scheme)],
          empty: scheme.onSurface.withValues(alpha: .12),
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(child: child),
        ),
      ),
      child: child,
    );
  }
}

class _FillTween extends Tween<List<double>> {
  _FillTween(List<double> end) : super(end: end);

  @override
  List<double> lerp(double t) => [
    for (final (i, to) in end!.indexed) begin![i] + (to - begin![i]) * t,
  ];
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.fill,
    required this.colors,
    required this.empty,
  });

  final List<double> fill;
  final List<Color> colors;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width * .12;
    final rim = (Offset.zero & size).deflate(width / 2 + 1);
    // The round ends reach past the arc by half its width.
    final cap = width / rim.width;
    final part = 2 * math.pi / fill.length;
    final gap = fill.length == 1 ? 0.0 : cap * 2 + .12;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    for (final (i, amount) in fill.indexed) {
      final from = -math.pi / 2 + i * part + gap / 2;
      canvas.drawArc(rim, from, part - gap, false, paint..color = empty);
      if (amount <= 0) continue;
      canvas.drawArc(
        rim,
        from,
        (part - gap) * math.min(1, amount),
        false,
        paint..color = colors[i],
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.empty != empty ||
      !_same(old.fill, fill) ||
      !_same(old.colors, colors);

  static bool _same(List<Object> a, List<Object> b) =>
      a.indexed.every((item) => item.$2 == b[item.$1]);
}
