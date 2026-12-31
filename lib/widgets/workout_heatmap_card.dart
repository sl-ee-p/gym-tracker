import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../coach/coach_models.dart' show DeloadWindow;
import '../models/achievement.dart';
import '../providers/coach_provider.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../screens/records_screen.dart';
import '../screens/workout_heatmap_screen.dart';
import '../theme/app_theme.dart';
import '../utils/app_date.dart';
import '../utils/app_spacing.dart';
import 'workout_heatmap.dart';
import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';
import '../l10n/load_format.dart';
import '../l10n/app_locale.dart';

/// The dashboard's training-consistency card: a weekly goal ring, the day
/// grid, and recent achievements.
///
/// It used to lead with "Current streak" and "Longest streak". Both are gone
/// on purpose — see [Achievement]. A weekly target fits how strength training
/// actually works (rest days are part of the plan, and the unit that matters
/// is the week), and it resets on Monday rather than punishing one missed day
/// by wiping out months of work.
class WorkoutHeatmapCard extends StatefulWidget {
  const WorkoutHeatmapCard({super.key});

  @override
  State<WorkoutHeatmapCard> createState() => _WorkoutHeatmapCardState();
}

class _WorkoutHeatmapCardState extends State<WorkoutHeatmapCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProgressProvider>().ensureHeatmapData(
            history: context.read<WorkoutProvider>().historyVersion,
            library: context.read<ExerciseProvider>().exercises,
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const WorkoutHeatmapScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Builder(
            builder: (context) {
              // Only what it shows: it stays mounted under the workout
              // screen, where these say something with every set.
              context.select<ProgressProvider, Object>(
                (p) => (p.workoutDates, p.workoutsThisWeek, p.achievements),
              );
              final progressProvider = context.read<ProgressProvider>();
              context.select<UserProvider, Object>(
                (u) => (u.weeklyWorkoutGoal, u.weightUnit),
              );
              final userProvider = context.read<UserProvider>();
              final deloadWeeks =
                  context.select<CoachProvider, List<DeloadWindow>?>(
                    (coach) => coach.deloadWeeks(),
                  ) ??
                  const [];
              final workoutDays = progressProvider.workoutDates.toSet();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WeeklyGoalSummary(
                    completed: progressProvider.workoutsThisWeek,
                    goal: userProvider.weeklyWorkoutGoal,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: WorkoutHeatmap(
                      workoutDays: workoutDays,
                      weeksToShow: 12,
                      deloadWeeks: deloadWeeks,
                    ),
                  ),
                  HeatmapDeloadLegend(
                    workoutDays: workoutDays,
                    deloadWeeks: deloadWeeks,
                  ),
                  if (progressProvider.achievements.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    const Divider(height: 1),
                    const SizedBox(height: AppSpacing.md),
                    for (final achievement in progressProvider.achievements)
                      AchievementRow(
                        achievement: achievement,
                        weightUnit: userProvider.weightUnit,
                      ),
                    const AllRecordsButton(),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// "3 of 4 this week" with a progress ring.
///
/// The ring fills but never overflows past full, and passing the goal is
/// acknowledged rather than turned into a new bar to clear — the point is to
/// show up, not to chase an ever-rising number.
class WeeklyGoalSummary extends StatelessWidget {
  const WeeklyGoalSummary({
    super.key,
    required this.completed,
    required this.goal,
  });

  final int completed;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final success = context.semanticColors.success;
    final safeGoal = goal <= 0 ? 1 : goal;
    final progress = (completed / safeGoal).clamp(0.0, 1.0);
    final metGoal = completed >= safeGoal;

    return Row(
      children: [
        SizedBox(
          width: 52,
          height: 52,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // A determinate indicator rather than a custom painter: this is
              // a plain fraction, and the theme already styles it correctly.
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 5,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation(
                    metGoal ? success : theme.colorScheme.primary,
                  ),
                ),
              ),
              if (metGoal)
                Icon(Icons.check, size: 22, color: success)
              else
                Text(
                  '$completed',
                  style: theme.textTheme.titleMedium,
                ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppLocalizations.of(context).coachReviewTitle, style: theme.textTheme.labelMedium),
              const SizedBox(height: 2),
              Text(
                AppLocalizations.of(context).heatmapWeekProgress(completed, safeGoal),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 2),
              Text(
                metGoal
                    ? AppLocalizations.of(context).heatmapGoalReached
                    : AppLocalizations.of(context).heatmapResets(_daysLeft()),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: metGoal ? success : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  int _daysLeft() {
    final now = DateTime.now();
    // Including today: on a Sunday there is still one day left, not zero.
    return 7 - (daysBetween(startOfWeek(now), now));
  }
}

/// Opens the page with every record and round total.
class AllRecordsButton extends StatelessWidget {
  const AllRecordsButton({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RecordsScreen()),
    ),
    child: Text(AppLocalizations.of(context).recordsAll),
  );
}

/// One line of the achievements feed.
class AchievementRow extends StatelessWidget {
  const AchievementRow({
    super.key,
    required this.achievement,
    required this.weightUnit,
    this.onTap,
  });

  final Achievement achievement;
  final String weightUnit;

  /// Makes the row a button, as high as a finger needs.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRecord = achievement.kind == AchievementKind.personalRecord;
    final color =
        isRecord ? context.semanticColors.success : theme.colorScheme.secondary;

    // Records arrive as raw kg + reps; converting and labelling them is a
    // display concern and belongs here. Unit goes with the weight, reps last:
    // "100 kg × 8".
    final detail = isRecord
        ? _describeRecord()
        : achievement.workouts == null
        ? achievement.detail
        : AppLocalizations.of(context).achievementWorkoutsDetail;

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            isRecord ? Icons.trending_up : Icons.military_tech_outlined,
            size: 14,
            color: color,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text.rich(
              // On one, a long name would push the weight out.
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              TextSpan(
                style: theme.textTheme.bodySmall,
                children: [
                  TextSpan(
                    text: isRecord ? AppLocalizations.of(context).achievementNewBest : AppLocalizations.of(context).achievementMilestone,
                    style: TextStyle(color: color, fontWeight: FontWeight.w600),
                  ),
                  TextSpan(
                    text: _title(context),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (detail.isNotEmpty) TextSpan(text: '  $detail'),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            _relativeDate(achievement.date),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(child: row),
      ),
    );
  }

  String _title(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (achievement.workouts case final workouts?) {
      return l10n.achievementWorkouts(workouts);
    }
    String whole(int number) =>
        MaterialLocalizations.of(context).formatDecimal(number);
    if (achievement.sets case final sets?) {
      return l10n.milestoneSets(whole(sets));
    }
    if (achievement.volume case final volume?) {
      return l10n.milestoneVolume('${whole(volume)} $weightUnit');
    }
    return achievement.title;
  }

  String _describeRecord() {
    final weightKg = achievement.weightKg;
    if (weightKg == null) return '';
    final weight =
        formatLoad(weightKg, unit: weightUnit, type: achievement.loadType);
    final reps = achievement.reps;
    // Never "75 kg" on one line and "× 9" on the next.
    return (reps == null ? weight : '$weight × $reps')
        .replaceAll(' ', '\u00A0');
  }

  String _relativeDate(DateTime date) {
    final days = daysBetween(date, DateTime.now());
    if (days <= 0) return AppLocale.l10n.relativeToday;
    if (days == 1) return AppLocale.l10n.relativeYesterday;
    if (days < 7) return AppLocale.l10n.relativeDaysAgo(days);
    if (days < 35) return AppLocale.l10n.relativeWeeksAgo((days / 7).floor());
    return L10nFormat.date(date);
  }
}
