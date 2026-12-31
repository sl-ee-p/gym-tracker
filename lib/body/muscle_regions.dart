/// Pure-Dart mapping from stored exercise muscle-group strings to 3D
/// [BodyRegion]s and direct/indirect set weights.
///
/// Zero Flutter imports so pure-Dart logic (such as exercise similarity
/// ranking and body-recovery tests) can reuse the exact same table and
/// main-muscle rule without duplicating them.
library;

import '../models/exercise.dart';
import 'body_region.dart';

/// The comparison key for a muscle-group string.
///
/// Mirrors [Exercise.normalizeName] (trim + lower-case) and additionally
/// collapses runs of internal whitespace, so `'Rear   Delts'` and
/// `'rear delts'` are the same key.
///
/// The trim is load-bearing rather than defensive: [Exercise.fromMap] splits
/// the stored column on `,` without trimming, so a row written by an older
/// build — or any import that used `', '` as its separator — yields values
/// with a leading space.
String normalizeMuscleGroup(String raw) =>
    raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Which areas of the 3D body each muscle-group string lights up. The keys
/// are [normalizeMuscleGroup]'s, as in the flat diagram's own table; the
/// body also has the lower back, which that one can't draw.
const Map<String, Set<BodyRegion>> _regionsByGroup = {
  'chest': {BodyRegion.chest},
  'pecs': {BodyRegion.chest},
  'pec': {BodyRegion.chest},
  'pectorals': {BodyRegion.chest},
  'triceps': {BodyRegion.triceps},
  'tricep': {BodyRegion.triceps},
  'tris': {BodyRegion.triceps},
  'biceps': {BodyRegion.biceps},
  'bicep': {BodyRegion.biceps},
  'bis': {BodyRegion.biceps},
  'forearms': {BodyRegion.forearms},
  'forearm': {BodyRegion.forearms},
  'arms': _arms,
  'arm': _arms,
  // The front and side: presses list "Shoulders" and don't train the rear
  // ones, which the library names on their own.
  'shoulders': {BodyRegion.shoulders},
  'shoulder': {BodyRegion.shoulders},
  'delts': {BodyRegion.shoulders},
  'deltoids': {BodyRegion.shoulders},
  'front delts': {BodyRegion.shoulders},
  'anterior delts': {BodyRegion.shoulders},
  'side delts': {BodyRegion.shoulders},
  'lateral delts': {BodyRegion.shoulders},
  'medial delts': {BodyRegion.shoulders},
  'rear delts': {BodyRegion.rearDelts},
  'rear delt': {BodyRegion.rearDelts},
  'rear deltoids': {BodyRegion.rearDelts},
  'posterior delts': {BodyRegion.rearDelts},
  'back': {BodyRegion.lats, BodyRegion.traps},
  'upper back': {BodyRegion.traps},
  'lats': {BodyRegion.lats},
  'latissimus dorsi': {BodyRegion.lats},
  'traps': {BodyRegion.traps},
  'trapezius': {BodyRegion.traps},
  'lower back': {BodyRegion.lowerBack},
  'erector spinae': {BodyRegion.lowerBack},
  'spinal erectors': {BodyRegion.lowerBack},
  'lumbar': {BodyRegion.lowerBack},
  'abs': {BodyRegion.abs},
  'abdominals': {BodyRegion.abs},
  'abdominal': {BodyRegion.abs},
  'rectus abdominis': {BodyRegion.abs},
  'obliques': {BodyRegion.obliques},
  'oblique': {BodyRegion.obliques},
  'core': {BodyRegion.abs, BodyRegion.obliques, BodyRegion.lowerBack},
  'glutes': {BodyRegion.glutes},
  'glute': {BodyRegion.glutes},
  'gluteus': {BodyRegion.glutes},
  'quadriceps': {BodyRegion.quads},
  'quads': {BodyRegion.quads},
  'quad': {BodyRegion.quads},
  'hamstrings': {BodyRegion.hamstrings},
  'hamstring': {BodyRegion.hamstrings},
  'hams': {BodyRegion.hamstrings},
  'adductors': {BodyRegion.adductors},
  'inner thigh': {BodyRegion.adductors},
  'inner thighs': {BodyRegion.adductors},
  'calves': {BodyRegion.calves},
  'calf': {BodyRegion.calves},
  'shins': {BodyRegion.shins},
  'tibialis anterior': {BodyRegion.shins},
  'neck': {BodyRegion.traps},
  'legs': _legs,
  'leg': _legs,
  'full body': _everything,
  'fullbody': _everything,
  'full-body': _everything,
  'total body': _everything,
};

const _arms = {BodyRegion.biceps, BodyRegion.triceps, BodyRegion.forearms};
const _legs = {
  BodyRegion.quads,
  BodyRegion.hamstrings,
  BodyRegion.glutes,
  BodyRegion.adductors,
  BodyRegion.calves,
};
const _everything = {
  BodyRegion.chest,
  BodyRegion.shoulders,
  BodyRegion.rearDelts,
  BodyRegion.traps,
  BodyRegion.lats,
  BodyRegion.lowerBack,
  BodyRegion.abs,
  BodyRegion.obliques,
  ..._arms,
  ..._legs,
  BodyRegion.shins,
};

/// The areas an exercise with these muscle groups works. A group typed by
/// hand that isn't known lights nothing.
Set<BodyRegion> bodyRegionsOf(Iterable<String> muscleGroups) => {
  for (final group in muscleGroups)
    ...?_regionsByGroup[normalizeMuscleGroup(group)],
};

/// The sets of a muscle, those of the exercises that name it first apart from
/// those it only helped in.
class SetCount {
  const SetCount({this.direct = 0, this.indirect = 0});

  final int direct;
  final int indirect;

  int get total => direct + indirect;

  /// A set that only helped counts half: of the ways to count them it is the
  /// one that goes best with growth (`docs/BODY.md` § 9).
  double get effective => direct + indirect / 2;
}

/// Working sets per area, by whether the exercise is for it: the first group
/// it lists, as the app's own lifts do.
Map<BodyRegion, SetCount> setCountsPerRegion(
  Map<int, int> setsByExercise,
  Map<int, Exercise> library,
) {
  final counts = <BodyRegion, SetCount>{};
  setsByExercise.forEach((id, count) {
    setCountsOf(library[id]?.muscleGroups ?? const [], count).forEach((
      region,
      more,
    ) {
      final before = counts[region] ?? const SetCount();
      counts[region] = SetCount(
        direct: before.direct + more.direct,
        indirect: before.indirect + more.indirect,
      );
    });
  });
  return counts;
}

/// What [sets] of one exercise with these muscle groups are for each area.
Map<BodyRegion, SetCount> setCountsOf(List<String> muscleGroups, int sets) {
  // The first that is known: a word of the lifter's own lights nothing.
  final main = muscleGroups
      .map((group) => bodyRegionsOf([group]))
      .firstWhere((regions) => regions.isNotEmpty, orElse: () => const {});
  return {
    for (final region in bodyRegionsOf(muscleGroups))
      region: main.contains(region)
          ? SetCount(direct: sets)
          : SetCount(indirect: sets),
  };
}
