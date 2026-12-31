import '../models/exercise_set.dart';
import '../models/workout_session.dart';

/// How far past [workout.date] the latest set in [sets] sits, or the span
/// between the first and last set if a set was stamped before [workout.date].
/// [Duration.zero] when there are no sets.
Duration setsSpan(WorkoutSession workout, List<ExerciseSet> sets) {
  var span = Duration.zero;
  DateTime? earliest;
  DateTime? latest;
  for (final set in sets) {
    final offset = set.timestamp.difference(workout.date);
    if (offset > span) span = offset;
    if (earliest == null || set.timestamp.isBefore(earliest)) {
      earliest = set.timestamp;
    }
    if (latest == null || set.timestamp.isAfter(latest)) {
      latest = set.timestamp;
    }
  }
  if (earliest != null && latest != null) {
    final between = latest.difference(earliest);
    if (between > span) span = between;
  }
  return span;
}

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
