import 'dart:async';
import '../providers/coach_provider.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import 'home_widget_service.dart';

/// Reloads every provider after the database was replaced wholesale (Clear
/// or Restore), in the same order startup uses: UserProvider first, since
/// ProgressProvider needs its saved date range. Then re-applies what lives
/// outside the app — scheduled reminders and the home-screen widget.
Future<void> reloadAllData({
  required UserProvider userProvider,
  required ExerciseProvider exerciseProvider,
  required WorkoutProvider workoutProvider,
  required ProgressProvider progressProvider,
  CoachProvider? coachProvider,
}) async {
  coachProvider?.reset();
  await userProvider.initialize();
  await Future.wait([
    exerciseProvider.initialize(),
    workoutProvider.initialize(),
    progressProvider.initialize(
      savedDateRange: userProvider.progressDateRange,
    ),
  ]);

  unawaited(userProvider.syncReminders());
  unawaited(HomeWidgetService.refresh(
    workoutDays: progressProvider.workoutDates.toSet(),
    workoutsThisWeek: progressProvider.workoutsThisWeek,
    weeklyGoal: userProvider.weeklyWorkoutGoal,
    themeMode: userProvider.themeMode,
    accentLight: userProvider.accentColorLight,
    accentDark: userProvider.accentColorDark,
    highlightLight: userProvider.highlightColorLight,
    highlightDark: userProvider.highlightColorDark,
  ));
}
