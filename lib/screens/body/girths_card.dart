import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/body_shape.dart';
import '../../body/recomposition.dart';
import '../../body/weight_trend.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../models/body_measurement.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../utils/length_format.dart';
import '../../utils/weight_format.dart';
import '../../widgets/body/body_state.dart';
import 'panel_chart.dart';
import 'panel_parts.dart';
import 'weight_note.dart';

/// What the chart can show.
enum _Girth { waist, chest, arms, thighs, hips, lean }

/// Days back; null is everything.
enum ChartRange {
  weeks12(84),
  year(365),
  all(null);

  const ChartRange(this.days);

  final int? days;

  String label(AppLocalizations l) => switch (this) {
    ChartRange.weeks12 => l.bodyRange12Weeks,
    ChartRange.year => l.bodyRangeYear,
    ChartRange.all => l.bodyRangeAll,
  };
}

/// "L 36.2 · R 36.8 cm (+1.7%)".
String sidesText(AppLocalizations l10n, SideDifference sides, String unit) {
  return l10n.bodySides(
    formatTenth(cmToUnit(sides.left, unit)),
    formatTenth(cmToUnit(sides.right, unit)),
    unit,
    formatSigned((sides.percent * 10).roundToDouble() / 10),
  );
}

/// A girth over the weeks, left and right apart, or the fat-free mass.
class GirthsCard extends StatefulWidget {
  const GirthsCard({super.key, required this.state});

  final BodyState state;

  @override
  State<GirthsCard> createState() => _GirthsCardState();
}

class _GirthsCardState extends State<GirthsCard> {
  _Girth _shown = _Girth.waist;
  ChartRange _range = ChartRange.weeks12;

  static String _label(AppLocalizations l, _Girth girth) => switch (girth) {
    _Girth.waist => l.measureWaist,
    _Girth.chest => l.measureChest,
    _Girth.arms => l.bodyArms,
    _Girth.thighs => l.bodyThighs,
    _Girth.hips => l.measureHips,
    _Girth.lean => l.bodyLeanChoice,
  };

  /// The last value of each day.
  static List<DayValue> _daysOf(BodyProvider body, MeasurementType type) {
    final days = <int, double>{
      for (final entry in body.measurements)
        if (entry.type == type) epochDay(entry.date): entry.value,
    };
    return [
      for (final MapEntry(key: day, :value) in days.entries)
        (day: day, value: value),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final body = context.watch<BodyProvider>();
    final weightUnit = context.select<UserProvider, String>(
      (u) => u.weightUnit,
    );
    final state = widget.state;
    final isLean = _shown == _Girth.lean;
    final unit = isLean ? weightUnit : lengthUnitFor(weightUnit);
    double shown(double value) =>
        isLean ? kgToUnit(value, unit) : cmToUnit(value, unit);

    final types = switch (_shown) {
      _Girth.waist => [MeasurementType.waist],
      _Girth.chest => [MeasurementType.chest],
      _Girth.hips => [MeasurementType.hips],
      _Girth.arms => [MeasurementType.leftArm, MeasurementType.rightArm],
      _Girth.thighs => [MeasurementType.leftThigh, MeasurementType.rightThigh],
      _Girth.lean => const <MeasurementType>[],
    };
    final days = _range.days;
    final from = days == null ? null : epochDay(state.now) - days;
    final raw = isLean
        ? [leanMassOver(state, body)]
        : [for (final type in types) _daysOf(body, type)];
    final thighs = _shown == _Girth.thighs;
    final series = [
      for (final (i, points) in raw.indexed)
        ChartSeries(
          color: i == 0 && raw.length > 1 ? scheme.primary : scheme.secondary,
          name: raw.length == 1
              ? null
              : i == 0
              ? (thighs ? l10n.bodyLeftThigh : l10n.bodyLeft)
              : (thighs ? l10n.bodyRightThigh : l10n.bodyRight),
          points: [
            for (final point in points)
              if (from == null || point.day > from)
                (day: point.day, value: shown(point.value)),
          ],
        ),
    ].where((each) => each.points.isNotEmpty).toList();
    final isCurve = series.any((each) => each.points.length > 1);

    final sides = switch (_shown) {
      _Girth.arms => sidesOf(body, BodyGirth.arm),
      _Girth.thighs => sidesOf(body, BodyGirth.thigh),
      _ => null,
    };
    final both = _shown != _Girth.waist || state.isMinor
        ? null
        : WeightAndWaist.of(
            waists: [
              for (final point in raw.single)
                if (from == null || point.day > from) point,
            ],
            trend: body.weightTrend,
          );
    String value(double v) => '${formatTenth(v)} $unit';
    String date(int day) =>
        L10nFormat.monthDay(addDays(state.now, day - epochDay(state.now)));

    return PanelCard(
      title: l10n.bodyGirthsTitle,
      children: [
        ChoiceChips<_Girth>(
          choices: {
            for (final girth in _Girth.values)
              if (girth != _Girth.lean || state.composition != null)
                girth: _label(l10n, girth),
          },
          isSelected: (girth) => girth == _shown,
          onTap: (girth) => setState(() => _shown = girth),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (!isCurve)
          PanelNote(l10n.bodyGirthsEmpty)
        else
          PanelChart(
            series: series,
            format: value,
            semanticLabel: [
              for (final each in series)
                l10n.bodyChartSummary(
                  [_label(l10n, _shown), ?each.name].join(' '),
                  value(each.points.first.value),
                  date(each.points.first.day),
                  value(each.points.last.value),
                  date(each.points.last.day),
                ),
            ].join('. '),
          ),
        const SizedBox(height: AppSpacing.sm),
        ChoiceChips<ChartRange>(
          choices: {
            for (final range in ChartRange.values) range: range.label(l10n),
          },
          isSelected: (range) => range == _range,
          onTap: (range) => setState(() => _range = range),
        ),
        if (both != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _WeightAndWaistNote(both, weightUnit: weightUnit, lengthUnit: unit),
        ],
        if (sides != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            sidesText(l10n, sides, unit),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          PanelNote(l10n.bodySidesHint),
        ],
      ],
    );
  }
}

/// "In 12 weeks: weight steady (−0.2 kg), waist −2.1 cm", and what that
/// usually means when it means something.
class _WeightAndWaistNote extends StatelessWidget {
  const _WeightAndWaistNote(
    this.both, {
    required this.weightUnit,
    required this.lengthUnit,
  });

  final WeightAndWaist both;
  final String weightUnit;
  final String lengthUnit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String say(String change, {required bool isSteady}) =>
        isSteady ? l10n.changeSteady(change) : change;
    final waist = (cmToUnit(both.waistCm, lengthUnit) * 10).roundToDouble();
    final meaning = switch (both.meaning) {
      Recomposition.fatForMuscle => l10n.weightWaistRecomp,
      Recomposition.gainWithoutWaist => l10n.weightWaistGain,
      Recomposition.fatLoss => l10n.weightWaistLoss,
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.weightWaist(
            both.weeks,
            say(
              formatChange(both.kg, weightUnit),
              isSteady: both.isWeightSteady,
            ),
            say(
              '${formatSigned(waist / 10)} $lengthUnit',
              isSteady: both.isWaistSteady,
            ),
          ),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (meaning != null) ...[const SizedBox(height: 2), PanelNote(meaning)],
      ],
    );
  }
}

