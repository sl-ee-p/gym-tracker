import 'package:material_ui/material_ui.dart';

import '../../body/body_light.dart';
import '../../body/body_math.dart';
import '../../body/body_shape.dart';
import '../../food/macros.dart';
import '../../models/body_settings.dart';
import '../../models/habit_definition.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../models/daily_habits.dart';
import '../../models/food.dart';
import '../../providers/body_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/weight_format.dart';

/// The Body screen's enums in words.
extension BodyGirthL10n on BodyGirth {
  String label(AppLocalizations l) => switch (this) {
    BodyGirth.neck => l.measureNeck,
    BodyGirth.chest => l.measureChest,
    BodyGirth.waist => l.measureWaist,
    BodyGirth.hips => l.measureHips,
    BodyGirth.arm => l.bodyGirthArm,
    BodyGirth.thigh => l.bodyGirthThigh,
    BodyGirth.calf => l.bodyGirthCalf,
  };

  /// Where the tape goes. A woman's waist is the narrowest point, a man's is
  /// at the navel: the body fat formula needs them so (docs/BODY.md).
  String howTo(AppLocalizations l, BodySex sex) => switch (this) {
    BodyGirth.neck => l.bodyHowNeck,
    BodyGirth.chest => l.bodyHowChest,
    BodyGirth.waist =>
      sex == BodySex.female ? l.bodyHowWaistFemale : l.bodyHowWaistMale,
    BodyGirth.hips => l.bodyHowHips,
    BodyGirth.arm => l.bodyHowArm,
    BodyGirth.thigh => l.bodyHowThigh,
    BodyGirth.calf => l.bodyHowCalf,
  };
}

extension BodyLightL10n on BodyLight {
  String label(AppLocalizations l) => switch (this) {
    BodyLight.dawn => l.bodyLightDawn,
    BodyLight.day => l.bodyLightDay,
    BodyLight.sunset => l.bodyLightSunset,
    BodyLight.night => l.bodyLightNight,
  };

  IconData get icon => switch (this) {
    BodyLight.dawn => Icons.wb_twilight,
    BodyLight.day => Icons.light_mode_outlined,
    BodyLight.sunset => Icons.wb_twilight,
    BodyLight.night => Icons.dark_mode_outlined,
  };
}

extension GlowPeriodL10n on GlowPeriod {
  String label(AppLocalizations l) => switch (this) {
    GlowPeriod.today => l.bodyPeriodToday,
    _ => l.bodyPeriodDays(days),
  };
}

extension HabitL10n on HabitDefinition {
  String label(AppLocalizations l) => switch (core) {
    Habit.water => l.bodyHabitWater,
    Habit.sleep => l.bodyHabitSleep,
    Habit.steps => l.bodyHabitSteps,
    null => switch (preset) {
      HabitPreset.creatine => l.habitCreatine,
      HabitPreset.mobility => l.habitMobility,
      HabitPreset.outdoors => l.habitOutdoors,
      HabitPreset.noAlcohol => l.habitNoAlcohol,
      HabitPreset.caffeine => l.habitCaffeine,
      HabitPreset.weighIn => l.habitWeighIn,
      null => name,
    },
  };

  /// What the app has to say about its own.
  String? hint(AppLocalizations l) => switch (core) {
    Habit.water => null,
    Habit.sleep => l.habitSleepHint,
    Habit.steps => null,
    null => switch (preset) {
      HabitPreset.creatine => l.habitCreatineHint,
      HabitPreset.caffeine => l.habitCaffeineHint,
      HabitPreset.weighIn => l.habitWeighInHint,
      _ => null,
    },
  };
}

/// Habits' amounts in words and digits, the way the lifter counts them.
class HabitFormat {
  HabitFormat(this.context, this.settings);

  final BuildContext context;
  final BodySettings settings;
  late final _l10n = AppLocalizations.of(context);

  /// "7.5", "5,200", "Done": without the unit.
  String amount(HabitDefinition habit, double value) {
    if (habit.isCheck) return value > 0 ? _l10n.habitDone : _l10n.habitNotDone;
    final shown = this.shown(habit, value);
    return shown >= 1000
        ? MaterialLocalizations.of(context).formatDecimal(shown.round())
        : formatDecimal(shown);
  }

  /// The number as it is shown and typed: water in its unit.
  double shown(HabitDefinition habit, double value) {
    if (habit.core != Habit.water) return value;
    final amount = settings.waterShown(value);
    final to = switch (settings.waterUnit) {
      WaterUnit.glass => 10,
      WaterUnit.litre => 100,
      WaterUnit.ml || WaterUnit.ounce => 1,
    };
    return (amount * to).roundToDouble() / to;
  }

