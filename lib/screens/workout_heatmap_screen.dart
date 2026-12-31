import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/coach_provider.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../utils/app_spacing.dart';
import '../widgets/workout_heatmap.dart';
import '../widgets/workout_heatmap_card.dart';
import '../widgets/system_nav_bar_spacer.dart';
import '../l10n/app_localizations.dart';

/// The full-year view of the same data the dashboard card shows.
///
/// Titled "Training Consistency" rather than "Workout Streak": the two streak
/// counters this screen led with are gone, replaced by the weekly goal and the
/// achievements feed. See [Achievement] for the reasoning.
class WorkoutHeatmapScreen extends StatefulWidget {
  const WorkoutHeatmapScreen({super.key});

  @override
  State<WorkoutHeatmapScreen> createState() => _WorkoutHeatmapScreenState();
}

class _WorkoutHeatmapScreenState extends State<WorkoutHeatmapScreen> {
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
    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(title: Text(AppLocalizations.of(context).heatmapTitle)),
      body: Consumer3<ProgressProvider, UserProvider, CoachProvider>(
        builder: (context, progressProvider, userProvider, coach, child) {
          final workoutDays = progressProvider.workoutDates.toSet();
          final deloadWeeks = coach.deloadWeeks() ?? const [];
          final achievements = progressProvider.achievements;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WeeklyGoalSummary(
                  completed: progressProvider.workoutsThisWeek,
                  goal: userProvider.weeklyWorkoutGoal,
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  AppLocalizations.of(context).heatmapLast12Months,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.md),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  // reverse: true so the view opens on the most recent weeks
                  // rather than a year ago.
                  reverse: true,
                  child: WorkoutHeatmap(
                    workoutDays: workoutDays,
                    weeksToShow: 52,
                    deloadWeeks: deloadWeeks,
                  ),
                ),
                HeatmapDeloadLegend(
                  workoutDays: workoutDays,
                  deloadWeeks: deloadWeeks,
                  weeksToShow: 52,
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  AppLocalizations.of(context).heatmapRecentAchievements,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.md),
                if (achievements.isEmpty)
                  Text(
                    AppLocalizations.of(context).heatmapNoAchievements,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  )
                else ...[
                  for (final achievement in achievements)
                    AchievementRow(
                      achievement: achievement,
                      weightUnit: userProvider.weightUnit,
                    ),
                  const AllRecordsButton(),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
