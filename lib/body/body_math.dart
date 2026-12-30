/// The Body screen's numbers besides the figure itself. Pure Dart; every
/// formula and its source is in `docs/BODY.md`.
library;

import 'dart:math' as math;

import 'body_region.dart';
import 'body_shape.dart';

/// Around an ellipse [width] wide and [depth] deep (Ramanujan's first
/// approximation, better than 0.1% for a body's proportions).
double ellipsePerimeter(double width, double depth) {
  final a = width / 2, b = depth / 2;
  return math.pi * (3 * (a + b) - math.sqrt((3 * a + b) * (a + 3 * b)));
}

/// What the figure is heading for. Mirrors `BodyGoal`, which the pure code
/// can't import without the database model.
enum ForecastGoal { muscle, leaner, steady }

/// The body after twelve weeks of sticking to the plan: a careful guess, not
/// a promise.
///
/// - Leaner: half a percent of body weight a week, never below BMI 21; about
///   a centimetre off the waist per kilo.
/// - Muscle: what beginners gain in studies. [experienced] lifters get half.
/// - Steady: small gains, and a slimmer waist only where there is one to
///   lose.
BodyShape forecast(
  BodyShape now, {
  required ForecastGoal goal,
  bool experienced = false,
}) {
  final gain = experienced ? .5 : 1.0;
  var weight = now.weightKg;
  final change = <BodyGirth, double>{};
  final leanest = 21 * math.pow(now.heightCm / 100, 2).toDouble();
  if (goal == ForecastGoal.leaner && weight > leanest) {
    final maxLoss = weight * .06;
    final lost = math.min(maxLoss, weight - leanest);
    weight -= lost;
    // If BMI 21 is reached before twelve weeks are up, spend the remaining
    // share of the window at maintenance so the forecast stays continuous.
    final recomp = maxLoss > 0 ? (1 - lost / maxLoss).clamp(0.0, 1.0) : 0.0;
    change.addAll({
      BodyGirth.waist:
          -.9 * lost + (now.waistToHeight >= .45 ? -1.5 * recomp : 0),
      BodyGirth.hips: -.6 * lost,
      BodyGirth.chest: -.35 * lost + 1 * gain * recomp,
      if (recomp > 0) BodyGirth.arm: .5 * gain * recomp,
      BodyGirth.thigh: -.3 * lost + .8 * gain * recomp,
      BodyGirth.neck: -.15 * lost,
    });
  } else if (goal == ForecastGoal.muscle) {
    weight *= 1 + .025 * gain;
    change.addAll({
      BodyGirth.chest: 2 * gain,
      BodyGirth.arm: 1 * gain,
      BodyGirth.thigh: 1.5 * gain,
      BodyGirth.calf: .4 * gain,
      BodyGirth.waist: .5 * gain,
    });
  } else {
    change.addAll({
      if (now.waistToHeight >= .45) BodyGirth.waist: -1.5,
      BodyGirth.chest: 1 * gain,
      BodyGirth.arm: .5 * gain,
      BodyGirth.thigh: .8 * gain,
    });
  }
  double half(double v) => (v * 2).roundToDouble() / 2;
  final girths = {
    for (final girth in BodyGirth.values)
      girth: change[girth] == null
          ? now[girth]
          : half(now[girth] + change[girth]!)
                .clamp(girth.min, girth.max)
                .toDouble(),
  };
  final next = now.copyWith(
    weightKg: half(weight),
    girths: girths,
    clearBodyFat: true,
  );
  final logged = now.bodyFatPercent;
  if (logged == null) return next;
  // A logged body fat moves by as much as the tape formula does.
  final moved = next.bodyFat - now.withoutLoggedFat.bodyFat;
  return next.copyWith(bodyFatPercent: (logged + moved).clamp(3, 60));
}

/// Daily energy and protein to start from (Mifflin-St Jeor).
class EnergyNeeds {
  const EnergyNeeds({
    required this.basal,
    required this.maintenance,
    required this.target,
    required this.protein,
  });

  /// kcal at complete rest, rounded to 10.
  final int basal;

  /// kcal used on an average day, rounded to 50.
  final int maintenance;

  /// kcal to eat for the goal, rounded to 50.
  final int target;

  /// Grams a day, rounded to 5.
  final int protein;

  /// Null for under 18s: the formula and a diet are not for them.
  static EnergyNeeds? estimate({
    required BodySex sex,
    required double heightCm,
    required double weightKg,
    required int age,
    required int trainingDays,
    required ForecastGoal goal,
    required ProteinNeed protein,
  }) {
    if (age < 18) return null;
    final basal =
        10 * weightKg +
        6.25 * heightCm -
        5 * age +
        (sex == BodySex.female ? -161 : 5);
    // 1.45 for two sessions a week to 1.65 for six: between the usual
    // "lightly" and "very active".
    final total = basal * (1.35 + .05 * trainingDays);
    final bmi = BodyShape.bmi(heightCm: heightCm, weightKg: weightKg);
    final target = goal == ForecastGoal.leaner && bmi >= 21
        ? math.max(basal, total * .85)
        : goal == ForecastGoal.muscle || bmi < 18.5
        ? total * 1.08
        : total;
    int round(double v, int to) => (v / to).round() * to;
    return EnergyNeeds(
      basal: round(basal, 10),
      maintenance: round(total, 50),
      target: round(target, 50),
      protein: protein.gramsFor(heightCm: heightCm, weightKg: weightKg),
    );
  }
}