  double stored(HabitDefinition habit, double shown) =>
      habit.core == Habit.water ? settings.waterStored(shown) : shown;

  /// After the number; may be empty.
  String unit(HabitDefinition habit, double value) => switch (habit.core) {
    Habit.water => switch (settings.waterUnit) {
      // "1 glass", but "0.5 glasses" and "1.5 glasses".
      WaterUnit.glass => _l10n.bodyHabitWaterUnit(
        shown(habit, value) == 1 ? 1 : 2,
      ),
      WaterUnit.ml => 'ml',
      WaterUnit.litre => 'l',
      WaterUnit.ounce => 'fl oz',
    },
    Habit.sleep => 'h',
    Habit.steps => '',
    null =>
      habit.isCheck ? '' : habit.unit ?? (habit.preset == null ? '' : 'min'),
  };

  /// "7.5 h", "1 glass", "5,200", "Done".
  String full(HabitDefinition habit, double value) =>
      '${amount(habit, value)} ${unit(habit, value)}'.trimRight();
}

/// "2.340": kcal and grams of a day.
String formatWhole(BuildContext context, num value) =>
    MaterialLocalizations.of(context).formatDecimal(value.round());

/// "Today", "Yesterday", or "Mon 22 Dec".
String dayLabel(AppLocalizations l, DateTime day) => switch (daysBetween(
  day,
  BodyProvider.now(),
)) {
  0 => l.commonToday,
  1 => l.commonYesterday,
  _ => '${L10nFormat.weekdayShort(day.weekday)} ${L10nFormat.monthDay(day)}',
};

extension MacroL10n on Macro {
  String label(AppLocalizations l) => switch (this) {
    Macro.protein => l.macroProtein,
    Macro.carbs => l.macroCarbs,
    Macro.fat => l.macroFat,
  };
}

extension MealSlotL10n on MealSlot {
  String label(AppLocalizations l) => switch (this) {
    MealSlot.breakfast => l.mealBreakfast,
    MealSlot.lunch => l.mealLunch,
    MealSlot.dinner => l.mealDinner,
    MealSlot.snacks => l.mealSnacks,
  };
}

/// "520 kcal · 34 g protein", or the protein alone.
String macroSumText(
  BuildContext context,
  Macros macros, {
  required bool quiet,
}) {
  final l10n = AppLocalizations.of(context);
  final protein = formatWhole(context, macros.protein);
  return quiet
      ? l10n.macroProteinGrams(protein)
      : l10n.macroSum(formatWhole(context, macros.kcal), protein);
}

extension FoodL10n on Food {
  String label(AppLocalizations l) => foodLabel(l, key, name);
}

extension FoodEntryL10n on FoodEntry {
  String label(AppLocalizations l) => foodLabel(l, catalogKey, name);

  /// "150 g", "2 portions"; null for plain numbers.
  String? amountText(AppLocalizations l) => switch (amount) {
    null => null,
    final amount when perPortion => l.foodPortions(
      amount,
      formatDecimal(amount),
    ),
    final amount => l.foodGrams(formatDecimal(amount)),
  };
}

extension MealItemL10n on MealItem {
  String label(AppLocalizations l) => foodLabel(l, catalogKey, name);

  /// "150 g", "2 portions"; null for plain numbers.
  String? amountText(AppLocalizations l) => switch (amount) {
    null => null,
    final amount when perPortion => l.foodPortions(
      amount,
      formatDecimal(amount),
    ),
    final amount => l.foodGrams(formatDecimal(amount)),
  };
}

/// The app's own foods in its language, the lifter's as typed. A key this
/// version doesn't know (a backup from a newer one) falls back to the name.
String foodLabel(AppLocalizations l, String? key, String name) {
  final common = key == null ? null : _commonFoods(l)[key];
  return common ?? (name.isEmpty ? l.foodNumbers : name);
}

/// The names in `foodNames` by key, taken apart once per language.
Map<String, String> _commonFoods(AppLocalizations l) =>
    _foodNames[l.localeName] ??= {
      for (final food in l.foodNames.split('|'))
        food.substring(0, food.indexOf('=')): food.substring(
          food.indexOf('=') + 1,
        ),
    };
final _foodNames = <String, Map<String, String>>{};

String feelLabel(AppLocalizations l, int? energy) => switch (energy) {
  1 => l.bodyFeel1,
  2 => l.bodyFeel2,
  3 => l.bodyFeel3,
  4 => l.bodyFeel4,
  5 => l.bodyFeel5,
  _ => l.bodyFeelUnset,
};
