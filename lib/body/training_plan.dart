/// A week of training from a goal, the days available and the equipment.
/// Pure Dart: it works on names and returns codes, and the screen turns the
/// result into templates when the lifter asks.
library;

import 'dart:math' as math;

import '../models/body_settings.dart';
import 'body_region.dart';

/// A movement the week is built from, with a lift for each [Equipment].
enum Movement {
  squat(
    compound: true,
    works: {BodyRegion.quads, BodyRegion.glutes},
    lifts: ['Squat', 'Goblet Squat', 'Banded Squat', 'Bodyweight Squat'],
    others: ['Back Squat', 'Hack Squat', 'Front Squat', 'Smith Machine Squat'],
  ),
  hinge(
    compound: true,
    works: {BodyRegion.hamstrings, BodyRegion.glutes},
    lifts: [
      'Romanian Deadlift',
      'Dumbbell Romanian Deadlift',
      'Banded Good Morning',
      'Single-leg Glute Bridge',
    ],
    others: ['Deadlift', 'Stiff-leg Deadlift'],
  ),
  lunge(
    compound: true,
    works: {BodyRegion.quads, BodyRegion.glutes},
    lifts: [
      'Leg Press',
      'Bulgarian Split Squat',
      'Banded Lunge',
      'Reverse Lunge',
    ],
    others: ['Lunges', 'Walking Lunge', 'Bulgarian Split Squat'],
  ),
  press(
    compound: true,
    works: {BodyRegion.chest, BodyRegion.triceps, BodyRegion.shoulders},
    lifts: ['Bench Press', 'Dumbbell Press', 'Banded Press', 'Push-ups'],
    others: ['Chest Press', 'Machine Chest Press', 'Dumbbell Bench Press'],
  ),
  inclinePress(
    compound: true,
    works: {BodyRegion.chest, BodyRegion.shoulders, BodyRegion.triceps},
    lifts: [
      'Incline Bench Press',
      'Incline Dumbbell Press',
      'Banded Incline Press',
      'Feet-elevated Push-ups',
    ],
    others: ['Incline Dumbbell Press', 'Incline Chest Press'],
  ),
  overheadPress(
    compound: true,
    works: {BodyRegion.shoulders, BodyRegion.triceps},
    lifts: [
      'Overhead Press',
      'Dumbbell Shoulder Press',
      'Banded Shoulder Press',
      'Pike Push-ups',
    ],
    others: ['Shoulder Press', 'Military Press', 'Dumbbell Shoulder Press'],
  ),
  row(
    compound: true,
    works: {BodyRegion.lats, BodyRegion.traps, BodyRegion.biceps},
    lifts: ['Bent-over Row', 'Dumbbell Row', 'Banded Row', 'Inverted Row'],
    others: ['Low Row', 'Cable Row', 'Seated Row', 'T-Bar Row', 'Machine Row'],
  ),
  pulldown(
    compound: true,
    works: {BodyRegion.lats, BodyRegion.biceps},
    lifts: ['Lat Pulldown', 'Dumbbell Pullover', 'Banded Pulldown', 'Pull-ups'],
    others: ['Lat Machine', 'Pull-ups', 'Lat Pulley', 'Chin-ups'],
  ),
  lateralRaise(
    compound: false,
    works: {BodyRegion.shoulders},
    lifts: [
      'Lateral Raises',
      'Lateral Raises',
      'Banded Lateral Raises',
      'Plank Shoulder Taps',
    ],
    others: ['Lateral Raise', 'Cable Lateral Raises', 'Side Raises'],
  ),
  curl(
    compound: false,
    works: {BodyRegion.biceps},
    lifts: ['Bicep Curls', 'Bicep Curls', 'Banded Curls', 'Towel Curls'],
    others: ['Hammer Curls', 'Preacher Curls', 'Bayesian Curls', 'Cable Curls'],
  ),
  pushdown(
    compound: false,
    works: {BodyRegion.triceps},
    lifts: [
      'Tricep Extensions',
      'Tricep Extensions',
      'Banded Pushdown',
      'Close-grip Push-ups',
    ],
    others: ['Tricep Pushdown', 'Triceps Pushdown', 'Skullcrushers'],
  ),
  legCurl(
    compound: false,
    works: {BodyRegion.hamstrings},
    lifts: [
      'Leg Curl',
      'Dumbbell Leg Curl',
      'Banded Leg Curl',
      'Towel Leg Curl',
    ],
    others: ['Lying Leg Curl', 'Seated Leg Curl'],
  ),
  hipThrust(
    compound: true,
    works: {BodyRegion.glutes, BodyRegion.hamstrings},
    lifts: [
      'Hip Thrust',
      'Dumbbell Hip Thrust',
      'Banded Glute Bridge',
      'Bodyweight Hip Thrust',
    ],
    others: ['Glute Bridge', 'Machine Hip Thrust'],
  ),
  calfRaise(
    compound: false,
    works: {BodyRegion.calves},
    lifts: [
      'Calf Raises',
      'Dumbbell Calf Raises',
      'Banded Calf Raises',
      'Step Calf Raises',
    ],
    others: ['Seated Calf Raises', 'Standing Calf Raises'],
  ),
  crunch(
    compound: false,
    works: {BodyRegion.abs},
    lifts: ['Cable Crunch', 'Weighted Dead Bug', 'Banded Crunch', 'Dead Bug'],
    others: ['Crunches', 'Hanging Leg Raises', 'Ab Machine'],
  ),
  antiRotation(
    compound: false,
    works: {BodyRegion.obliques},
    lifts: [
      'Pallof Press',
      'Dumbbell Side Bend',
      'Banded Pallof Press',
      'Side Plank',
    ],
    others: ['Russian Twists', 'Cable Woodchop'],
  );

