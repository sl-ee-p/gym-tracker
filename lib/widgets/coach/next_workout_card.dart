import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_models.dart';
import '../../coach/today_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../models/exercise.dart';
import '../../providers/coach_provider.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/workout_provider.dart';
import '../../screens/templates_screen.dart';
import '../../screens/workout_screen.dart';
import '../../services/coach_service.dart';
import '../../utils/app_spacing.dart';
import 'coach_text.dart';

/// The Today hub's first card: the template the coach picks for today
/// ([TodayPlanner.pick]), each exercise's first-set target from the session
/// rules, and a button that starts it. The targets reach the workout through
/// the usual suggestion row; nothing is pre-filled.
class NextWorkoutCard extends StatelessWidget {
  const NextWorkoutCard({super.key});

  /// Exercises listed before "+N more".
  static const int maxListed = 6;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final coach = context.watch<CoachProvider>();
    final workouts = context.watch<WorkoutProvider>();
    final library = {
      for (final e in context.watch<ExerciseProvider>().exercises)
        if (e.id != null) e.id!: e,
    };
    final templates = [
      for (final t in workouts.templates)
        if (t.id != null)
          PlanTemplate(
            id: t.id!,
            name: t.name,
            exerciseIds: t.exerciseIds.where(library.containsKey).toList(),
          ),
    ];

    final Widget body;
    if (templates.every((t) => t.exerciseIds.isEmpty)) {
      body = const _NoTemplates();
    } else {
      final sessions = coach.recentSessions();
      final pick = sessions == null
          ? null
          : const TodayPlanner().pick(
              templates: templates,
              sessions: sessions,
              muscleGroups: {
                for (final e in library.values) e.id!: e.muscleGroups,
              },
              now: DateTime.now(),
            );
      body = pick == null
          ? const _Loading()
          : _Pick(
              pick: pick,
              template: templates.firstWhere((t) => t.id == pick.templateId),
              library: library,
            );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.event_available,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(l10n.coachNextWorkout, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: body,
            ),
          ],
        ),
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick({
    required this.pick,
    required this.template,
    required this.library,
  });

  final NextWorkoutPick pick;
  final PlanTemplate template;
  final Map<int, Exercise> library;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final coach = context.watch<CoachProvider>();
    final active = context.select<WorkoutProvider, bool>(
      (w) => w.hasActiveWorkout,
    );
    final ids = template.exerciseIds;
    final listed = ids.take(NextWorkoutCard.maxListed).toList();
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(template.name, style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(
          pick.daysSinceDone == null
              ? l10n.coachNextNotRecent
              : l10n.coachNextLastDone(pick.daysSinceDone!),
          style: muted,
        ),
        if (pick.restDays != null)
          Text(l10n.coachNextRested(pick.restDays!), style: muted),
        const SizedBox(height: AppSpacing.md),
        for (final id in listed)
          _ExerciseTarget(exercise: library[id]!, coach: coach),
        if (ids.length > listed.length)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              l10n.coachNextMore(ids.length - listed.length),
              style: muted,
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () =>
                active ? _openWorkout(context) : _start(context, template.id),
            icon: Icon(active ? Icons.play_arrow : Icons.add),
            label: Text(active ? l10n.coachNextContinue : l10n.coachNextStart),
          ),
        ),
      ],
    );
  }

  Future<void> _start(BuildContext context, int templateId) async {
    final l10n = AppLocalizations.of(context);
    try {
      await context.read<WorkoutProvider>().startWorkoutFromTemplate(
        templateId,
      );
    } catch (e) {
      debugPrint('Coach: could not start template $templateId: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.coachNextStartFailed)));
      }
      return;
    }
    if (context.mounted) _openWorkout(context);
  }

  void _openWorkout(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const WorkoutScreen()));
}

/// One exercise of the pick with its first-set target, or a placeholder of
/// the same height while its report loads.
class _ExerciseTarget extends StatelessWidget {
  const _ExerciseTarget({required this.exercise, required this.coach});

  final Exercise exercise;
  final CoachProvider coach;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final report = CoachService.supports(exercise)
        ? coach.reportFor(exercise)
        : null;
    final loading = report == null && CoachService.supports(exercise);
    final suggestion = report?.suggestion;
    final hasTarget =
        suggestion != null &&
        report!.status != CoachStatus.noData &&
        report.status != CoachStatus.unsupported;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              exercise.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          if (loading)
            Container(
              width: 96,
              height: 14,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
            )
          else
            Text(
              hasTarget
                  ? CoachText(l10n, report.unit).suggestion(suggestion)
                  : l10n.coachNextNoTarget,
              style: hasTarget
                  ? theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    )
                  : theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
            ),
        ],
      ),
    );
  }
}

class _NoTemplates extends StatelessWidget {
  const _NoTemplates();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.coachNextNoTemplatesTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.coachNextNoTemplatesBody,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const TemplatesScreen())),
          icon: const Icon(Icons.playlist_add_check),
          label: Text(l10n.coachNextOpenTemplates),
        ),
      ],
    );
  }
}

/// Roughly the shape of [_Pick], so the card doesn't jump when it loads.
class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget block(double w, double h) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        block(140, 24),
        block(180, 12),
        const SizedBox(height: AppSpacing.md),
        for (var i = 0; i < 3; i++) block(double.infinity, 16),
        const SizedBox(height: AppSpacing.md),
        block(double.infinity, 40),
      ],
    );
  }
}
