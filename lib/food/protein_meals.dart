/// The day's meals with enough protein to count for muscle. Pure Dart; the
/// reasons are in `docs/BODY.md` § 4.
library;

import '../body/body_math.dart';
import '../models/food.dart';

/// Grams a kg in each of four meals make the 1.6 a day (Schoenfeld and Aragon
/// 2018).
const _perMeal = ProteinNeed.perKg(.4);

/// The protein that makes a meal count, to 5 g and between 20 and 40.
int proteinAMeal({required double heightCm, required double weightKg}) =>
    _perMeal.gramsFor(heightCm: heightCm, weightKg: weightKg).clamp(20, 40);

/// How many meals of a day have it.
class ProteinMeals {
  const ProteinMeals({required this.count, required this.isPartial});

  final int count;

  /// Most of the day's protein was logged without a meal, which leaves it out.
  final bool isPartial;

  /// A meal logged in several entries is one.
  static ProteinMeals of(Iterable<FoodEntry> entries, {required int grams}) {
    final bySlot = <MealSlot, double>{};
    var loose = 0.0, all = 0.0;
    for (final entry in entries) {
      final protein = entry.macros.protein;
      all += protein;
      if (entry.slot case final slot?) {
        bySlot[slot] = (bySlot[slot] ?? 0) + protein;
      } else {
        loose += protein;
      }
    }
    return ProteinMeals(
      // By the grams on show: 29.6 reads 30.
      count: bySlot.values.where((g) => g.round() >= grams).length,
      isPartial: loose > all / 2,
    );
  }
}
