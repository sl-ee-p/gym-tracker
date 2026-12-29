import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/body_shape.dart';
import '../../l10n/app_localizations.dart';
import '../../models/body_measurement.dart';
import '../../models/body_settings.dart';
import '../../providers/body_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/length_format.dart';
import '../../utils/weight_format.dart';
import '../../widgets/body/body_state.dart';
import '../../widgets/body/number_sheet.dart';
import 'body_labels.dart';

/// Asks for a girth and logs it with today's date: both sides for the arms
/// and the thighs, which PlateLog keeps apart.
Future<void> editGirth(
  BuildContext context,
  BodyState state,
  BodyGirth girth,
) async {
  final l10n = AppLocalizations.of(context);
  final body = context.read<BodyProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final unit = lengthUnitFor(context.read<UserProvider>().weightUnit);
  final types = BodyState.typesOf(girth);
  final typed = await showNumberSheet(
    context,
    title: girth.label(l10n),
    hint: girth.howTo(l10n, state.shape.sex),
    fields: [
      for (final (i, type) in types.indexed)
        NumberField(
          label: types.length == 1
              ? girth.label(l10n)
              : switch ((girth, i)) {
                  (BodyGirth.thigh, 0) => l10n.bodyLeftThigh,
                  (BodyGirth.thigh, _) => l10n.bodyRightThigh,
                  (_, 0) => l10n.bodyLeft,
                  _ => l10n.bodyRight,
                },
          unit: unit,
          min: cmToUnit(girth.min, unit),
          max: cmToUnit(girth.max, unit),
          value: switch (body.latest(type)?.value) {
            final cm? => cmToUnit(cm, unit),
            null => null,
          },
        ),
    ],
  );
  if (typed == null) return;
  try {
    final changed = <MeasurementType, double>{};
    for (final (i, value) in typed.indexed) {
      if (value == null) continue;
      final cm = unitToCm(value, unit).clamp(girth.min, girth.max).toDouble();
      final old = body.latest(types[i])?.value;
      // Left as it was: not a new measurement. Compared as shown, since a
      // value stored in cm doesn't come back exactly from two decimals of an
      // inch.
      if (old != null &&
          formatDecimal(cmToUnit(old, unit)) ==
              formatDecimal(cmToUnit(cm, unit))) {
        continue;
      }
      changed[types[i]] = cm;
    }
    await body.logMeasurements(changed);
  } catch (e) {
    debugPrint('Body: could not save the measurement: $e');
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.measureSaveError('$e'))),
    );
  }
}

/// Asks for today's weight and logs it as a weigh-in.
Future<void> editWeight(BuildContext context, BodyState state) async {
  final l10n = AppLocalizations.of(context);
  final body = context.read<BodyProvider>();
  final user = context.read<UserProvider>();
  final progress = context.read<ProgressProvider?>();
  final messenger = ScaffoldMessenger.of(context);
  final unit = user.weightUnit;
  final kg = state.weightKg;
  final typed = await showNumberSheet(
    context,
    title: l10n.bodyWeight,
    hint: l10n.bodyWeightHint,
    fields: [
      NumberField(
        label: l10n.bodyWeight,
        unit: unit,
        min: kgToUnit(BodyShape.minWeight, unit),
        max: kgToUnit(BodyShape.maxWeight, unit),
        value: kg == null ? null : kgToUnit(kg, unit),
      ),
    ],
  );
  final value = typed?.single;
  if (value == null) return;
  try {
    // Left as it was, it is the same weight again: read back from two
    // decimals of a pound it would be another one.
    final same =
        kg != null && formatDecimal(value) == formatDecimal(kgToUnit(kg, unit));
    final typedKg = (same ? kg : unitToKg(value, unit))
        .clamp(BodyShape.minWeight, BodyShape.maxWeight)
        .toDouble();
    await body.logWeight(typedKg);
    await user.updateCurrentWeight(typedKg);
    await progress?.reloadBodyWeight();
  } catch (e) {
    debugPrint('Body: could not save the weight: $e');
    messenger.showSnackBar(SnackBar(content: Text(l10n.weightAddError('$e'))));
  }
}

Future<void> editHeight(BuildContext context, BodyState state) async {
  final l10n = AppLocalizations.of(context);
  final user = context.read<UserProvider>();
  final unit = lengthUnitFor(user.weightUnit);
  final cm = state.settings.heightCm;
  final typed = await showNumberSheet(
    context,
    title: l10n.bodyHeight,
    clearable: true,
    fields: [
      NumberField(
        label: l10n.bodyHeight,
        unit: unit,
        min: cmToUnit(BodyShape.minHeight, unit),
        max: cmToUnit(BodyShape.maxHeight, unit),
        value: cm == null ? null : cmToUnit(cm, unit),
      ),
    ],
  );
  if (typed == null) return;
  final value = typed.single;
  await user.updateBody(
    (b) => b.copyWith(
      heightCm: () => value == null
          ? null
          : unitToCm(
              value,
              unit,
            ).clamp(BodyShape.minHeight, BodyShape.maxHeight).toDouble(),
    ),
  );
}

Future<void> editBirthYear(BuildContext context, BodyState state) async {
  final l10n = AppLocalizations.of(context);
  final user = context.read<UserProvider>();
  final typed = await showNumberSheet(
    context,
    title: l10n.bodyBirthYear,
    hint: l10n.bodyBirthYearHint,
    clearable: true,
    fields: [
      NumberField(
        label: l10n.bodyBirthYear,
        unit: '',
        min: (state.now.year - BodySettings.maxAge).toDouble(),
        max: (state.now.year - BodySettings.minAge).toDouble(),
        value: state.settings.birthYear?.toDouble(),
        decimals: false,
      ),
    ],
  );
  if (typed == null) return;
  await user.updateBody(
    (b) => b.copyWith(birthYear: () => typed.single?.round()),
  );
}
