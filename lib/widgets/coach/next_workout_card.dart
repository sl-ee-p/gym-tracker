import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_models.dart';
import '../../coach/today_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../models/exercise.dart';
import '../../providers/coach_provider.dart';
import '../../providers/workout_provider.dart';
import '../../screens/templates_screen.dart';
import '../../screens/workout_screen.dart';
import '../../services/coach_service.dart';
import '../../utils/app_spacing.dart';
import '../start_workout.dart';
import 'coach_reset.dart';
import 'coach_text.dart';
import 'coach_today.dart';
import 'coach_why_sheet.dart';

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
    final today = CoachToday.of(context);
    final pick = today.pick;

    final Widget body;
    if (!today.hasTemplates) {
      body = const _NoTemplates();
    } else {
      body = pick == null
          ? const _Loading()
          : _Pick(
              pick: pick,
              template: today.templateById(pick.templateId)!,
              library: today.library,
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
                Expanded(
                  child: Text(
                    l10n.coachNextWorkout,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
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
    final reports = _reports(coach, listed);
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
          _ExerciseTarget(
            exercise: library[id]!,
            report: reports[id],
            onTap: _whyHandler(context, coach, library[id]!, reports[id]),
          ),
        if (ids.length > listed.length)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              l10n.coachNextMore(ids.length - listed.length),
              style: muted,
            ),
          ),
        if (reports.values.any(_countsOnOrder))
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(l10n.coachNextOrder, style: muted),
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

  /// Each of [listed]'s reports at its place in the template (docs/COACH.md
  /// § 19): after the sets the template plans ahead of it, or as many as the
  /// lifter usually does. Null while one loads.
  Map<int, CoachReport?> _reports(CoachProvider coach, List<int> listed) {
    final before = <int>[];
    final reports = <int, CoachReport?>{};
    for (final id in listed) {
      final exercise = library[id]!;
      if (CoachService.supports(exercise)) {
        reports[id] = coach.plannedReportFor(exercise, before);
      }
      final sets = template.setCounts[id] ?? coach.usualSetsFor(id) ?? 0;
      before.addAll(List.filled(sets, id));
    }
    return reports;
  }

  /// Opens the Why sheet for [exercise] at its planned place in the template.
  /// Null while loading or when there is nothing to explain (no data or an
  /// unsupported external lift).
  VoidCallback? _whyHandler(
    BuildContext context,
    CoachProvider coach,
    Exercise exercise,
    CoachReport? report,
  ) {
    if (report == null) return null;
    final hasTarget =
        report.suggestion != null &&
        report.status != CoachStatus.noData &&
        report.status != CoachStatus.unsupported;
    final needsBodyWeight =
        report.status == CoachStatus.unsupported &&
        report.loadType != LoadType.external &&
        CoachService.supports(exercise);
    if (!hasTarget && !needsBodyWeight) return null;
    return () => showCoachWhySheet(
      context,
      report: report,
      plateLoaded: isPlateLoaded(exercise, report),
      confidence: hasTarget ? coach.confidenceFor(exercise) : null,
      exerciseName: exercise.name,
      onReset: hasTarget
          ? () => confirmCoachReset(
              context,
              exerciseId: exercise.id,
              exerciseName: exercise.name,
            )
          : null,
    );
  }

  /// The target moved because of the template's order.
  static bool _countsOnOrder(CoachReport? report) =>
      report?.suggestion?.reasons.any(CoachText.isContextShift) ?? false;

  Future<void> _start(BuildContext context, int templateId) => startWorkoutWith(
    context,
    (workouts) => workouts.startWorkoutFromTemplate(templateId),
  );

  void _openWorkout(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const WorkoutScreen()));
}

/// One exercise of the pick with its first-set target, or a placeholder of
/// the same height while its report loads.
class _ExerciseTarget extends StatelessWidget {
  const _ExerciseTarget({
    required this.exercise,
    required this.report,
    this.onTap,
  });

  final Exercise exercise;

  /// Null while it loads, or for a lift the coach doesn't steer.
  final CoachReport? report;

  /// Opens the exercise's Why sheet at its place in the template.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final report = this.report;
    final loading = report == null && CoachService.supports(exercise);
    final suggestion = report?.suggestion;
    final hasTarget =
        suggestion != null &&
        report!.status != CoachStatus.noData &&
        report.status != CoachStatus.unsupported;

    // As high with its target as while that loads, or the page would jump.
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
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
                  ? CoachText.forReport(l10n, report).suggestion(suggestion)
                  : l10n.coachNextNoTarget,
              style: hasTarget
                  ? theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    )
                  : theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
            ),
          const SizedBox(width: AppSpacing.xs),
          SizedBox(
            width: 18,
            child: onTap == null
                ? null
                : Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
          ),
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      onTapHint: l10n.coachWhy,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: row,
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
