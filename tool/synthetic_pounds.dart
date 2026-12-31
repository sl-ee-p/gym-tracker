// The coach guard's made-up lifter who changes from kilograms to pounds
// (plan 13, B3): the varied history of synthetic_varied.dart, with every
// weight from [poundsFrom] on the nearest that pounds can load. No personal
// data; written by `dart run tool/make_synthetic_history.dart --pounds`.
//
// The weights are stored as the app stores them: a number of pounds divided
// by its factor, not rounded. The record flags stay as they were in kilograms;
// no pounds report reads them.
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/models/exercise.dart';

import 'synthetic_varied.dart';

/// The lifter's first day in pounds, a Monday three weeks after the break.
final poundsFrom = DateTime(2026, 3, 30);

Map<String, Object?> syntheticPoundsBackup() {
  final backup = variedSyntheticBackup();
  final tables = backup['tables']! as Map<String, Object?>;
  List<Map<String, Object?>> table(String name) =>
      tables[name]! as List<Map<String, Object?>>;

  final exercises = {
    for (final e in table('exercises'))
      e['id']: Exercise.fromMap(e.cast<String, dynamic>()),
  };
  double converted(Object? kg, Exercise e) {
    final pounds = (kg! as double) * coachLbsPerKg;
    double steps(double from, double step) =>
        from + ((pounds - from) / step).round() * step;
    final whole = e.usesPlateCalculator
        ? steps(45, 5)
        : e.loadType == LoadType.bodyweight
        ? steps(0, 2.5)
        : steps(0, 5);
    return (whole < 0 ? 0 : whole) / coachLbsPerKg;
  }

  bool after(Object? date) =>
      !DateTime.parse(date! as String).isBefore(poundsFrom);
  for (final s in table('exercise_sets')) {
    if (s['weight'] == null || !after(s['timestamp'])) continue;
    s['weight'] = converted(s['weight'], exercises[s['exerciseId']]!);
  }
  for (final r in table('coach_feedback')) {
    if (!after(r['date'])) continue;
    r['weightKg'] = converted(r['weightKg'], exercises[r['exerciseId']]!);
  }
  for (final w in table('weight_entries')) {
    if (!after(w['date'])) continue;
    final pounds = (w['weight']! as double) * coachLbsPerKg;
    w['weight'] = (pounds * 10).round() / 10 / coachLbsPerKg;
  }
  table('user_profiles').single['weightUnit'] = 'lbs';
  return backup;
}
