import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/feature_settings.dart';
import '../providers/user_provider.dart';
import '../utils/app_spacing.dart';
import '../utils/weight_format.dart';
import '../widgets/setting_tiles.dart';
import '../widgets/system_nav_bar_spacer.dart';

/// What the workout screen shows and how its set form works (plan 14, M1),
/// with the coach's row in it (M2).
/// Opened from Settings and from the workout screen's own menu. Every change
/// applies at once, like those of Customise Home.
class CustomizeWorkoutScreen extends StatelessWidget {
  const CustomizeWorkoutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final user = context.read<UserProvider>();
    final isDefault = context.select<UserProvider, bool>(
      (user) => user.settings.isDefault(WorkoutSettings.all),
    );
    final (unit, partials, rpe, coach) = context
        .select<UserProvider, (String, bool, bool, bool)>(
          (user) => (
            user.weightUnit,
            user.partialRepsEnabled,
            user.rpeEnabled,
            user.coachEnabled,
          ),
        );
    final coachRow = context.setting(WorkoutSettings.coachRow);
    final steps = context.setting(WorkoutSettings.stepButtons);
    final weightStep = WorkoutSettings.weightStep(unit);

    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(
        title: Text(l10n.customiseWorkoutTitle),
        actions: [
          if (!isDefault)
            // An icon: beside the word, the Italian title was cut off.
            IconButton(
              onPressed: () => user.resetSettings(WorkoutSettings.all),
              icon: const Icon(Icons.restart_alt),
              tooltip: l10n.commonReset,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(
            l10n.customiseWorkoutBody,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _Group(
            title: l10n.customiseWorkoutForm,
            children: [
              SettingChoice(
                WorkoutSettings.stepButtons,
                icon: Icons.exposure,
                title: l10n.settingStepButtons,
                options: [
                  for (final value in StepButtons.values)
                    (
                      value: value,
                      label: switch (value) {
                        StepButtons.both => l10n.settingStepBoth,
                        StepButtons.weight => l10n.settingStepWeight,
                        StepButtons.reps => l10n.settingStepReps,
                        StepButtons.off => l10n.commonOff,
                      },
                      body: null,
                    ),
                ],
              ),
              if (steps.hasWeight)
                SettingChoice(
                  weightStep,
                  // Its choices are others in the other unit.
                  key: ValueKey(unit),
                  icon: Icons.fitness_center,
                  title: l10n.settingWeightStep,
                  options: [
                    (
                      value: null,
                      label: l10n.settingAutomatic,
                      body: l10n.settingWeightStepAuto,
                    ),
                    for (final step in weightStep.values)
                      (
                        value: step,
                        label: '${formatDecimal(step)} $unit',
                        body: null,
                      ),
                  ],
                ),
              if (steps.hasReps)
                SettingChoice(
                  WorkoutSettings.repsStep,
                  icon: Icons.repeat,
                  title: l10n.settingRepsStep,
                  options: [
                    for (final step in WorkoutSettings.repsStep.values)
                      (
                        value: step,
                        label: l10n.commonRepCount(step.round()),
                        body: null,
                      ),
                  ],
                ),
              SettingChoice(
                WorkoutSettings.lastTime,
                icon: Icons.history,
                title: l10n.settingLastTime,
                options: [
                  for (final value in LastTimeView.values)
                    (
                      value: value,
                      label: switch (value) {
                        LastTimeView.sets => l10n.settingLastTimeSets,
                        LastTimeView.line => l10n.settingLastTimeLine,
                        LastTimeView.off => l10n.commonOff,
                      },
                      body: null,
                    ),
                ],
              ),
              SettingChoice(
                WorkoutSettings.copyLast,
                icon: Icons.replay,
                title: l10n.settingCopyLast,
                options: [
                  for (final value in CopyLast.values)
                    (
                      value: value,
                      label: switch (value) {
                        CopyLast.weight => l10n.settingCopyWeight,
                        CopyLast.weightAndReps => l10n.settingCopyBoth,
                        CopyLast.off => l10n.commonOff,
                      },
                      body: null,
                    ),
                ],
              ),
              SettingChoice(
                WorkoutSettings.note,
                icon: Icons.edit_note,
                title: l10n.setNoteChip,
                options: [
                  for (final value in NoteField.values)
                    (
                      value: value,
                      label: switch (value) {
                        NoteField.chip => l10n.settingNoteChip,
                        NoteField.open => l10n.settingNoteOpen,
                        NoteField.off => l10n.commonOff,
                      },
                      body: null,
                    ),
                ],
              ),
              SettingSwitch(
                WorkoutSettings.warmupButton,
                icon: Icons.whatshot_outlined,
                title: l10n.settingWarmupButton,
              ),
              SettingSwitch(
                WorkoutSettings.continuesSet,
                icon: Icons.playlist_add,
                title: l10n.settingContinues,
                subtitle: l10n.settingContinuesBody,
              ),
              SettingSwitch(
                WorkoutSettings.plateCalculator,
                icon: Icons.calculate_outlined,
                title: l10n.settingPlateCalculator,
                subtitle: l10n.settingPlateCalculatorBody,
              ),
              // These two only switch the extra inputs on or off. Anything
              // already logged keeps showing either way.
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.add_circle_outline),
                title: Text(l10n.settingsPartials),
                subtitle: Text(l10n.settingsPartialsBody),
                value: partials,
                onChanged: user.updatePartialRepsEnabled,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.speed),
                title: Text(l10n.settingsRpe),
                subtitle: Text(l10n.settingsRpeBody),
                value: rpe,
                onChanged: user.updateRpeEnabled,
              ),
              SettingSwitch(
                WorkoutSettings.oddSetQuestion,
                icon: Icons.help_outline,
                title: l10n.settingOddSet,
                subtitle: l10n.settingOddSetBody,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          _Group(
            title: l10n.customiseWorkoutCoach,
            children: [
              if (coach) ...[
                SettingChoice(
                  WorkoutSettings.coachRow,
                  icon: Icons.auto_graph,
                  title: l10n.settingCoachRow,
                  options: [
                    for (final value in CoachRow.values)
                      (
                        value: value,
                        label: switch (value) {
                          CoachRow.all => l10n.settingCoachRowAll,
                          CoachRow.target => l10n.settingCoachRowTarget,
                          CoachRow.off => l10n.commonOff,
                        },
                        body: value == CoachRow.off
                            ? l10n.settingCoachRowOff
                            : null,
                      ),
                  ],
                ),
                if (coachRow == CoachRow.all) ...[
                  SettingSwitch(
                    WorkoutSettings.coachPlates,
                    icon: Icons.album_outlined,
                    title: l10n.settingCoachPlates,
                  ),
                  SettingSwitch(
                    WorkoutSettings.coachReason,
                    icon: Icons.short_text,
                    title: l10n.settingCoachReason,
                    subtitle: l10n.settingCoachReasonBody,
                  ),
                  SettingSwitch(
                    WorkoutSettings.coachWarmup,
                    icon: Icons.whatshot_outlined,
                    title: l10n.settingCoachWarmup,
                  ),
                  SettingSwitch(
                    WorkoutSettings.coachRest,
                    icon: Icons.timer_outlined,
                    title: l10n.settingCoachRest,
                  ),
                ],
                if (coachRow != CoachRow.off) ...[
                  SettingSwitch(
                    WorkoutSettings.coachRating,
                    icon: Icons.thumbs_up_down_outlined,
                    title: l10n.settingCoachRating,
                    subtitle: l10n.settingCoachRatingBody,
                  ),
                  SettingSwitch(
                    WorkoutSettings.deloadOffer,
                    icon: Icons.pause_circle_outline,
                    title: l10n.settingDeloadOffer,
                    subtitle: l10n.settingDeloadOfferBody,
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
              ],
              // On its own for a screen reader, like the title.
              Semantics(
                container: true,
                child: Text(
                  l10n.customiseWorkoutCoachBody,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          _Group(
            title: l10n.customiseWorkoutScreen,
            children: [
              SettingSwitch(
                WorkoutSettings.counts,
                icon: Icons.tag,
                title: l10n.settingCounts,
              ),
              SettingSwitch(
                WorkoutSettings.muscles,
                icon: Icons.accessibility_new,
                title: l10n.settingMuscles,
              ),
              SettingSwitch(
                WorkoutSettings.restButton,
                icon: Icons.timer_outlined,
                title: l10n.settingRestButton,
                subtitle: l10n.settingElseInMenu,
              ),
              SettingSwitch(
                WorkoutSettings.supersetButton,
                icon: Icons.link,
                title: l10n.settingSupersetButton,
                subtitle: l10n.settingElseInMenu,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // On its own for a screen reader, or it is read as part of the
          // first row.
          Semantics(
            container: true,
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...children,
        ],
      ),
    ),
  );
}
