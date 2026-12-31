import '../food/macros.dart';

/// Something to eat: one of the app's own list ([key], `foodCatalog`) or one
/// the lifter typed in ([id], table `foods`, schema v18).
class Food {
  const Food({
    this.id,
    this.key,
    this.name = '',
    required this.per,
    this.perPortion = false,
    this.usual = 100,
    this.piece,
  });

  final int? id;

  /// Its name in the `foodNames` string.
  final String? key;

  /// As typed; empty for the app's own, which are named in the app's
  /// language.
  final String name;

  /// What 100 g hold, or one portion if [perPortion].
  final Macros per;
  final bool perPortion;

  /// The amount to start from: grams, or portions.
  final double usual;

  /// Grams of one, for what comes in pieces.
  final double? piece;

  Macros of(double amount) => per * (perPortion ? amount : amount / 100);

  bool isSameAs(Food other) =>
      key == null ? id != null && id == other.id : key == other.key;

  Map<String, Object?> toMap() => {
    'name': name,
    'perPortion': perPortion ? 1 : 0,
    ...per.toMap(),
  };

  factory Food.fromMap(Map<String, dynamic> map) {
    final perPortion = map['perPortion'] == 1;
    return Food(
      id: (map['id'] as num).toInt(),
      name: map['name'] as String,
      per: Macros.fromMap(map),
      perPortion: perPortion,
      usual: perPortion ? 1 : 100,
    );
  }
}

/// The meals a day is sorted into (schema v19).
enum MealSlot {
  breakfast,
  lunch,
  dinner,
  snacks;

  static MealSlot? parse(String? name) {
    for (final slot in values) {
      if (slot.name == name) return slot;
    }
    return null;
  }

  /// The one [hour] of the day is for.
  static MealSlot at(int hour) => switch (hour) {
    >= 4 && < 11 => breakfast,
    >= 11 && < 15 => lunch,
    >= 18 && < 23 => dinner,
    _ => snacks,
  };
}

/// Something eaten on a day (schema v18, `food_entries`). It keeps its own
/// figures: correcting or deleting a food doesn't change the days before.
class FoodEntry {
  const FoodEntry({
    this.id,
    required this.day,
    this.catalogKey,
    this.foodId,
    this.name = '',
    this.amount,
    this.perPortion = false,
    required this.macros,
    this.slot,
  });

  /// [name] is the food's as it was shown, in case a later version of the
  /// app's list no longer has it.
  FoodEntry.of(
    Food food,
    double this.amount, {
    required this.day,
    required this.name,
    this.slot,
  }) : id = null,
       catalogKey = food.key,
       foodId = food.id,
       perPortion = food.perPortion,
       macros = food.of(amount);

  final int? id;

  /// The local calendar day, as `2026-12-28`.
  final String day;
  final String? catalogKey;
  final int? foodId;
  final String name;

  /// Grams, or portions if [perPortion]; null for numbers typed without a
  /// food.
  final double? amount;
  final bool perPortion;

  /// All that was eaten of it, not per 100 g.
  final Macros macros;

  /// Null for what was logged before there were meals.
  final MealSlot? slot;

  bool isOf(Food food) => food.key == null
      ? foodId != null && foodId == food.id
      : catalogKey == food.key;

  /// The same, more or less of it. Only for an entry with an [amount].
  FoodEntry withAmount(double next) => copyWith(
    amount: next,
    // Nothing to scale from: a backup could hold a 0, the app never logs it.
    macros: amount! > 0 ? macros * (next / amount!) : macros,
  );

  FoodEntry copyWith({
    double? amount,
    Macros? macros,
    MealSlot? Function()? slot,
  }) => FoodEntry(
    id: id,
    day: day,
    catalogKey: catalogKey,
    foodId: foodId,
    name: name,
    amount: amount ?? this.amount,
    perPortion: perPortion,
    macros: macros ?? this.macros,
    slot: slot == null ? this.slot : slot(),
  );

  /// The same on another [day], as a new entry.
  FoodEntry on(String day, {MealSlot? slot}) => FoodEntry(
    day: day,
    catalogKey: catalogKey,
    foodId: foodId,
    name: name,
    amount: amount,
    perPortion: perPortion,
    macros: macros,
    slot: slot ?? this.slot,
  );