/// Protein a day, by what the lifter trains for (`docs/BODY.md` § 4).
class ProteinNeed {
  const ProteinNeed.perKg(this.perKg) : leanKg = null;

  /// Of the fat-free mass, when it is known: that is what a diet has to
  /// spare.
  const ProteinNeed.ofLean(double this.leanKg) : perKg = 2.4;

  /// Grams for each kg.
  final double perKg;
  final double? leanKg;

  /// Rounded to 5, counting no more than the weight at BMI 25: fat needs no
  /// protein.
  int gramsFor({required double heightCm, required double weightKg}) {
    final counted =
        leanKg ??
        math.min(weightKg, 25 * math.pow(heightCm / 100, 2).toDouble());
    return (perKg * counted / 5).round() * 5;
  }
}

/// The day out of 100: 60 for the workout's sets, 40 for the habits. On a
/// rest day (the week's workouts are done) the habits are all of it.
class DayScore {
  const DayScore({
    required this.setsDone,
    required this.setsPlanned,
    required this.habits,
    this.isRestDay = false,
  });

  final int setsDone;
  final int setsPlanned;

  /// Each habit's progress, 0 to 1.
  final List<double> habits;
  final bool isRestDay;

  int get setsLeft => math.max(0, setsPlanned - setsDone);

  /// What the habits are worth together: all of it on a rest day, nothing
  /// when there are none.
  int get habitPoints => habits.isEmpty
      ? 0
      : isRestDay || setsPlanned == 0
      ? 100
      : 40;
  int get setPoints => isRestDay || setsPlanned == 0 ? 0 : 100 - habitPoints;

  double get _habit =>
      habits.isEmpty ? 0 : habits.reduce((a, b) => a + b) / habits.length;
  double get _sets =>
      setsPlanned == 0 ? 0 : math.min(1, setsDone / setsPlanned);

  /// What the sets, and the habits, have earned of theirs.
  int get setsEarned => (setPoints * _sets).round();

  int get points => (setPoints * _sets + habitPoints * _habit).round();
}

/// The sets a window counts as "fully worked", for the figure's colour.
enum GlowPeriod {
  today(1, 6),
  week(7, 14),
  month(30, 56);

  const GlowPeriod(this.days, this.full);

  final int days;

  /// Sets at which a muscle is at its deepest red.
  final int full;

  /// 0 for an untouched muscle; a single set already shows.
  double heat(num sets) => sets <= 0 ? 0 : .3 + .7 * math.min(1, sets / full);
}

/// The sets a muscle needs in a week to grow, roughly.
const int solidWeeklySets = 10;

/// What the figures say, as codes for the screen to put into words.
enum BodyReading {
  /// BMI under 18.5: eat first, and see a doctor before training hard.
  underweight,

  /// Waist over half the height, or six tenths of it.
  waistOverHalf,
  waistHigh,
  waistFine,

  /// Neck, waist (and hips) not measured: the body fat is a guess.
  measureForBodyFat;

  static List<BodyReading> of(BodyShape shape) => [
    if (shape.bodyMassIndex < 18.5)
      underweight
    else
      switch (WaistBand.of(shape.waistToHeight)) {
        WaistBand.fine => waistFine,
        WaistBand.increased => waistOverHalf,
        WaistBand.high => waistHigh,
      },
    if (!shape.hasTapeBodyFat && shape.bodyFatPercent == null)
      measureForBodyFat,
  ];
}

/// The muscles under half of [solidWeeklySets] this week, most behind first.
List<BodyRegion> behindThisWeek(Map<BodyRegion, int> sets, {int most = 4}) {
  if (sets.values.every((count) => count == 0)) return const [];
  // Nobody plans sets for these on their own.
  const minor = {BodyRegion.shins, BodyRegion.adductors, BodyRegion.traps};
  final behind = [
    for (final region in BodyRegion.values)
      if (!minor.contains(region) && (sets[region] ?? 0) < solidWeeklySets / 2)
        region,
  ];
  mergeSortBy(behind, (region) => sets[region] ?? 0);
  return behind.take(most).toList();
}

/// A stable sort: ties keep the body's order.
void mergeSortBy<T>(List<T> list, int Function(T) key) {
  final indexed = [for (final (i, item) in list.indexed) (key(item), i, item)]
    ..sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  for (final (i, entry) in indexed.indexed) {
    list[i] = entry.$3;
  }
}