  const Movement({
    required this.compound,
    required this.works,
    required this.lifts,
    required this.others,
  });

  /// Several joints: heavier, and longer rests.
  final bool compound;

  /// The muscles it trains, the main one first.
  final Set<BodyRegion> works;

  /// The usual lift per [Equipment], in its order.
  final List<String> lifts;

  /// Gym lifts that do the same job, for a lifter who already does one.
  final List<String> others;

  /// The names that fit, best first.
  List<String> namesFor(Equipment equipment) => [
    lifts[equipment.index],
    if (equipment == Equipment.gym) ...others,
  ];

  /// The muscle groups a new exercise is stored with, in the library's own
  /// words.
  List<String> get muscleGroups => switch (this) {
    squat || lunge => const ['Quadriceps', 'Glutes'],
    hinge => const ['Hamstrings', 'Glutes'],
    press || inclinePress => const ['Chest', 'Triceps', 'Shoulders'],
    overheadPress => const ['Shoulders', 'Triceps'],
    row || pulldown => const ['Back', 'Biceps'],
    lateralRaise => const ['Shoulders'],
    curl => const ['Biceps'],
    pushdown => const ['Triceps'],
    legCurl => const ['Hamstrings'],
    hipThrust => const ['Glutes', 'Hamstrings'],
    calfRaise => const ['Calves'],
    crunch => const ['Abs'],
    antiRotation => const ['Obliques'],
  };

  /// The default category a new exercise goes in, by its stored name.
  String get category => switch (this) {
    press || inclinePress || overheadPress || lateralRaise => 'Push',
    row || pulldown => 'Pull',
    squat || hinge || lunge || legCurl || hipThrust || calfRaise => 'Legs',
    curl || pushdown => 'Arms',
    crunch || antiRotation => 'Core',
  };
}

/// One day of the week. The screen names it.
enum PlanDay {
  fullA([
    Movement.squat,
    Movement.press,
    Movement.row,
    Movement.lateralRaise,
    Movement.crunch,
  ]),
  fullB([
    Movement.hinge,
    Movement.overheadPress,
    Movement.pulldown,
    Movement.lunge,
    Movement.antiRotation,
  ]),
  fullC([
    Movement.hipThrust,
    Movement.inclinePress,
    Movement.row,
    Movement.curl,
    Movement.pushdown,
    Movement.calfRaise,
  ]),
  upperA([
    Movement.press,
    Movement.row,
    Movement.overheadPress,
    Movement.pulldown,
    Movement.curl,
    Movement.pushdown,
  ]),
  lowerA([
    Movement.squat,
    Movement.hinge,
    Movement.lunge,
    Movement.calfRaise,
    Movement.crunch,
  ]),
  upperB([
    Movement.pulldown,
    Movement.inclinePress,
    Movement.row,
    Movement.lateralRaise,
    Movement.pushdown,
    Movement.curl,
  ]),
  lowerB([
    Movement.hipThrust,
    Movement.lunge,
    Movement.legCurl,
    Movement.calfRaise,
    Movement.antiRotation,
  ]),
  push([
    Movement.press,
    Movement.overheadPress,
    Movement.inclinePress,
    Movement.lateralRaise,
    Movement.pushdown,
  ]),
  pull([Movement.pulldown, Movement.row, Movement.curl, Movement.crunch]),
  legs([
    Movement.squat,
    Movement.hinge,
    Movement.lunge,
    Movement.legCurl,
    Movement.calfRaise,
  ]);

