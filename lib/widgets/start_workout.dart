import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/workout_provider.dart';
import '../screens/workout_screen.dart';

/// Runs [start], one of [WorkoutProvider]'s ways to begin a workout, and
/// opens the workout screen on it ([open]). Says so when it fails. A second
/// tap while the first is still being written does nothing: it would find a
/// workout already there, or open the screen twice.
Future<void> startWorkoutWith(
  BuildContext context,
  Future<void> Function(WorkoutProvider workouts) start, {
  bool open = true,
}) async {
  final workouts = context.read<WorkoutProvider>();
  if (workouts.isStarting) return;
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  try {
    await start(workouts);
  } catch (e) {
    debugPrint('Could not start the workout: $e');
    messenger.showSnackBar(SnackBar(content: Text(l10n.coachNextStartFailed)));
    return;
  }
  if (open && context.mounted) {
    await navigator.push(
      MaterialPageRoute<void>(builder: (_) => const WorkoutScreen()),
    );
  }
}
