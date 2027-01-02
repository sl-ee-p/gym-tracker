/// The training calculations screens and exports share (roadmap P2-M2):
/// one copy of each rule in `docs/CALCULATIONS.md`, so History, Details,
/// Progress, Analytics, the PDF and the CSVs can't drift apart again.
///
/// Pure Dart, no Flutter (test/metrics/metrics_test.dart checks the
/// imports). The coach keeps its own formulas in `lib/coach/`, so the
/// coach guard can't move; effective load is [BodyLoad]'s rule.
library;

import 'dart:math' as math;

import '../coach/body_load.dart' show BodyLoad;
import '../models/exercise.dart' show LoadType;

/// A set's weight for volume, in SQL (CALCULATIONS.md § 1): the load of an
/// external lift; 0 for a bodyweight or assisted one, whose logged number
/// is added load or assistance, not the load (plan 5): those count by sets.
/// Needs `exercise_sets es` and `exercises e` joined; a set whose exercise
/// row is gone reads external. [volumeWeightOfStored] is the Dart side.
const String volumeWeightSql =
    "(CASE WHEN COALESCE(e.loadType, 'external') = 'external' "
    'THEN COALESCE(es.weight, 0) ELSE 0 END)';

/// [volumeWeightSql] for a row's stored `loadType` and `weight`: only a
/// missing or literal 'external' type counts the weight, as in SQL.
double? volumeWeightOfStored(Object? storedType, double? weight) =>
    storedType == null || storedType == LoadType.external.storedName
    ? weight
    : 0;

/// What one set adds to a volume total: weight × full reps for an external
/// lift (0 when either is missing), 0 for a bodyweight or assisted one.
/// Warm-ups are the caller's to leave out ([isWorkingSet]).
double setVolume(LoadType type, double? weight, int? reps) =>
    type == LoadType.external && weight != null && reps != null
    ? weight * reps
    : 0;

/// Whether a set counts toward volume, reps, e1RM and records: not a
/// warm-up. [isWarmup] as stored (0/1) or as a bool.
bool isWorkingSet(Object? isWarmup) => isWarmup != 1 && isWarmup != true;

/// Whether a working set is one more in a count of sets: not when it only
/// completes the one before it (`exercise_sets.continuesSet`, schema v21,
/// CALCULATIONS.md § 0.7). Everything else about it counts. Both as stored
/// (0/1) or as bools.
bool isCountedSet(Object? isWarmup, Object? continuesSet) =>
    isWorkingSet(isWarmup) && continuesSet != 1 && continuesSet != true;

/// [isCountedSet] of `exercise_sets es` in SQL, and a count of them.
const String countedSetSql = '(es.isWarmup = 0 AND es.continuesSet = 0)';
const String setCountSql = 'COUNT(CASE WHEN $countedSetSql THEN es.id END)';

/// Reps on one side of a both-sides lift (`Exercise.repsBothSides`: 16
/// logged = 8 a side; an odd total floors), the logged reps otherwise.
/// What e1RM and the rep-range bands count (CALCULATIONS.md § 0.5).
int repsPerSide(int reps, {required bool bothSides}) =>
    bothSides ? reps ~/ 2 : reps;

/// [repsPerSide] in SQL. Needs `exercise_sets es` and `exercises e`.
const String repsPerSideSql =
    '(CASE WHEN COALESCE(e.repsBothSides, 0) = 1 '
    'THEN es.reps / 2 ELSE es.reps END)';

/// Epley one-rep-max estimate: `w x (1 + reps/30)`.
///
/// Returns null above [maxMeaningfulReps]. Every 1RM formula is fitted to low
/// rep ranges and drifts badly beyond about ten — a 20-rep set would estimate
/// a number the lifter has no chance of hitting, which is worse than showing
/// no estimate at all. Null too without a load: nothing says nothing about
/// a maximum.
double? estimateOneRepMax(
  double weightKg,
  int reps, {
  int maxMeaningfulReps = 12,
}) {
  if (reps < 1 || reps > maxMeaningfulReps || weightKg <= 0) return null;
  return weightKg * (1 + reps / 30);
}

/// A bodyweight lift's logged weight with the placeholder for "none"
/// (under [BodyLoad.placeholderKg]) read as 0; any other weight as is.
double addedLoad(LoadType type, double weight) =>
    type == LoadType.bodyweight && weight < BodyLoad.placeholderKg ? 0 : weight;

/// What a bodyweight or assisted set really moved, in kg: [bodyWeightKg] +
/// the added load, or [bodyWeightKg] − the assistance (never under 0: a
/// typo, or an old weigh-in).
double effectiveLoad(LoadType type, double bodyWeightKg, double weight) =>
    type == LoadType.assisted
    ? math.max(0.0, bodyWeightKg - weight)
    : bodyWeightKg + addedLoad(type, weight);

/// The number the record rule (`findRepRecords`) and the rep-max table
/// compare: the negated assistance for an assisted lift (less help is the
/// harder set), the added load for a bodyweight one (a placeholder is none,
/// since P2-M4: CALCULATIONS.md D5), the logged weight otherwise.
double recordWeight(LoadType type, double weight) =>
    type == LoadType.assisted ? -weight : addedLoad(type, weight);

/// [recordWeight] of `es.weight` in SQL, for one exercise's [type].
String recordWeightSql(LoadType type) => switch (type) {
      LoadType.external => 'es.weight',
      LoadType.bodyweight =>
        '(CASE WHEN es.weight < ${BodyLoad.placeholderKg} THEN 0 '
            'ELSE es.weight END)',
      LoadType.assisted => '(-es.weight)',
    };

/// The version of the record rule. Stored flags from an older one are
/// recalculated once (`WorkoutRepository.ensureRecordRuleCurrent`).
/// 2: bodyweight placeholders count as no added load (P2-M4).
const int recordRuleVersion = 2;
