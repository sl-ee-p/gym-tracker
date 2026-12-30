/// Whether workouts went differently after different days. Pure Dart; the
/// rules are in `docs/BODY.md` § 8.
///
/// It describes the lifter's own logs and nothing more: which of two things
/// caused the other, or whether a third did both, can't be seen in them.
library;

import 'dart:math' as math;

/// A workout with what is known of the day.
class TrainedDay {
  const TrainedDay({
    required this.change,
    required this.sets,
    this.sleep,
    this.protein,
    this.energy,
  });

  /// The mean change of each lift's estimated 1RM against its time before:
  /// 0.02 is 2% stronger.
  final double change;

  /// Working sets.
  final int sets;

  /// Hours, the night before.
  final double? sleep;

  /// Of the target, on the day before: that is what the body had.
  final double? protein;

  /// 1 to 5.
  final int? energy;
}

enum PatternKind { sleep, protein, energy }

/// The workouts after one kind of day.
class PatternGroup {
  const PatternGroup({
    required this.workouts,
    required this.change,
    required this.sets,
  });

  final int workouts;

  /// Averages.
  final double change;
  final double sets;
}

/// Workouts after a good day against those after a poor one.
class HabitPattern {
  const HabitPattern({
    required this.kind,
    required this.good,
    required this.poor,
    required this.isClear,
  });

  final PatternKind kind;
  final PatternGroup good;
  final PatternGroup poor;

  /// The two averages are further apart than chance alone usually puts them
  /// (twice the standard error of their difference).
  final bool isClear;

  /// Under these there is nothing to say.
  static const leastWorkouts = 12;
  static const leastInGroup = 4;
}

/// The patterns with enough workouts behind them; often none.
List<HabitPattern> habitPatterns(List<TrainedDay> days) {
  HabitPattern? compare(
    PatternKind kind,
    // True after a good day, false after a poor one, null in between.
    bool? Function(TrainedDay day) isGood,
    bool Function(TrainedDay day) isKnown,
  ) {
    if (days.where(isKnown).length < HabitPattern.leastWorkouts) return null;
    final good = [
      for (final day in days)
        if (isGood(day) ?? false) day,
    ];
    final poor = [
      for (final day in days)
        if (!(isGood(day) ?? true)) day,
    ];
    if (good.length < HabitPattern.leastInGroup ||
        poor.length < HabitPattern.leastInGroup) {
      return null;
    }
    final (a, b) = (_group(good), _group(poor));
    final error = math.sqrt(_spread(good, a) + _spread(poor, b));
    return HabitPattern(
      kind: kind,
      good: a,
      poor: b,
      isClear: (a.change - b.change).abs() > 2 * error,
    );
  }

  return [
    ?compare(
      PatternKind.sleep,
      (day) => switch (day.sleep) {
        final hours? when hours >= 7 => true,
        final hours? when hours < 6.5 => false,
        _ => null,
      },
      (day) => day.sleep != null,
    ),
    ?compare(
      PatternKind.protein,
      (day) => switch (day.protein) {
        final share? when share >= .9 => true,
        final share? when share < .75 => false,
        _ => null,
      },
      (day) => day.protein != null,
    ),
    ?compare(
      PatternKind.energy,
      (day) => switch (day.energy) {
        final level? when level >= 4 => true,
        final level? when level <= 2 => false,
        _ => null,
      },
      (day) => day.energy != null,
    ),
  ];
}

PatternGroup _group(List<TrainedDay> days) => PatternGroup(
  workouts: days.length,
  change: days.fold(0.0, (sum, day) => sum + day.change) / days.length,
  sets: days.fold(0, (sum, day) => sum + day.sets) / days.length,
);

/// The squared standard error of a group's average change.
double _spread(List<TrainedDay> days, PatternGroup group) {
  var sum = 0.0;
  for (final day in days) {
    sum += math.pow(day.change - group.change, 2);
  }
  return sum / (days.length - 1) / days.length;
}
