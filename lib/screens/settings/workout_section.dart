import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../dialogs/target_weight_dialog.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/weight_format.dart';
import '../../widgets/coach/coach_goal_picker.dart';
import '../../widgets/coach/coach_reset.dart';
import '../../widgets/reminder_setting.dart';
import '../categories_screen.dart';
import '../customize_rest_screen.dart';
import '../customize_workout_screen.dart';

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
                    final l10n = AppLocalizations.of(context);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.straighten),
                            const SizedBox(width: 16),
                            Expanded(
                              // On its own for a screen reader, right before its choices.
                              child: Semantics(
                                container: true,
                                header: true,
                                child: Text(
                                  l10n.settingsWeightUnit,
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: 'kg',
                              label: Text(l10n.settingsKilograms),
                            ),
                            ButtonSegment(
                              value: 'lbs',
                              label: Text(l10n.settingsPounds),
                            ),
                          ],
                          selected: {userProvider.weightUnit},
                          onSelectionChanged: (selection) {
                            userProvider.updateWeightUnit(selection.first);
                          },
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 8),

                Consumer<UserProvider>(
                  builder: (context, userProvider, child) {
                    final unit = userProvider.weightUnit;
                    // Its own button, or the card's title is read as part of it.
                    return Semantics(
                      container: true,
                      child: ListTile(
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
                      ),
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
                          // Not "50%".
                          semanticFormatterCallback: (value) =>
                              AppLocalizations.of(context)
                                  .settingsGoalPerWeek(value.round()),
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
                Consumer<UserProvider>(
                  builder: (context, userProvider, child) {
                    return Column(
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.tune),
                          title: Text(
                            AppLocalizations.of(context).customiseWorkoutTitle,
                          ),
                          subtitle: Text(
                            AppLocalizations.of(context).customiseWorkoutTile,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const CustomizeWorkoutScreen(),
                            ),
                          ),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.timer_outlined),
                          title: Text(
                            AppLocalizations.of(context).restTimerTitle,
                          ),
                          subtitle: Text(
                            AppLocalizations.of(context).customiseRestTile,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const CustomizeRestScreen(),
                            ),
                          ),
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
                        ReminderSetting(
                          icon: Icons.fitness_center,
                          title: AppLocalizations.of(context).settingsWorkoutReminder,
                          schedule: userProvider.workoutReminder,
                          defaultDays: const {1, 3, 5},
                          onChanged: userProvider.updateWorkoutReminder,
                        ),
                        const Divider(height: 24),
                        ReminderSetting(
                          icon: Icons.monitor_weight_outlined,
                          title: AppLocalizations.of(context).settingsWeighInReminder,
                          schedule: userProvider.weighInReminder,
                          defaultDays: const {1},
                          onChanged: userProvider.updateWeighInReminder,
                        ),
                        const Divider(height: 24),
                        ReminderSetting(
                          icon: Icons.checklist,
                          title: AppLocalizations.of(context).habitReminder,
                          schedule: userProvider.body.habitReminder,
                          defaultDays: const {1, 2, 3, 4, 5, 6, 7},
                          onChanged: userProvider.updateHabitReminder,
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
          helperMaxLines: 2,
          errorMaxLines: 2,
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
