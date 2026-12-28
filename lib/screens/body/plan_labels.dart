import '../../body/training_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../models/body_settings.dart';

extension BodyGoalL10n on BodyGoal {
  String label(AppLocalizations l) => switch (this) {
    BodyGoal.muscle => l.bodyGoalMuscle,
    BodyGoal.leaner => l.bodyGoalLeaner,
    BodyGoal.strength => l.bodyGoalStrength,
    BodyGoal.health => l.bodyGoalHealth,
  };
}

extension EquipmentL10n on Equipment {
  String label(AppLocalizations l) => switch (this) {
    Equipment.gym => l.bodyEquipmentGym,
    Equipment.dumbbells => l.bodyEquipmentDumbbells,
    Equipment.bands => l.bodyEquipmentBands,
    Equipment.none => l.bodyEquipmentNone,
  };
}

extension PlanDayL10n on PlanDay {
  String label(AppLocalizations l) => switch (this) {
    PlanDay.fullA => l.bodyDayFullA,
    PlanDay.fullB => l.bodyDayFullB,
    PlanDay.fullC => l.bodyDayFullC,
    PlanDay.upperA => l.bodyDayUpperA,
    PlanDay.upperB => l.bodyDayUpperB,
    PlanDay.lowerA => l.bodyDayLowerA,
    PlanDay.lowerB => l.bodyDayLowerB,
    PlanDay.push => l.bodyDayPush,
    PlanDay.pull => l.bodyDayPull,
    PlanDay.legs => l.bodyDayLegs,
  };
}
