import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/food/macros.dart';
import 'package:gym_app/food/protein_meals.dart';
import 'package:gym_app/models/food.dart';

FoodEntry _ate(double protein, [MealSlot? slot]) => FoodEntry(
  day: '2026-12-31',
  macros: Macros(kcal: 0, protein: protein, carbs: 0, fat: 0),
  slot: slot,
);

void main() {
  test('0.4 g a kg, to 5 g, between 20 and 40', () {
    int of(double kg, [double cm = 180]) =>
        proteinAMeal(heightCm: cm, weightKg: kg);
    expect(of(78), 30);
    expect(of(45, 160), 20);
    expect(of(40, 150), 20);
    // No more than the weight at BMI 25: 81 kg here.
    expect(of(140), 30);
    expect(of(125, 210), 40);
  });

  test('a meal in several entries is one, and nearly enough isn’t', () {
    final meals = ProteinMeals.of([
      _ate(18, MealSlot.lunch),
      _ate(11.6, MealSlot.lunch),
      _ate(60, MealSlot.dinner),
      _ate(29.4, MealSlot.breakfast),
    ], grams: 30);
    expect((meals.count, meals.isPartial), (2, false));
  });

  test('without a meal it is left out, and said when it is most of it', () {
    ProteinMeals of(double loose) =>
        ProteinMeals.of([_ate(loose), _ate(40, MealSlot.dinner)], grams: 30);
    expect((of(90).count, of(90).isPartial), (1, true));
    expect(of(40).isPartial, isFalse);
    final nothing = ProteinMeals.of(const [], grams: 30);
    expect((nothing.count, nothing.isPartial), (0, false));
  });
}
