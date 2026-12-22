/// Plateau-breaker suggestions for a stalled lift: a fresh rep-range pivot
/// and biomechanically matched alternative exercises already in the lifter's
/// library. Pure Dart, no Flutter imports.
library;

import 'coach_models.dart';

const _minorGroups = {
  'forearms',
  'lower back',
  'rear delts',
  'calves',
  'abs',
  'core',
  'obliques',
};

/// One candidate swap exercise from the lifter's active library.
class PlateauCandidate {
  const PlateauCandidate({
    required this.id,
    required this.name,
    required this.muscleGroups,
    this.daysSinceTrained,
  });

  final int id;
  final String name;
  final List<String> muscleGroups;

  /// Days since last trained, or null when not trained in the recent window
  /// (fresh variation).
  final int? daysSinceTrained;
}

/// What the coach suggests to break a persistent plateau on a stalled lift.
class PlateauAdvice {
  const PlateauAdvice({
    required this.pivotLo,
    required this.pivotHi,
    required this.swaps,
  });

  /// Suggested alternative rep range (totals if both-sides).
  final int pivotLo;
  final int pivotHi;

  /// Up to 3 alternative exercises sharing primary muscle groups.
  final List<PlateauCandidate> swaps;
}

class PlateauAdvisor {
  const PlateauAdvisor();

  /// Suggests a rep-range pivot and up to [maxSwaps] library exercises
  /// sharing primary muscle groups with the stalled lift.
  PlateauAdvice advise({
    required int exerciseId,
    required List<String> muscleGroups,
    required RepRange currentRange,
    required List<PlateauCandidate> library,
    bool repsBothSides = false,
    int maxSwaps = 3,
  }) {
    final sides = repsBothSides ? 2 : 1;
    final perSideHi = (currentRange.hi / sides).round();
    final (pLo, pHi) = perSideHi <= 8
        ? (10, 12)
        : perSideHi >= 12
        ? (6, 8)
        : (5, 7);

    Set<String> norm(List<String> gs) => {
      for (final g in gs)
        if (g.trim().isNotEmpty) g.trim().toLowerCase(),
    };
    Set<String> primary(Set<String> gs) {
      final major = gs.where((g) => !_minorGroups.contains(g)).toSet();
      return major.isEmpty ? gs : major;
    }

    final targetAll = norm(muscleGroups);
    final targetPrimary = primary(targetAll);
    if (targetPrimary.isEmpty) {
      return PlateauAdvice(
        pivotLo: pLo * sides,
        pivotHi: pHi * sides,
        swaps: const [],
      );
    }

    final scored = <(double, int, PlateauCandidate)>[];
    for (final c in library) {
      if (c.id == exerciseId) continue;
      final cAll = norm(c.muscleGroups);
      final cPrimary = primary(cAll);
      final sharedPrimary = targetPrimary.intersection(cPrimary).length;
      if (sharedPrimary == 0) continue;
      final union = targetAll.union(cAll).length;
      final jaccard = union == 0
          ? 0.0
          : targetAll.intersection(cAll).length / union;
      // Bonus for variations not trained in the last 14 days (fresh stimulus).
      final freshBonus =
          c.daysSinceTrained == null || c.daysSinceTrained! >= 14 ? 0.15 : 0.0;
      scored.add((jaccard + freshBonus, sharedPrimary, c));
    }
    scored.sort((a, b) {
      final byScore = b.$1.compareTo(a.$1);
      if (byScore != 0) return byScore;
      final byPrimary = b.$2.compareTo(a.$2);
      if (byPrimary != 0) return byPrimary;
      return a.$3.name.compareTo(b.$3.name);
    });

    return PlateauAdvice(
      pivotLo: pLo * sides,
      pivotHi: pHi * sides,
      swaps: [for (final x in scored.take(maxSwaps)) x.$3],
    );
  }
}
