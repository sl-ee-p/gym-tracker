import '../body/habit_math.dart';
import '../body/weight_trend.dart';
import '../food/macros.dart';
import '../l10n/app_locale.dart';
import '../models/body_measurement.dart';
import '../models/body_settings.dart';
import '../models/daily_habits.dart';
import '../models/habit_definition.dart';
import '../screens/body/body_labels.dart' show HabitL10n;
import '../utils/app_date.dart';
import '../utils/daily_weight.dart';
import '../utils/length_format.dart';
import '../utils/weight_format.dart';
import 'food_repository.dart';
import 'habit_repository.dart';
import 'measurement_repository.dart';
import 'weight_repository.dart';

/// A line of the report: what, and how much.
typedef ReportLine = ({String label, String value});

/// What the PDF says about the body and the habits between two days: how the
/// weight and the girths changed, and the average day. In the app's language,
/// ready to be laid out on another isolate.
class BodyReport {
  const BodyReport._();

  static Future<List<ReportLine>> build({
    required DateTime from,
    required DateTime to,
    required String weightUnit,
    required BodySettings settings,
  }) async {
    final l10n = AppLocale.l10n;
    final first = epochDay(from), last = epochDay(to);
    bool isIn(int day) => day >= first && day <= last;
    final length = lengthUnitFor(weightUnit);
    double tenth(double value) => (value * 10).roundToDouble() / 10;

    ReportLine change(String label, double a, double b, String unit) {
      final by = tenth(b) - tenth(a);
      final sign = by > 0 ? '+' : (by < 0 ? '-' : '');
      return (
        label: label,
        value:
            '${formatDecimal(tenth(a))} > ${formatDecimal(tenth(b))} $unit '
            '($sign${formatDecimal(tenth(by.abs()))})',
      );
    }

    // The trend over every weigh-in, then the part asked for.
    final weights = weightTrend(
      dailyWeights(
        await WeightRepository().getWeightEntriesByDateRange(null, null),
      ),
    ).where((each) => isIn(each.day)).toList();
    final measured = [
      for (final entry in await MeasurementRepository().getAll())
        if (isIn(epochDay(entry.date))) entry,
    ];
    final habits = [
      for (final day in await HabitRepository().getSince(
        DailyHabits.keyOf(from),
      ))
        if (isIn(epochDay(DateTime.parse(day.day)))) day,
    ];
    final food = [
      for (final MapEntry(key: day, :value)
          in (await FoodRepository().getTotalsSince(DailyHabits.keyOf(from)))
              .entries)
        if (isIn(epochDay(DateTime.parse(day)))) value,
    ];

    final weighedDays = {
      for (final entry in await WeightRepository().getWeightEntriesByDateRange(
        null,
        null,
      ))
        epochDay(entry.date),
    };
    final (definitions, firstDays, logs) = await (
      HabitRepository().getDefinitions(),
      HabitRepository().getFirstDays(),
      HabitRepository().getLogsSince(DailyHabits.keyOf(from)),
    ).wait;
    final done = {
      for (final log in logs)
        (epochDay(DateTime.parse(log.day)), log.habitId): log.value,
    };

    /// How often [habit] was done, as the Habits page counts: from its first
    /// day on, and today only once it is.
    ReportLine? daysOf(HabitDefinition habit) {
      final since = habit.isAutomatic
          ? weighedDays.fold<int?>(
              null,
              (a, b) => a == null || b < a ? b : a,
            )
          : switch (firstDays[habit.id]) {
              final day? => epochDay(DateTime.parse(day)),
              null => null,
            };
      final count = recentDays(
        (day) => habit.isAutomatic
            ? weighedDays.contains(day)
            // Odd steps don't add up to the last digit.
            : (done[(day, habit.id!)] ?? 0) / habit.target >= .995,
        today: last,
        // Not a day before the report's own first.
        since: since == null || since > first ? since : first,
        days: last - first + 1,
      );
      return count.days == 0
          ? null
          : (
              label: habit.label(l10n),
              value: l10n.pdfHabitDays(count.done, count.days),
            );
    }

    /// Of the days it was logged on; null when there are none.
    double? average(Iterable<double> values) {
      final logged = values.where((value) => value > 0).toList();
      return logged.isEmpty
          ? null
          : logged.reduce((a, b) => a + b) / logged.length;
    }

    double? habit(Habit habit) => average(habits.map((day) => day[habit]));
    final isMinor = settings.isMinorIn(to.year);
    final eaten = food.isEmpty
        ? null
        : food.fold(Macros.zero, (sum, day) => sum + day) * (1 / food.length);
    final names = {
      MeasurementType.waist: l10n.measureWaist,
      MeasurementType.chest: l10n.measureChest,
      MeasurementType.hips: l10n.measureHips,
      MeasurementType.neck: l10n.measureNeck,
      MeasurementType.leftArm: l10n.measureLeftArm,
      MeasurementType.rightArm: l10n.measureRightArm,
      MeasurementType.leftThigh: l10n.measureLeftThigh,
      MeasurementType.rightThigh: l10n.measureRightThigh,
      MeasurementType.calves: l10n.measureCalves,
      if (!isMinor) MeasurementType.bodyFat: l10n.measureBodyFat,
    };

    return [
      if (weights.length > 1)
        change(
          l10n.pdfWeightTrend,
          kgToUnit(weights.first.kg, weightUnit),
          kgToUnit(weights.last.kg, weightUnit),
          weightUnit,
        ),
      for (final MapEntry(key: type, value: name) in names.entries)
        if ([
              for (final entry in measured)
                if (entry.type == type) entry.value,
            ]
            case final values when values.length > 1)
          change(
            name,
            type.isLength ? cmToUnit(values.first, length) : values.first,
            type.isLength ? cmToUnit(values.last, length) : values.last,
            type.isLength ? length : '%',
          ),
      if (habit(Habit.sleep) case final hours?)
        (
          label: l10n.bodyHabitSleep,
          value: l10n.pdfADay('${formatDecimal(tenth(hours))} h'),
        ),
      if (habit(Habit.steps) case final steps?)
        (label: l10n.bodyHabitSteps, value: l10n.pdfADay('${steps.round()}')),
      if (habit(Habit.water) case final glasses?)
        (
          label: l10n.bodyHabitWater,
          value: l10n.pdfADay(switch (settings.waterUnit) {
            WaterUnit.ml => '${settings.waterShown(glasses).round()} ml',
            WaterUnit.ounce =>
              '${formatDecimal(tenth(settings.waterShown(glasses)))} fl oz',
            WaterUnit.litre || WaterUnit.glass =>
              '${formatDecimal(tenth(glasses * BodySettings.defaultGlassMl / 1000))} l',
          }),
        ),
      for (final habit in definitions)
        if (habit.core == null && !habit.isArchived) ?daysOf(habit),
      if (eaten != null && !isMinor) ...[
        if (!settings.hideCalories)
          (
            label: l10n.pdfEnergy,
            value: l10n.pdfADay('${eaten.kcal.round()} kcal'),
          ),
        (
          label: l10n.macroProtein,
          value: l10n.pdfADay('${eaten.protein.round()} g'),
        ),
        if (!settings.hideCalories) ...[
          (
            label: l10n.macroCarbs,
            value: l10n.pdfADay('${eaten.carbs.round()} g'),
          ),
          (label: l10n.macroFat, value: l10n.pdfADay('${eaten.fat.round()} g')),
        ],
        // None in what was logged before 1.31.0.
        if (eaten.fiber >= .5)
          (
            label: l10n.macroFiber,
            value: l10n.pdfADay('${eaten.fiber.round()} g'),
          ),
      ],
    ];
  }
}
