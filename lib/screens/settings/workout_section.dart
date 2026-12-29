import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../dialogs/target_weight_dialog.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../models/reminder_schedule.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/weight_format.dart';
import '../../widgets/coach/coach_goal_picker.dart';
import '../../widgets/coach/coach_reset.dart';
import '../categories_screen.dart';

/// Settings: units, the training goal, workout logging, reminders and the
/// exercise library.
class WorkoutSection extends StatefulWidget {
  const WorkoutSection({super.key});

  @override
  State<WorkoutSection> createState() => _WorkoutSectionState();
}

class _WorkoutSectionState extends State<WorkoutSection> {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Unit Preferences
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).settingsUnits,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                
                Consumer<UserProvider>(
                  builder: (context, userProvider, child) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.straighten),
                      title: Text(AppLocalizations.of(context).settingsWeightUnit),
                      subtitle: Text(userProvider.weightUnit.toUpperCase()),
                      trailing: DropdownButton<String>(
                        value: userProvider.weightUnit,
                        items: [
                          DropdownMenuItem(value: 'kg', child: Text(AppLocalizations.of(context).settingsKilograms)),
                          DropdownMenuItem(value: 'lbs', child: Text(AppLocalizations.of(context).settingsPounds)),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            userProvider.updateWeightUnit(value);
                          }
                        },
                      ),
                    );
                  },
                ),

                Consumer<UserProvider>(
                  builder: (context, userProvider, child) {
                    final unit = userProvider.weightUnit;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.fitness_center),
                      title: Text(AppLocalizations.of(context).settingsDefaultBar),
                      subtitle: Text(
                        AppLocalizations.of(context).settingsDefaultBarBody,
                      ),
                      trailing: Text(
                        formatWeight(userProvider.defaultBarWeightKg,
                            unit: unit),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      onTap: () => _editDefaultBarWeight(userProvider),
                    );
                  },
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Training goal
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).settingsGoals,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                Consumer<UserProvider>(
                  builder: (context, userProvider, child) {
                    final goal = userProvider.weeklyWorkoutGoal;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.flag_outlined),
                          title: Text(AppLocalizations.of(context).settingsWeeklyGoal),
                          subtitle: Text(
                            AppLocalizations.of(context).settingsWeeklyGoalBody,
                          ),
                          trailing: Text(
                            AppLocalizations.of(context).settingsGoalPerWeek(goal),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        // A slider rather than a text field: the useful
                        // range is small and bounded, and 1-7 covers every
                        // realistic training split.
                        Slider(
                          value: goal.clamp(1, 7).toDouble(),
                          min: 1,
                          max: 7,
                          divisions: 6,
                          label: '$goal',
                          onChanged: (value) => userProvider
                              .updateWeeklyWorkoutGoal(value.round()),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.monitor_weight_outlined),
                          title: Text(AppLocalizations.of(context).settingsTargetWeight),
                          subtitle: Text(
                            AppLocalizations.of(context).settingsTargetWeightBody,
                          ),
                          trailing: Text(
                            userProvider.targetWeight == null
                                ? AppLocalizations.of(context).commonNotSet
                                : userProvider
                                    .formatWeight(userProvider.targetWeight!),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          onTap: () => showTargetWeightDialog(context),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Workout logging options
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).settingsWorkoutSection,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                // These only switch the extra inputs on or off. Anything
                // already logged keeps showing either way.
                Consumer<UserProvider>(
                  builder: (context, userProvider, child) {
                    return Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(Icons.add_circle_outline),
                          title: Text(AppLocalizations.of(context).settingsPartials),
                          subtitle: Text(
                            AppLocalizations.of(context).settingsPartialsBody,
                          ),
                          value: userProvider.partialRepsEnabled,
                          onChanged: userProvider.updatePartialRepsEnabled,
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(Icons.speed),
                          title: Text(AppLocalizations.of(context).settingsRpe),
                          subtitle: Text(AppLocalizations.of(context).settingsRpeBody),
                          value: userProvider.rpeEnabled,
                          onChanged: userProvider.updateRpeEnabled,
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(Icons.trending_up),
                          title: Text(
                            AppLocalizations.of(context).coachSettingTitle,
                          ),
                          subtitle: Text(
                            AppLocalizations.of(context).coachSettingSubtitle,
                          ),
                          value: userProvider.coachEnabled,
                          onChanged: userProvider.updateCoachEnabled,
                        ),
                        if (userProvider.coachEnabled) ...[
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.flag_outlined),
                            title: Text(
                              AppLocalizations.of(context)
                                  .coachGoalSettingTitle,
                            ),
                            subtitle: Text(
                              coachGoalName(
                                AppLocalizations.of(context),
                                userProvider.coachGoal,
                              ),
                            ),
                            onTap: () => showCoachGoalDialog(context),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            secondary: const Icon(Icons.bedtime_outlined),
                            title: Text(
                              AppLocalizations.of(context)
                                  .readinessSettingTitle,
                            ),
                            subtitle: Text(
                              AppLocalizations.of(context)
                                  .readinessSettingSubtitle,
                            ),
                            value: userProvider.readinessPrompt,
                            onChanged: userProvider.updateReadinessPrompt,
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.restart_alt),
                            title: Text(
                              AppLocalizations.of(context).coachResetTitle,
                            ),
                            subtitle: Text(
                              AppLocalizations.of(context)
                                  .coachResetAllSubtitle,
                            ),
                            onTap: () => confirmCoachReset(context),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Reminders
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).settingsReminders,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Consumer<UserProvider>(
                  builder: (context, userProvider, child) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ReminderSetting(
                          icon: Icons.fitness_center,
                          title: AppLocalizations.of(context).settingsWorkoutReminder,
                          schedule: userProvider.workoutReminder,
                          defaultDays: const {1, 3, 5},
                          onChanged: userProvider.updateWorkoutReminder,
                        ),
                        const Divider(height: 24),
                        _ReminderSetting(
                          icon: Icons.monitor_weight_outlined,
                          title: AppLocalizations.of(context).settingsWeighInReminder,
                          schedule: userProvider.weighInReminder,
                          defaultDays: const {1},
                          onChanged: userProvider.updateWeighInReminder,
                        ),
                        const Divider(height: 24),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(Icons.volume_up_outlined),
                          title: Text(AppLocalizations.of(context).settingsNotificationSound),
                          subtitle: Text(
                            AppLocalizations.of(context).settingsNotificationSoundBody,
                          ),
                          value: userProvider.notificationSoundEnabled,
                          onChanged:
                              userProvider.updateNotificationSoundEnabled,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Exercise library management
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).settingsExerciseLibrary,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                Consumer<ExerciseProvider>(
                  builder: (context, exerciseProvider, child) {
                    final count = exerciseProvider.categories.length;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.category),
                      title: Text(AppLocalizations.of(context).commonCategories),
                      subtitle: Text(
                        AppLocalizations.of(context).settingsCategoriesBody(count),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const CategoriesScreen(),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Prompts for the fallback bar weight used by the plate calculator when an
  /// exercise doesn't define its own. Entered and shown in the display unit;
  /// stored as kg like every other weight.
  Future<void> _editDefaultBarWeight(UserProvider userProvider) async {
    final unit = userProvider.weightUnit;
    final result = await showDialog<double>(
      context: context,
      builder: (context) => _DefaultBarWeightDialog(
        unit: unit,
        initialKg: userProvider.defaultBarWeightKg,
      ),
    );
    if (result != null) await userProvider.updateDefaultBarWeight(result);
  }
}

class _DefaultBarWeightDialog extends StatefulWidget {
  const _DefaultBarWeightDialog({
    required this.unit,
    required this.initialKg,
  });

  final String unit;
  final double initialKg;

  @override
  State<_DefaultBarWeightDialog> createState() =>
      _DefaultBarWeightDialogState();
}

class _DefaultBarWeightDialogState extends State<_DefaultBarWeightDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: formatWeightValue(widget.initialKg, unit: widget.unit),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final kg = parseWeightToKg(_controller.text, unit: widget.unit);
    if (kg == null || kg <= 0) {
      setState(() {
        _errorText = AppLocalizations.of(context).validationInvalid;
      });
      return;
    }
    Navigator.of(context).pop(kg);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.settingsDefaultBar),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: const [DecimalWeightInputFormatter()],
        decoration: InputDecoration(
          labelText: l10n.settingsBarWeight,
          suffixText: widget.unit,
          helperText: l10n.settingsBarWeightHelp,
          errorText: _errorText,
        ),
        onChanged: (_) {
          if (_errorText != null) setState(() => _errorText = null);
        },
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

/// One weekly reminder: an on/off switch, the weekdays it fires on, and the
/// time. Every change saves immediately and reschedules — see
/// UserProvider.updateWorkoutReminder.
class _ReminderSetting extends StatelessWidget {
  const _ReminderSetting({
    required this.icon,
    required this.title,
    required this.schedule,
    required this.defaultDays,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final ReminderSchedule schedule;

  /// The days a freshly switched-on reminder starts with, so the switch
  /// alone does something useful.
  final Set<int> defaultDays;
  final Future<void> Function(ReminderSchedule) onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = schedule.isEnabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(icon),
          title: Text(title),
          subtitle: Text(enabled
              ? AppLocalizations.of(context).settingsReminderAt(_describeDays(context, schedule.days), formatMinutesOfDay(schedule.minutesOfDay))
              : AppLocalizations.of(context).commonOff),
          value: enabled,
          onChanged: (on) => onChanged(ReminderSchedule(
            days: on ? defaultDays : const {},
            minutesOfDay: schedule.minutesOfDay,
          )),
        ),
        if (enabled) ...[
          Wrap(
            spacing: 4,
            children: [
              for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                FilterChip(
                  label: Text(
                    L10nFormat.weekdayNarrow(day),
                    semanticsLabel: L10nFormat.weekday(day),
                  ),
                  showCheckmark: false,
                  selected: schedule.days.contains(day),
                  onSelected: (selected) {
                    final days = Set<int>.from(schedule.days);
                    selected ? days.add(day) : days.remove(day);
                    onChanged(ReminderSchedule(
                        days: days, minutesOfDay: schedule.minutesOfDay));
                  },
                ),
            ],
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: Text(AppLocalizations.of(context).settingsTime),
            trailing: Text(
              formatMinutesOfDay(schedule.minutesOfDay),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime:
                    TimeOfDay(hour: schedule.hour, minute: schedule.minute),
              );
              if (picked == null) return;
              await onChanged(ReminderSchedule(
                days: schedule.days,
                minutesOfDay: picked.hour * 60 + picked.minute,
              ));
            },
          ),
        ],
      ],
    );
  }

  static String _describeDays(BuildContext context, Set<int> days) {
    if (days.length == 7) return AppLocalizations.of(context).settingsEveryDay;
    return (days.toList()..sort()).map(L10nFormat.weekdayShort).join(', ');
  }
}
