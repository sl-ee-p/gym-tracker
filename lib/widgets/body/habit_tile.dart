import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/daily_habits.dart';
import '../../providers/body_provider.dart';
import '../../screens/body/body_labels.dart';
import '../../utils/app_spacing.dart';
import 'body_state.dart';
import 'habit_icon.dart';
import 'number_sheet.dart';

/// One habit beside the figure: how much, how far along, and a step up or
/// down. Tapping the number types it.
class HabitTile extends StatelessWidget {
  const HabitTile({super.key, required this.habit, required this.state});

  final Habit habit;
  final BodyState state;

  static const width = 94.0;

  Future<void> _type(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final body = context.read<BodyProvider>();
    final now = state.habits[habit];
    final typed = await showNumberSheet(
      context,
      title: habit.label(l10n),
      hint: switch (habit) {
        Habit.water => l10n.bodyHabitWaterHint,
        Habit.protein => l10n.bodyHabitProteinHint(
          state.targetOf(habit).round(),
        ),
        _ => null,
      },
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final value = state.habits[habit];
    final progress = state.progressOf(habit);
    final done = progress >= 1;
    final label = habit.label(l10n);
    final amount = formatHabit(context, habit, value);
    final unit = habit.unit(l10n, value);

    Widget button(IconData icon, String tooltip, double by) => Expanded(
      child: IconButton(
        onPressed: by < 0 && value == 0
            ? null
            : () => context.read<BodyProvider>().changeHabit(habit, by),
        icon: Icon(icon, size: 20),
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minHeight: 44),
      ),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: width,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow.withValues(alpha: .82),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: done
              ? scheme.secondary
              : scheme.outlineVariant.withValues(alpha: .6),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              label: label,
              value: l10n.bodyHabitProgress(
                '$amount $unit',
                '${formatHabit(context, habit, state.targetOf(habit))} $unit',
              ),
              child: ExcludeSemantics(
                child: InkWell(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.lg),
                  ),
                  onTap: () => _type(context),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 10, 4, 2),
                    child: Column(
                      children: [
                        HabitIcon(habit: habit, progress: progress, size: 38),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text.rich(
                            TextSpan(
                              text: amount,
                              style: theme.textTheme.titleLarge,
                              children: [
                                if (unit.isNotEmpty)
                                  TextSpan(
                                    text: ' $unit',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Text(
                          label,
                          maxLines: 1,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                button(Icons.remove, l10n.bodyHabitLess(label), -habit.step),
                button(Icons.add, l10n.bodyHabitMore(label), habit.step),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
