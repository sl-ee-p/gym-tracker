import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/body_math.dart';
import '../../body/body_shape.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_spacing.dart';
import '../../utils/body_regions.dart';
import '../../utils/length_format.dart';
import '../../utils/weight_format.dart';
import '../../widgets/body/body_state.dart';
import 'body_labels.dart';
import 'girths_card.dart';
import 'panel_parts.dart';
import 'plan_labels.dart';
import 'shape_edit.dart';
import 'weight_note.dart';

/// Under the figure on Shape: the numbers it is made from, and what they say.
class ShapePanel extends StatelessWidget {
  const ShapePanel({
    super.key,
    required this.state,
    required this.forecast,
    required this.onForecast,
  });

  final BodyState state;
  final bool forecast;
  final ValueChanged<bool> onForecast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final user = context.watch<UserProvider>();
    final body = context.watch<BodyProvider>();
    final settings = state.settings;
    final shape = state.shape;
    final lengthUnit = lengthUnitFor(user.weightUnit);
    final age = settings.ageIn(state.now.year);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.md),
        Text(l10n.bodyShapeTitle, style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        PanelNote(l10n.bodyShapeIntro),
        const SizedBox(height: AppSpacing.md),
        if (!state.isMinor) ...[
          ChoiceChips<bool>(
            choices: {false: l10n.bodyNow, true: l10n.bodyIn12Weeks},
            isSelected: (value) => value == forecast,
            onTap: onForecast,
          ),
          if (forecast)
            PanelNote(
              [
                l10n.bodyForecastNote(settings.goal.label(l10n)),
                if (state.inTwelveWeeksAsNow case final kg?)
                  l10n.bodyForecastPace(
                    '${formatTenth(kgToUnit(kg, user.weightUnit))} '
                    '${user.weightUnit}',
                  ),
              ].join(' '),
            ),
          const SizedBox(height: AppSpacing.md),
        ],
        PanelCard(
          title: l10n.bodyBasics,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l10n.bodySex, style: theme.textTheme.bodyLarge),
                ),
                ChoiceChips<BodySex>(
                  choices: {
                    BodySex.male: l10n.bodySexMale,
                    BodySex.female: l10n.bodySexFemale,
                  },
                  isSelected: (sex) => sex == settings.sex,
                  onTap: (sex) => user.updateBody((b) => b.copyWith(sex: sex)),
                ),
              ],
            ),
            _ValueRow(
              label: l10n.bodyBirthYear,
              value: age == null
                  ? null
                  : '${settings.birthYear} · ${l10n.bodyAge(age)}',
              onTap: () => editBirthYear(context, state),
            ),
            _ValueRow(
              label: l10n.bodyHeight,
              value: settings.heightCm == null
                  ? null
                  : formatLength(settings.heightCm!, lengthUnit: lengthUnit),
              onTap: () => editHeight(context, state),
            ),
            _ValueRow(
              label: l10n.bodyWeight,
              value: state.weightKg == null
                  ? null
                  : formatWeight(state.weightKg!, unit: user.weightUnit),
              onTap: () => editWeight(context, state),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        PanelCard(
          title: l10n.bodyTape,
          children: [
            for (final girth in BodyGirth.values) ...[
              _ValueRow(
                label: girth.label(l10n),
                // A tenth of what is shown, as in the figure's callouts.
                value:
                    '${formatDecimal((cmToUnit(shape[girth], lengthUnit) * 10).roundToDouble() / 10)} $lengthUnit',
                note: shape.measured.contains(girth)
                    ? null
                    : l10n.bodyEstimated,
                onTap: () => editGirth(context, state, girth),
              ),
              if (sidesOf(body, girth) case final sides?)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    sidesText(l10n, sides, lengthUnit),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: AppSpacing.sm),
            PanelNote(l10n.bodyTapeHint),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _Reading(state: state),
      ],
    );
  }
}

