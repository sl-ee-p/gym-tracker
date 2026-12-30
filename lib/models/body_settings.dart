import '../body/body_light.dart';
import '../body/body_region.dart';
import '../body/body_shape.dart';
import '../food/macros.dart';
import 'reminder_schedule.dart';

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

/// What water is counted in. The stored amounts are glasses of 250 ml either
/// way, so changing it changes no day.
enum WaterUnit {
  glass,
  ml,
  litre,
  ounce;

  static WaterUnit parse(String? name) =>
      values.firstWhere((unit) => unit.name == name, orElse: () => glass);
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
    this.waterUnit = WaterUnit.glass,
    this.glassMl = defaultGlassMl,
    this.waterTrainingExtra = false,
    this.hideCalories = false,
    this.hideDayScore = false,
    this.macroCycling = false,
    this.adaptiveEnergy = true,
    this.habitReminder = noReminder,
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

  /// What water is shown in, and how much one glass is (schema v19, as the
  /// rest below).
  final WaterUnit waterUnit;
  final double glassMl;

  /// Half a litre more on the days with a workout.
  final bool waterTrainingExtra;

  /// Protein and fibre only.
  final bool hideCalories;

  /// No points out of 100.
  final bool hideDayScore;

  /// More carbs on the days with a workout, fewer on the others.
  final bool macroCycling;

  /// Energy worked out from the food and the weight logged.
  final bool adaptiveEnergy;

  /// The evening question about the day's habits.
  final ReminderSchedule habitReminder;

  static const defaultGlassMl = 250.0;
  static const noReminder = ReminderSchedule(days: {}, minutesOfDay: 21 * 60);

  /// Stored water, in glasses of 250 ml, as it is shown, and back.
  double waterShown(double stored) => stored * defaultGlassMl / _waterUnitMl;
  double waterStored(double shown) => shown * _waterUnitMl / defaultGlassMl;

  double get _waterUnitMl => switch (waterUnit) {
    WaterUnit.glass => glassMl,
    WaterUnit.ml => 1,
    WaterUnit.litre => 1000,
    WaterUnit.ounce => _ounceMl,
  };

  /// What a tap adds, stored: a glass, or a cup of eight ounces.
  double get waterStep =>
      (waterUnit == WaterUnit.ounce ? 8 * _ounceMl : glassMl) / defaultGlassMl;

  static const _ounceMl = 29.5735;

  static const minGlassMl = 50.0;
  static const maxGlassMl = 2000.0;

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
    WaterUnit? waterUnit,
    double? glassMl,
    bool? waterTrainingExtra,
    bool? hideCalories,
    bool? hideDayScore,
    bool? macroCycling,
    bool? adaptiveEnergy,
    ReminderSchedule? habitReminder,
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
    waterUnit: waterUnit ?? this.waterUnit,
    glassMl: glassMl ?? this.glassMl,
    waterTrainingExtra: waterTrainingExtra ?? this.waterTrainingExtra,
    hideCalories: hideCalories ?? this.hideCalories,
    hideDayScore: hideDayScore ?? this.hideDayScore,
    macroCycling: macroCycling ?? this.macroCycling,
    adaptiveEnergy: adaptiveEnergy ?? this.adaptiveEnergy,
    habitReminder: habitReminder ?? this.habitReminder,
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
    'waterUnit': waterUnit == WaterUnit.glass ? null : waterUnit.name,
    'waterGlassMl': glassMl == defaultGlassMl ? null : glassMl,
    'waterTrainingExtra': waterTrainingExtra ? 1 : 0,
    'hideCalories': hideCalories ? 1 : 0,
    'hideDayScore': hideDayScore ? 1 : 0,
    'macroCycling': macroCycling ? 1 : 0,
    'adaptiveTdee': adaptiveEnergy ? 1 : 0,
    'habitReminderDays': habitReminder.encodeDays(),
    'habitReminderMinutes': habitReminder.minutesOfDay,
  };

  factory BodySettings.fromMap(Map<String, dynamic> map) {
    final names = (map['priorityMuscles'] as String?)?.split(',') ?? const [];
    final kcal = (map['kcalGoal'] as num?)?.toInt();
    final protein = (map['proteinGoal'] as num?)?.toInt();
    final fat = (map['fatGoal'] as num?)?.toInt();
    final glass = (map['waterGlassMl'] as num?)?.toDouble() ?? defaultGlassMl;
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
      macroTargets:
          kcal == null ||
              kcal <= 0 ||
              protein == null ||
              protein <= 0 ||
              fat == null ||
              fat < 0
          ? null
          : MacroTargets(kcal: kcal, protein: protein, fat: fat),
      waterUnit: WaterUnit.parse(map['waterUnit'] as String?),
      glassMl: glass >= minGlassMl && glass <= maxGlassMl
          ? glass
          : defaultGlassMl,
      waterTrainingExtra: map['waterTrainingExtra'] == 1,
      hideCalories: map['hideCalories'] == 1,
      hideDayScore: map['hideDayScore'] == 1,
      macroCycling: map['macroCycling'] == 1,
      // Defaults to on, as its column does.
      adaptiveEnergy: map['adaptiveTdee'] != 0,
      habitReminder: ReminderSchedule.parse(
        map['habitReminderDays'] as String?,
        (map['habitReminderMinutes'] as num?)?.toInt() ??
            noReminder.minutesOfDay,
      ),
    );
  }
}
