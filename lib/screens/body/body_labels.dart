import 'package:material_ui/material_ui.dart';

import '../../body/body_light.dart';
import '../../body/body_math.dart';
import '../../body/body_shape.dart';
import '../../food/macros.dart';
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

extension HabitL10n on Habit {
  String label(AppLocalizations l) => switch (this) {
    Habit.water => l.bodyHabitWater,
    Habit.sleep => l.bodyHabitSleep,
    Habit.steps => l.bodyHabitSteps,
  };

  /// After the number; empty for steps.
  String unit(AppLocalizations l, double value) => switch (this) {
    // "1 glass", but "0.5 glasses" and "1.5 glasses".
    Habit.water => l.bodyHabitWaterUnit(value == 1 ? 1 : 2),
    Habit.sleep => 'h',
    Habit.steps => '',
  };
}

/// "7,5 h", "1 bicch.", "5.200": the number with its own unit, for a screen
/// reader.
String formatHabitWithUnit(BuildContext context, Habit habit, double value) =>
    '${formatHabit(context, habit, value)} '
            '${habit.unit(AppLocalizations.of(context), value)}'
        .trimRight();

/// "7,5", and "5.200" for steps.
String formatHabit(BuildContext context, Habit habit, double value) =>
    habit == Habit.steps
    ? MaterialLocalizations.of(context).formatDecimal(value.round())
    : formatDecimal(value);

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