/// A value to tap and change.
class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.note,
  });

  final String label;

  /// Null when it isn't known.
  final String? value;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final known = value != null && note == null;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
            const SizedBox(width: AppSpacing.md),
            if (note case final note?)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: Text(
                  note,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            Text(
              value ?? AppLocalizations.of(context).commonAdd,
              style: theme.textTheme.titleSmall?.copyWith(
                color: value == null
                    ? scheme.primary
                    : known
                    ? scheme.onSurface
                    : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(Icons.chevron_right, size: 20, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// The ratios, the body fat and what to make of them.
class _Reading extends StatelessWidget {
  const _Reading({required this.state});

  final BodyState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shape = state.shape;
    final unit = context.select<UserProvider, String>((u) => u.weightUnit);
    final known =
        BodyShape.acceptsHeight(state.settings.heightCm) &&
        BodyShape.acceptsWeight(state.weightKg);
    if (!known) {
      return PanelCard(
        title: l10n.bodyReadingTitle,
        children: [PanelNote(l10n.bodyReadIncomplete)],
      );
    }
    final behind = behindThisWeek(state.effectiveIn(GlowPeriod.week));
    final lines = [
      for (final reading in BodyReading.of(shape))
        if (reading != BodyReading.measureForBodyFat || !state.isMinor)
          switch (reading) {
            BodyReading.underweight => l10n.bodyReadUnderweight,
            BodyReading.waistOverHalf => l10n.bodyReadWaistOver,
            BodyReading.waistHigh => l10n.bodyReadWaistHigh,
            BodyReading.waistFine => l10n.bodyReadWaistFine,
            BodyReading.measureForBodyFat => l10n.bodyReadMeasure,
          },
      // Seven centimetres and a half more at the navel (docs/BODY.md § 2).
      if (shape.sex == BodySex.female &&
          shape.waistToHeight < .5 &&
          shape.waistToHeight + 7.5 / shape.heightCm >= .5)
        l10n.bodyReadWaistSite,
      if (behind.isNotEmpty)
        l10n.bodyReadBehind(
          behind.map((r) => r.label(l10n).toLowerCase()).join(', '),
        ),
    ];
    return PanelCard(
      title: l10n.bodyReadingTitle,
      children: [
        PanelFigures(perRow: 3, [
          if (!state.isMinor)
            PanelFigure(
              value: '${shape.bodyFat.round()}%',
              label: switch (shape.bodyFatSource) {
                BodyFatSource.logged => l10n.bodyFatLogged,
                BodyFatSource.tape => l10n.bodyFatTape,
                BodyFatSource.waist => l10n.bodyFatWaist,
                BodyFatSource.guess => l10n.bodyFatGuess,
              },
            ),
          if (state.composition case final parts?) ...[
            PanelFigure(
              value: '${formatTenth(kgToUnit(parts.fatKg, unit))} $unit',
              label: l10n.bodyFatMass,
            ),
            PanelFigure(
              value: '${formatTenth(kgToUnit(parts.leanKg, unit))} $unit',
              label: l10n.bodyLeanMass,
            ),
            PanelFigure(
              value: formatTenth(parts.leanIndex),
              label: l10n.bodyLeanIndex,
            ),
          ],
          PanelFigure(
            value: formatDecimal(shape.waistToHeight),
            label: l10n.bodyWaistToHeight,
          ),
          if (shape.measured.containsAll(const [
            BodyGirth.waist,
            BodyGirth.hips,
          ]))
            PanelFigure(
              value: formatDecimal(shape.waistToHips),
              label: l10n.bodyWaistToHips,
            ),
          PanelFigure(
            value: formatDecimal(shape.chestToWaist),
            label: l10n.bodyChestToWaist,
          ),
        ]),
        for (final line in lines) ...[
          const SizedBox(height: AppSpacing.md),
          Text(line, style: Theme.of(context).textTheme.bodyMedium),
        ],
        const SizedBox(height: AppSpacing.md),
        PanelNote(l10n.bodyReadNote),
      ],
    );
  }
}
