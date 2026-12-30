import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../screens/body/body_labels.dart';
import '../../screens/body/food_screen.dart';
import '../../screens/body/macros_screen.dart';
import 'body_state.dart';
import 'macro_ring.dart';
import 'stage_tile.dart';

/// Today's food beside the figure. Opens the macro tracker; the plus goes
/// straight to the foods.
class MacroTile extends StatelessWidget {
  const MacroTile({super.key, required this.state});

  final BodyState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final quiet = state.settings.hideCalories;
    void open(Widget page) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => page));

    return StageTile(
      icon: MacroRing(
        progress: state.macroProgress(state.eaten, state.now),
        isProteinOnly: state.settings.hideCalories,
        size: 38,
        child: Icon(
          Icons.restaurant,
          size: 16,
          color: scheme.onSurface.withValues(alpha: .7),
        ),
      ),
      amount: formatWhole(
        context,
        quiet ? state.eaten.protein : state.eaten.kcal,
      ),
      unit: quiet ? 'g' : 'kcal',
      caption: quiet
          ? l10n.macroProtein
          : l10n.macroTileProtein(formatWhole(context, state.eaten.protein)),
      semanticLabel: l10n.macroTitle,
      semanticValue: macroSummary(context, state),
      isDone: state.proteinProgress >= 1,
      onTap: () => open(const MacrosScreen()),
      actions: [
        (
          icon: Icons.add,
          tooltip: l10n.macroAdd,
          onPressed: () => open(FoodScreen(day: state.now)),
        ),
      ],
    );
  }
}

/// The day so far, for a screen reader.
String macroSummary(BuildContext context, BodyState state) {
  final l10n = AppLocalizations.of(context);
  final protein = formatWhole(context, state.eaten.protein);
  return state.settings.hideCalories
      ? '${l10n.macroProtein} ${l10n.macroOf(protein, '${state.proteinTarget}')}'
      : l10n.macroTileValue(
          formatWhole(context, state.eaten.kcal),
          protein,
          '${state.proteinTarget}',
        );
}
