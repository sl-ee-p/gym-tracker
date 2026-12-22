import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../coach/weekly_review.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/coach_provider.dart';
import '../../providers/workout_provider.dart';
import '../../screens/exercise_details_screen.dart';
import '../../screens/workout_screen.dart';
import '../../theme/numeric_text_styles.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import 'coach_today.dart';
import '../../l10n/data_labels.dart';
import '../../l10n/load_format.dart';
import '../../l10n/workout_title.dart';
import '../../utils/workout_naming.dart';

/// The Coach tab's weekly review (docs/COACH.md § 12): this week against the
/// lifter's usual, new bests, stalled lifts, sets per muscle group and up to
/// three suggestions, each with one action and a "hide until next week".
class WeeklyReviewCard extends StatelessWidget {
  const WeeklyReviewCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final today = CoachToday.of(context);
    final review = today.review;
    final locale = Localizations.localeOf(context).toString();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.insights,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(l10n.coachReviewTitle, style: theme.textTheme.titleMedium),
              ],
            ),
            if (review != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.coachReviewWeekOf(
                  DateFormat.MMMd(locale).format(review.weekStart),
                  review.daysLeft,
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: review == null
                  ? const _Loading()
                  : _Body(review: review, today: today),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.review, required this.today});

  final WeeklyReview review;
  final CoachToday today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final unit = context.select<CoachProvider, String>((c) => c.unit);
    final stalled = today.reportsReady ? today.stalledLifts : null;
    final hasUsual = review.usualSessions != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Tile(
              label: l10n.coachReviewWorkouts,
              value: '${review.sessions}',
              detail: hasUsual
                  ? l10n.coachReviewUsually(_whole(review.usualSessions!))
                  : null,
            ),
            _Tile(
              label: l10n.coachReviewNewBests,
              value: '${review.records.length}',
            ),
            _Tile(
              label: l10n.coachReviewStalled,
              value: stalled == null ? '–' : '$stalled',
            ),
          ],
        ),
        for (final r in review.records.reversed.take(3))
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              l10n.coachReviewRecord(
                r.exerciseName ?? '–',
                l10n.coachWeightTimesReps(
                  formatLoad(
                    r.weightKg,
                    unit: unit,
                    type: r.loadType,
                    l10n: l10n,
                  ),
                  '${r.reps}',
                ),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: muted,
            ),
          ),
        if (review.deloadWeeksLeftOut > 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              l10n.coachReviewDeloadLeftOut(review.deloadWeeksLeftOut),
              style: muted,
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        if (!hasUsual)
          Text(l10n.coachReviewNoHistory, style: muted)
        else if (!today.reportsReady && review.suggestions.isEmpty)
          const _SuggestionPlaceholder()
        else if (review.suggestions.isEmpty)
          Text(l10n.coachReviewAllGood, style: theme.textTheme.bodyMedium)
        else
          for (final s in review.suggestions)
            _Suggestion(suggestion: s, review: review, today: today),
        if (review.groups.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          _Groups(groups: review.groups),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, this.detail});

  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 2,
            style: theme.textTheme.labelMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: 2),
          Text(value, style: NumericTextStyles.title()),
          if (detail != null)
            Text(
              detail!,
              style: theme.textTheme.labelSmall?.copyWith(color: muted),
            ),
        ],
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  /// "Repeat Push (30 Nov)": the workout's stored or derived name (plan 3,
  /// H2); the date alone when it has nothing to be called by.
  String _repeatLabel(BuildContext context, AppLocalizations l10n, String locale) {
    final s = suggestion;
    final date = DateFormat.MMMd(locale).format(s.workoutDate!);
    final session = today.sessions
        ?.where((t) => t.workoutId == s.workoutId)
        .firstOrNull;
    if (session == null) return l10n.coachReviewRepeat(date);
    final title = workoutNamerOf(context).titleFor(
      name: session.name,
      workingSets: session.workingSets,
      templateId: session.templateId,
    );
    if (title is UntitledTitle) return l10n.coachReviewRepeat(date);
    return l10n.coachReviewRepeatNamed(workoutTitleText(l10n, title), date);
  }

  const _Suggestion({
    required this.suggestion,
    required this.review,
    required this.today,
  });

  final ReviewSuggestion suggestion;
  final WeeklyReview review;
  final CoachToday today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final s = suggestion;
    final exercise = s.exerciseId == null ? null : today.library[s.exerciseId];
    final active = context.select<WorkoutProvider, bool>(
      (w) => w.hasActiveWorkout,
    );

    final (icon, title, body) = switch (s.kind) {
      ReviewSuggestionKind.volumeBehind => (
        Icons.fitness_center,
        l10n.coachReviewVolumeTitle(muscleGroupLabel(l10n, s.group!)),
        [
          l10n.coachReviewVolumeBody(s.sets!, _whole(s.usual!)),
          if (s.alsoGroups.isNotEmpty)
            l10n.coachReviewAlso(muscleGroupsLabel(l10n, s.alsoGroups)),
        ].join('\n'),
      ),
      ReviewSuggestionKind.sessionsBehind => (
        Icons.event_repeat,
        l10n.coachReviewSessionsTitle(s.sessions!, _whole(s.usual!)),
        l10n.coachReviewSessionsBody(s.daysLeft!),
      ),
      ReviewSuggestionKind.deloadDue => (
        Icons.trending_down,
        l10n.coachReviewDeloadTitle(s.count!),
        exercise == null
            ? ''
            : l10n.coachReviewDeloadBody(exercise.name, s.stalledSessions!),
      ),
    };

    final String action;
    if (active && s.action != ReviewActionKind.openExercise) {
      action = l10n.coachNextContinue;
    } else {
      action = switch (s.action) {
        ReviewActionKind.repeatWorkout => _repeatLabel(context, l10n, locale),
        ReviewActionKind.startTemplate => l10n.coachReviewStartTemplate(
          today.templateById(s.templateId)?.name ?? '',
        ),
        ReviewActionKind.openExercise => l10n.coachReviewOpenExercise(
          exercise?.name ?? '',
        ),
      };
    }

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(icon, size: 20, color: scheme.primary),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    if (body.isNotEmpty)
                      Text(
                        body,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: l10n.coachReviewDismiss,
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => context
                    .read<CoachProvider>()
                    .dismissSuggestion(review.weekStart, s.dismissKeys),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => _act(context, active),
              child: Text(action),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _act(BuildContext context, bool active) async {
    final l10n = AppLocalizations.of(context);
    final s = suggestion;
    final navigator = Navigator.of(context);
    void openWorkout() => navigator.push(
      MaterialPageRoute(builder: (_) => const WorkoutScreen()),
    );

    if (s.action == ReviewActionKind.openExercise) {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ExerciseDetailsScreen(exerciseId: s.exerciseId!),
        ),
      );
      return;
    }
    if (active) return openWorkout();
    final workouts = context.read<WorkoutProvider>();
    try {
      if (s.action == ReviewActionKind.startTemplate) {
        await workouts.startWorkoutFromTemplate(s.templateId!);
      } else {
        await workouts.duplicateWorkout(s.workoutId!);
      }
    } catch (e) {
      debugPrint('Coach: could not start a suggested workout: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.coachNextStartFailed)));
      }
      return;
    }
    if (context.mounted) openWorkout();
  }
}

