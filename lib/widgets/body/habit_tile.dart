import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/daily_habits.dart';
import '../../providers/body_provider.dart';
import '../../screens/body/body_labels.dart';
import 'body_state.dart';
import 'habit_icon.dart';
import 'number_sheet.dart';
import 'stage_tile.dart';

/// One habit beside the figure: how much, how far along, and a step up or
/// down. Tapping the number types it.
class HabitTile extends StatelessWidget {
  const HabitTile({super.key, required this.habit, required this.state});

  final Habit habit;
  final BodyState state;

  Future<void> _type(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final body = context.read<BodyProvider>();
    final now = state.habits[habit];
    final typed = await showNumberSheet(
      context,
      title: habit.label(l10n),
      hint: habit == Habit.water ? l10n.bodyHabitWaterHint : null,
      fields: [
        NumberField(
          label: habit.label(l10n),
          unit: habit.unit(l10n, 2),
          min: 0,
          max: habit.most,
          value: now == 0 ? null : now,
          decimals: habit == Habit.sleep || habit == Habit.water,
        ),
      ],
    );
    final value = typed?.single;
    if (value != null) {
      await body.changeHabit(habit, value - body.today[habit]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = state.habits[habit];
    final progress = state.habits.progress(habit);
    final label = habit.label(l10n);
    final amount = formatHabit(context, habit, value);
    final unit = habit.unit(l10n, value);

    StageTileAction step(IconData icon, String tooltip, double by) => (
      icon: icon,
      tooltip: tooltip,
      onPressed: by < 0 && value <= 0 || by > 0 && value >= habit.most
          ? null
          : () => context.read<BodyProvider>().changeHabit(habit, by),
    );

    return StageTile(
      icon: HabitIcon(habit: habit, progress: progress, size: 38),
      amount: amount,
      unit: unit,
      caption: label,
      semanticLabel: label,
      semanticValue: l10n.bodyHabitProgress(
        formatHabitWithUnit(context, habit, value),
        formatHabitWithUnit(context, habit, habit.target),
      ),
      isDone: progress >= 1,
      onTap: () => _type(context),
      actions: [
        step(Icons.remove, l10n.bodyHabitLess(label), -habit.step),
        step(Icons.add, l10n.bodyHabitMore(label), habit.step),
      ],
    );
  }
}
