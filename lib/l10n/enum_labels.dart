import '../models/analytics.dart';
import '../models/body_measurement.dart';
import '../models/exercise.dart';
import '../models/home_block.dart';
import '../models/progress_date_range.dart';
import 'app_localizations.dart';

// The models keep their English labels (stable, used by tests and logs);
// the UI shows these, in the app's language.

extension ProgressDateRangeL10n on ProgressDateRange {
  String localizedLabel(AppLocalizations l) => switch (this) {
    ProgressDateRange.last30 => l.rangeLast30,
    ProgressDateRange.last90 => l.rangeLast90,
    ProgressDateRange.last6months => l.rangeLast6Months,
    ProgressDateRange.lastyear => l.rangeLastYear,
    ProgressDateRange.all => l.rangeAll,
  };

  /// For the AppBar chip: at most 4 characters.
  String localizedShortLabel(AppLocalizations l) => switch (this) {
    ProgressDateRange.last30 => l.rangeLast30Short,
    ProgressDateRange.last90 => l.rangeLast90Short,
    ProgressDateRange.last6months => l.rangeLast6MonthsShort,
    ProgressDateRange.lastyear => l.rangeLastYearShort,
    ProgressDateRange.all => l.rangeAllShort,
  };
}

extension ExerciseMetricL10n on ExerciseMetric {
  String localizedLabel(AppLocalizations l) => switch (this) {
    ExerciseMetric.maxWeight => l.metricTopSet,
    ExerciseMetric.estimatedOneRepMax => l.metricE1rm,
    ExerciseMetric.volume => l.metricVolume,
    ExerciseMetric.totalReps => l.metricReps,
  };

  String localizedDescription(AppLocalizations l) => switch (this) {
    ExerciseMetric.maxWeight => l.metricTopSetBody,
    ExerciseMetric.estimatedOneRepMax => l.metricE1rmBody,
    ExerciseMetric.volume => l.metricVolumeBody,
    ExerciseMetric.totalReps => l.metricRepsBody,
  };
}

extension ChartStyleL10n on ChartStyle {
  String localizedLabel(AppLocalizations l) => switch (this) {
    ChartStyle.line => l.chartLine,
    ChartStyle.bar => l.chartBars,
  };
}

extension RepRangeBandL10n on RepRangeBand {
  String localizedLabel(AppLocalizations l) => switch (this) {
    RepRangeBand.strength => l.bandStrength,
    RepRangeBand.hypertrophy => l.bandHypertrophy,
    RepRangeBand.endurance => l.bandEndurance,
  };

  String localizedRangeLabel(AppLocalizations l) => switch (this) {
    RepRangeBand.strength => l.bandStrengthReps,
    RepRangeBand.hypertrophy => l.bandHypertrophyReps,
    RepRangeBand.endurance => l.bandEnduranceReps,
  };
}

extension MeasurementTypeL10n on MeasurementType {
  String localizedLabel(AppLocalizations l) => switch (this) {
    MeasurementType.waist => l.measureWaist,
    MeasurementType.chest => l.measureChest,
    MeasurementType.hips => l.measureHips,
    MeasurementType.neck => l.measureNeck,
    MeasurementType.leftArm => l.measureLeftArm,
    MeasurementType.rightArm => l.measureRightArm,
    MeasurementType.leftThigh => l.measureLeftThigh,
    MeasurementType.rightThigh => l.measureRightThigh,
    MeasurementType.calves => l.measureCalves,
    MeasurementType.bodyFat => l.measureBodyFat,
  };
}

extension HomeBlockL10n on HomeBlock {
  String localizedLabel(AppLocalizations l) => switch (this) {
    HomeBlock.workout => l.homeBlockWorkout,
    HomeBlock.body => l.homeBlockBody,
    HomeBlock.welcome => l.homeBlockWelcome,
    HomeBlock.quickActions => l.homeBlockQuickActions,
    HomeBlock.heatmap => l.homeBlockHeatmap,
    HomeBlock.recent => l.homeBlockRecent,
    HomeBlock.weightGoal => l.homeBlockWeightGoal,
  };
}

extension LoadTypeL10n on LoadType {
  String localizedLabel(AppLocalizations l) => switch (this) {
    LoadType.external => l.loadTypeExternal,
    LoadType.bodyweight => l.loadTypeBodyweight,
    LoadType.assisted => l.loadTypeAssisted,
  };

  String localizedHelp(AppLocalizations l) => switch (this) {
    LoadType.external => l.loadTypeExternalBody,
    LoadType.bodyweight => l.loadTypeBodyweightBody,
    LoadType.assisted => l.loadTypeAssistedBody,
  };

  /// The set form's weight field label.
  String weightFieldLabel(AppLocalizations l) => switch (this) {
    LoadType.external => l.setWeight,
    LoadType.bodyweight => l.setAddedWeight,
    LoadType.assisted => l.setAssistance,
  };

  /// A bodyweight or assisted set may log 0 (nothing added, no help).
  bool get allowsZeroWeight => this != LoadType.external;
}
