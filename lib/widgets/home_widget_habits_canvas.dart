import 'package:material_ui/material_ui.dart';

import '../food/macros.dart';
import '../models/habit_definition.dart';
import 'body/habit_icon.dart';
import 'body/macro_ring.dart';

/// A drawing of the widget and the number under it.
typedef HabitGlance = ({
  HabitDefinition habit,

  /// 0 to 1.
  double progress,
  String amount,
});

/// The day in macros: all three, or the protein alone where calories are
/// hidden.
typedef MacroGlance = ({
  Map<Macro, double> progress,
  bool isProteinOnly,
  String amount,
});

/// What the habits widget shows, in words and numbers ready to draw: Home's
/// Body card in small, under the same rules (`HabitsWidgetSync`).
class HabitsGlance {
  const HabitsGlance({
    required this.day,
    required this.habits,
    this.score,
    this.scoreOf = '',
    this.macros,
    this.spoken = '',
  });

  /// "Thu 31 Dec", never "today": nothing wakes the widget at midnight, and
  /// yesterday's glasses must not pass for this morning's.
  final String day;
  final List<HabitGlance> habits;

  /// "64"; null when the lifter hides the day's score.
  final String? score;

  /// "of 100".
  final String scoreOf;

  /// Null under 18.
  final MacroGlance? macros;

  /// The same for a screen reader.
  final String spoken;

  /// Two with the same one look the same.
  Object get identity => [
    day,
    score,
    scoreOf,
    spoken,
    for (final (:habit, :progress, :amount) in habits)
      '${habit.core?.name ?? habit.icon} $progress $amount',
    if (macros case final macros?)
      '${macros.progress} ${macros.isProteinOnly} ${macros.amount}',
  ].join('\n');
}

/// The picture of the 2×2 widget. Drawn like [HomeWidgetHeatmapCanvas], with
/// the same limits: no theme above it, no `textTheme`, one frame, and a fixed
/// size. The card around it is Android's.
class HomeWidgetHabitsCanvas extends StatelessWidget {
  const HomeWidgetHabitsCanvas({
    super.key,
    required this.theme,
    required this.glance,
  });

  static const Size logicalSize = Size(168, 168);

  static const double _padding = 14, _icon = 42;

  final ThemeData theme;
  final HabitsGlance glance;

  @override
  Widget build(BuildContext context) {
    final colors = theme.colorScheme;
    final macros = glance.macros;
    final cells = [
      for (final (:habit, :progress, :amount) in glance.habits)
        _Cell(
          amount: amount,
          child: HabitIcon(habit: habit, progress: progress, size: _icon),
        ),
      if (macros != null)
        _Cell(
          amount: macros.amount,
          child: MacroRing(
            progress: macros.progress,
            isProteinOnly: macros.isProteinOnly,
            size: _icon,
          ),
        ),
    ];
    return Theme(
      data: theme,
      // Pins the text scale: the picture can't grow with it.
      child: MediaQuery(
        data: const MediaQueryData(),
        child: SizedBox.fromSize(
          size: logicalSize,
          child: Padding(
            padding: const EdgeInsets.all(_padding),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: _Line(
                        glance.day,
                        size: 11,
                        weight: FontWeight.w600,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (glance.score case final score?) ...[
                      _Line(
                        score,
                        size: 18,
                        weight: FontWeight.w700,
                        color: colors.secondary,
                      ),
                      const SizedBox(width: 3),
                      _Line(
                        glance.scoreOf,
                        size: 9.5,
                        weight: FontWeight.w500,
                        color: colors.onSurfaceVariant,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                for (var row = 0; row < cells.length; row += 2)
                  Expanded(
                    child: Row(
                      children: [
                        for (final cell in cells.skip(row).take(2))
                          Expanded(child: cell),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.child, required this.amount});

  final Widget child;
  final String amount;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      child,
      const SizedBox(height: 2),
      _Line(
        amount,
        size: 10,
        weight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    ],
  );
}

/// One line, which fades rather than pushing the rest out of the picture.
class _Line extends StatelessWidget {
  const _Line(
    this.text, {
    required this.size,
    required this.weight,
    required this.color,
  });

  final String text;
  final double size;
  final FontWeight weight;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.fade,
    style: TextStyle(
      fontSize: size,
      fontWeight: weight,
      height: 1.1,
      color: color,
    ),
  );
}
