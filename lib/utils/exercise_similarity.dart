/// Pure-Dart ranking of replacement exercises by shared [BodyRegion]s
/// (plan 13, A1). Zero Flutter imports.
///
/// Reuses [setCountsOf] so main vs secondary muscles follow the exact same
/// rule as the Body screen and the exercise form (the first known muscle
/// group is main; unknown custom strings contribute no regions).
library;

import 'dart:math' as math;

import '../body/body_region.dart';
import '../body/muscle_regions.dart';
import '../models/exercise.dart';

class ExerciseSimilarity {
  const ExerciseSimilarity._();

  // Target main regions weigh more than candidate main regions so matching the
  // swapped exercise's primary muscle (even as a secondary on the candidate,
  // e.g. Dips for Bench Press) outranks only matching its secondary muscles
  // (e.g. Overhead Press for Bench Press).
  static const int _targetMainWeight = 3;
  static const int _targetSecondaryWeight = 1;
  static const int _candidateMainWeight = 2;
  static const int _candidateSecondaryWeight = 1;

  /// Ranks [candidates] as replacements for [target]:
  /// 1. Higher shared-muscle similarity first (main muscle counting most,
  ///    unfocused matches like "Full Body" normalised down).
  /// 2. Favourites before non-favourites within equal similarity.
  /// 3. Alphabetical by name, then id.
  ///
  /// Excludes [target] itself (by id when set, otherwise by identity).
  static List<Exercise> rank(Exercise target, Iterable<Exercise> candidates) {
    final targetWeights = _weightsOf(
      target.muscleGroups,
      mainWeight: _targetMainWeight,
      secondaryWeight: _targetSecondaryWeight,
    );

    final scored = <_RankedCandidate>[];
    for (final candidate in candidates) {
      if (_isSameExercise(target, candidate)) continue;
      final (:dot, :normSq) = _dotAndNormSq(targetWeights, candidate);
      scored.add(
        _RankedCandidate(exercise: candidate, dot: dot, normSq: normSq),
      );
    }

    scored.sort(_compareCandidates);
    return [for (final item in scored) item.exercise];
  }

  /// Normalised similarity score in `[0.0, 1.0]` between [target] and
  /// [candidate], or `0.0` when either has no mapped [BodyRegion]s or they
  /// share none. Its ordering matches [rank] exactly.
  static double score(Exercise target, Exercise candidate) {
    final targetWeights = _weightsOf(
      target.muscleGroups,
      mainWeight: _targetMainWeight,
      secondaryWeight: _targetSecondaryWeight,
    );
    if (targetWeights.isEmpty) return 0.0;
    final (:dot, :normSq) = _dotAndNormSq(targetWeights, candidate);
    if (dot == 0 || normSq == 0) return 0.0;
    var targetNormSq = 0;
    for (final w in targetWeights.values) {
      targetNormSq += w * w;
    }
    return dot / (math.sqrt(targetNormSq) * math.sqrt(normSq));
  }

  static bool _isSameExercise(Exercise a, Exercise b) =>
      identical(a, b) || (a.id != null && b.id != null && a.id == b.id);

  static Map<BodyRegion, int> _weightsOf(
    List<String> muscleGroups, {
    required int mainWeight,
    required int secondaryWeight,
  }) {
    final counts = setCountsOf(muscleGroups, 1);
    return {
      for (final MapEntry(key: region, value: count) in counts.entries)
        region: count.direct > 0 ? mainWeight : secondaryWeight,
    };
  }

  static ({int dot, int normSq}) _dotAndNormSq(
    Map<BodyRegion, int> targetWeights,
    Exercise candidate,
  ) {
    if (targetWeights.isEmpty) return (dot: 0, normSq: 0);
    final candidateWeights = _weightsOf(
      candidate.muscleGroups,
      mainWeight: _candidateMainWeight,
      secondaryWeight: _candidateSecondaryWeight,
    );
    if (candidateWeights.isEmpty) return (dot: 0, normSq: 0);

    var dot = 0;
    var normSq = 0;
    for (final MapEntry(key: region, value: weight) in candidateWeights.entries) {
      normSq += weight * weight;
      final targetWeight = targetWeights[region];
      if (targetWeight != null) {
        dot += targetWeight * weight;
      }
    }
    return (dot: dot, normSq: normSq);
  }

  static int _compareCandidates(_RankedCandidate a, _RankedCandidate b) {
    // Exact integer comparison of dotA / sqrt(normSqA) vs dotB / sqrt(normSqB)
    // so mathematically equal similarities never suffer float rounding drift
    // and always fall through cleanly to the favourites tie-break.
    final byScore = _compareSimilarity(a, b);
    if (byScore != 0) return byScore;

    if (a.exercise.isFavorite != b.exercise.isFavorite) {
      return a.exercise.isFavorite ? -1 : 1;
    }

    final byName = a.exercise.name
        .toLowerCase()
        .compareTo(b.exercise.name.toLowerCase());
    if (byName != 0) return byName;
    return (a.exercise.id ?? 0).compareTo(b.exercise.id ?? 0);
  }

  static int _compareSimilarity(_RankedCandidate a, _RankedCandidate b) {
    final aHas = a.dot > 0 && a.normSq > 0;
    final bHas = b.dot > 0 && b.normSq > 0;
    if (!aHas && !bHas) return 0;
    if (aHas != bHas) return aHas ? -1 : 1;
    final lhs = a.dot * a.dot * b.normSq;
    final rhs = b.dot * b.dot * a.normSq;
    return rhs.compareTo(lhs);
  }
}

class _RankedCandidate {
  const _RankedCandidate({
    required this.exercise,
    required this.dot,
    required this.normSq,
  });

  final Exercise exercise;
  final int dot;
  final int normSq;
}
