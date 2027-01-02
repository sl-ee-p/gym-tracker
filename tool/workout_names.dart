// Replays the derived-name rules (lib/utils/workout_naming.dart) over a
// backup: how many completed workouts each rule names, and every name.
// The output holds personal data: write it outside the repo.
//
//   dart run tool/workout_names.dart <backup.json> <out.md>
import 'dart:convert';
import 'dart:io';

import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/utils/workout_naming.dart';

void main(List<String> args) {
  final tables = (jsonDecode(File(args[0]).readAsStringSync()) as Map)['tables']
      as Map;
  List<Map> rows(String t) => ((tables[t] as List?) ?? const []).cast<Map>();
  final categories = {for (final c in rows('exercise_categories')) c['id']: c['name'] as String};
  final namer = WorkoutNamer(
    templates: [
      for (final t in rows('workout_templates'))
        PlanTemplate(
          id: t['id'] as int,
          name: t['name'] as String,
          exerciseIds: [
            for (final s in '${t['exerciseIds'] ?? ''}'.split(','))
              if (int.tryParse(s) case final int id) id,
          ],
        ),
    ],
    exercises: {
      for (final e in rows('exercises'))
        e['id'] as int: NamingExercise(
          category: categories[e['categoryId']],
          muscleGroups: [
            for (final g in '${e['muscleGroups'] ?? ''}'.split(','))
              if (g.trim().isNotEmpty) g.trim(),
          ],
        ),
    },
  );
  final setsByWorkout = <int, Map<int, int>>{};
  for (final s in rows('exercise_sets')) {
    if (s['isWarmup'] == 1 || s['continuesSet'] == 1) continue;
    final m = setsByWorkout.putIfAbsent(s['workoutSessionId'] as int, () => {});
    m[s['exerciseId'] as int] = (m[s['exerciseId'] as int] ?? 0) + 1;
  }
  final counts = <String, int>{};
  final names = <String, int>{};
  final workouts = rows('workout_sessions').where((w) => w['isCompleted'] == 1);
  for (final w in workouts) {
    final title = namer.titleFor(
      name: w['name'] as String?,
      workingSets: setsByWorkout[w['id']] ?? const {},
      templateId: w['templateId'] as int?,
    );
    final (rule, text) = switch (title) {
      StoredTitle(:final name) => ('stored', name),
      TemplateTitle(:final name) => ('template', name),
      CategoryTitle(:final category) => ('category', category),
      MusclesTitle(:final groups) => ('muscles', groups.join(' · ')),
      UntitledTitle() => ('untitled', '(Workout)'),
    };
    counts[rule] = (counts[rule] ?? 0) + 1;
    names['$rule: $text'] = (names['$rule: $text'] ?? 0) + 1;
  }
  final out = StringBuffer('# Derived workout names\n\n')
    ..writeln('${workouts.length} completed workouts.\n')
    ..writeln('| Rule | Workouts |\n|---|---|');
  for (final r in ['stored', 'template', 'category', 'muscles', 'untitled']) {
    out.writeln('| $r | ${counts[r] ?? 0} |');
  }
  out.writeln('\n| Name | Workouts |\n|---|---|');
  for (final e in names.entries.toList()..sort((a, b) => b.value - a.value)) {
    out.writeln('| ${e.key} | ${e.value} |');
  }
  File(args[1]).writeAsStringSync(out.toString());
}
