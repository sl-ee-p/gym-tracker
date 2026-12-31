import 'dart:math' as math;

import '../utils/plate_calculator.dart';
import 'coach_models.dart';

/// Turns "add a step" or "take off 10%" into a weight the lifter can load.
///
/// Every weight here is in the display unit. Machines, cables and dumbbells
/// rarely follow one clean grid (a 16/18/20 dumbbell rack, a stack with a
/// 26.5 kg add-on), so stack equipment prefers the weights the lifter has
/// actually used (the *ladder*) and falls back to the learned step. Plate-
/// loaded lifts round down to what the bar and standard plates can make.
class LoadGrid {
  LoadGrid._({
    required this.unit,
    required this.step,
    required this.ladder,
    required this.equipment,
    required this.minWeight,
    required this.maxWeight,
    this.poundsOnly = false,
  });

  /// [usedWeights] are the display-unit weights of recent working sets.
  factory LoadGrid.learn({
    required Iterable<double> usedWeights,
    required String unit,
    required CoachEquipment equipment,
  }) {
    final ladder = usedWeights.map(_round2).toSet().toList()..sort();
    final double step;
    if (equipment.plateLoaded) {
      final plates = PlateDefaults.platesFor(unit);
      step = 2 * plates.reduce((a, b) => a < b ? a : b);
    } else {
      step = learnStep(ladder, unit);
    }
    return LoadGrid._(
      unit: unit,
      step: step,
      ladder: ladder,
      equipment: equipment,
      minWeight: _round2(
        unit == 'lbs'
            ? equipment.minWeightKg * coachLbsPerKg
            : equipment.minWeightKg,
      ),
      maxWeight: switch (equipment.maxWeightKg) {
        null => double.infinity,
        final kg => _round2(unit == 'lbs' ? kg * coachLbsPerKg : kg),
      },
    );
  }

  final String unit;
  final double step;
  final List<double> ladder;
  final CoachEquipment equipment;

  /// [CoachEquipment.minWeightKg] in the display unit.
  final double minWeight;

  /// [CoachEquipment.maxWeightKg] in the display unit: an assisted lift with
  /// no assistance left. Infinite without one.
  final double maxWeight;

  /// Made by [inPounds]: steps count from a weight that pounds can load, also
  /// when what was lifted is a converted one ("11.02 lb").
  final bool poundsOnly;

  static const List<double> _kgSteps = [1, 1.25, 2, 2.5, 5];
  static const List<double> _lbsSteps = [2.5, 5, 10];

  /// Coarse stacks. Only when four or more weights are all a multiple of one
  /// of these apart: a lifter who sometimes skips a pin has shown the pin in
  /// between, and one who adds two pins at a time looks the same for a while.
  static const List<double> _coarseKgSteps = [7.5, 10];
  static const List<double> _coarseLbsSteps = [15, 20];

  static double defaultStep(String unit) => unit == 'lbs' ? 5 : 2.5;

  /// Whether a stored weight was logged in pounds: it comes to a quarter of a
  /// pound, and not to a round number of kilograms (22 kg are 48.5 lb).
  static bool loggedInPounds(double kg) =>
      isQuarterPound(kg * coachLbsPerKg) &&
      (kg * 100 - (kg * 100).roundToDouble()).abs() > 1e-6;

  /// Up to the rounding of a weight shown with two decimals.
  static bool isQuarterPound(double lbs) =>
      (lbs * 4 - (lbs * 4).roundToDouble()).abs() < 0.06;

  /// Most common gap between adjacent distinct weights (ties go to the
  /// smaller gap), snapped to a standard increment. Needs three distinct
  /// weights; otherwise the default step.
  static double learnStep(List<double> sortedLadder, String unit) {
    if (sortedLadder.length < 3) return defaultStep(unit);
    final counts = <double, int>{};
    for (var i = 1; i < sortedLadder.length; i++) {
      final gap = _round2(sortedLadder[i] - sortedLadder[i - 1]);
      if (gap > 0) counts[gap] = (counts[gap] ?? 0) + 1;
    }
    if (counts.isEmpty) return defaultStep(unit);
    if (sortedLadder.length > 3) {
      final coarse = unit == 'lbs' ? _coarseLbsSteps : _coarseKgSteps;
      for (final s in coarse.reversed) {
        if (counts.keys.every((gap) => gap >= s && gap % s == 0)) return s;
      }
    }
    final mode = counts.entries.reduce((a, b) {
      if (a.value != b.value) return a.value > b.value ? a : b;
      return a.key < b.key ? a : b;
    }).key;
    final allowed = unit == 'lbs' ? _lbsSteps : _kgSteps;
    return allowed.reduce(
      (a, b) => (a - mode).abs() <= (b - mode).abs() ? a : b,
    );
  }

