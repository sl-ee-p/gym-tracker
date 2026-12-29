/// Names for workouts saved without one (plan 3, H2). 85 of the owner's 86
/// workouts have no name, so history shows a derived one instead. Derived
/// names are display only and never stored, so a better rule later renames
/// old workouts too; a name the lifter types (Rename) always wins.
///
/// Pure Dart: the screens, the PDF and the weekly review localise the
/// [WorkoutTitle] it returns.
library;

import '../coach/today_plan.dart';

/// What a workout is called, before localisation.
sealed class WorkoutTitle {
  const WorkoutTitle();
}

/// The name the lifter gave it.
class StoredTitle extends WorkoutTitle {
  const StoredTitle(this.name);
  final String name;
}

/// The template it was started from, or matches (the coach's N3 rule).
class TemplateTitle extends WorkoutTitle {
  const TemplateTitle(this.name);
  final String name;
}

/// The category most of its working sets belong to, as stored ("Pull").
class CategoryTitle extends WorkoutTitle {
  const CategoryTitle(this.category);
  final String category;
}

/// Its top one or two muscle groups by working sets, as stored.
class MusclesTitle extends WorkoutTitle {
  const MusclesTitle(this.groups);
  final List<String> groups;
}

/// Nothing to go on (no sets, or exercises with no category or muscles).
class UntitledTitle extends WorkoutTitle {
  const UntitledTitle();
}

/// What the namer needs to know about one exercise.
class NamingExercise {
  const NamingExercise({this.category, this.muscleGroups = const []});

  /// The stored name of its category, if it has one.
  final String? category;
  final List<String> muscleGroups;
}

class WorkoutNamer {
  const WorkoutNamer({
    required this.templates,
    required this.exercises,
  });

  /// In list order: the first of equally good matches wins.
  final List<PlanTemplate> templates;
  final Map<int, NamingExercise> exercises;

  /// Rules, in order: the stored name; the template it was started from or
  /// matches by name or by at least half its exercises (min 2), the one
  /// sharing the most exercises; the category holding more working sets
  /// than any other; the top two muscle groups by working sets.
  /// [workingSets] maps exercise id → working sets (warm-ups excluded).
  WorkoutTitle titleFor({
    required String? name,
    required Map<int, int> workingSets,
    int? templateId,
  }) {
    final stored = name?.trim();
    if (stored != null && stored.isNotEmpty) return StoredTitle(stored);

    final positiveSets = {
      for (final entry in workingSets.entries)
        if (entry.value > 0) entry.key: entry.value,
    };
    final session = TrainedSession(
      date: DateTime(2000),
      name: null,
      workingSets: positiveSets,
      templateId: templateId,
    );
    PlanTemplate? best;
    var bestShared = -1;
    for (final t in templates) {
      if (t.id == templateId) {
        best = t;
        break;
      }
      if (!TodayPlanner.sessionMatchesTemplate(session, t)) continue;
      final shared = t.exerciseIds.toSet().where(positiveSets.containsKey).length;
      if (shared > bestShared) {
        best = t;
        bestShared = shared;
      }
    }
    if (best != null) return TemplateTitle(best.name);

    final byCategory = <String, int>{};
    final byMuscle = <String, int>{};
    for (final MapEntry(key: id, value: sets) in workingSets.entries) {
      final exercise = exercises[id];
      if (exercise == null || sets <= 0) continue;
      final category = exercise.category;
      if (category != null) {
        byCategory[category] = (byCategory[category] ?? 0) + sets;
      }
      for (final group in exercise.muscleGroups) {
        byMuscle[group] = (byMuscle[group] ?? 0) + sets;
      }
    }
    final categories = _ranked(byCategory);
    if (categories.isNotEmpty &&
        (categories.length == 1 ||
            byCategory[categories[0]]! > byCategory[categories[1]]!)) {
      return CategoryTitle(categories.first);
    }
    final muscles = _ranked(byMuscle);
    if (muscles.isNotEmpty) return MusclesTitle(muscles.take(2).toList());
    return const UntitledTitle();
  }

  /// Keys by count, highest first; ties by first appearance.
  static List<String> _ranked(Map<String, int> counts) {
    final keys = counts.keys.toList();
    final order = {for (var i = 0; i < keys.length; i++) keys[i]: i};
    return keys
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : order[a]!.compareTo(order[b]!);
      });
  }
}
