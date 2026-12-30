import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/habit_definition.dart';
import '../../providers/body_provider.dart';
import '../../screens/body/body_labels.dart';
import '../../screens/body/habit_sheet.dart';
import '../../screens/body/shape_edit.dart';
import 'body_state.dart';
import 'habit_icon.dart';
import 'stage_tile.dart';

/// One habit beside the figure: how much, how far along, and a step up or
/// down. Tapping it opens the habit, with the days before.
class HabitTile extends StatelessWidget {
  const HabitTile({super.key, required this.habit, required this.state});

  final HabitDefinition habit;
  final BodyState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final format = HabitFormat(context, state.settings);
    final value = state.habitValue(habit);
    final target = state.habitTarget(habit);
    final progress = state.habitProgress(habit);
    final label = habit.label(l10n);
    final by = state.habitStep(habit);

    StageTileAction step(IconData icon, String tooltip, double by) => (
      icon: icon,
      tooltip: tooltip,
      onPressed: by < 0 && value <= 0 || by > 0 && value >= habit.most
          ? null
          : () => context.read<BodyProvider>().changeHabit(habit, by),
    );

    return StageTile(
      icon: HabitIcon(habit: habit, progress: progress, size: 38),
      amount: format.amount(habit, value),
      unit: format.unit(habit, value),
      caption: label,
      semanticLabel: label,
      semanticValue: habit.isCheck
          ? format.full(habit, value)
          : l10n.bodyHabitProgress(
              format.full(habit, value),
              format.full(habit, target),
            ),
      isDone: progress >= 1,
      onTap: () => showHabitSheet(context, habit),
      actions: habit.isCheck
          ? [
              (
                icon: value > 0
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
                tooltip: l10n.habitToggle(label),
                onPressed: () => toggleHabit(context, state, habit),
              ),
            ]
          : [
              step(Icons.remove, l10n.bodyHabitLess(label), -by),
              step(Icons.add, l10n.bodyHabitMore(label), by),
            ],
    );
  }
}

/// Ticks [habit] or takes the tick away; the weigh-in asks for the weight.
Future<void> toggleHabit(
  BuildContext context,
  BodyState state,
  HabitDefinition habit, {
  DateTime? day,
}) async {
  if (habit.isAutomatic) {
    // One of another day is logged under Progress, with its date.
    if (day == null) await editWeight(context, state);
    return;
  }
  final done = state.habitValue(habit, day) > 0;
  await context.read<BodyProvider>().setHabit(habit, done ? 0 : 1, day: day);
}
