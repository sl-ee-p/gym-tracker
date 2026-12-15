import '../models/exercise_set.dart';
import '../models/workout_session.dart';

/// How long [workout] lasted after its start: the later of its last set and
/// its recorded duration. Moving the workout moves its sets by the same
/// offset, so this is how far past the new start they land.
Duration workoutSpan(WorkoutSession workout, List<ExerciseSet> sets) {
  var span = workout.duration ?? Duration.zero;
  for (final set in sets) {
    final offset = set.timestamp.difference(workout.date);
    if (offset > span) span = offset;
  }
  return span;
}
