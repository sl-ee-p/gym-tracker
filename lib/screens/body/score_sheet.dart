import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../utils/app_spacing.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/body/body_state.dart';
import '../../widgets/body/habit_icon.dart';
import 'body_labels.dart';
import 'panel_parts.dart';

/// What the day's score is made of, and how steady the week is.
Future<void> showScoreSheet(BuildContext context) =>
    showAppSheet<void>(context: context, builder: (_) => const _ScoreSheet());

class _ScoreSheet extends StatelessWidget {
  const _ScoreSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final l10n = AppLocalizations.of(context);
    final state = BodyState.of(context);
    final score = state.score;

    Widget row(Widget icon, String title, String? under, String points) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              SizedBox(width: 32, child: icon),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.bodyLarge),
                    if (under != null) Text(under, style: muted),
                  ],
                ),
              ),
              Text(points, style: theme.textTheme.titleSmall),
            ],
          ),
        );
    String percent(double value) => '${(value * 100).round()}%';

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .8,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.bodyScoreLabel(score.points),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (score.setPoints > 0)
              row(
                const Icon(Icons.fitness_center),
                l10n.scoreSets,
                l10n.bodySetsOf(score.setsDone, score.setsPlanned),
                l10n.bodySetsOf(score.setsEarned, score.setPoints),
              )
            else if (state.isRestDay)
              PanelNote(l10n.bodyRestDayBody),
            if (score.habitPoints > 0)
              row(
                const Icon(Icons.checklist),
                l10n.habitsTitle,
                l10n.scoreHabitsEach,
                l10n.bodySetsOf(
                  score.points - score.setsEarned,
                  score.habitPoints,
                ),
              ),
            const Divider(),
            for (final habit in state.habitList)
              row(
                HabitIcon(
                  habit: habit,
                  progress: state.habitProgress(habit),
                  size: 28,
                ),
                habit.label(l10n),
                state.habitCredit(habit) > state.habitProgress(habit)
                    ? l10n.scoreWeekDone
                    : l10n.habitThisWeek(
                        state.habitThisWeek(habit),
                        habit.weeklyTarget,
                      ),
                percent(state.habitCredit(habit)),
              ),
            if (!state.isMinor)
              row(
                const Icon(Icons.restaurant),
                l10n.macroProtein,
                l10n.macroOf(
                  formatWhole(context, state.eaten.protein),
                  formatWhole(context, state.proteinTarget),
                ),
                percent(state.proteinProgress),
              ),
            const SizedBox(height: AppSpacing.md),
            PanelNote(l10n.habitNoStreak),
          ],
        ),
      ),
    );
  }
}
