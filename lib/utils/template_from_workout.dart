import '../models/exercise_set.dart';
import '../models/workout_exercise_group.dart';

/// What "Save as template" takes from a logged workout (plan 4 T2).
class TemplateDraft {
  const TemplateDraft({
    required this.exerciseIds,
    required this.exerciseGroupIds,
    required this.setCounts,
    required this.dominantCategoryId,
  });

  /// In the order they were first logged, supersets kept together.
  final List<int> exerciseIds;

  /// Parallel to [exerciseIds], in `WorkoutTemplate.exerciseGroupIds` form:
  /// null for standalone, else the group's first member.
  final List<int?> exerciseGroupIds;

  /// Parallel to [exerciseIds]: the working (non-warm-up) sets done, or null
  /// when there were only warm-ups.
  final List<int?> setCounts;

  /// The category most working sets belong to, for a name suggestion.
  final int? dominantCategoryId;

  bool get isEmpty => exerciseIds.isEmpty;
}

/// Builds a [TemplateDraft] from a workout's [sets] and [groups].
/// [categoryOfExercise] maps every exercise still in the library to its
/// category; exercises missing from it (deleted) are left out.
TemplateDraft templateDraftFromWorkout({
  required List<ExerciseSet> sets,
  required List<WorkoutExerciseGroup> groups,
  required Map<int, int> categoryOfExercise,
}) {
  final ordered = [...sets]..sort(ExerciseSet.byTimeLogged);
  final ids = <int>[];
  for (final set in ordered) {
    if (categoryOfExercise.containsKey(set.exerciseId) &&
        !ids.contains(set.exerciseId)) {
      ids.add(set.exerciseId);
    }
  }

  // Groups with 2+ surviving members, in the superset's own order (its second
  // exercise may have been logged first), anchored on their first member.
  final anchorOf = <int, int>{};
  final membersOf = <int, List<int>>{};
  final byOrder = [...groups]
    ..sort((a, b) => a.groupOrder.compareTo(b.groupOrder));
  final membersByGroup = <int, List<int>>{};
  for (final g in byOrder) {
    if (ids.contains(g.exerciseId)) {
      membersByGroup.putIfAbsent(g.groupId, () => []).add(g.exerciseId);
    }
  }
  for (final members in membersByGroup.values) {
    if (members.length < 2) continue;
    membersOf[members.first] = members;
    for (final id in members) {
      anchorOf[id] = members.first;
    }
  }

  // Members of a group become contiguous where the first of them was logged.
  final exerciseIds = <int>[];
  for (final id in ids) {
    if (exerciseIds.contains(id)) continue;
    final anchor = anchorOf[id];
    if (anchor == null) {
      exerciseIds.add(id);
    } else {
      exerciseIds.addAll(membersOf[anchor]!);
    }
  }

  final working = <int, int>{};
  final setsByCategory = <int, int>{};
  for (final set in sets) {
    if (!set.countsAsSet) continue;
    final category = categoryOfExercise[set.exerciseId];
    if (category == null) continue;
    working[set.exerciseId] = (working[set.exerciseId] ?? 0) + 1;
    setsByCategory[category] = (setsByCategory[category] ?? 0) + 1;
  }
  int? dominant;
  for (final entry in setsByCategory.entries) {
    if (dominant == null || entry.value > setsByCategory[dominant]!) {
      dominant = entry.key;
    }
  }

  return TemplateDraft(
    exerciseIds: exerciseIds,
    exerciseGroupIds: [for (final id in exerciseIds) anchorOf[id]],
    setCounts: [for (final id in exerciseIds) working[id]],
    dominantCategoryId: dominant,
  );
}
