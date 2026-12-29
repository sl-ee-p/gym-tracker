import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/workout_exercise_group.dart';
import 'package:gym_app/utils/template_from_workout.dart';

void main() {
  final start = DateTime(2026, 12, 1, 18);
  var nextId = 1;

  ExerciseSet set(int exerciseId, int minute, {bool warmup = false}) =>
      ExerciseSet(
        id: nextId++,
        workoutSessionId: 1,
        exerciseId: exerciseId,
        setNumber: 1,
        weight: 50,
        reps: 8,
        timestamp: start.add(Duration(minutes: minute)),
        isWarmup: warmup,
      );

  WorkoutExerciseGroup group(int exerciseId, int groupId, int order) =>
      WorkoutExerciseGroup(
        workoutSessionId: 1,
        exerciseId: exerciseId,
        groupId: groupId,
        groupOrder: order,
      );

  test('keeps first-logged order and counts working sets only', () {
    final draft = templateDraftFromWorkout(
      sets: [
        set(20, 10),
        set(10, 0, warmup: true),
        set(10, 2),
        set(10, 4),
        set(20, 12),
        set(10, 6),
        set(30, 20, warmup: true),
      ],
      groups: const [],
      categoryOfExercise: {10: 1, 20: 1, 30: 2},
    );

    expect(draft.exerciseIds, [10, 20, 30]);
    expect(draft.exerciseGroupIds, [null, null, null]);
    expect(draft.setCounts, [3, 2, null]);
    expect(draft.dominantCategoryId, 1);
  });

  test('leaves out deleted exercises and orders by id on equal timestamps', () {
    final draft = templateDraftFromWorkout(
      sets: [set(10, 0), set(99, 0), set(20, 0)],
      groups: const [],
      categoryOfExercise: {10: 1, 20: 2},
    );

    expect(draft.exerciseIds, [10, 20]);
    expect(draft.setCounts, [1, 1]);
  });

  test('a superset becomes contiguous, anchored on its first member', () {
    // Logged A, B, C, then D; B and D were a superset.
    final draft = templateDraftFromWorkout(
      sets: [set(1, 0), set(2, 1), set(3, 2), set(4, 3), set(2, 4)],
      groups: [group(2, 7, 0), group(4, 7, 1)],
      categoryOfExercise: {1: 1, 2: 1, 3: 2, 4: 2},
    );

    expect(draft.exerciseIds, [1, 2, 4, 3]);
    expect(draft.exerciseGroupIds, [null, 2, 2, null]);
    expect(draft.setCounts, [1, 2, 1, 1]);
  });

  test('a superset keeps its own order, whichever was logged first', () {
    final draft = templateDraftFromWorkout(
      sets: [set(4, 0), set(1, 1), set(2, 2)],
      groups: [group(4, 2, 1), group(2, 2, 0)],
      categoryOfExercise: {1: 1, 2: 1, 4: 2},
    );
    expect(draft.exerciseIds, [2, 4, 1]);
    expect(draft.exerciseGroupIds, [2, 2, null]);
  });

  test('a group left with one member (the other deleted) goes standalone', () {
    final draft = templateDraftFromWorkout(
      sets: [set(1, 0), set(2, 1)],
      groups: [group(1, 3, 0), group(2, 3, 1)],
      categoryOfExercise: {1: 1},
    );

    expect(draft.exerciseIds, [1]);
    expect(draft.exerciseGroupIds, [null]);
  });

  test('an empty workout gives an empty draft', () {
    final draft = templateDraftFromWorkout(
      sets: const [],
      groups: const [],
      categoryOfExercise: const {},
    );

    expect(draft.isEmpty, isTrue);
    expect(draft.dominantCategoryId, isNull);
  });
}
