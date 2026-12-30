import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/body_math.dart';
import '../../body/body_region.dart';
import '../../body/training_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../models/body_settings.dart';
import '../../models/exercise.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/workout_provider.dart';
import '../../utils/app_spacing.dart';
import '../../utils/body_regions.dart';
import '../../widgets/body/body_state.dart';
import '../templates_screen.dart';
import 'energy_card.dart';
import 'macros_screen.dart';
import 'panel_parts.dart';
import 'plan_labels.dart';

/// Under the figure on Plan: what to train for, and the week that follows.
class PlanPanel extends StatelessWidget {
  const PlanPanel({super.key, required this.state});

  final BodyState state;

  static List<(PlanDay, List<PlannedLift>)> weekOf(BodyState state) =>
      trainingWeek(
        settings: state.settings,
        library: [
          for (final exercise in state.library.values)
            if (!exercise.isArchived)
              (
                id: exercise.id!,
                name: exercise.name,
                lastDone: state.lastDone[exercise.id],
              ),
        ],
      );

  /// The glow of the planned week.
  static List<double> heatOf(BodyState state) {
    final sets = <BodyRegion, double>{};
    for (final (_, lifts) in weekOf(state)) {
      for (final lift in lifts) {
        // The library's own muscle groups where the lift is in it, so the
        // plan glows as the workout will.
        final counts = setCountsOf(
          lift.exerciseId == null
              ? lift.movement.muscleGroups
              : state.library[lift.exerciseId]!.muscleGroups,
          lift.sets,
        );
        counts.forEach((region, count) {
          sets[region] = (sets[region] ?? 0) + count.effective;
        });
      }
    }
    return [
      for (final region in BodyRegion.values)
        GlowPeriod.week.heat(sets[region] ?? 0),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final user = context.read<UserProvider>();
    final settings = state.settings;
    final week = weekOf(state);
    void change(BodySettings Function(BodySettings) to) => user.updateBody(to);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.md),
        Text(l10n.bodyPlanTitle, style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        PanelNote(l10n.bodyPlanIntro),
        const SizedBox(height: AppSpacing.md),
        PanelCard(
          title: l10n.bodyGoalTitle,
          children: [
            ChoiceChips<BodyGoal>(
              choices: {for (final g in BodyGoal.values) g: g.label(l10n)},
              isSelected: (g) => g == settings.goal,
              onTap: (g) => change((b) => b.copyWith(goal: g)),
            ),
            if (state.isLeanEnough &&
                !state.isMinor &&
                !settings.hideCalories) ...[
              const SizedBox(height: AppSpacing.xs),
              PanelNote(l10n.bodyGoalLeanEnough),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text(l10n.bodyDaysTitle, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (
                  var d = BodySettings.minDays;
                  d <= BodySettings.maxDays;
                  d++
                )
                  ButtonSegment(value: d, label: Text('$d')),
              ],
              selected: {settings.trainingDays},
              onSelectionChanged: (days) =>
                  change((b) => b.copyWith(trainingDays: days.single)),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(l10n.bodyEquipmentTitle, style: theme.textTheme.titleSmall),
            ChoiceChips<Equipment>(
              choices: {for (final e in Equipment.values) e: e.label(l10n)},
              isSelected: (e) => e == settings.equipment,
              onTap: (e) => change((b) => b.copyWith(equipment: e)),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(l10n.bodyPriorityTitle, style: theme.textTheme.titleSmall),
            ChoiceChips<BodyRegion>(
              choices: {
                for (final region in _choosable) region: region.label(l10n),
              },
              isSelected: settings.priorities.contains,
              onTap: (region) => change(
                (b) => b.copyWith(
                  priorities: b.priorities.contains(region)
                      ? ({...b.priorities}..remove(region))
                      : {...b.priorities, region},
                ),
              ),
            ),
            PanelNote(l10n.bodyMusclePriorityHint),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        PanelCard(
          title: l10n.bodyWeekTitle,
          children: [
            for (final (i, (day, lifts)) in week.indexed) ...[
              if (i > 0) const Divider(height: AppSpacing.xl),
              Text(day.label(l10n), style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              for (final lift in lifts) _LiftLine(lift: lift),
            ],
            const SizedBox(height: AppSpacing.md),
            PanelNote(l10n.bodyWeekProgress),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: () => _save(context, week),
              icon: const Icon(Icons.bookmark_add_outlined),
              label: Text(l10n.bodySavePlan),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _EatCard(state: state),
        if (state.energySoFar != null) ...[
          const SizedBox(height: AppSpacing.lg),
          EnergyCard(state: state),
        ],
      ],
    );
  }

  /// The muscles some movement trains first: only they can get the extra set.
  static final _choosable = [
    for (final region in BodyRegion.values)
      if (prioritizableRegions.contains(region)) region,
  ];

  /// Adds the week to the templates, and to the library what it lacks.
  Future<void> _save(
    BuildContext context,
    List<(PlanDay, List<PlannedLift>)> week,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final exercises = context.read<ExerciseProvider>();
    final workouts = context.read<WorkoutProvider>();
    final user = context.read<UserProvider>();
    final goal = user.weeklyWorkoutGoal;
    var moveGoal = goal != week.length;
    final missing = <String, Movement>{
      for (final (_, lifts) in week)
        for (final lift in lifts)
          if (lift.exerciseId == null) lift.name: lift.movement,
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.bodySavePlanTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                l10n.bodySavePlanBody(week.length),
                if (missing.isNotEmpty)
                  l10n.bodySavePlanNew(missing.length, missing.keys.join(', ')),
              ].join('\n\n'),
            ),
            // Otherwise the last days of the plan would show as rest days.
            if (goal != week.length)
              StatefulBuilder(
                builder: (context, setState) => CheckboxListTile(
                  value: moveGoal,
                  onChanged: (on) => setState(() => moveGoal = on!),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: const EdgeInsets.only(top: AppSpacing.sm),
                  title: Text(l10n.bodySavePlanGoal(week.length, goal)),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final ids = <String, int>{};
      for (final MapEntry(key: name, value: movement) in missing.entries) {
        // An archived one with this name comes back rather than twice.
        final known = exercises.findByName(name);
        if (known != null) {
          if (known.isArchived) {
            await exercises.updateExercise(
              known.copyWith(clearArchivedAt: true),
            );
          }
          ids[name] = known.id!;
          continue;
        }
        final category = exercises.categories
            .where((c) => c.name == movement.category)
            .followedBy(exercises.categories)
            .first;
        final added = await exercises.addExercise(
          Exercise(
            name: name,
            categoryId: category.id!,
            muscleGroups: movement.muscleGroups,
            loadType: state.settings.equipment == Equipment.none
                ? LoadType.bodyweight
                : LoadType.external,
          ),
        );
        ids[name] = added.id!;
      }
      // Newest first in the list: the last day goes in first.
      for (final (day, lifts) in week.reversed) {
        await workouts.createTemplate(
          name: day.label(l10n),
          exerciseIds: [
            for (final lift in lifts) lift.exerciseId ?? ids[lift.name]!,
          ],
          setCounts: [for (final lift in lifts) lift.sets],
        );
      }
      if (moveGoal) await user.updateWeeklyWorkoutGoal(week.length);
    } catch (e) {
      debugPrint('Body: could not save the plan: $e');
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.bodyPlanSaved(week.length)),
        persist: false,
        action: SnackBarAction(
          label: l10n.commonTemplates,
          onPressed: () => navigator.push(
            MaterialPageRoute<void>(builder: (_) => const TemplatesScreen()),
          ),
        ),
      ),
    );
  }
}

class _LiftLine extends StatelessWidget {
  const _LiftLine({required this.lift});

  final PlannedLift lift;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final seconds = lift.rest.inSeconds;
    final rest =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                text: lift.name,
                children: [
                  if (lift.exerciseId == null)
                    TextSpan(
                      text: '  ${l10n.bodyLiftNew}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.secondary,
                      ),
                    ),
                ],
              ),
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                lift.repsMin == null
                    ? l10n.bodyLiftToLimit(lift.sets)
                    : l10n.bodyLiftReps(
                        lift.sets,
                        lift.repsMin!,
                        lift.repsMax!,
                      ),
                style: theme.textTheme.titleSmall,
              ),
              Text(
                l10n.bodyLiftRest(rest),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EatCard extends StatelessWidget {
  const _EatCard({required this.state});

  final BodyState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final energy = state.energy;
    final targets = state.macroTargets;
    final quiet = state.settings.hideCalories;
    String number(int v) => MaterialLocalizations.of(context).formatDecimal(v);
    return PanelCard(
      title: l10n.bodyEatTitle,
      children: [
        if (state.isMinor)
          PanelNote(l10n.bodyEatMinor)
        else if (targets == null)
          PanelNote(l10n.bodyEatIncomplete)
        else ...[
          PanelFigures([
            if (!quiet)
              PanelFigure(
                value: number(targets.kcal),
                label: state.settings.macroTargets == null
                    ? l10n.bodyEatTarget
                    : l10n.macroTargetsKcal,
              ),
            PanelFigure(
              value: '${targets.protein} g',
              label: l10n.bodyEatProtein,
            ),
            if (quiet)
              PanelFigure(value: '${targets.fiber} g', label: l10n.bodyEatFiber)
            else if (energy != null)
              PanelFigure(
                value: number(energy.maintenance),
                label: l10n.bodyEatUsed,
              ),
          ]),
          const SizedBox(height: AppSpacing.md),
          MacroNote(state: state),
        ],
      ],
    );
  }
}