/// Sets per muscle group this week against the usual, most usual first.
/// Six rows until expanded.
class _Groups extends StatefulWidget {
  const _Groups({required this.groups});

  final List<GroupVolume> groups;

  @override
  State<_Groups> createState() => _GroupsState();
}

class _GroupsState extends State<_Groups> {
  static const int _collapsed = 6;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final groups = widget.groups;
    final shown = _expanded ? groups : groups.take(_collapsed).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.coachReviewGroupsTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        for (final g in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(
                  width: 104,
                  child: Text(
                    muscleGroupLabel(AppLocalizations.of(context), g.group),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: LinearProgressIndicator(
                      value: _share(g),
                      minHeight: 8,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                SizedBox(
                  width: 56,
                  child: Text(
                    g.usual == null
                        ? '${g.sets}'
                        : l10n.coachReviewGroupSets(g.sets, _whole(g.usual!)),
                    textAlign: TextAlign.end,
                    style: NumericTextStyles.body(
                      color: scheme.onSurfaceVariant,
                    ).copyWith(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        if (groups.length > _collapsed)
          TextButton(
            // Flush with the rows above rather than indented by the
            // button's own padding.
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
            ),
            onPressed: () => setState(() => _expanded = !_expanded),
            child: Text(
              _expanded ? l10n.coachReviewShowLess : l10n.coachReviewShowAll,
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.coachReviewGuideline,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// This week as a share of the usual (or of itself, with no usual).
  static double _share(GroupVolume g) {
    final usual = g.usual;
    if (usual == null || usual <= 0) return g.sets > 0 ? 1 : 0;
    return (g.sets / usual).clamp(0.0, 1.0);
  }
}

class _SuggestionPlaceholder extends StatelessWidget {
  const _SuggestionPlaceholder();

  @override
  Widget build(BuildContext context) => Container(
    height: 72,
    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget block(double h) => Container(
      height: h,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
    );
    return Column(children: [block(52), block(72), block(96)]);
  }
}

/// A usual, as whole sets or sessions: "9", never "8.7".
String _whole(double usual) => formatDecimal(usual.roundToDouble());
