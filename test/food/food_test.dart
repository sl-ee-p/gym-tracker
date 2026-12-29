import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_math.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/food/food_catalog.dart';
import 'package:gym_app/food/food_search.dart';
import 'package:gym_app/food/macros.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/food.dart';
import 'package:gym_app/screens/body/body_labels.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final it = lookupAppLocalizations(const Locale('it'));

  group('targets', () {
    test('the four always add up', () {
      const own = MacroTargets(kcal: 2300, protein: 150, fat: 70);
      expect(own.carbs, 268); // (2300 - 600 - 630) / 4 = 267.5
      const tight = MacroTargets(kcal: 1200, protein: 200, fat: 60);
      expect(tight.kcalForCarbs, isNegative);
      expect(tight.carbs, 0);
    });

    test('suggested ones keep fat between 20 and 35% and leave carbs', () {
      for (final sex in BodySex.values) {
        for (final goal in ForecastGoal.values) {
          for (final kg in [48.0, 70.0, 95.0, 140.0]) {
            final needs = EnergyNeeds.estimate(
              sex: sex,
              heightCm: 170,
              weightKg: kg,
              age: 40,
              trainingDays: 3,
              goal: goal,
            )!;
            final targets = MacroTargets.suggested(needs);
            final why = '$sex $goal $kg';
            expect(targets.kcal, needs.target, reason: why);
            expect(targets.protein, needs.protein, reason: why);
            expect(
              targets.fat * 9 / targets.kcal,
              inInclusiveRange(.2, .35),
              reason: why,
            );
            expect(targets.carbs, greaterThan(100), reason: why);
          }
        }
      }
    });
  });

  test('amounts are per 100 g, or per portion', () {
    const rice = Food(
      key: 'riceRaw',
      per: Macros(kcal: 365, protein: 7.1, carbs: 78.7, fat: .7),
    );
    expect(rice.of(80).kcal, closeTo(292, .01));
    const pie = Food(id: 1, per: Macros(kcal: 400), perPortion: true);
    expect(pie.of(1.5).kcal, 600);
    final entry = FoodEntry.of(rice, 80, day: '2026-12-28', name: 'Rice');
    expect(entry.withAmount(160).macros.kcal, closeTo(584, .01));
    expect(const Macros.ofGrams(protein: 10, carbs: 20, fat: 10).kcal, 210);
  });

  group('the common foods', () {
    test('have a key, a name in both languages and an amount', () {
      expect({for (final food in foodCatalog) food.key}.length, 232);
      for (final l10n in [en, it]) {
        final names = {for (final food in foodCatalog) food.label(l10n)};
        expect(names, hasLength(foodCatalog.length));
        expect(names, isNot(contains(l10n.foodNumbers)));
      }
      expect(foodCatalog.every((food) => food.usual > 0), isTrue);
    });

    test('hold what their energy says', () {
      for (final food in foodCatalog) {
        final per = food.per;
        final reason = '${food.key}';
        expect(
          per.protein + per.carbs + per.fat,
          lessThan(101),
          reason: reason,
        );
        expect(per.kcal, lessThanOrEqualTo(900), reason: reason);
        // Alcohol and the fibre of seeds have energy of their own.
        if (['wineRed', 'wineWhite', 'chia', 'flax'].contains(food.key)) {
          continue;
        }
        final grams = Macros.ofGrams(
          protein: per.protein,
          carbs: per.carbs,
          fat: per.fat,
        );
        expect(per.kcal, closeTo(grams.kcal, 55), reason: reason);
      }
    });
  });

  group('search', () {
    List<String> find(AppLocalizations l10n, String query) => [
      for (final food in FoodIndex(
        foodCatalog,
        (food) => food.label(l10n),
      ).search(query))
        food.key!,
    ];

    test('finds words in any order, without accents or capitals', () {
      expect(find(it, 'POLLO petto').take(2), [
        'chickenBreastRaw',
        'chickenBreastCooked',
      ]);
      expect(find(it, 'caffe'), ['espresso']);
      expect(find(it, 'olio oliva'), ['oliveOil']);
      expect(find(en, 'eggplant'), ['aubergine']);
    });

    test('puts names that start with it first', () {
      expect(find(it, 'olio').first, 'oliveOil');
      expect(find(it, 'riso').take(2), ['riceRaw', 'riceCooked']);
      expect(find(en, 'rice'), isNot(contains('ricotta')));
    });

    test('what was typed goes before its stem', () {
      final fish = find(it, 'pesce');
      expect(fish.first, 'swordfishRaw');
      expect(fish.indexOf('fishFingers'), isNonNegative);
    });

    test('takes singular for plural', () {
      expect(find(it, 'uova').first, 'egg');
      expect(find(it, 'mele').first, 'apple');
      expect(find(it, 'pomodoro'), contains('tomato'));
      expect(find(en, 'eggs').first, 'egg');
      expect(find(en, 'potato'), contains('potatoRaw'));
    });

    test('finds nothing for nonsense and everything for nothing', () {
      expect(find(en, 'xyzzy'), isEmpty);
      expect(find(en, '  '), hasLength(foodCatalog.length));
    });
  });
}
