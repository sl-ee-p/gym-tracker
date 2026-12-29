import '../body/body_math.dart';

/// The three nutrients a day of food is counted in, besides its energy.
enum Macro {
  protein(4),
  carbs(4),
  fat(9);

  const Macro(this.kcalPerGram);

  final int kcalPerGram;
}

/// Energy and macros of a food, a portion or a day.
class Macros {
  const Macros({this.kcal = 0, this.protein = 0, this.carbs = 0, this.fat = 0});

  /// Without a figure for the energy: 4, 4 and 9 kcal a gram.
  const Macros.ofGrams({this.protein = 0, this.carbs = 0, this.fat = 0})
    : kcal = 4 * protein + 4 * carbs + 9 * fat;

  static const zero = Macros();

  final double kcal;

  /// Grams.
  final double protein;

  /// Grams, without the fibre, as European labels print them.
  final double carbs;

  /// Grams.
  final double fat;

  double operator [](Macro macro) => switch (macro) {
    Macro.protein => protein,
    Macro.carbs => carbs,
    Macro.fat => fat,
  };

  Macros operator +(Macros other) => Macros(
    kcal: kcal + other.kcal,
    protein: protein + other.protein,
    carbs: carbs + other.carbs,
    fat: fat + other.fat,
  );

  Macros operator *(double by) => Macros(
    kcal: kcal * by,
    protein: protein * by,
    carbs: carbs * by,
    fat: fat * by,
  );

  Map<String, Object?> toMap() => {
    'kcal': kcal,
    'protein': protein,
    'carbs': carbs,
    'fat': fat,
  };

  factory Macros.fromMap(Map<String, dynamic> map) {
    double read(String column) => (map[column] as num?)?.toDouble() ?? 0;
    return Macros(
      kcal: read('kcal'),
      protein: read('protein'),
      carbs: read('carbs'),
      fat: read('fat'),
    );
  }
}

/// What to eat in a day. Energy, protein and fat are chosen; the carbs are
/// what is left, so the four always add up.
class MacroTargets {
  const MacroTargets({
    required this.kcal,
    required this.protein,
    required this.fat,
  });

  final int kcal;

  /// Grams.
  final int protein;

  /// Grams.
  final int fat;

  /// From the estimated needs: 30% of the energy as fat, the middle of the
  /// 20–35% EFSA recommends to adults.
  factory MacroTargets.suggested(EnergyNeeds needs) => MacroTargets(
    kcal: needs.target,
    protein: needs.protein,
    fat: (needs.target * .3 / Macro.fat.kcalPerGram / 5).round() * 5,
  );

  /// The kcal protein and fat leave for the carbs; negative when they alone
  /// are more than the day's.
  int get kcalForCarbs =>
      kcal - protein * Macro.protein.kcalPerGram - fat * Macro.fat.kcalPerGram;

  /// Grams.
  int get carbs =>
      kcalForCarbs <= 0 ? 0 : (kcalForCarbs / Macro.carbs.kcalPerGram).round();

  int operator [](Macro macro) => switch (macro) {
    Macro.protein => protein,
    Macro.carbs => carbs,
    Macro.fat => fat,
  };
}
