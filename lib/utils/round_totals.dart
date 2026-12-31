/// The round totals a history has passed. Pure Dart.
library;

import '../models/achievement.dart';

const List<int> _workouts = [
  10, 25, 50, 100, 150, 200, 250, 300, 400, 500, 750, 1000, 1500, 2000, 3000, //
  4000, 5000,
];

const List<int> _sets = [
  100, 250, 500, 1000, 2500, 5000, 7500, 10000, 15000, 20000, 25000, 30000, //
  40000, 50000, 75000, 100000,
];

/// In the lifter's own unit: a round number of kilos isn't one of pounds.
const List<int> _volume = [
  10000, 50000, 100000, 250000, 500000, 1000000, 1500000, 2000000, 3000000, //
  4000000, 5000000, 7500000, 10000000, 15000000, 20000000, 30000000, 50000000,
];

/// Each round total of [work] (completed workouts, oldest first), dated to the
/// workout that crossed it; newest first. Nothing is stored, so a workout added
/// to the past or deleted moves them, or takes them away. [inUnit] turns kilos
/// into the lifter's unit.
List<Achievement> roundTotals(
  Iterable<({DateTime date, int sets, double volumeKg})> work, {
  required double Function(double kg) inUnit,
}) {
  final passed = <Achievement>[];
  var workouts = 0, sets = 0;
  var volumeKg = 0.0;
  var nextWorkouts = 0, nextSets = 0, nextVolume = 0;
  for (final each in work) {
    workouts++;
    sets += each.sets;
    volumeKg += each.volumeKg;
    // A hair under a round number is only how doubles add up.
    final volume = inUnit(volumeKg) + 1e-6;
    Achievement total({int? workouts, int? sets, int? volume}) => Achievement(
      kind: AchievementKind.milestone,
      title: '',
      date: each.date,
      workouts: workouts,
      sets: sets,
      volume: volume,
    );
    for (; nextWorkouts < _workouts.length; nextWorkouts++) {
      if (workouts < _workouts[nextWorkouts]) break;
      passed.add(total(workouts: _workouts[nextWorkouts]));
    }
    for (; nextSets < _sets.length; nextSets++) {
      if (sets < _sets[nextSets]) break;
      passed.add(total(sets: _sets[nextSets]));
    }
    for (; nextVolume < _volume.length; nextVolume++) {
      if (volume < _volume[nextVolume]) break;
      passed.add(total(volume: _volume[nextVolume]));
    }
  }
  return passed.reversed.toList();
}
