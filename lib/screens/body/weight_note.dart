import 'package:material_ui/material_ui.dart';

import '../../body/weight_trend.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/weight_format.dart';
import '../../widgets/body/body_state.dart';
import 'panel_parts.dart';
import 'plan_labels.dart';

/// "−0.4 kg", "+0.2 kg", "0 kg": a change, to a tenth.
String formatChange(double kg, String unit) {
  final shown = (kgToUnit(kg, unit) * 10).roundToDouble() / 10;
  return '${_signed(shown, formatDecimal(shown.abs()))} $unit';
}

/// "−0.5", "+0.25", "0": a signed number, to a hundredth.
String formatSigned(double value) {
  final shown = (value * 100).roundToDouble() / 100;
  return _signed(shown, formatDecimal(shown.abs()));
}

/// "36.8", to a tenth.
String formatTenth(double value) =>
    formatDecimal((value * 10).roundToDouble() / 10);

String _signed(double value, String text) => value == 0
    ? text
    : value > 0
    ? '+$text'
    : '−$text';

/// How much the weight changes in a week, and how that suits the goal.
/// Nothing at all for under 18s.
class WeightRateNote extends StatelessWidget {
  const WeightRateNote({super.key, required this.state, required this.unit});

  final BodyState state;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (state.isMinor) return const SizedBox.shrink();
    final percent = state.weeklyPercent;
    if (percent == null) return PanelNote(l10n.bodyRateNeeds);

    final goal = state.forecastGoal;
    final (low, high) = WeightPace.zoneOf(
      goal,
      experienced: state.isExperienced,
    );
    final name = state.settings.goal.label(l10n);
    final note = switch (WeightPace.of(
      percent,
      goal,
      experienced: state.isExperienced,
    )) {
      WeightPace.losingFast => l10n.bodyPaceFast,
      _ when state.isLeanEnough => null,
      WeightPace.onTrack => l10n.bodyPaceGood(name),
      WeightPace.over || WeightPace.under => l10n.bodyPaceZone(
        name,
        formatSigned(low),
        formatSigned(high),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.bodyRate(
            formatChange(state.weeklyKg!, unit),
            formatSigned(percent),
          ),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (note != null) ...[const SizedBox(height: 2), PanelNote(note)],
      ],
    );
  }
}
