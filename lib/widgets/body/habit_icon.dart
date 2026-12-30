import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/daily_habits.dart';
import '../../models/habit_definition.dart';

/// The drawings a habit of one's own can have, by the name that is stored.
const habitIcons = <String, IconData>{
  'star': Icons.star_outline,
  'pill': Icons.medication_outlined,
  'stretch': Icons.self_improvement,
  'sun': Icons.wb_sunny_outlined,
  'run': Icons.directions_run,
  'bike': Icons.directions_bike,
  'fruit': Icons.eco_outlined,
  'coffee': Icons.coffee_outlined,
  'noDrinks': Icons.no_drinks_outlined,
  'book': Icons.menu_book_outlined,
  'heart': Icons.favorite_outline,
  'bath': Icons.shower_outlined,
  'phone': Icons.phonelink_off,
  'scale': Icons.monitor_weight_outlined,
};

/// A habit's drawing, which fills up from the bottom as the day goes: a
/// glass, a moon and a shoe, a disc with an icon for the others. Copper once
/// the target is reached, like the plate's rim.
class HabitIcon extends StatelessWidget {
  const HabitIcon({
    super.key,
    required this.habit,
    required this.progress,
    this.size = 42,
  });

  final HabitDefinition habit;

  /// 0 to 1.
  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final core = habit.core;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: progress),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => CustomPaint(
        size: Size.square(size),
        painter: _HabitPainter(
          habit: core,
          progress: value,
          line: scheme.onSurface.withValues(alpha: .7),
          empty: scheme.onSurface.withValues(alpha: .08),
          fill: Color.lerp(
            scheme.primary,
            scheme.secondary,
            ((value - .985) * 70).clamp(0, 1),
          )!,
        ),
        child: child,
      ),
      child: core != null
          ? null
          : SizedBox.square(
              dimension: size,
              child: Icon(
                habitIcons[habit.icon] ?? Icons.star_outline,
                size: size * .5,
                color: progress >= .5
                    ? (progress >= 1 ? scheme.onSecondary : scheme.onPrimary)
                    : scheme.onSurface.withValues(alpha: .75),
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

  /// Null for the disc.
  final Habit? habit;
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

  static final _disc = Path()
    ..addOval(Rect.fromCircle(center: const Offset(24, 24), radius: 20));

  Path get _outline => switch (habit) {
    null => _disc,
    Habit.water => _glass,
    Habit.sleep => _moon,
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
      case Habit.steps:
        canvas
          ..drawLine(const Offset(4, 34), const Offset(44, 34), stroke)
          ..drawLine(const Offset(20, 24), const Offset(24, 20.5), stroke)
          ..drawLine(const Offset(25.5, 26.5), const Offset(29, 23), stroke);
      case Habit.water || Habit.sleep || null:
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
