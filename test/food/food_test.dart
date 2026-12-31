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
              protein: const ProteinNeed.perKg(1.8),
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

  group('more carbs on training days', () {
    const targets = MacroTargets(kcal: 2500, protein: 160, fat: 80);
    MacroTargets on(bool training, int days, {MacroTargets of = targets}) =>
        of.cycled(isTraining: training, trainingDays: days, floor: 1700);

    test('the week keeps its energy, protein and fat stay', () {
      for (var days = 2; days <= 6; days++) {
        final work = on(true, days), rest = on(false, days);
        final week = work.kcal * days + rest.kcal * (7 - days);
        // Each is rounded to 10.
        expect(week, closeTo(2500 * 7, 35), reason: '$days');
        expect(work.kcal, greaterThan(2500), reason: '$days');
        expect((work.protein, work.fat), (160, 80));
        expect(rest.carbs, lessThan(work.carbs));
      }
      expect(on(true, 3).kcal, 2750);
      expect(on(false, 3).kcal, 2310);
    });

    test('a rest day never loses over 15%, whatever the plan', () {
      for (var days = 2; days <= 6; days++) {
        expect(on(false, days).kcal, greaterThanOrEqualTo(2120));
      }
      // Six days of a tenth more would leave the seventh with 1,000.
      expect(on(true, 6).kcal, 2560);
    });

    test('nor goes under the floor, or out of carbs', () {
      const low = MacroTargets(kcal: 1800, protein: 150, fat: 60);
      expect(on(false, 4, of: low).kcal, greaterThanOrEqualTo(1700));
      expect(on(true, 4, of: low).kcal, lessThanOrEqualTo(1880));
      const floor = MacroTargets(kcal: 1700, protein: 150, fat: 60);
      expect(on(false, 4, of: floor).kcal, 1700);
      expect(on(true, 4, of: floor).kcal, 1700);
      const noCarbs = MacroTargets(kcal: 2000, protein: 300, fat: 90);
      expect(on(false, 3, of: noCarbs).kcal, 2000);
    });
  });

  test('fibre: 14 g for each 1,000 kcal, 25 at least', () {
    expect(const MacroTargets(kcal: 1500, protein: 1, fat: 1).fiber, 25);
    expect(const MacroTargets(kcal: 2500, protein: 1, fat: 1).fiber, 35);
    final day = const Macros(fiber: 3, kcal: 10) * 2 + const Macros(fiber: 1);
    expect(day.fiber, 7);
    expect(Macros.fromMap(day.toMap()).fiber, 7);
    expect(Macros.fromMap(const {'kcal': 5}).fiber, 0);
    // European labels count 2 kcal for a gram of it.
    expect(const Macros.ofGrams(carbs: 10, fiber: 5).kcal, 50);
  });

  test('the meal an hour is for', () {
    expect(
      [
        for (final hour in [3, 7, 10, 11, 14, 15, 17, 18, 22, 23])
          MealSlot.at(hour).name,
      ],
      [
        'snacks', 'breakfast', 'breakfast', 'lunch', 'lunch', //
        'snacks', 'snacks', 'dinner', 'dinner', 'snacks',
      ],
    );
  });

  test(
    'a saved meal goes by the food as it is now, else by its own numbers',
    () {
      const own = Food(id: 7, name: 'Skyr', per: Macros(kcal: 60, protein: 11));
      final meal = SavedMeal(
        name: 'Breakfast',
        items: [
          MealItem.of(FoodEntry.of(own, 200, day: '2026-12-01', name: 'Skyr')),
          const MealItem(name: 'Coffee bar', macros: Macros(kcal: 90)),
        ],
      );
      expect(meal.macrosNow(const []).kcal, 210);
      const corrected = Food(id: 7, name: 'Skyr', per: Macros(kcal: 65));
      expect(meal.macrosNow(const [corrected]).kcal, 220);
      // Counted by the portion now: 200 of them would be a mistake.
      const portions = Food(id: 7, per: Macros(kcal: 90), perPortion: true);
      expect(meal.macrosNow(const [portions]).kcal, 210);
      final entries = meal.entries(
        day: '2026-12-30',
        slot: MealSlot.breakfast,
        times: 1.5,
        known: const [own],
      );
      expect([for (final e in entries) e.amount], [300, null]);
      expect([for (final e in entries) e.macros.kcal], [180, 135]);
      expect(entries.every((e) => e.slot == MealSlot.breakfast), isTrue);
    },
  );

  test('editing a meal item scales by live food when present, else by stored figures', () {
    const own = Food(
      id: 7,
      name: 'Skyr',
      per: Macros(kcal: 60, protein: 11, carbs: 4, fat: .2),
    );
    const updated = Food(
      id: 7,
      name: 'Skyr',
      per: Macros(kcal: 65, protein: 12, carbs: 4, fat: .2),
    );
    const bread = Food(
      id: 8,
      name: 'Bread',
      per: Macros(kcal: 250, protein: 8),
      perPortion: true,
    );

    final skyrItem = MealItem.ofFood(own, 200, name: 'Skyr');
    expect(skyrItem.backingFood(const [updated]), same(updated));
    final scaledLive = skyrItem.withAmount(300, const [updated]);
    expect(scaledLive.amount, 300);
    expect(scaledLive.macros.kcal, closeTo(195, .01));
    expect(scaledLive.macros.protein, closeTo(36, .01));

    // Backing food deleted: scales stored figures proportionally.
    expect(skyrItem.backingFood(const []), isNull);
    final scaledDeleted = skyrItem.withAmount(300, const []);
    expect((scaledDeleted.foodId, scaledDeleted.amount), (7, 300));
    expect(scaledDeleted.macros.kcal, closeTo(180, .01));
    expect(scaledDeleted.macros.protein, closeTo(33, .01));

    // Backing food switched from grams to portions: falls back to stored.
    const switched = Food(id: 7, per: Macros(kcal: 90), perPortion: true);
    expect(skyrItem.backingFood(const [switched]), isNull);
    expect(skyrItem.withAmount(100, const [switched]).macros.kcal, 60);

    // Portion-based item scales per portion.
    final breadItem = MealItem.ofFood(bread, 1, name: 'Bread');
    final moreBread = breadItem.withAmount(2.5, const [bread]);
    expect((moreBread.perPortion, moreBread.amount), (true, 2.5));
    expect(moreBread.macros.kcal, closeTo(625, .01));

    // Zero amount from a malformed backup does not divide by zero.
    const zero = MealItem(
      foodId: 99,
      name: 'Zero',
      amount: 0,
      macros: Macros(kcal: 50),
    );
    expect(zero.withAmount(100, const []).macros.kcal, 50);

    // Fixed-macros item has no backing food.
    const fixed = MealItem(name: 'Coffee', macros: Macros(kcal: 90));
    expect(fixed.backingFood(const [own]), isNull);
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