  const PlanDay(this.movements);

  final List<Movement> movements;

  /// The days for a number of sessions a week.
  static List<PlanDay> week(int days) => switch (days) {
    <= 2 => const [fullA, fullB],
    3 => const [fullA, fullB, fullC],
    4 => const [upperA, lowerA, upperB, lowerB],
    5 => const [push, pull, legs, upperB, lowerB],
    _ => const [push, pull, legs, upperB, lowerB, upperA],
  };
}

/// A lift in the plan.
class PlannedLift {
  const PlannedLift({
    required this.movement,
    required this.name,
    required this.sets,
    required this.repsMin,
    required this.repsMax,
    required this.rest,
    this.exerciseId,
  });

  final Movement movement;

  /// The library's name, or the one a new exercise would get.
  final String name;

  /// Null when it isn't in the library yet.
  final int? exerciseId;

  final int sets;

  /// Null with no weight to choose: as many as are left with one in reserve.
  final int? repsMin;
  final int? repsMax;
  final Duration rest;
}

/// An exercise of the library, as the plan sees it.
typedef LibraryLift = ({int id, String name, DateTime? lastDone});

/// The week for [settings]. Each movement takes the lift the lifter already
/// does (the one done last), else the first that is in [library], else the
/// usual one, to be created. A lift appears once a day at most.
List<(PlanDay, List<PlannedLift>)> trainingWeek({
  required BodySettings settings,
  List<LibraryLift> library = const [],
}) {
  String key(String name) => name.trim().toLowerCase();
  final byName = {for (final lift in library) key(lift.name): lift};
  final equipment = settings.equipment;
  final heavy =
      settings.goal == BodyGoal.strength &&
      (equipment == Equipment.gym || equipment == Equipment.dumbbells);

  (String, int?) lift(Movement movement, Set<String> taken) {
    final names = movement.namesFor(equipment);
    final known = [
      for (final name in names)
        if (byName[key(name)] case final lift?)
          if (!taken.contains(key(name))) lift,
    ];
    LibraryLift? latest;
    for (final lift in known) {
      final done = lift.lastDone;
      if (done == null) continue;
      if (latest == null || done.isAfter(latest.lastDone!)) latest = lift;
    }
    final chosen = latest ?? known.firstOrNull;
    if (chosen != null) return (chosen.name, chosen.id);
    return (names.first, null);
  }

  return [
    for (final day in PlanDay.week(settings.trainingDays))
      (
        day,
        () {
          final taken = <String>{};
          return [
            for (final (place, movement) in day.movements.indexed)
              () {
                final (name, id) = lift(movement, taken);
                taken.add(key(name));
                var sets = movement.compound && place < 2 ? 4 : 3;
                if (settings.priorities.contains(movement.works.first)) sets++;
                final (repsMin, repsMax) = equipment == Equipment.none
                    ? (null, null)
                    : heavy && movement.compound
                    ? (4, 6)
                    : settings.goal == BodyGoal.health || !movement.compound
                    ? (10, 15)
                    : (8, 12);
                return PlannedLift(
                  movement: movement,
                  name: name,
                  exerciseId: id,
                  sets: sets,
                  repsMin: repsMin,
                  repsMax: repsMax,
                  rest: Duration(
                    seconds: heavy && movement.compound
                        ? 180
                        : movement.compound
                        ? 120
                        : 75,
                  ),
                );
              }(),
          ];
        }(),
      ),
  ];
}

/// The muscles some movement trains first: only they can get the extra set
/// when marked as a priority.
final Set<BodyRegion> prioritizableRegions = {
  for (final movement in Movement.values) movement.works.first,
};

/// The sets to aim for on a day of low [energy] (1 to 5): one fewer when
/// tired, never under two.
int setsForEnergy(int sets, int? energy) => energy != null && energy <= 2
    ? math.max(math.min(sets, 2), sets - 1)
    : sets;
