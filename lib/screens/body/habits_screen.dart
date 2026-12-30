import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/habit_definition.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_spacing.dart';
import '../../widgets/body/body_state.dart';
import '../../widgets/body/habit_icon.dart';
import '../../widgets/reminder_setting.dart';
import '../../widgets/system_nav_bar_spacer.dart';
import 'body_labels.dart';
import 'habit_editor.dart';
import 'panel_parts.dart';

/// The habits in use, the ones to add, and what goes with them: the evening
/// reminder and the day's score.
class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = BodyState.of(context);
    final body = context.watch<BodyProvider>();
    final user = context.watch<UserProvider>();
    final format = HabitFormat(context, state.settings);
    final all = body.allHabitDefinitions;
    final removed = [
      for (final habit in all)
        if (habit.isArchived) habit,
    ];
    final presets = [
      for (final preset in HabitPreset.values)
        if (!all.any((habit) => habit.preset == preset)) preset,
    ];

    Future<void> delete(HabitDefinition habit) async {
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.habitDeleteTitle(habit.label(l10n))),
          content: Text(l10n.habitDeleteBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.commonDelete),
            ),
          ],
        ),
      );
      if (sure == true) await body.deleteHabit(habit);
    }

    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(title: Text(l10n.habitsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PanelCard(
                    title: l10n.habitsYours,
                    children: [
                      for (final habit in state.habitList)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: HabitIcon(
                            habit: habit,
                            progress: state.habitProgress(habit),
                            size: 32,
                          ),
                          title: Text(habit.label(l10n)),
                          subtitle: Text(
                            [
                              if (!habit.isCheck)
                                l10n.habitADay(
                                  format.full(habit, habit.target),
                                ),
                              l10n.habitAWeek(habit.weeklyTarget),
                              if (habit.isPinned) l10n.habitBesideFigure,
                            ].join(' · '),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => editHabit(context, habit),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      PanelNote(l10n.habitsScoreNote),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PanelCard(
                    title: l10n.habitAdd,
                    children: [
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          for (final preset in presets)
                            ActionChip(
                              avatar: Icon(habitIcons[preset.icon], size: 18),
                              label: Text(
                                HabitDefinition.ofPreset(
                                  preset,
                                  sortOrder: 0,
                                ).label(l10n),
                              ),
                              onPressed: () => body.saveHabit(
                                HabitDefinition.ofPreset(
                                  preset,
                                  sortOrder: all.last.sortOrder + 1,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      OutlinedButton.icon(
                        onPressed: () => editHabit(context),
                        icon: const Icon(Icons.add),
                        label: Text(l10n.habitNew),
                      ),
                    ],
                  ),
                  if (removed.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    PanelCard(
                      title: l10n.habitsRemoved,
                      children: [
                        for (final habit in removed)
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  habit.label(l10n),
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                              ),
                              IconButton(
                                onPressed: () => body.saveHabit(
                                  habit.copyWith(archivedAt: () => null),
                                ),
                                icon: const Icon(Icons.undo),
                                tooltip: l10n.habitRestore,
                              ),
                              // The app's own three always can come back.
                              if (habit.core == null)
                                IconButton(
                                  onPressed: () => delete(habit),
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: l10n.commonDelete,
                                ),
                            ],
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  PanelCard(
                    children: [
                      ReminderSetting(
                        icon: Icons.notifications_outlined,
                        title: l10n.habitReminder,
                        schedule: state.settings.habitReminder,
                        defaultDays: const {1, 2, 3, 4, 5, 6, 7},
                        onChanged: user.updateHabitReminder,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.speed),
                        title: Text(l10n.scoreShow),
                        subtitle: Text(l10n.scoreShowBody),
                        value: !state.settings.hideDayScore,
                        onChanged: (on) => user.updateBody(
                          (b) => b.copyWith(hideDayScore: !on),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