  Map<String, Object?> toMap() => {
    'day': day,
    'catalogKey': catalogKey,
    'foodId': foodId,
    'name': name,
    'amount': amount,
    'perPortion': perPortion ? 1 : 0,
    ...macros.toMap(),
    'mealSlot': slot?.name,
  };

  factory FoodEntry.fromMap(Map<String, dynamic> map) => FoodEntry(
    id: (map['id'] as num).toInt(),
    day: map['day'] as String,
    catalogKey: map['catalogKey'] as String?,
    foodId: (map['foodId'] as num?)?.toInt(),
    name: map['name'] as String,
    amount: (map['amount'] as num?)?.toDouble(),
    perPortion: map['perPortion'] == 1,
    macros: Macros.fromMap(map),
    slot: MealSlot.parse(map['mealSlot'] as String?),
  );
}

/// One food of a [SavedMeal]: which one and how much, with the numbers it had
/// when it was saved.
class MealItem {
  const MealItem({
    this.catalogKey,
    this.foodId,
    required this.name,
    this.amount,
    this.perPortion = false,
    required this.macros,
  });

  MealItem.of(FoodEntry entry)
    : this(
        catalogKey: entry.catalogKey,
        foodId: entry.foodId,
        name: entry.name,
        amount: entry.amount,
        perPortion: entry.perPortion,
        macros: entry.macros,
      );

  MealItem.ofFood(Food food, double this.amount, {required this.name})
    : catalogKey = food.key,
      foodId = food.id,
      perPortion = food.perPortion,
      macros = food.of(amount);

  final String? catalogKey;
  final int? foodId;
  final String name;

  /// Null for plain numbers.
  final double? amount;
  final bool perPortion;
  final Macros macros;

  /// The backing food in [known], if it is still there and still counted the
  /// same way.
  Food? backingFood(Iterable<Food> known) {
    if (amount == null) return null;
    for (final food in known) {
      final same = catalogKey != null
          ? food.key == catalogKey
          : foodId != null && food.id == foodId;
      if (same && food.perPortion == perPortion) return food;
    }
    return null;
  }

  /// As it is now: by the food in [known], if it is still there and still
  /// counted the same way, else by the numbers kept.
  Macros macrosNow(Iterable<Food> known) {
    final amount = this.amount;
    if (amount == null) return macros;
    return backingFood(known)?.of(amount) ?? macros;
  }

  /// The same item with [next] as its amount. Uses the backing food in [known]
  /// if it is still there and counted the same way, else scales the kept
  /// figures. Only for an item with an [amount].
  MealItem withAmount(double next, Iterable<Food> known) {
    final food = backingFood(known);
    return MealItem(
      catalogKey: catalogKey,
      foodId: foodId,
      name: name,
      amount: next,
      perPortion: perPortion,
      macros: food != null
          ? food.of(next)
          : amount! > 0
          ? macros * (next / amount!)
          : macros,
    );
  }

  Map<String, Object?> toMap() => {
    'catalogKey': catalogKey,
    'foodId': foodId,
    'name': name,
    'amount': amount,
    'perPortion': perPortion ? 1 : 0,
    ...macros.toMap(),
  };

  factory MealItem.fromMap(Map<String, dynamic> map) => MealItem(
    catalogKey: map['catalogKey'] as String?,
    foodId: (map['foodId'] as num?)?.toInt(),
    name: map['name'] as String,
    amount: (map['amount'] as num?)?.toDouble(),
    perPortion: map['perPortion'] == 1,
    macros: Macros.fromMap(map),
  );
}

/// A meal to log again (schema v19, `meal_templates` and
/// `meal_template_items`).
class SavedMeal {
  const SavedMeal({this.id, required this.name, required this.items});

  final int? id;
  final String name;
  final List<MealItem> items;

  Macros macrosNow(Iterable<Food> known) =>
      items.fold(Macros.zero, (sum, item) => sum + item.macrosNow(known));

  /// What [times] of it comes to on [day]: ordinary entries, each to be
  /// changed on its own afterwards.
  List<FoodEntry> entries({
    required String day,
    required MealSlot slot,
    required double times,
    required Iterable<Food> known,
  }) => [
    for (final item in items)
      FoodEntry(
        day: day,
        slot: slot,
        catalogKey: item.catalogKey,
        foodId: item.foodId,
        name: item.name,
        amount: item.amount == null ? null : item.amount! * times,
        perPortion: item.perPortion,
        macros: item.macrosNow(known) * times,
      ),
  ];
}
