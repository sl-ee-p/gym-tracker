import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../coach/today_plan.dart';
import '../models/exercise.dart';
import '../models/exercise_category.dart';
import '../models/exercise_set.dart';
import '../models/workout_session.dart';
import '../models/workout_template.dart';
import '../providers/exercise_provider.dart';
import '../providers/workout_provider.dart';
import '../utils/workout_naming.dart';
import 'app_localizations.dart';
import 'data_labels.dart';

/// [title] in the app's language: categories and muscle groups through
/// [categoryLabel] / [muscleGroupLabel], so Push/Pull/Legs stay English in
/// Italian as the owner chose.
String workoutTitleText(AppLocalizations l, WorkoutTitle title) =>
    switch (title) {
      StoredTitle(:final name) || TemplateTitle(:final name) => name,
      CategoryTitle(:final category) => categoryLabel(l, category),
      MusclesTitle(:final groups) => muscleGroupsLabel(l, groups, separator: ' · '),
      UntitledTitle() => l.commonWorkoutUnnamed,
    };

/// The namer for [templates] and the exercise library.
WorkoutNamer workoutNamerFor({
  required Iterable<WorkoutTemplate> templates,
  required Iterable<Exercise> exercises,
  required Iterable<ExerciseCategory> categories,
}) {
  final categoryNames = {
    for (final c in categories)
      if (c.id != null) c.id!: c.name,
  };
  return WorkoutNamer(
    templates: [
      for (final t in templates)
        if (t.id != null)
          PlanTemplate(id: t.id!, name: t.name, exerciseIds: t.exerciseIds),
    ],
    exercises: {
      for (final e in exercises)
        if (e.id != null)
          e.id!: NamingExercise(
            category: categoryNames[e.categoryId],
            muscleGroups: e.muscleGroups,
          ),
    },
  );
}

/// The namer from the providers. Call it from build: it listens, so a
/// renamed template or category renames the workouts shown.
WorkoutNamer workoutNamerOf(BuildContext context) {
  final exercises = context.watch<ExerciseProvider>();
  return workoutNamerFor(
    templates: context.select<WorkoutProvider, List<WorkoutTemplate>>(
      (workouts) => workouts.templates,
    ),
    exercises: exercises.exercises,
    categories: exercises.categories,
  );
}

/// Exercise id → working sets (warm-ups excluded, one with what completes it).
Map<int, int> workingSetsOf(Iterable<ExerciseSet> sets) {
  final counts = <int, int>{};
  for (final set in sets) {
    if (!set.countsAsSet) continue;
    counts[set.exerciseId] = (counts[set.exerciseId] ?? 0) + 1;
  }
  return counts;
}

/// What [workout] is called on screen: its name, or a derived one.
String workoutDisplayName(
  AppLocalizations l,
  WorkoutNamer namer,
  WorkoutSession workout,
  Iterable<ExerciseSet> sets,
) =>
    workoutTitleText(
      l,
      namer.titleFor(
        name: workout.name,
        workingSets: workingSetsOf(sets),
        templateId: workout.templateId,
      ),
    );
