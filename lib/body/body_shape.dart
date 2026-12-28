import 'dart:math' as math;

/// Which of the two base figures the body starts from.
enum BodySex {
  male,
  female;

  static BodySex? parse(String? name) {
    for (final sex in values) {
      if (sex.name == name) return sex;
    }
    return null;
  }
}

/// The circumferences the figure is shaped by, in the order they are shown.
enum BodyGirth {
  neck(25, 60),
  chest(60, 170),
  waist(45, 190),
  hips(60, 190),
  arm(17, 65),
  thigh(30, 100),
  calf(22, 65);

  const BodyGirth(this.min, this.max);

  /// Plausible range in cm. A value outside it is ignored by the figure.
  final double min;
  final double max;

  bool accepts(double? cm) => cm != null && cm >= min && cm <= max;
}

/// A whole body in numbers: sex, height, weight and every girth.
///
/// [BodyShape.resolve] fills in what the lifter hasn't measured.
class BodyShape {
  const BodyShape({
    required this.sex,
    required this.heightCm,
    required this.weightKg,
    required this.girths,
    this.measured = const {},
    this.bodyFatPercent,
  });

  final BodySex sex;
  final double heightCm;
  final double weightKg;

  /// Every [BodyGirth], in cm.
  final Map<BodyGirth, double> girths;

  /// The girths that were measured; the others are estimates.
  final Set<BodyGirth> measured;

  /// A logged body fat percentage, which wins over the tape formula.
  final double? bodyFatPercent;

  double operator [](BodyGirth girth) => girths[girth]!;

  static const double minHeight = 120;
  static const double maxHeight = 230;
  static const double minWeight = 30;
  static const double maxWeight = 260;

  static bool acceptsHeight(double? cm) =>
      cm != null && cm >= minHeight && cm <= maxHeight;
  static bool acceptsWeight(double? kg) =>
      kg != null && kg >= minWeight && kg <= maxWeight;

  /// The figure for what is known. Anything missing or out of range falls
  /// back to an average height and weight, and to [estimate] for the girths.
  factory BodyShape.resolve({
    BodySex sex = BodySex.male,
    double? heightCm,
    double? weightKg,
    Map<BodyGirth, double> girths = const {},
    double? bodyFatPercent,
  }) {
    final female = sex == BodySex.female;
    final height = acceptsHeight(heightCm)
        ? heightCm!
        : (female ? 164.0 : 176.0);
    final weight = acceptsWeight(weightKg) ? weightKg! : (female ? 60.0 : 74.0);
    final guess = estimate(sex: sex, heightCm: height, weightKg: weight);
    final measured = {
      for (final girth in BodyGirth.values)
        if (girth.accepts(girths[girth])) girth,
    };
    return BodyShape(
      sex: sex,
      heightCm: height,
      weightKg: weight,
      girths: {
        for (final girth in BodyGirth.values)
          girth: measured.contains(girth) ? girths[girth]! : guess[girth]!,
      },
      measured: measured,
      bodyFatPercent:
          bodyFatPercent != null && bodyFatPercent >= 2 && bodyFatPercent <= 70
          ? bodyFatPercent
          : null,
    );
  }

