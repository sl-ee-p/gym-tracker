import 'daily_habits.dart';

/// Done or not, or an amount to reach.
enum HabitKind { check, count }

/// The optional habits the app offers, off until picked.
enum HabitPreset {
  /// 3 to 5 g a day; what counts is every day.
  creatine(HabitKind.check, weeklyTarget: 7, icon: 'pill'),

  /// Minutes.
  mobility(HabitKind.count, target: 10, step: 5, icon: 'stretch'),

  /// Minutes in daylight.
  outdoors(HabitKind.count, target: 15, step: 5, icon: 'sun'),
  noAlcohol(HabitKind.check, icon: 'noDrinks'),

  /// None in the eight hours before bed.
  caffeine(HabitKind.check, icon: 'coffee'),

  /// Ticks itself on the days with a weigh-in.
  weighIn(HabitKind.check, weeklyTarget: 3, icon: 'scale');

  const HabitPreset(
    this.kind, {
    this.target = 1,
    this.step = 1,
    this.weeklyTarget = 6,
    required this.icon,
  });

  final HabitKind kind;
  final double target;
  final double step;
  final int weeklyTarget;
  final String icon;
}

/// A habit and what the lifter made of it (schema v19, `habit_definitions`):
/// water, sleep or steps ([core]), one of the app's optional ones ([preset])
/// or one of their own.
class HabitDefinition {
  const HabitDefinition({
    this.id,
    this.key,
    this.name = '',
    this.icon,
    required this.kind,
    this.unit,
    required this.target,
    this.step = 1,
    this.weeklyTarget = defaultWeeklyTarget,
    this.cue,
    this.isPinned = false,
    this.sortOrder = 0,
    this.archivedAt,
  });

  /// Water, sleep or steps as it comes: the three beside the figure.
  HabitDefinition.ofCore(Habit habit)
    : this(
        key: habit.name,
        kind: HabitKind.count,
        target: habit.target,
        step: habit.step,
        isPinned: true,
        sortOrder: habit.index,
      );

  HabitDefinition.ofPreset(HabitPreset preset, {required int sortOrder})
    : this(
        key: preset.name,
        kind: preset.kind,
        target: preset.target,
        step: preset.step,
        weeklyTarget: preset.weeklyTarget,
        icon: preset.icon,
        sortOrder: sortOrder,
      );

  /// One free day a week: a missed day doesn't undo a habit, and a goal with
  /// some slack is kept for longer (`docs/BODY.md` § 6).
  static const defaultWeeklyTarget = 6;

  /// How many fit beside the figure.
  static const maxPinned = 3;

  /// Null for water, sleep and steps until something of them was changed.
  final int? id;

  /// The app's own habits; null for the lifter's.
  final String? key;

  /// As typed; empty for the app's own, named in the app's language.
  final String name;

  /// A name in `habitIcons`.
  final String? icon;
  final HabitKind kind;

  /// After an amount, for one's own; the app's have theirs.
  final String? unit;

  /// For a day; 1 for [HabitKind.check]. Water is in glasses of 250 ml
  /// whatever it is shown in.
  final double target;

  /// What a tap adds.
  final double step;

  /// Days a week to do it on, 1 to 7.
  final int weeklyTarget;

  /// When or after what: "after breakfast".
  final String? cue;

  /// Beside the figure.
  final bool isPinned;
  final int sortOrder;
  final DateTime? archivedAt;

  Habit? get core {
    for (final habit in Habit.values) {
      if (habit.name == key) return habit;
    }
    return null;
  }

  HabitPreset? get preset {
    for (final preset in HabitPreset.values) {
      if (preset.name == key) return preset;
    }
    return null;
  }

  bool get isArchived => archivedAt != null;
  bool get isCheck => kind == HabitKind.check;

  /// Follows the weigh-ins: nothing to tap.
  bool get isAutomatic => preset == HabitPreset.weighIn;

  /// A typing error above this is cut off.
  double get most => isCheck ? 1 : core?.most ?? 100000;

  /// [value] in range, without the rounding errors of many small steps.
  double clean(double value) =>
      (value.clamp(0, most) * 1000).roundToDouble() / 1000;

  /// The same habit, whether it has a row by now or not.
  bool isSameAs(HabitDefinition other) =>
      key != null ? key == other.key : id != null && id == other.id;

  HabitDefinition copyWith({
    int? id,
    String? name,
    String? icon,
    String? Function()? unit,
    double? target,
    double? step,
    int? weeklyTarget,
    String? Function()? cue,
    bool? isPinned,
    int? sortOrder,
    DateTime? Function()? archivedAt,
  }) => HabitDefinition(
    id: id ?? this.id,
    key: key,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    kind: kind,
    unit: unit == null ? this.unit : unit(),
    target: target ?? this.target,
    step: step ?? this.step,
    weeklyTarget: weeklyTarget ?? this.weeklyTarget,
    cue: cue == null ? this.cue : cue(),
    isPinned: isPinned ?? this.isPinned,
    sortOrder: sortOrder ?? this.sortOrder,
    archivedAt: archivedAt == null ? this.archivedAt : archivedAt(),
  );

  Map<String, Object?> toMap() => {
    'key': key,
    'name': name,
    'icon': icon,
    'kind': kind.name,
    'unit': unit,
    'target': target,
    'step': step,
    'weeklyTarget': weeklyTarget,
    'cue': cue,
    'pinned': isPinned ? 1 : 0,
    'sortOrder': sortOrder,
    'archivedAt': archivedAt?.toIso8601String(),
  };

  factory HabitDefinition.fromMap(Map<String, dynamic> map) {
    final kind = map['kind'] == HabitKind.count.name
        ? HabitKind.count
        : HabitKind.check;
    // A 0 from a file edited by hand would divide by it.
    double positive(String column, double or) {
      final value = (map[column] as num?)?.toDouble() ?? or;
      return value > 0 ? value : or;
    }

    return HabitDefinition(
      id: (map['id'] as num).toInt(),
      key: map['key'] as String?,
      name: map['name'] as String? ?? '',
      icon: map['icon'] as String?,
      kind: kind,
      unit: map['unit'] as String?,
      target: kind == HabitKind.check ? 1 : positive('target', 1),
      step: positive('step', 1),
      weeklyTarget:
          ((map['weeklyTarget'] as num?)?.toInt() ?? defaultWeeklyTarget).clamp(
            1,
            7,
          ),
      cue: map['cue'] as String?,
      isPinned: map['pinned'] == 1,
      sortOrder: (map['sortOrder'] as num?)?.toInt() ?? 0,
      archivedAt: DateTime.tryParse(map['archivedAt'] as String? ?? ''),
    );
  }
}

/// [stored] with water, sleep and steps as they come where they have no row,
/// in the order they are shown, the archived ones too.
List<HabitDefinition> allHabits(List<HabitDefinition> stored) {
  final all = [
    for (final habit in Habit.values)
      if (!stored.any((row) => row.core == habit))
        HabitDefinition.ofCore(habit),
    ...stored,
  ];
  final indexed = [for (final (i, habit) in all.indexed) (i, habit)]
    ..sort(
      (a, b) => a.$2.sortOrder != b.$2.sortOrder
          ? a.$2.sortOrder - b.$2.sortOrder
          : a.$1 - b.$1,
    );
  return [for (final (_, habit) in indexed) habit];
}
