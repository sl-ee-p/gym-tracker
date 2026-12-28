import 'package:material_ui/material_ui.dart';

import '../../body/body_light.dart';
import '../../body/body_math.dart';
import '../../body/body_shape.dart';
import '../../l10n/app_localizations.dart';
import '../../models/daily_habits.dart';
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
    Habit.protein => l.bodyHabitProtein,
    Habit.steps => l.bodyHabitSteps,
  };

  /// After the number; empty for steps.
  String unit(AppLocalizations l, double value) => switch (this) {
    Habit.water => l.bodyHabitWaterUnit(value.round()),
    Habit.sleep => 'h',
    Habit.protein => 'g',
    Habit.steps => '',
  };
}

/// "7,5", and "5.200" for steps.
String formatHabit(BuildContext context, Habit habit, double value) =>
    habit == Habit.steps
    ? MaterialLocalizations.of(context).formatDecimal(value.round())
    : formatDecimal(value);

String feelLabel(AppLocalizations l, int? energy) => switch (energy) {
  1 => l.bodyFeel1,
  2 => l.bodyFeel2,
  3 => l.bodyFeel3,
  4 => l.bodyFeel4,
  5 => l.bodyFeel5,
  _ => l.bodyFeelUnset,
};
