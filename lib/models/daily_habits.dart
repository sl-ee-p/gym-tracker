/// The habits a day is scored on, besides training.
enum Habit {
  /// Glasses.
  water(step: 1, target: 8, most: 40),

  /// Hours.
  sleep(step: .5, target: 8, most: 24),

  /// Grams. The target follows the lifter's weight ([DailyHabits.progress]).
  protein(step: 10, target: 100, most: 600),
  steps(step: 500, target: 8000, most: 100000);

  const Habit({required this.step, required this.target, required this.most});

  /// What one tap adds or takes away.
  final double step;
  final double target;

  /// A typing error above this is cut off.
  final double most;
}

/// One day of habits (schema v18, `daily_habits`).
class DailyHabits {
  const DailyHabits({required this.day, this.values = const {}, this.energy});

  /// The local calendar day, as `2026-12-28`.
  final String day;
  final Map<Habit, double> values;

  /// How the lifter feels, 1 (drained) to 5 (at their best); null until said.
  final int? energy;

  static String keyOf(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  double operator [](Habit habit) => values[habit] ?? 0;

  bool get isEmpty => energy == null && values.values.every((v) => v == 0);

  DailyHabits changed(Habit habit, double by) {
    // Tenths, so half hours don't gather rounding errors.
    final next = ((this[habit] + by) * 10).roundToDouble() / 10;
    return DailyHabits(
      day: day,
      energy: energy,
      values: {...values, habit: next.clamp(0, habit.most)},
    );
  }

  DailyHabits withEnergy(int level) =>
      DailyHabits(day: day, values: values, energy: level.clamp(1, 5));

  /// How much of [habit]'s target is done, 0 to 1.
  double progress(Habit habit, {double? target}) =>
      (this[habit] / (target ?? habit.target)).clamp(0, 1);

  Map<String, Object?> toMap() => {
    'day': day,
    'water': this[Habit.water],
    'sleep': this[Habit.sleep],
    'protein': this[Habit.protein],
    'steps': this[Habit.steps],
    'energy': energy,
  };

  factory DailyHabits.fromMap(Map<String, dynamic> map) => DailyHabits(
    day: map['day'] as String,
    values: {
      for (final habit in Habit.values)
        habit: (map[habit.name] as num?)?.toDouble() ?? 0,
    },
    energy: (map['energy'] as num?)?.toInt(),
  );
}
