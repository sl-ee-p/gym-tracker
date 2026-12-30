import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/habit_definition.dart';
import '../../providers/body_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../widgets/body/body_state.dart';
import '../../widgets/body/habit_icon.dart';
import '../../widgets/body/habit_tile.dart';
import 'body_labels.dart';
import 'day_nav.dart';
import 'habit_sheet.dart';
import 'habits_screen.dart';
import 'panel_parts.dart';

/// The habits of a day: today those that aren't beside the figure, on a day
/// before all of them.
class HabitsCard extends StatelessWidget {
  const HabitsCard({
    super.key,
    required this.state,
    required this.day,
    required this.onDay,
  });

  final BodyState state;

  /// Null is today.
  final DateTime? day;
  final ValueChanged<DateTime?> onDay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final habits = [
      for (final habit in state.habitList)
        if (day != null || !state.pinnedHabits.contains(habit)) habit,
    ];
    void manage() => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const HabitsScreen()));
    return PanelCard(
      title: l10n.habitsTitle,
      trailing: IconButton(
        onPressed: manage,
        icon: const Icon(Icons.tune),
        tooltip: l10n.habitsManage,
      ),
      children: [
        DayNav(
          day: day ?? state.now,
          onDay: (to) => onDay(isSameDay(to, state.now) ? null : to),
        ),
        for (final habit in habits)
          _HabitRow(state: state, habit: habit, day: day),
        if (habits.isEmpty) ...[
          PanelNote(l10n.habitsNoMore),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: manage,
              icon: const Icon(Icons.add),
              label: Text(l10n.habitAdd),
            ),
          ),
        ],
      ],
    );
  }
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({
    required this.state,
    required this.habit,
    required this.day,
  });

  final BodyState state;
  final HabitDefinition habit;
  final DateTime? day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final format = HabitFormat(context, state.settings);
    final body = context.read<BodyProvider>();
    final label = habit.label(l10n);
    final value = state.habitValue(habit, day);
    final step = state.habitStep(habit);
    final under = habit.isCheck
        ? (habit.cue?.isNotEmpty ?? false)
              ? habit.cue!
              : l10n.habitThisWeek(
                  state.habitThisWeek(habit),
                  habit.weeklyTarget,
                )
        : l10n.bodyHabitProgress(
            format.amount(habit, value),
            format.full(habit, state.habitTarget(habit, day)),
          );
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: () => showHabitSheet(context, habit, day: day),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Row(
                  children: [
                    HabitIcon(
                      habit: habit,
                      progress: state.habitProgress(habit, day),
                      size: 32,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: theme.textTheme.bodyLarge),
                          Text(
                            under,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (habit.isCheck)
          IconButton(
            // A weigh-in of another day is logged with its date elsewhere.
            onPressed: habit.isAutomatic && day != null
                ? null
                : () => toggleHabit(context, state, habit, day: day),
            icon: Icon(
              value > 0 ? Icons.check_circle : Icons.radio_button_unchecked,
              color: value > 0 ? scheme.secondary : null,
            ),
            tooltip: l10n.habitToggle(label),
          )
        else ...[
          IconButton(
            onPressed: value <= 0
                ? null
                : () => body.changeHabit(habit, -step, day: day),
            icon: const Icon(Icons.remove),
            tooltip: l10n.bodyHabitLess(label),
          ),
          IconButton(
            onPressed: value >= habit.most
                ? null
                : () => body.changeHabit(habit, step, day: day),
            icon: const Icon(Icons.add),
            tooltip: l10n.bodyHabitMore(label),
          ),
        ],
      ],
    );
  }
}
