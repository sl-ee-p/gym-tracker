import '../body/body_light.dart';
import '../body/body_region.dart';
import '../body/body_shape.dart';
import '../food/macros.dart';

/// What the lifter trains for on the Body screen's plan. The coach's own
/// goal (`CoachGoal`) is separate: that one only sets rep ranges.
enum BodyGoal {
  muscle,
  leaner,
  strength,
  health;

  static BodyGoal parse(String? name) =>
      values.firstWhere((goal) => goal.name == name, orElse: () => health);
}

/// What there is to train with.
enum Equipment {
  gym,
  dumbbells,
  bands,
  none;

  static Equipment parse(String? name) =>
      values.firstWhere((e) => e.name == name, orElse: () => gym);
}

/// The profile's part for the Body screen (schema v18), stored in columns of
/// `user_profiles`. Weight and girths are not here: they are the ones the
/// lifter logs anyway.
class BodySettings {
  const BodySettings({
    this.sex,
    this.birthYear,
    this.heightCm,
    this.goal = BodyGoal.health,
    this.trainingDays = 3,
    this.equipment = Equipment.gym,
    this.priorities = const {},
    this.light,
    this.macroTargets,
  });

  /// Null until chosen; the figure starts from the male base.
  final BodySex? sex;

  /// The year rather than an age, which would go stale.
  final int? birthYear;
  final double? heightCm;
  final BodyGoal goal;

  /// Sessions a week the plan is built for, [minDays] to [maxDays].
  final int trainingDays;
  final Equipment equipment;

  /// Muscles that get an extra set in the plan.
  final Set<BodyRegion> priorities;

  /// The studio's light; null follows the time of day.
  final BodyLight? light;

  /// The lifter's own daily targets; null uses the suggested ones.
  final MacroTargets? macroTargets;

  static const minDays = 2;
  static const maxDays = 6;
  static const minAge = 12;
  static const maxAge = 100;

  /// The age reached this year, or null when unknown or impossible.
  int? ageIn(int year) {
    final born = birthYear;
    if (born == null) return null;
    final age = year - born;
    return age >= minAge && age <= maxAge ? age : null;
  }

  /// Whether the lifter is, or may still be, under 18: only the year of birth
  /// is known, so the year someone turns 18 counts as under. Ages under
  /// [minAge] (e.g. from imported data) still count as minor rather than
  /// falling back to adult.
  bool isMinorIn(int year) {
    final born = birthYear;
    if (born == null) return false;
    final age = year - born;
    return age >= 0 && age <= 18;
  }

  BodySettings copyWith({
    BodySex? sex,
    int? Function()? birthYear,
    double? Function()? heightCm,
    BodyGoal? goal,
    int? trainingDays,
    Equipment? equipment,
    Set<BodyRegion>? priorities,
    BodyLight? Function()? light,
    MacroTargets? Function()? macroTargets,
  }) => BodySettings(
    sex: sex ?? this.sex,
    birthYear: birthYear == null ? this.birthYear : birthYear(),
    heightCm: heightCm == null ? this.heightCm : heightCm(),
    goal: goal ?? this.goal,
    trainingDays: trainingDays ?? this.trainingDays,
    equipment: equipment ?? this.equipment,
    priorities: priorities ?? this.priorities,
    light: light == null ? this.light : light(),
    macroTargets: macroTargets == null ? this.macroTargets : macroTargets(),
  );

  Map<String, Object?> toMap() => {
    'sex': sex?.name,
    'birthYear': birthYear,
    'heightCm': heightCm,
    'bodyGoal': goal.name,
    'trainingDays': trainingDays,
    'equipment': equipment.name,
    'priorityMuscles': priorities.isEmpty
        ? null
        : [
            for (final region in BodyRegion.values)
              if (priorities.contains(region)) region.name,
          ].join(','),
    'bodyLight': light?.name,
    'kcalGoal': macroTargets?.kcal,
    'proteinGoal': macroTargets?.protein,
    'fatGoal': macroTargets?.fat,
  };

  factory BodySettings.fromMap(Map<String, dynamic> map) {
    final names = (map['priorityMuscles'] as String?)?.split(',') ?? const [];
    final kcal = (map['kcalGoal'] as num?)?.toInt();
    final protein = (map['proteinGoal'] as num?)?.toInt();
    final fat = (map['fatGoal'] as num?)?.toInt();
    return BodySettings(
      sex: BodySex.parse(map['sex'] as String?),
      birthYear: (map['birthYear'] as num?)?.toInt(),
      heightCm: (map['heightCm'] as num?)?.toDouble(),
      goal: BodyGoal.parse(map['bodyGoal'] as String?),
      trainingDays: ((map['trainingDays'] as num?)?.toInt() ?? 3).clamp(
        minDays,
        maxDays,
      ),
      equipment: Equipment.parse(map['equipment'] as String?),
      priorities: {
        for (final region in BodyRegion.values)
          if (names.contains(region.name)) region,
      },
      light: BodyLight.parse(map['bodyLight'] as String?),
      macroTargets: kcal == null || protein == null || fat == null
          ? null
          : MacroTargets(kcal: kcal, protein: protein, fat: fat),
    );
  }
}
