import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/daily_habits.dart';

/// A habit's drawing, which fills up from the bottom as the day goes: a
/// glass, a moon, an egg and a shoe. Copper once the target is reached, like
/// the plate's rim.
class HabitIcon extends StatelessWidget {
  const HabitIcon({
    super.key,
    required this.habit,
    required this.progress,
    this.size = 42,
  });

  final Habit habit;

  /// 0 to 1.
  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: progress),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => CustomPaint(
        size: Size.square(size),
        painter: _HabitPainter(
          habit: habit,
          progress: value,
          line: scheme.onSurface.withValues(alpha: .7),
          empty: scheme.onSurface.withValues(alpha: .08),
          fill: Color.lerp(
            scheme.primary,
            scheme.secondary,
            ((value - .985) * 70).clamp(0, 1),
          )!,
        ),
      ),
    );
  }
}

class _HabitPainter extends CustomPainter {
  const _HabitPainter({
    required this.habit,
    required this.progress,
    required this.line,
    required this.empty,
    required this.fill,
  });

  final Habit habit;
  final double progress;
  final Color line;
  final Color empty;
  final Color fill;

  /// The drawings are laid out on a 48 × 48 square.
  static const _side = 48.0;

  static final _glass = Path()
    ..moveTo(11, 7)
    ..lineTo(37, 7)
    ..lineTo(33.8, 39)
    ..quadraticBezierTo(33.4, 42.5, 29.8, 42.5)
    ..lineTo(18.2, 42.5)
    ..quadraticBezierTo(14.6, 42.5, 14.2, 39)
    ..close();

  static final _moon = Path.combine(
    PathOperation.difference,
    Path()..addOval(Rect.fromCircle(center: const Offset(23, 25), radius: 18)),
    Path()..addOval(Rect.fromCircle(center: const Offset(32, 18), radius: 15)),
  );

  static final _egg = Path()
    ..moveTo(24, 5)
    ..cubicTo(33, 5, 39.5, 18, 39.5, 28)
    ..cubicTo(39.5, 37.5, 32.8, 43, 24, 43)
    ..cubicTo(15.2, 43, 8.5, 37.5, 8.5, 28)
    ..cubicTo(8.5, 18, 15, 5, 24, 5)
    ..close();

  static final _shoe = Path()
    ..moveTo(5, 14)
    ..cubicTo(8.5, 16.5, 13, 16, 16, 12.5)
    ..cubicTo(18, 17, 21, 20.5, 26, 22.5)
    ..lineTo(36, 26)
    ..cubicTo(42, 28, 45, 30, 45, 35)
    ..lineTo(45, 36)
    ..quadraticBezierTo(45, 40, 41, 40)
    ..lineTo(7, 40)
    ..quadraticBezierTo(3, 40, 3, 36)
    ..lineTo(3, 28)
    ..cubicTo(3, 23, 3.6, 18, 5, 14)
    ..close();

  Path get _outline => switch (habit) {
    Habit.water => _glass,
    Habit.sleep => _moon,
    Habit.protein => _egg,
    Habit.steps => _shoe,
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _side);
    final outline = _outline;
    final box = outline.getBounds();
    canvas.drawPath(outline, Paint()..color = empty);
    if (progress > 0) {
      canvas.save();
      canvas.clipPath(outline);
      final top = box.bottom - box.height * progress;
      final level = Path()..moveTo(box.left - 2, top);
      // A ripple on the water; the others fill flat.
      final wave = habit == Habit.water && progress < 1 ? 1.1 : 0.0;
      for (var x = box.left - 2; x <= box.right + 2; x += 2) {
        level.lineTo(x, top + math.sin(x * .42) * wave);
      }
      level
        ..lineTo(box.right + 2, box.bottom + 2)
        ..lineTo(box.left - 2, box.bottom + 2)
        ..close();
      canvas.drawPath(
        level,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [fill, Color.lerp(fill, Colors.black, .22)!],
          ).createShader(box),
      );
      canvas.restore();
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = line;
    canvas.drawPath(outline, stroke);
    switch (habit) {
      case Habit.protein:
        canvas.drawCircle(const Offset(24, 29), 6.5, stroke);
      case Habit.steps:
        canvas
          ..drawLine(const Offset(4, 34), const Offset(44, 34), stroke)
          ..drawLine(const Offset(20, 24), const Offset(24, 20.5), stroke)
          ..drawLine(const Offset(25.5, 26.5), const Offset(29, 23), stroke);
      case Habit.water || Habit.sleep:
        break;
    }
  }

  @override
  bool shouldRepaint(_HabitPainter old) =>
      old.habit != habit ||
      old.progress != progress ||
      old.fill != fill ||
      old.line != line;
}