  /// The same grid with [weights] (display unit) added to the ladder, e.g.
  /// what was loaded today. The step stays the one learned from history.
  LoadGrid including(Iterable<double> weights) => LoadGrid._(
    unit: unit,
    step: step,
    ladder: {...ladder, ...weights.map(_round2).map(_start)}.toList()..sort(),
    equipment: equipment,
    minWeight: minWeight,
    maxWeight: maxWeight,
    poundsOnly: poundsOnly,
  );

  /// This grid for targets that have to be loaded in pounds. The ladder is
  /// [pounds], what was logged in them, and for each of [converted], logged in
  /// kilograms, the weight [nearest] to it. The step comes from one of the
  /// two, as between 55 and 55.12 lb there is none.
  LoadGrid inPounds({
    required Iterable<double> pounds,
    required Iterable<double> converted,
  }) {
    LoadGrid of(Iterable<double> weights, double step) => LoadGrid._(
      unit: unit,
      step: step,
      ladder: weights.map(_round2).toSet().toList()..sort(),
      equipment: equipment,
      minWeight: minWeight,
      maxWeight: maxWeight,
      poundsOnly: true,
    );
    final logged = of(pounds, step), before = of(converted, step);
    if (before.ladder.isEmpty) return logged;
    final by = equipment.plateLoaded
        ? step
        : learnStep((logged.ladder.length < 3 ? before : logged).ladder, unit);
    final own = of(logged.ladder, by);
    return of([...own.ladder, ...before.ladder.map(own.nearest)], by);
  }

  /// What pounds can load nearest to [weight], converted from kilograms: a
  /// weight used before, or a whole number of steps. Never more than half a
  /// step away.
  double nearest(double weight) {
    if (equipment.plateLoaded) {
      final under = _plateFloor(weight + 0.001);
      final over = _plateFloor(under + step + 0.001);
      return over - weight < weight - under ? over : under;
    }
    double? best;
    for (final w in ladder) {
      final off = (w - weight).abs();
      if (off <= step / 2 && (best == null || off < (best - weight).abs())) {
        best = w;
      }
    }
    return best ?? nearestSteps(weight, step);
  }

  /// The whole number of [step]s nearest to [pounds]. Something light that
  /// would become nothing goes by the smallest plate; [pounds] itself when it
  /// is lighter than that too.
  static double nearestSteps(double pounds, double step) {
    for (final s in [step, _lbsSteps.first]) {
      final steps = (pounds / s).round();
      if (steps > 0) return _round2(steps * s);
    }
    return pounds;
  }

  /// [steps] increments above [from], up to [maxWeight].
  double up(double from, {int steps = 1}) {
    final to = _up(_start(from), steps);
    return to > maxWeight ? math.max(from, maxWeight) : to;
  }

  double _up(double from, int steps) {
    final target = from + steps * step;
    if (equipment.plateLoaded) return _plateFloor(target + 0.001);
    if (steps == 1) {
      for (final w in ladder) {
        if (w > from + 0.001 && w <= target + 0.001) return w;
      }
    } else {
      // The used weight nearest under the target, if it is closer to it
      // than to one step less.
      for (final w in ladder.reversed) {
        if (w <= target + 0.001 && w > target - step / 2) return w;
      }
    }
    return _round2(target);
  }

  /// The heaviest loadable weight at or below [target], measured from the
  /// working weight [from]. Never returns more than [target], unless
  /// nothing that light can be loaded ([minWeight], an empty bar): then the
  /// lightest weight there is, and never more than [from].
  double down(double from, double target) {
    final start = _start(from);
    if (start != from) return down(start, target + start - from);
    if (equipment.plateLoaded) {
      final v = _plateFloor(target + 0.001);
      return v > from ? from : v;
    }
    if (target <= minWeight) return _lightest(from);
    double? best;
    for (final w in ladder) {
      if (w <= target + 0.001 && w >= target - step - 0.001) best = w;
    }
    if (best != null) return best;
    final stepsDown = ((from - target) / step - 1e-9).ceil();
    final v = _round2(from - stepsDown * step);
    return v <= minWeight ? _lightest(from) : v;
  }

  double _start(double from) =>
      poundsOnly && !isQuarterPound(from) ? nearest(from) : from;

  /// [minWeight], or without one the lightest weight used; [from] when that
  /// isn't lighter.
  double _lightest(double from) {
    final w = minWeight > 0 ? minWeight : ladder.firstOrNull ?? from;
    return w < from ? w : from;
  }

  double _plateFloor(double target) {
    return _round2(
      PlateCalculator.calculate(
        targetWeight: target,
        barWeight: _round2(
          PlateDefaults.barWeightIn(unit, equipment.barWeightKg),
        ),
        availablePlates: PlateDefaults.platesFor(unit),
      ).achievedWeight,
    );
  }

  static double _round2(double v) => (v * 100).roundToDouble() / 100;
}