  /// Girths guessed from sex, height and weight: a straight line in BMI
  /// around 22, half scaled with height, fitted on the 6,068 people of the
  /// ANSUR II survey. Half of them are within 1 to 3 cm of it, so it is
  /// rounded to half a centimetre. Two girths differ from the survey's on
  /// purpose: the arm hangs relaxed here (1.4 cm less than flexed), and a
  /// woman's waist is the narrowest point, not the navel. See `docs/BODY.md`.
  static Map<BodyGirth, double> estimate({
    required BodySex sex,
    required double heightCm,
    required double weightKg,
  }) {
    final female = sex == BodySex.female;
    final d = bmi(heightCm: heightCm, weightKg: weightKg) - 22;
    final k = heightCm / (female ? 164 : 176);
    final raw = female
        ? {
            BodyGirth.neck: 31.7 + .39 * d,
            BodyGirth.chest: 88.2 + 1.95 * d,
            BodyGirth.waist: 71 + 2.25 * d,
            BodyGirth.hips: 96 + 1.85 * d,
            BodyGirth.arm: 26.6 + .76 * d,
            BodyGirth.thigh: 57 + 1.38 * d,
            BodyGirth.calf: 35.4 + .6 * d,
          }
        : {
            BodyGirth.neck: 36.9 + .51 * d,
            BodyGirth.chest: 94.9 + 1.94 * d,
            BodyGirth.waist: 80.1 + 2.48 * d,
            BodyGirth.hips: 92.6 + 1.67 * d,
            BodyGirth.arm: 30.5 + .7 * d,
            BodyGirth.thigh: 55.3 + 1.28 * d,
            BodyGirth.calf: 35.9 + .59 * d,
          };
    return raw.map((girth, cm) {
      final scaled = (cm * (.5 + .5 * k) * 2).roundToDouble() / 2;
      return MapEntry(girth, scaled.clamp(girth.min, girth.max));
    });
  }

  static double bmi({required double heightCm, required double weightKg}) =>
      weightKg / math.pow(heightCm / 100, 2);

  double get bodyMassIndex => bmi(heightCm: heightCm, weightKg: weightKg);

  /// Body fat for the figure's look: the logged value, else [navyBodyFat].
  double get bodyFat =>
      bodyFatPercent ??
      navyBodyFat(
        sex: sex,
        heightCm: heightCm,
        neckCm: this[BodyGirth.neck],
        waistCm: this[BodyGirth.waist],
        hipsCm: this[BodyGirth.hips],
      );

  /// Whether every girth the tape formula uses was measured.
  bool get hasTapeBodyFat =>
      measured.contains(BodyGirth.neck) &&
      measured.contains(BodyGirth.waist) &&
      (sex == BodySex.male || measured.contains(BodyGirth.hips));

  double get waistToHeight => this[BodyGirth.waist] / heightCm;
  double get chestToWaist => this[BodyGirth.chest] / this[BodyGirth.waist];

  /// The same body judged by the tape alone.
  BodyShape get withoutLoggedFat => BodyShape(
    sex: sex,
    heightCm: heightCm,
    weightKg: weightKg,
    girths: girths,
    measured: measured,
  );

  BodyShape copyWith({
    double? weightKg,
    Map<BodyGirth, double>? girths,
    double? bodyFatPercent,
    bool clearBodyFat = false,
  }) => BodyShape(
    sex: sex,
    heightCm: heightCm,
    weightKg: weightKg ?? this.weightKg,
    girths: girths ?? this.girths,
    measured: measured,
    bodyFatPercent: clearBodyFat
        ? null
        : (bodyFatPercent ?? this.bodyFatPercent),
  );

  @override
  bool operator ==(Object other) =>
      other is BodyShape &&
      other.sex == sex &&
      other.heightCm == heightCm &&
      other.weightKg == weightKg &&
      other.bodyFatPercent == bodyFatPercent &&
      BodyGirth.values.every((girth) => other[girth] == this[girth]);

  @override
  int get hashCode => Object.hash(
    sex,
    heightCm,
    weightKg,
    bodyFatPercent,
    Object.hashAll([for (final girth in BodyGirth.values) this[girth]]),
  );
}

/// Body fat from the tape (US Navy: Hodgdon and Beckett 1984), metric form.
/// Clamped to 4–55%: outside it the formula says nothing.
double navyBodyFat({
  required BodySex sex,
  required double heightCm,
  required double neckCm,
  required double waistCm,
  required double hipsCm,
}) {
  double log10(double x) => math.log(x) / math.ln10;
  final density = sex == BodySex.female
      ? 1.29579 -
            .35004 * log10(math.max(20, waistCm + hipsCm - neckCm)) +
            .22100 * log10(heightCm)
      : 1.0324 -
            .19077 * log10(math.max(10, waistCm - neckCm)) +
            .15456 * log10(heightCm);
  return (495 / density - 450).clamp(4.0, 55.0);
}
