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
  });

  /// [name] is the food's as it was shown, in case a later version of the
  /// app's list no longer has it.
  FoodEntry.of(
    Food food,
    double this.amount, {
    required this.day,
    required this.name,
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

  bool isOf(Food food) => food.key == null
      ? foodId != null && foodId == food.id
      : catalogKey == food.key;

  /// The same, more or less of it. Only for an entry with an [amount].
  FoodEntry withAmount(double next) => FoodEntry(
    id: id,
    day: day,
    catalogKey: catalogKey,
    foodId: foodId,
    name: name,
    amount: next,
    perPortion: perPortion,
    // Nothing to scale from: a backup could hold a 0, the app never logs it.
    macros: amount! > 0 ? macros * (next / amount!) : macros,
  );

  Map<String, Object?> toMap() => {
    'day': day,
    'catalogKey': catalogKey,
    'foodId': foodId,
    'name': name,
    'amount': amount,
    'perPortion': perPortion ? 1 : 0,
    ...macros.toMap(),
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
  );
}
