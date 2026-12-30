/// The habits kept in `daily_habits`, as they come: what the lifter changes
/// of them is a `HabitDefinition`.
enum Habit {
  /// Glasses of 250 ml.
  water(step: 1, target: 8, most: 40),

  /// Hours.
  sleep(step: .5, target: 8, most: 24),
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

  DailyHabits withValue(Habit habit, double value) =>
      DailyHabits(day: day, energy: energy, values: {...values, habit: value});

  DailyHabits withEnergy(int level) =>
      DailyHabits(day: day, values: values, energy: level.clamp(1, 5));

  Map<String, Object?> toMap() => {
    'day': day,
    'water': this[Habit.water],
    'sleep': this[Habit.sleep],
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
