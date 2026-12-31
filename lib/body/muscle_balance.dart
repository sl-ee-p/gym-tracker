/// Muscles that work against each other, side by side. There is no agreed
/// right ratio, so there is no target here. Pure Dart; `docs/BODY.md` § 9.
library;

import 'dart:math' as math;

import 'body_region.dart';

enum MusclePair {
  chestAndBack(BodyRegion.chest, BodyRegion.lats),
  quadsAndHamstrings(BodyRegion.quads, BodyRegion.hamstrings),
  shoulders(BodyRegion.shoulders, BodyRegion.rearDelts);

  const MusclePair(this.first, this.second);

  /// Where the figure turns to for each; the back is seen by its lats.
  final BodyRegion first;
  final BodyRegion second;
}

/// The sets of each side of a [pair].
class PairSets {
  const PairSets(this.pair, this.first, this.second);

  factory PairSets.of(MusclePair pair, Map<BodyRegion, double> sets) {
    double setsOf(BodyRegion region) => sets[region] ?? 0;
    return PairSets(
      pair,
      setsOf(pair.first),
      // An exercise for the "back" is for the lats and the traps at once: the
      // sum of the two would count it twice.
      pair == MusclePair.chestAndBack
          ? math.max(setsOf(BodyRegion.lats), setsOf(BodyRegion.traps))
          : setsOf(pair.second),
    );
  }

  final MusclePair pair;
  final double first;
  final double second;

  /// Sets of the two together before one can be called much less.
  static const neededSets = 10;

  BodyRegion get fewer => second < first ? pair.second : pair.first;

  /// One side has less than half the sets of the other.
  bool get isUneven =>
      first + second >= neededSets &&
      math.min(first, second) < math.max(first, second) / 2;
}
