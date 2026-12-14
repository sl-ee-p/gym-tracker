// Plan 3 H2: names for unnamed workouts. Pure rules on synthetic sessions.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/workout_title.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gym_app/utils/workout_naming.dart';

void main() {
  // 1 Lat Pulldown (Pull; Back, Biceps), 2 Row (Pull; Back), 3 Curl (Arms;
  // Biceps), 4 Bench (Push; Chest, Triceps), 5 Dips (Push; Chest, Triceps),
  // 6 Plank (no category; Core), 7 Mystery (no category, no muscles).
  const exercises = {
    1: NamingExercise(category: 'Pull', muscleGroups: ['Back', 'Biceps']),
    2: NamingExercise(category: 'Pull', muscleGroups: ['Back']),
    3: NamingExercise(category: 'Arms', muscleGroups: ['Biceps']),
    4: NamingExercise(category: 'Push', muscleGroups: ['Chest', 'Triceps']),
    5: NamingExercise(category: 'Push', muscleGroups: ['Chest', 'Triceps']),
    6: NamingExercise(muscleGroups: ['Core']),
    7: NamingExercise(),
  };
  const pullRevised = PlanTemplate(
    id: 10,
    name: 'Pull Revised',
    exerciseIds: [1, 2, 3],
  );
  const upper = PlanTemplate(id: 11, name: 'Upper', exerciseIds: [1, 4]);
  const namer = WorkoutNamer(
    templates: [pullRevised, upper],
    exercises: exercises,
  );

  WorkoutTitle title(Map<int, int> sets, {String? name, int? templateId}) =>
      namer.titleFor(name: name, workingSets: sets, templateId: templateId);

  test('a stored name wins, trimmed; a blank one does not count', () {
    expect(
      (title({1: 3}, name: ' Heavy pull ') as StoredTitle).name,
      'Heavy pull',
    );
    expect(title({1: 3, 2: 3}, name: '  '), isA<TemplateTitle>());
  });

  test('the template it was started from, even with other exercises', () {
    final t = title({4: 3, 5: 3}, templateId: pullRevised.id);
    expect((t as TemplateTitle).name, 'Pull Revised');
  });

  test('a template matched by half its exercises, min 2', () {
    expect((title({1: 3, 2: 2}) as TemplateTitle).name, 'Pull Revised');
    // One shared exercise is not enough, even for a 2-exercise template.
    expect(title({4: 3}), isA<CategoryTitle>());
  });

  test('of several matches, the one sharing the most exercises', () {
    // Shares 1 and 4 with Upper (2 of 2) and 1, 2, 3 with Pull Revised.
    final t = title({1: 2, 2: 2, 3: 2, 4: 2});
    expect((t as TemplateTitle).name, 'Pull Revised');
  });

  test('then the category with the most working sets', () {
    final t = title({4: 3, 5: 3, 3: 2});
    expect((t as CategoryTitle).category, 'Push');
  });

  test('a tie between categories falls to the muscle groups', () {
    final t = title({4: 3, 3: 3});
    // Chest 3, Triceps 3, Biceps 3: first seen wins the tie.
    expect((t as MusclesTitle).groups, ['Chest', 'Triceps']);
  });

  test('no categories: the top two muscle groups; nothing: untitled', () {
    expect((title({6: 3}) as MusclesTitle).groups, ['Core']);
    expect(title({7: 3}), isA<UntitledTitle>());
    expect(title({}), isA<UntitledTitle>());
    expect(title({99: 3}), isA<UntitledTitle>(), reason: 'unknown exercise');
  });

  test('in Italian, PPL stays English and muscles are translated', () {
    final it = lookupAppLocalizations(const Locale('it'));
    expect(workoutTitleText(it, const CategoryTitle('Push')), it.categoryPush);
    expect(
      workoutTitleText(it, const MusclesTitle(['Chest', 'Triceps'])),
      '${it.muscleChest} · ${it.muscleTriceps}',
    );
    expect(
      workoutTitleText(it, const UntitledTitle()),
      it.commonWorkoutUnnamed,
    );
  });
}
