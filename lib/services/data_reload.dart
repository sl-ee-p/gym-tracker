import 'dart:async';
import '../providers/body_provider.dart';
import '../providers/coach_provider.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/rest_timer_controller.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import 'home_widget_service.dart';

/// Reloads every provider after the database was replaced wholesale (Clear
/// or Restore), in the same order startup uses: UserProvider first, since
/// ProgressProvider needs its saved date range. Then re-applies what lives
/// outside the app — scheduled reminders and the home-screen widget. A rest
/// still running belonged to the data that was replaced, so it stops.
Future<void> reloadAllData({
  required UserProvider userProvider,
  required ExerciseProvider exerciseProvider,
  required WorkoutProvider workoutProvider,
  required ProgressProvider progressProvider,
  CoachProvider? coachProvider,
  BodyProvider? bodyProvider,
  RestTimerController? restTimer,
}) async {
  restTimer?.stop();
  restTimer?.forgetLastUsed();
  coachProvider?.reset();
  workoutProvider.forgetInMemoryActive();
  await userProvider.initialize();
  await Future.wait([
    exerciseProvider.initialize(),
    workoutProvider.initialize(),
    progressProvider.initialize(
      savedDateRange: userProvider.progressDateRange,
    ),
  ]);
  await bodyProvider?.reload();

  unawaited(userProvider.syncReminders());
  _refreshWidget(userProvider, progressProvider);
}

/// After one finished workout was moved, deleted or put back, which
/// [WorkoutProvider] has done and read again itself: the records of the sets
/// in a running one, the charts, and the home-screen widget.
Future<void> reloadAfterHistoryEdit({
  required UserProvider userProvider,
  required WorkoutProvider workoutProvider,
  required ProgressProvider progressProvider,
}) async {
  await workoutProvider.loadActiveWorkout();
  await progressProvider.reload();
  _refreshWidget(userProvider, progressProvider);
}

void _refreshWidget(UserProvider user, ProgressProvider progress) =>
    unawaited(HomeWidgetService.refresh(
      workoutDays: progress.workoutDates.toSet(),
      workoutsThisWeek: progress.workoutsThisWeek,
      weeklyGoal: user.weeklyWorkoutGoal,
      themeMode: user.themeMode,
      accentLight: user.accentColorLight,
      accentDark: user.accentColorDark,
      highlightLight: user.highlightColorLight,
      highlightDark: user.highlightColorDark,
    ));