/// The last left and right of [girth], when they were measured within a
/// fortnight of each other.
SideDifference? sidesOf(BodyProvider body, BodyGirth girth) {
  final types = BodyState.typesOf(girth);
  if (types.length != 2) return null;
  final left = body.latest(types[0]), right = body.latest(types[1]);
  if (left == null || right == null || left.value <= 0) return null;
  if (daysBetween(left.date, right.date).abs() > SideDifference.mostDays) {
    return null;
  }
  return SideDifference(left: left.value, right: right.value);
}

/// The fat-free mass on each day a body fat, or a girth it is worked out
/// from, was logged: with the girths known by then and the weight's trend.
List<DayValue> leanMassOver(BodyState state, BodyProvider body) {
  final trend = body.weightTrend;
  if (trend.isEmpty || state.composition == null) return const [];
  const girths = {
    MeasurementType.neck: BodyGirth.neck,
    MeasurementType.waist: BodyGirth.waist,
    MeasurementType.hips: BodyGirth.hips,
  };
  final known = <BodyGirth, double>{};
  double? logged;
  final result = <int, double>{};
  var at = 0;
  for (final entry in body.measurements) {
    final girth = girths[entry.type];
    if (girth != null) {
      known[girth] = entry.value;
    } else if (entry.type == MeasurementType.bodyFat) {
      logged = entry.value;
    } else {
      continue;
    }
    final day = epochDay(entry.date);
    while (at + 1 < trend.length && trend[at + 1].day <= day) {
      at++;
    }
    final DayWeight weight = trend[at];
    final shape = BodyShape.resolve(
      sex: state.shape.sex,
      heightCm: state.shape.heightCm,
      weightKg: weight.kg,
      girths: known,
      bodyFatPercent: logged,
    );
    // One kind of figure for the whole curve: another formula would look
    // like a change of the body.
    if (shape.bodyFatSource != state.shape.bodyFatSource) continue;
    result[day] = BodyComposition(
      weightKg: weight.kg,
      fatPercent: shape.bodyFat,
      heightCm: shape.heightCm,
      sex: shape.sex,
    ).leanKg;
  }
  return [
    for (final MapEntry(key: day, :value) in result.entries)
      (day: day, value: value),
  ];
}
