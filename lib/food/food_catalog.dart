// Written by tool/foods/make_foods.py from USDA FoodData Central, SR Legacy
// (public domain). Don't edit: change tool/foods/foods.csv and run it.

import '../models/food.dart';
import 'macros.dart';

/// The common foods that come with the app, per 100 g.
const foodCatalog = <Food>[
  // Chicken, broiler or fryers, breast, skinless, boneless, meat only, raw
  Food(
    key: 'chickenBreastRaw',
    per: Macros(kcal: 120, protein: 22.5, carbs: 0, fat: 2.6),
    usual: 150,
  ),
  // Chicken, broilers or fryers, breast, meat only, cooked, roasted
  Food(
    key: 'chickenBreastCooked',
    per: Macros(kcal: 165, protein: 31, carbs: 0, fat: 3.6),
    usual: 120,
  ),
  // Chicken, broilers or fryers, dark meat, thigh, meat only, raw
  Food(
    key: 'chickenThighRaw',
    per: Macros(kcal: 121, protein: 19.7, carbs: 0, fat: 4.1),
    usual: 150,
  ),
  // Chicken, broilers or fryers, thigh, meat only, cooked, roasted
  Food(
    key: 'chickenThighCooked',
    per: Macros(kcal: 179, protein: 24.8, carbs: 0, fat: 8.2),
    usual: 120,
  ),
  // Chicken, broilers or fryers, dark meat, drumstick, meat only, raw
  Food(
    key: 'chickenDrumstickRaw',
    per: Macros(kcal: 116, protein: 19.4, carbs: 0, fat: 3.7),
    usual: 150,
  ),
  // Chicken, liver, all classes, raw
  Food(
    key: 'chickenLiverRaw',
    per: Macros(kcal: 119, protein: 16.9, carbs: 0.7, fat: 4.8),
    usual: 100,
  ),
  // Turkey, whole, breast, meat only, raw
  Food(
    key: 'turkeyBreastRaw',
    per: Macros(kcal: 114, protein: 23.7, carbs: 0.1, fat: 1.5),
    usual: 150,
  ),
  // Turkey, whole, breast, meat only, cooked, roasted
  Food(
    key: 'turkeyBreastCooked',
    per: Macros(kcal: 147, protein: 30.1, carbs: 0, fat: 2.1),
    usual: 120,
  ),
  // Turkey breast, sliced, prepackaged
  Food(
    key: 'turkeySliced',
    per: Macros(kcal: 106, protein: 14.8, carbs: 2.2, fat: 3.8),
    usual: 50,
  ),
  // Beef, ground, 95% lean meat / 5% fat, raw
  Food(
    key: 'beefMince5Raw',
    per: Macros(kcal: 137, protein: 21.4, carbs: 0, fat: 5),
    usual: 150,
  ),
  // Beef, ground, 90% lean meat / 10% fat, raw
  Food(
    key: 'beefMince10Raw',
    per: Macros(kcal: 176, protein: 20, carbs: 0, fat: 10),
    usual: 150,
  ),
  // Beef, ground, 85% lean meat / 15% fat, raw (Includes foods for USDA's Food Distribution Program)
  Food(
    key: 'beefMince15Raw',
    per: Macros(kcal: 215, protein: 18.6, carbs: 0, fat: 15),
    usual: 150,
  ),
  // Beef, ground, 90% lean meat / 10% fat, patty, cooked, broiled
  Food(
    key: 'beefMince10Cooked',
    per: Macros(kcal: 217, protein: 26.1, carbs: 0, fat: 11.8),
    usual: 120,
  ),
  // Beef, top sirloin, steak, separable lean only, trimmed to 1/8" fat, all grades, raw
  Food(
    key: 'beefSteakRaw',
    per: Macros(kcal: 131, protein: 22.1, carbs: 0, fat: 4.1),
    usual: 200,
  ),
  // Beef, top sirloin, steak, separable lean only, trimmed to 0" fat, all grades, cooked, broiled
  Food(
    key: 'beefSteakCooked',
    per: Macros(kcal: 183, protein: 30.6, carbs: 0, fat: 5.8),
    usual: 150,
  ),
  // Beef, tenderloin, steak, separable lean only, trimmed to 1/8" fat, all grades, raw
  Food(
    key: 'beefFilletRaw',
    per: Macros(kcal: 153, protein: 22.1, carbs: 0, fat: 6.5),
    usual: 200,
  ),
  // Beef, variety meats and by-products, liver, raw
  Food(
    key: 'beefLiverRaw',
    per: Macros(kcal: 135, protein: 20.4, carbs: 3.9, fat: 3.6),
    usual: 120,
  ),
  // Veal, loin, separable lean only, raw
  Food(
    key: 'vealRaw',
    per: Macros(kcal: 114, protein: 21.9, carbs: 0, fat: 2.9),
    usual: 150,
  ),
  // Pork, fresh, loin, top loin (chops), boneless, separable lean only, raw
  Food(
    key: 'porkLoinRaw',
    per: Macros(kcal: 127, protein: 22.4, carbs: 0, fat: 3.4),
    usual: 150,
  ),
  // Pork, fresh, loin, top loin (chops), boneless, separable lean only, cooked, broiled
  Food(
    key: 'porkLoinCooked',
    per: Macros(kcal: 173, protein: 27.6, carbs: 0, fat: 6.1),
    usual: 120,
  ),
  // Pork, fresh, loin, tenderloin, separable lean only, raw
  Food(
    key: 'porkFilletRaw',
    per: Macros(kcal: 109, protein: 20.9, carbs: 0, fat: 2.2),
    usual: 150,
  ),
  // Lamb, loin, separable lean only, trimmed to 1/4" fat, choice, raw
  Food(
    key: 'lambRaw',
    per: Macros(kcal: 143, protein: 20.9, carbs: 0, fat: 5.9),
    usual: 150,
  ),
  // Game meat, horse, raw
  Food(
    key: 'horseRaw',
    per: Macros(kcal: 133, protein: 21.4, carbs: 0, fat: 4.6),
    usual: 150,
  ),
  // Game meat, rabbit, domesticated, composite of cuts, raw
  Food(
    key: 'rabbitRaw',
    per: Macros(kcal: 136, protein: 20.1, carbs: 0, fat: 5.5),
    usual: 150,
  ),
  // Sausage, Italian, pork, mild, raw
  Food(
    key: 'sausageRaw',
    per: Macros(kcal: 290, protein: 13.9, carbs: 3, fat: 24.3),
    usual: 100,
  ),
  // Frankfurter, meat
  Food(
    key: 'hotDog',
    per: Macros(kcal: 290, protein: 10.3, carbs: 4.2, fat: 25.8),
    usual: 50,
  ),
  // Ham, sliced, regular (approximately 11% fat)
  Food(
    key: 'hamCooked',
    per: Macros(kcal: 164, protein: 16.6, carbs: 2.3, fat: 8.8, fiber: 1.3),
    usual: 50,
  ),
  // Beef, cured, dried
  Food(
    key: 'driedBeef',
    per: Macros(kcal: 153, protein: 31.1, carbs: 2.8, fat: 1.9),
    usual: 50,
  ),
  // Salami, Italian, pork
  Food(
    key: 'salami',
    per: Macros(kcal: 425, protein: 21.7, carbs: 1.2, fat: 37),
    usual: 30,
  ),
  // Mortadella, beef, pork
  Food(
    key: 'mortadella',
    per: Macros(kcal: 311, protein: 16.4, carbs: 3, fat: 25.4),
    usual: 40,
  ),
  // Pork, cured, bacon, pre-sliced, cooked, pan-fried
  Food(
    key: 'baconCooked',
    per: Macros(kcal: 468, protein: 33.9, carbs: 1.7, fat: 35.1),
    usual: 20,
  ),
  // Fish, salmon, Atlantic, farmed, raw
  Food(
    key: 'salmonRaw',
    per: Macros(kcal: 208, protein: 20.4, carbs: 0, fat: 13.4),
    usual: 150,
  ),
  // Fish, salmon, Atlantic, farmed, cooked, dry heat
  Food(
    key: 'salmonCooked',
    per: Macros(kcal: 206, protein: 22.1, carbs: 0, fat: 12.3),
    usual: 130,
  ),
  // Fish, salmon, chinook, smoked, (lox), regular
  Food(
    key: 'salmonSmoked',
    per: Macros(kcal: 117, protein: 18.3, carbs: 0, fat: 4.3),
    usual: 50,
  ),
  // Fish, tuna, light, canned in water, drained solids (Includes foods for USDA's Food Distribution Program)
  Food(
    key: 'tunaWater',
    per: Macros(kcal: 86, protein: 19.4, carbs: 0, fat: 1),
    usual: 80,
  ),
  // Fish, tuna, light, canned in oil, drained solids
  Food(
    key: 'tunaOil',
    per: Macros(kcal: 198, protein: 29.1, carbs: 0, fat: 8.2),
    usual: 80,
  ),
  // Fish, tuna, fresh, yellowfin, raw
  Food(
    key: 'tunaRaw',
    per: Macros(kcal: 109, protein: 24.4, carbs: 0, fat: 0.5),
    usual: 150,
  ),
  // Fish, cod, Atlantic, raw
  Food(
    key: 'codRaw',
    per: Macros(kcal: 82, protein: 17.8, carbs: 0, fat: 0.7),
    usual: 150,
  ),
  // Fish, cod, Atlantic, cooked, dry heat
  Food(
    key: 'codCooked',
    per: Macros(kcal: 105, protein: 22.8, carbs: 0, fat: 0.9),
    usual: 130,
  ),
  // Fish, sea bass, mixed species, raw
  Food(
    key: 'seaBassRaw',
    per: Macros(kcal: 97, protein: 18.4, carbs: 0, fat: 2),
    usual: 150,
  ),
  // Fish, trout, rainbow, farmed, raw
  Food(
    key: 'troutRaw',
    per: Macros(kcal: 141, protein: 19.9, carbs: 0, fat: 6.2),
    usual: 150,
  ),
  // Fish, swordfish, raw
  Food(
    key: 'swordfishRaw',
    per: Macros(kcal: 144, protein: 19.7, carbs: 0, fat: 6.7),
    usual: 150,
  ),
  // Fish, tilapia, raw
  Food(
    key: 'tilapiaRaw',
    per: Macros(kcal: 96, protein: 20.1, carbs: 0, fat: 1.7),
    usual: 150,
  ),
  // Fish, mackerel, Atlantic, raw
  Food(
    key: 'mackerelRaw',
    per: Macros(kcal: 205, protein: 18.6, carbs: 0, fat: 13.9),
    usual: 150,
  ),
  // Fish, sardine, Atlantic, canned in oil, drained solids with bone
  Food(
    key: 'sardinesOil',
    per: Macros(kcal: 208, protein: 24.6, carbs: 0, fat: 11.4),
    usual: 60,
  ),
  // Fish, anchovy, european, canned in oil, drained solids
  Food(
    key: 'anchoviesOil',
    per: Macros(kcal: 210, protein: 28.9, carbs: 0, fat: 9.7),
    usual: 15,
  ),
  // Crustaceans, shrimp, raw
  Food(
    key: 'prawnsRaw',
    per: Macros(kcal: 85, protein: 20.1, carbs: 0, fat: 0.5),
    usual: 150,
  ),
  // Mollusks, squid, mixed species, raw
  Food(
    key: 'squidRaw',
    per: Macros(kcal: 92, protein: 15.6, carbs: 3.1, fat: 1.4),
    usual: 150,
  ),
  // Mollusks, octopus, common, raw
  Food(
    key: 'octopusRaw',
    per: Macros(kcal: 82, protein: 14.9, carbs: 2.2, fat: 1),
    usual: 150,
  ),
  // Mollusks, mussel, blue, raw
  Food(
    key: 'musselsRaw',
    per: Macros(kcal: 86, protein: 11.9, carbs: 3.7, fat: 2.2),
    usual: 150,
  ),
  // Fish, fish sticks, frozen, prepared
  Food(
    key: 'fishFingers',
    per: Macros(kcal: 277, protein: 11, carbs: 20.2, fat: 16.2, fiber: 1.5),
    usual: 100,
  ),
  // Egg, whole, raw, fresh
  Food(
    key: 'egg',
    per: Macros(kcal: 143, protein: 12.6, carbs: 0.7, fat: 9.5),
    usual: 50,
    piece: 50,
  ),
  // Egg, white, raw, fresh
  Food(
    key: 'eggWhite',
    per: Macros(kcal: 52, protein: 10.9, carbs: 0.7, fat: 0.2),
    usual: 33,
    piece: 33,
  ),
  // Egg, yolk, raw, fresh
  Food(
    key: 'eggYolk',
    per: Macros(kcal: 322, protein: 15.9, carbs: 3.6, fat: 26.5),
    usual: 17,
    piece: 17,
  ),
  // Milk, whole, 3.25% milkfat, with added vitamin D
  Food(
    key: 'milkWhole',
    per: Macros(kcal: 61, protein: 3.1, carbs: 4.8, fat: 3.2),
    usual: 200,
  ),
  // Milk, reduced fat, fluid, 2% milkfat, with added vitamin A and vitamin D
  Food(
    key: 'milkSemi',
    per: Macros(kcal: 50, protein: 3.3, carbs: 4.8, fat: 2),
    usual: 200,
  ),
  // Milk, nonfat, fluid, with added vitamin A and vitamin D (fat free or skim)
  Food(
    key: 'milkSkimmed',
    per: Macros(kcal: 34, protein: 3.4, carbs: 5, fat: 0.1),
    usual: 200,
  ),
  // Yogurt, Greek, plain, nonfat (Includes foods for USDA's Food Distribution Program)
  Food(
    key: 'yogurtGreek0',
    per: Macros(kcal: 59, protein: 10.2, carbs: 3.6, fat: 0.4),
    usual: 170,
  ),
  // Yogurt, Greek, plain, whole milk
  Food(
    key: 'yogurtGreek5',
    per: Macros(kcal: 97, protein: 9, carbs: 4, fat: 5),
    usual: 170,
  ),
  // Yogurt, plain, whole milk
  Food(
    key: 'yogurtWhole',
    per: Macros(kcal: 61, protein: 3.5, carbs: 4.7, fat: 3.2),
    usual: 125,
  ),
  // Yogurt, plain, skim milk
  Food(
    key: 'yogurtLow',
    per: Macros(kcal: 56, protein: 5.7, carbs: 7.7, fat: 0.2),
    usual: 125,
  ),
  // Yogurt, fruit, low fat,9 g protein/8 oz
  Food(
    key: 'yogurtFruit',
    per: Macros(kcal: 99, protein: 4, carbs: 18.6, fat: 1.1),
    usual: 125,
  ),
  // Kefir, lowfat, plain, LIFEWAY
  Food(
    key: 'kefir',
    per: Macros(kcal: 43, protein: 3.8, carbs: 4.8, fat: 1),
    usual: 200,
  ),
  // Cheese, cottage, creamed, large or small curd
  Food(
    key: 'cottageCheese',
    per: Macros(kcal: 98, protein: 11.1, carbs: 3.4, fat: 4.3),
    usual: 100,
  ),
  // Cheese, ricotta, whole milk
  Food(
    key: 'ricotta',
    per: Macros(kcal: 150, protein: 7.5, carbs: 7.3, fat: 10.2),
    usual: 100,
  ),
  // Cheese, mozzarella, whole milk
  Food(
    key: 'mozzarella',
    per: Macros(kcal: 299, protein: 22.2, carbs: 2.4, fat: 22.1),
    usual: 125,
  ),
  // Cheese, parmesan, hard
  Food(
    key: 'parmesan',
    per: Macros(kcal: 392, protein: 35.8, carbs: 3.2, fat: 25),
    usual: 20,
  ),
  // Cheese, romano
  Food(
    key: 'pecorino',
    per: Macros(kcal: 387, protein: 31.8, carbs: 3.6, fat: 26.9),
    usual: 20,
  ),
  // Cheese, feta
  Food(
    key: 'feta',
    per: Macros(kcal: 265, protein: 14.2, carbs: 3.9, fat: 21.5),
    usual: 50,
  ),
  // Cheese, gouda
  Food(
    key: 'gouda',
    per: Macros(kcal: 356, protein: 24.9, carbs: 2.2, fat: 27.4),
    usual: 30,
  ),
  // Cheese, cheddar (Includes foods for USDA's Food Distribution Program)
  Food(
    key: 'cheddar',
    per: Macros(kcal: 403, protein: 22.9, carbs: 3.4, fat: 33.3),
    usual: 30,
  ),
  // Cheese, swiss
  Food(
    key: 'swissCheese',
    per: Macros(kcal: 393, protein: 27, carbs: 1.4, fat: 31),
    usual: 30,
  ),
  // Cheese, provolone
  Food(
    key: 'provolone',
    per: Macros(kcal: 351, protein: 25.6, carbs: 2.1, fat: 26.6),
    usual: 30,
  ),
  // Cheese, fontina
  Food(
    key: 'fontina',
    per: Macros(kcal: 389, protein: 25.6, carbs: 1.6, fat: 31.1),
    usual: 30,
  ),
  // Cheese, brie
  Food(
    key: 'brie',
    per: Macros(kcal: 334, protein: 20.8, carbs: 0.5, fat: 27.7),
    usual: 30,
  ),
  // Cheese, blue
  Food(
    key: 'blueCheese',
    per: Macros(kcal: 353, protein: 21.4, carbs: 2.3, fat: 28.7),
    usual: 30,
  ),
  // Cheese, goat, soft type
  Food(
    key: 'goatCheese',
    per: Macros(kcal: 264, protein: 18.5, carbs: 0, fat: 21.1),
    usual: 50,
  ),
  // Cheese, cream
  Food(
    key: 'creamCheese',
    per: Macros(kcal: 350, protein: 6.2, carbs: 5.5, fat: 34.4),
    usual: 30,
  ),
  // Cream, fluid, heavy whipping
  Food(
    key: 'cream',
    per: Macros(kcal: 340, protein: 2.8, carbs: 2.8, fat: 36.1),
    usual: 30,
  ),
  // Butter, without salt
  Food(
    key: 'butter',
    per: Macros(kcal: 717, protein: 0.8, carbs: 0.1, fat: 81.1),
    usual: 10,
  ),
  // Beverages, Protein powder whey based
  Food(
    key: 'wheyProtein',
    per: Macros(kcal: 352, protein: 78.1, carbs: 3.1, fat: 1.6, fiber: 3.1),
    usual: 30,
  ),
  // Soy protein isolate
  Food(
    key: 'soyProtein',
    per: Macros(kcal: 335, protein: 88.3, carbs: 0, fat: 3.4),
    usual: 30,
  ),
  // HOUSE FOODS Premium Firm Tofu
  Food(
    key: 'tofu',
    per: Macros(kcal: 85, protein: 10.9, carbs: 0.1, fat: 4.2, fiber: 0.9),
    usual: 125,
  ),
  // Tempeh
  Food(
    key: 'tempeh',
    per: Macros(kcal: 192, protein: 20.3, carbs: 7.6, fat: 10.8),
    usual: 100,
  ),
  // Soymilk (all flavors), unsweetened, with added calcium, vitamins A and D
  Food(
    key: 'soyMilk',
    per: Macros(kcal: 33, protein: 2.9, carbs: 1.2, fat: 1.6, fiber: 0.5),
    usual: 200,
  ),
  // Beverages, almond milk, unsweetened, shelf stable
  Food(
    key: 'almondMilk',
    per: Macros(kcal: 15, protein: 0.4, carbs: 1.1, fat: 1, fiber: 0.2),
    usual: 200,
  ),
  // Rice, white, long-grain, regular, raw, unenriched
  Food(
    key: 'riceRaw',
    per: Macros(kcal: 365, protein: 7.1, carbs: 78.7, fat: 0.7, fiber: 1.3),
    usual: 80,
  ),
  // Rice, white, long-grain, regular, unenriched, cooked without salt
  Food(
    key: 'riceCooked',
    per: Macros(kcal: 130, protein: 2.7, carbs: 27.8, fat: 0.3, fiber: 0.4),
    usual: 200,
  ),
  // Rice, brown, long-grain, raw (Includes foods for USDA's Food Distribution Program)
  Food(
    key: 'riceBrownRaw',
    per: Macros(kcal: 367, protein: 7.5, carbs: 72.7, fat: 3.2, fiber: 3.6),
    usual: 80,
  ),
  // Rice, brown, long-grain, cooked (Includes foods for USDA's Food Distribution Program)
  Food(
    key: 'riceBrownCooked',
    per: Macros(kcal: 123, protein: 2.7, carbs: 24, fat: 1, fiber: 1.6),
    usual: 200,
  ),
  // Pasta, dry, enriched
  Food(
    key: 'pastaRaw',
    per: Macros(kcal: 371, protein: 13, carbs: 71.5, fat: 1.5, fiber: 3.2),
    usual: 80,
  ),
  // Pasta, cooked, enriched, without added salt
  Food(
    key: 'pastaCooked',
    per: Macros(kcal: 158, protein: 5.8, carbs: 29.1, fat: 0.9, fiber: 1.8),
    usual: 200,
  ),
  // Pasta, whole-wheat, dry (Includes foods for USDA's Food Distribution Program)
  Food(
    key: 'pastaWholeRaw',
    per: Macros(kcal: 352, protein: 13.9, carbs: 64.2, fat: 2.9, fiber: 9.2),
    usual: 80,
  ),
  // Pasta, whole-wheat, cooked (Includes foods for USDA's Food Distribution Program)
  Food(
    key: 'pastaWholeCooked',
    per: Macros(kcal: 149, protein: 6, carbs: 26.2, fat: 1.7, fiber: 3.9),
    usual: 200,
  ),
  // Noodles, egg, dry, unenriched
  Food(
    key: 'eggPastaRaw',
    per: Macros(kcal: 384, protein: 14.2, carbs: 68, fat: 4.4, fiber: 3.3),
    usual: 80,
  ),
  // Rice noodles, cooked
  Food(
    key: 'riceNoodlesCooked',
    per: Macros(kcal: 108, protein: 1.8, carbs: 23, fat: 0.2, fiber: 1),
    usual: 200,
  ),
  // Couscous, dry
  Food(
    key: 'couscousRaw',
    per: Macros(kcal: 376, protein: 12.8, carbs: 72.4, fat: 0.6, fiber: 5),
    usual: 70,
  ),
  // Couscous, cooked
  Food(
    key: 'couscousCooked',
    per: Macros(kcal: 112, protein: 3.8, carbs: 21.8, fat: 0.2, fiber: 1.4),
    usual: 180,
  ),
  // Bulgur, dry
  Food(
    key: 'bulgurRaw',
    per: Macros(kcal: 342, protein: 12.3, carbs: 63.4, fat: 1.3, fiber: 12.5),
    usual: 70,
  ),
  // Quinoa, uncooked
  Food(
    key: 'quinoaRaw',
    per: Macros(kcal: 368, protein: 14.1, carbs: 57.2, fat: 6.1, fiber: 7),
    usual: 70,
  ),
  // Quinoa, cooked
  Food(
    key: 'quinoaCooked',
    per: Macros(kcal: 120, protein: 4.4, carbs: 18.5, fat: 1.9, fiber: 2.8),
    usual: 180,
  ),
  // Barley, pearled, raw
  Food(
    key: 'barleyRaw',
    per: Macros(kcal: 352, protein: 9.9, carbs: 62.1, fat: 1.2, fiber: 15.6),
    usual: 70,
  ),
  // Spelt, uncooked
  Food(
    key: 'speltRaw',
    per: Macros(kcal: 338, protein: 14.6, carbs: 59.5, fat: 2.4, fiber: 10.7),
    usual: 70,
  ),
  // Cornmeal, degermed, enriched, white
  Food(
    key: 'cornmeal',
    per: Macros(kcal: 370, protein: 7.1, carbs: 75.5, fat: 1.8, fiber: 3.9),
    usual: 70,
  ),
  // Cereals, oats, regular and quick, not fortified, dry
  Food(
    key: 'oats',
    per: Macros(kcal: 379, protein: 13.2, carbs: 57.6, fat: 6.5, fiber: 10.1),
    usual: 50,
  ),
  // Cereals ready-to-eat, RALSTON Corn Flakes
  Food(
    key: 'cornFlakes',
    per: Macros(kcal: 384, protein: 5.9, carbs: 85.3, fat: 0.9, fiber: 2.7),
    usual: 30,
  ),
  // Cereals ready-to-eat, granola, homemade
  Food(
    key: 'granola',
    per: Macros(kcal: 489, protein: 13.7, carbs: 45, fat: 24.3, fiber: 8.9),
    usual: 50,
  ),
  // Wheat flour, white, all-purpose, unenriched
  Food(
    key: 'flourWhite',
    per: Macros(kcal: 364, protein: 10.3, carbs: 73.6, fat: 1, fiber: 2.7),
    usual: 100,
  ),
  // Wheat flour, whole-grain, soft wheat
  Food(
    key: 'flourWhole',
    per: Macros(kcal: 332, protein: 9.6, carbs: 61.4, fat: 1.9, fiber: 13.1),
    usual: 100,
  ),
  // Bread, Italian
  Food(
    key: 'breadWhite',
    per: Macros(kcal: 259, protein: 9.5, carbs: 46, fat: 2.7, fiber: 2.1),
    usual: 60,
  ),
  // Bread, whole-wheat, commercially prepared
  Food(
    key: 'breadWhole',
    per: Macros(kcal: 252, protein: 12.4, carbs: 36.7, fat: 3.5, fiber: 6),
    usual: 60,
  ),
  // Bread, rye
  Food(
    key: 'breadRye',
    per: Macros(kcal: 259, protein: 8.5, carbs: 42.5, fat: 3.3, fiber: 5.8),
    usual: 60,
  ),
  // Bread, pita, white, unenriched
  Food(
    key: 'pita',
    per: Macros(kcal: 275, protein: 9.1, carbs: 53.5, fat: 1.2, fiber: 2.2),
    usual: 60,
  ),
  // Focaccia, Italian flatbread, plain
  Food(
    key: 'focaccia',
    per: Macros(kcal: 249, protein: 8.8, carbs: 34, fat: 7.9, fiber: 1.8),
    usual: 80,
  ),
  // Tortillas, ready-to-bake or -fry, flour, refrigerated
  Food(
    key: 'tortillaWheat',
    per: Macros(kcal: 306, protein: 8.2, carbs: 45.9, fat: 8, fiber: 3.5),
    usual: 50,
  ),
  // Crackers, rusk toast
  Food(
    key: 'rusks',
    per: Macros(kcal: 407, protein: 13.5, carbs: 72.3, fat: 7.2),
    usual: 30,
  ),
  // Bread, sticks, plain
  Food(
    key: 'breadsticks',
    per: Macros(kcal: 412, protein: 12, carbs: 65.4, fat: 9.5, fiber: 3),
    usual: 30,
  ),
  // Crackers, saltines (includes oyster, soda, soup)
  Food(
    key: 'crackers',
    per: Macros(kcal: 418, protein: 9.5, carbs: 71.2, fat: 8.6, fiber: 2.8),
    usual: 30,
  ),
  // Snacks, rice cakes, brown rice, plain, unsalted
  Food(
    key: 'riceCakes',
    per: Macros(kcal: 387, protein: 8.2, carbs: 77.3, fat: 2.8, fiber: 4.2),
    usual: 9,
    piece: 9,
  ),
  // Fast Food, Pizza Chain, 14" pizza, cheese topping, regular crust
  Food(
    key: 'pizza',
    per: Macros(kcal: 266, protein: 11.4, carbs: 31, fat: 9.7, fiber: 2.3),
    usual: 300,
  ),
  // Potatoes, flesh and skin, raw
  Food(
    key: 'potatoRaw',
    per: Macros(kcal: 77, protein: 2, carbs: 15.4, fat: 0.1, fiber: 2.1),
    usual: 200,
  ),
  // Potatoes, boiled, cooked without skin, flesh, without salt
  Food(
    key: 'potatoBoiled',
    per: Macros(kcal: 86, protein: 1.7, carbs: 18.2, fat: 0.1, fiber: 1.8),
    usual: 200,
  ),
  // Potatoes, baked, flesh, without salt
  Food(
    key: 'potatoBaked',
    per: Macros(kcal: 93, protein: 2, carbs: 20.1, fat: 0.1, fiber: 1.5),
    usual: 200,
  ),
  // Fast foods, potato, french fried in vegetable oil
  Food(
    key: 'fries',
    per: Macros(kcal: 312, protein: 3.4, carbs: 37.6, fat: 14.7, fiber: 3.8),
    usual: 100,
  ),
  // Sweet potato, raw, unprepared (Includes foods for USDA's Food Distribution Program)
  Food(
    key: 'sweetPotatoRaw',
    per: Macros(kcal: 86, protein: 1.6, carbs: 17.1, fat: 0.1, fiber: 3),
    usual: 200,
  ),
  // Sweet potato, cooked, baked in skin, flesh, without salt
  Food(
    key: 'sweetPotatoCooked',
    per: Macros(kcal: 90, protein: 2, carbs: 17.4, fat: 0.1, fiber: 3.3),
    usual: 200,
  ),
  // Lentils, raw
  Food(
    key: 'lentilsRaw',
    per: Macros(kcal: 352, protein: 24.6, carbs: 52.7, fat: 1.1, fiber: 10.7),
    usual: 60,
  ),
  // Lentils, mature seeds, cooked, boiled, without salt
  Food(
    key: 'lentilsCooked',
    per: Macros(kcal: 116, protein: 9, carbs: 12.2, fat: 0.4, fiber: 7.9),
    usual: 150,
  ),
  // Chickpeas (garbanzo beans, bengal gram), mature seeds, raw
  Food(
    key: 'chickpeasRaw',
    per: Macros(kcal: 378, protein: 20.5, carbs: 50.8, fat: 6, fiber: 12.2),
    usual: 60,
  ),
  // Chickpeas (garbanzo beans, bengal gram), mature seeds, canned, drained solids
  Food(
    key: 'chickpeasTin',
    per: Macros(kcal: 139, protein: 7, carbs: 16.1, fat: 2.8, fiber: 6.4),
    usual: 150,
  ),
  // Beans, kidney, red, mature seeds, canned, drained solids
  Food(
    key: 'beansTin',
    per: Macros(kcal: 124, protein: 8, carbs: 16, fat: 1.1, fiber: 5.5),
    usual: 150,
  ),
  // Beans, black, mature seeds, cooked, boiled, without salt
  Food(
    key: 'blackBeansCooked',
    per: Macros(kcal: 132, protein: 8.9, carbs: 15, fat: 0.5, fiber: 8.7),
    usual: 150,
  ),
  // Peas, green, frozen, unprepared (Includes foods for USDA's Food Distribution Program)
  Food(
    key: 'peasFrozen',
    per: Macros(kcal: 77, protein: 5.2, carbs: 9.1, fat: 0.4, fiber: 4.5),
    usual: 150,
  ),
  // Broadbeans, immature seeds, raw
  Food(
    key: 'broadBeans',
    per: Macros(kcal: 72, protein: 5.6, carbs: 7.5, fat: 0.6, fiber: 4.2),
    usual: 150,
  ),
  // Edamame, frozen, prepared
  Food(
    key: 'edamame',
    per: Macros(kcal: 121, protein: 11.9, carbs: 3.7, fat: 5.2, fiber: 5.2),
    usual: 100,
  ),
  // Lupins, mature seeds, cooked, boiled, without salt
  Food(
    key: 'lupins',
    per: Macros(kcal: 119, protein: 15.6, carbs: 7.1, fat: 2.9, fiber: 2.8),
    usual: 60,
  ),
  // Hummus, commercial
  Food(
    key: 'hummus',
    per: Macros(kcal: 237, protein: 7.8, carbs: 9.5, fat: 17.8, fiber: 5.5),
    usual: 50,
  ),
  // Apples, raw, with skin (Includes foods for USDA's Food Distribution Program)
  Food(
    key: 'apple',
    per: Macros(kcal: 52, protein: 0.3, carbs: 11.4, fat: 0.2, fiber: 2.4),
    usual: 182,
    piece: 182,
  ),
  // Bananas, raw
  Food(
    key: 'banana',
    per: Macros(kcal: 89, protein: 1.1, carbs: 20.2, fat: 0.3, fiber: 2.6),
    usual: 118,
    piece: 118,
  ),
  // Oranges, raw, all commercial varieties
  Food(
    key: 'orange',
    per: Macros(kcal: 47, protein: 0.9, carbs: 9.3, fat: 0.1, fiber: 2.4),
    usual: 131,
    piece: 131,
  ),
  // Tangerines, (mandarin oranges), raw
  Food(
    key: 'tangerine',
    per: Macros(kcal: 53, protein: 0.8, carbs: 11.5, fat: 0.3, fiber: 1.8),
    usual: 88,
    piece: 88,
  ),
  // Pears, raw
  Food(
    key: 'pear',
    per: Macros(kcal: 57, protein: 0.4, carbs: 12.1, fat: 0.1, fiber: 3.1),
    usual: 178,
    piece: 178,
  ),
  // Peaches, yellow, raw
  Food(
    key: 'peach',
    per: Macros(kcal: 39, protein: 0.9, carbs: 8, fat: 0.2, fiber: 1.5),
    usual: 150,
    piece: 150,
  ),
  // Kiwifruit, green, raw
  Food(
    key: 'kiwi',
    per: Macros(kcal: 61, protein: 1.1, carbs: 11.7, fat: 0.5, fiber: 3),
    usual: 69,
    piece: 69,
  ),
  // Apricots, raw
  Food(
    key: 'apricot',
    per: Macros(kcal: 48, protein: 1.4, carbs: 9.1, fat: 0.4, fiber: 2),
    usual: 35,
    piece: 35,
  ),
  // Plums, raw
  Food(
    key: 'plum',
    per: Macros(kcal: 46, protein: 0.7, carbs: 10, fat: 0.3, fiber: 1.4),
    usual: 66,
    piece: 66,
  ),
  // Strawberries, raw
  Food(
    key: 'strawberries',
    per: Macros(kcal: 32, protein: 0.7, carbs: 5.7, fat: 0.3, fiber: 2),
    usual: 150,
  ),
  // Blueberries, raw
  Food(
    key: 'blueberries',
    per: Macros(kcal: 57, protein: 0.7, carbs: 12.1, fat: 0.3, fiber: 2.4),
    usual: 100,
  ),
  // Raspberries, raw
  Food(
    key: 'raspberries',
    per: Macros(kcal: 52, protein: 1.2, carbs: 5.4, fat: 0.7, fiber: 6.5),
    usual: 100,
  ),
  // Cherries, sweet, raw
  Food(
    key: 'cherries',
    per: Macros(kcal: 63, protein: 1.1, carbs: 13.9, fat: 0.2, fiber: 2.1),
    usual: 150,
  ),
  // Grapes, red or green (European type, such as Thompson seedless), raw
  Food(
    key: 'grapes',
    per: Macros(kcal: 69, protein: 0.7, carbs: 17.2, fat: 0.2, fiber: 0.9),
    usual: 150,
  ),
  // Pineapple, raw, all varieties
  Food(
    key: 'pineapple',
    per: Macros(kcal: 50, protein: 0.5, carbs: 11.7, fat: 0.1, fiber: 1.4),
    usual: 150,
  ),
  // Mangos, raw
  Food(
    key: 'mango',
    per: Macros(kcal: 60, protein: 0.8, carbs: 13.4, fat: 0.4, fiber: 1.6),
    usual: 150,
  ),
  // Melons, cantaloupe, raw
  Food(
    key: 'melon',
    per: Macros(kcal: 34, protein: 0.8, carbs: 7.3, fat: 0.2, fiber: 0.9),
    usual: 200,
  ),
  // Watermelon, raw
  Food(
    key: 'watermelon',
    per: Macros(kcal: 30, protein: 0.6, carbs: 7.1, fat: 0.1, fiber: 0.4),
    usual: 300,
  ),
  // Persimmons, japanese, raw
  Food(
    key: 'persimmon',
    per: Macros(kcal: 70, protein: 0.6, carbs: 15, fat: 0.2, fiber: 3.6),
    usual: 168,
    piece: 168,
  ),
  // Pomegranates, raw
  Food(
    key: 'pomegranate',
    per: Macros(kcal: 83, protein: 1.7, carbs: 14.7, fat: 1.2, fiber: 4),
    usual: 100,
  ),
  // Avocados, raw, all commercial varieties
  Food(
    key: 'avocado',
    per: Macros(kcal: 160, protein: 2, carbs: 1.8, fat: 14.7, fiber: 6.7),
    usual: 70,
  ),
  // Dates, medjool
  Food(
    key: 'dates',
    per: Macros(kcal: 277, protein: 1.8, carbs: 68.3, fat: 0.1, fiber: 6.7),
    usual: 24,
    piece: 24,
  ),
  // Raisins, golden, seedless
  Food(
    key: 'raisins',
    per: Macros(kcal: 301, protein: 3.3, carbs: 76.7, fat: 0.2, fiber: 3.3),
    usual: 30,
  ),
  // Figs, dried, uncooked
  Food(
    key: 'figsDried',
    per: Macros(kcal: 249, protein: 3.3, carbs: 54.1, fat: 0.9, fiber: 9.8),
    usual: 30,
  ),
  // Apricots, dried, sulfured, uncooked
  Food(
    key: 'apricotsDried',
    per: Macros(kcal: 241, protein: 3.4, carbs: 55.3, fat: 0.5, fiber: 7.3),
    usual: 30,
  ),
  // Orange juice, canned, unsweetened
  Food(
    key: 'orangeJuice',
    per: Macros(kcal: 47, protein: 0.7, carbs: 10.7, fat: 0.1, fiber: 0.3),
    usual: 200,
  ),
  // Apple juice, canned or bottled, unsweetened, without added ascorbic acid
  Food(
    key: 'appleJuice',
    per: Macros(kcal: 46, protein: 0.1, carbs: 11.1, fat: 0.1, fiber: 0.2),
    usual: 200,
  ),
  // Tomatoes, red, ripe, raw, year round average
  Food(
    key: 'tomato',
    per: Macros(kcal: 18, protein: 0.9, carbs: 2.7, fat: 0.2, fiber: 1.2),
    usual: 150,
  ),
  // Tomato products, canned, puree, without salt added
  Food(
    key: 'tomatoPassata',
    per: Macros(kcal: 38, protein: 1.6, carbs: 7.1, fat: 0.2, fiber: 1.9),
    usual: 100,
  ),
  // Tomatoes, red, ripe, canned, packed in tomato juice
  Food(
    key: 'tomatoesTin',
    per: Macros(kcal: 16, protein: 0.8, carbs: 1.6, fat: 0.2, fiber: 1.9),
    usual: 200,
  ),
  // Squash, summer, zucchini, includes skin, raw
  Food(
    key: 'courgette',
    per: Macros(kcal: 17, protein: 1.2, carbs: 2.1, fat: 0.3, fiber: 1),
    usual: 200,
  ),
  // Carrots, raw
  Food(
    key: 'carrot',
    per: Macros(kcal: 41, protein: 0.9, carbs: 6.8, fat: 0.2, fiber: 2.8),
    usual: 100,
  ),
  // Broccoli, raw
  Food(
    key: 'broccoli',
    per: Macros(kcal: 34, protein: 2.8, carbs: 4, fat: 0.4, fiber: 2.6),
    usual: 200,
  ),
  // Cauliflower, raw
  Food(
    key: 'cauliflower',
    per: Macros(kcal: 25, protein: 1.9, carbs: 3, fat: 0.3, fiber: 2),
    usual: 200,
  ),
  // Cabbage, raw
  Food(
    key: 'cabbage',
    per: Macros(kcal: 25, protein: 1.3, carbs: 3.3, fat: 0.1, fiber: 2.5),
    usual: 150,
  ),
  // Brussels sprouts, raw
  Food(
    key: 'sprouts',
    per: Macros(kcal: 43, protein: 3.4, carbs: 5.1, fat: 0.3, fiber: 3.8),
    usual: 150,
  ),
  // Kale, raw
  Food(
    key: 'kale',
    per: Macros(kcal: 35, protein: 2.9, carbs: 0.3, fat: 1.5, fiber: 4.1),
    usual: 100,
  ),
  // Spinach, raw
  Food(
    key: 'spinach',
    per: Macros(kcal: 23, protein: 2.9, carbs: 1.4, fat: 0.4, fiber: 2.2),
    usual: 100,
  ),
  // Chard, swiss, raw
  Food(
    key: 'chard',
    per: Macros(kcal: 19, protein: 1.8, carbs: 2.1, fat: 0.2, fiber: 1.6),
    usual: 150,
  ),
  // Lettuce, green leaf, raw
  Food(
    key: 'lettuce',
    per: Macros(kcal: 15, protein: 1.4, carbs: 1.6, fat: 0.1, fiber: 1.3),
    usual: 80,
  ),
  // Arugula, raw
  Food(
    key: 'rocket',
    per: Macros(kcal: 25, protein: 2.6, carbs: 2, fat: 0.7, fiber: 1.6),
    usual: 50,
  ),
  // Radicchio, raw
  Food(
    key: 'radicchio',
    per: Macros(kcal: 23, protein: 1.4, carbs: 3.6, fat: 0.2, fiber: 0.9),
    usual: 80,
  ),
  // Peppers, sweet, red, raw
  Food(
    key: 'pepper',
    per: Macros(kcal: 26, protein: 1, carbs: 3.9, fat: 0.3, fiber: 2.1),
    usual: 150,
  ),
  // Eggplant, raw
  Food(
    key: 'aubergine',
    per: Macros(kcal: 25, protein: 1, carbs: 2.9, fat: 0.2, fiber: 3),
    usual: 200,
  ),
  // Cucumber, with peel, raw
  Food(
    key: 'cucumber',
    per: Macros(kcal: 15, protein: 0.7, carbs: 3.1, fat: 0.1, fiber: 0.5),
    usual: 150,
  ),
  // Fennel, bulb, raw
  Food(
    key: 'fennel',
    per: Macros(kcal: 31, protein: 1.2, carbs: 4.2, fat: 0.2, fiber: 3.1),
    usual: 200,
  ),
  // Celery, raw
  Food(
    key: 'celery',
    per: Macros(kcal: 14, protein: 0.7, carbs: 1.4, fat: 0.2, fiber: 1.6),
    usual: 80,
  ),
  // Onions, raw
  Food(
    key: 'onion',
    per: Macros(kcal: 40, protein: 1.1, carbs: 7.6, fat: 0.1, fiber: 1.7),
    usual: 50,
  ),
  // Mushrooms, white, raw
  Food(
    key: 'mushrooms',
    per: Macros(kcal: 22, protein: 3.1, carbs: 2.3, fat: 0.3, fiber: 1),
    usual: 150,
  ),
  // Asparagus, raw
  Food(
    key: 'asparagus',
    per: Macros(kcal: 20, protein: 2.2, carbs: 1.8, fat: 0.1, fiber: 2.1),
    usual: 150,
  ),
  // Beans, snap, green, raw
  Food(
    key: 'greenBeans',
    per: Macros(kcal: 31, protein: 1.8, carbs: 4.3, fat: 0.2, fiber: 2.7),
    usual: 150,
  ),
  // Artichokes, (globe or french), raw
  Food(
    key: 'artichoke',
    per: Macros(kcal: 47, protein: 3.3, carbs: 5.1, fat: 0.1, fiber: 5.4),
    usual: 120,
  ),
  // Pumpkin, raw
  Food(
    key: 'pumpkin',
    per: Macros(kcal: 26, protein: 1, carbs: 6, fat: 0.1, fiber: 0.5),
    usual: 200,
  ),
  // Beets, cooked, boiled, drained
  Food(
    key: 'beetroot',
    per: Macros(kcal: 44, protein: 1.7, carbs: 8, fat: 0.2, fiber: 2),
    usual: 100,
  ),
  // Corn, sweet, yellow, canned, vacuum pack, regular pack
  Food(
    key: 'sweetcorn',
    per: Macros(kcal: 79, protein: 2.4, carbs: 17.4, fat: 0.5, fiber: 2),
    usual: 80,
  ),
  // Nuts, almonds
  Food(
    key: 'almonds',
    per: Macros(kcal: 579, protein: 21.1, carbs: 9.1, fat: 49.9, fiber: 12.5),
    usual: 30,
  ),
  // Nuts, walnuts, english
  Food(
    key: 'walnuts',
    per: Macros(kcal: 654, protein: 15.2, carbs: 7, fat: 65.2, fiber: 6.7),
    usual: 30,
  ),
  // Nuts, hazelnuts or filberts
  Food(
    key: 'hazelnuts',
    per: Macros(kcal: 628, protein: 14.9, carbs: 7, fat: 60.8, fiber: 9.7),
    usual: 30,
  ),
  // Nuts, cashew nuts, raw
  Food(
    key: 'cashews',
    per: Macros(kcal: 553, protein: 18.2, carbs: 26.9, fat: 43.9, fiber: 3.3),
    usual: 30,
  ),
  // Nuts, pistachio nuts, raw
  Food(
    key: 'pistachios',
    per: Macros(kcal: 560, protein: 20.2, carbs: 16.6, fat: 45.3, fiber: 10.6),
    usual: 30,
  ),
  // Peanuts, all types, dry-roasted, without salt
  Food(
    key: 'peanuts',
    per: Macros(kcal: 587, protein: 24.4, carbs: 12.9, fat: 49.7, fiber: 8.4),
    usual: 30,
  ),
  // Nuts, pine nuts, dried
  Food(
    key: 'pineNuts',
    per: Macros(kcal: 673, protein: 13.7, carbs: 9.4, fat: 68.4, fiber: 3.7),
    usual: 15,
  ),
  // Peanut butter, smooth style, without salt
  Food(
    key: 'peanutButter',
    per: Macros(kcal: 598, protein: 22.2, carbs: 17.3, fat: 51.4, fiber: 5),
    usual: 20,
  ),
  // Nuts, almond butter, plain, without salt added
  Food(
    key: 'almondButter',
    per: Macros(kcal: 614, protein: 21, carbs: 8.5, fat: 55.5, fiber: 10.3),
    usual: 20,
  ),
  // Seeds, chia seeds, dried
  Food(
    key: 'chia',
    per: Macros(kcal: 486, protein: 16.5, carbs: 7.7, fat: 30.7, fiber: 34.4),
    usual: 15,
  ),
  // Seeds, flaxseed
  Food(
    key: 'flax',
    per: Macros(kcal: 534, protein: 18.3, carbs: 1.6, fat: 42.2, fiber: 27.3),
    usual: 15,
  ),
  // Seeds, sunflower seed kernels, dried
  Food(
    key: 'sunflowerSeeds',
    per: Macros(kcal: 584, protein: 20.8, carbs: 11.4, fat: 51.5, fiber: 8.6),
    usual: 20,
  ),
  // Seeds, pumpkin and squash seed kernels, dried
  Food(
    key: 'pumpkinSeeds',
    per: Macros(kcal: 559, protein: 30.2, carbs: 4.7, fat: 49, fiber: 6),
    usual: 20,
  ),
  // Oil, olive, salad or cooking
  Food(
    key: 'oliveOil',
    per: Macros(kcal: 884, protein: 0, carbs: 0, fat: 100),
    usual: 10,
  ),
  // Oil, sunflower, linoleic, (approx. 65%)
  Food(
    key: 'seedOil',
    per: Macros(kcal: 884, protein: 0, carbs: 0, fat: 100),
    usual: 10,
  ),
  // Oil, coconut
  Food(
    key: 'coconutOil',
    per: Macros(kcal: 892, protein: 0, carbs: 0, fat: 99.1),
    usual: 10,
  ),
  // Olives, pickled, canned or bottled, green
  Food(
    key: 'olives',
    per: Macros(kcal: 145, protein: 1, carbs: 0.5, fat: 15.3, fiber: 3.3),
    usual: 30,
  ),
  // Salad dressing, mayonnaise, regular
  Food(
    key: 'mayonnaise',
    per: Macros(kcal: 680, protein: 1, carbs: 0.6, fat: 74.8),
    usual: 15,
  ),
  // Catsup
  Food(
    key: 'ketchup',
    per: Macros(kcal: 101, protein: 1, carbs: 27.1, fat: 0.1, fiber: 0.3),
    usual: 15,
  ),
  // Sauce, pesto, ready-to-serve, refrigerated
  Food(
    key: 'pesto',
    per: Macros(kcal: 418, protein: 9.8, carbs: 8.3, fat: 37.6, fiber: 1.8),
    usual: 40,
  ),
  // Soy sauce made from soy and wheat (shoyu)
  Food(
    key: 'soySauce',
    per: Macros(kcal: 53, protein: 8.1, carbs: 4.1, fat: 0.6, fiber: 0.8),
    usual: 15,
  ),
  // Honey
  Food(
    key: 'honey',
    per: Macros(kcal: 304, protein: 0.3, carbs: 82.2, fat: 0, fiber: 0.2),
    usual: 20,
  ),
  // Sugars, granulated
  Food(
    key: 'sugar',
    per: Macros(kcal: 387, protein: 0, carbs: 100, fat: 0),
    usual: 5,
  ),
  // Jams and preserves
  Food(
    key: 'jam',
    per: Macros(kcal: 278, protein: 0.4, carbs: 67.8, fat: 0.1, fiber: 1.1),
    usual: 20,
  ),
  // Chocolate-flavored hazelnut spread
  Food(
    key: 'hazelnutSpread',
    per: Macros(kcal: 539, protein: 5.4, carbs: 57, fat: 29.7, fiber: 5.4),
    usual: 20,
  ),
  // Chocolate, dark, 70-85% cacao solids
  Food(
    key: 'chocolateDark',
    per: Macros(kcal: 598, protein: 7.8, carbs: 35, fat: 42.6, fiber: 10.9),
    usual: 20,
  ),
  // Candies, milk chocolate
  Food(
    key: 'chocolateMilk',
    per: Macros(kcal: 535, protein: 7.7, carbs: 56, fat: 29.7, fiber: 3.4),
    usual: 20,
  ),
  // Cookies, Marie biscuit
  Food(
    key: 'biscuits',
    per: Macros(kcal: 406, protein: 7, carbs: 67, fat: 10.6, fiber: 3.5),
    usual: 30,
  ),
  // Croissants, butter
  Food(
    key: 'croissant',
    per: Macros(kcal: 406, protein: 8.2, carbs: 43.2, fat: 21, fiber: 2.6),
    usual: 57,
    piece: 57,
  ),
  // Cake, sponge, commercially prepared
  Food(
    key: 'spongeCake',
    per: Macros(kcal: 290, protein: 5.4, carbs: 60.5, fat: 2.7, fiber: 0.5),
    usual: 60,
  ),
  // Ice creams, vanilla
  Food(
    key: 'iceCream',
    per: Macros(kcal: 207, protein: 3.5, carbs: 22.9, fat: 11, fiber: 0.7),
    usual: 100,
  ),
  // Snacks, granola bars, hard, plain
  Food(
    key: 'granolaBar',
    per: Macros(kcal: 471, protein: 10.1, carbs: 59.1, fat: 19.8, fiber: 5.3),
    usual: 25,
  ),
  // Snacks, potato chips, plain, salted
  Food(
    key: 'crisps',
    per: Macros(kcal: 532, protein: 6.4, carbs: 50.7, fat: 34, fiber: 3.1),
    usual: 30,
  ),
  // Snacks, popcorn, air-popped
  Food(
    key: 'popcorn',
    per: Macros(kcal: 387, protein: 12.9, carbs: 63.3, fat: 4.5, fiber: 14.5),
    usual: 20,
  ),
  // Beverages, carbonated, cola, regular
  Food(
    key: 'cola',
    per: Macros(kcal: 42, protein: 0, carbs: 10.4, fat: 0.2),
    usual: 330,
  ),
  // Beverages, Energy drink, RED BULL
  Food(
    key: 'energyDrink',
    per: Macros(kcal: 43, protein: 0.5, carbs: 10.2, fat: 0),
    usual: 250,
  ),
  // Alcoholic beverage, beer, regular, all
  Food(
    key: 'beer',
    per: Macros(kcal: 43, protein: 0.5, carbs: 3.5, fat: 0),
    usual: 330,
  ),
  // Alcoholic beverage, wine, table, red
  Food(
    key: 'wineRed',
    per: Macros(kcal: 85, protein: 0.1, carbs: 2.6, fat: 0),
    usual: 125,
  ),
  // Alcoholic beverage, wine, table, white
  Food(
    key: 'wineWhite',
    per: Macros(kcal: 82, protein: 0.1, carbs: 2.6, fat: 0),
    usual: 125,
  ),
  // Beverages, coffee, brewed, espresso, restaurant-prepared
  Food(
    key: 'espresso',
    per: Macros(kcal: 9, protein: 0.1, carbs: 1.7, fat: 0.2),
    usual: 30,
  ),
];
