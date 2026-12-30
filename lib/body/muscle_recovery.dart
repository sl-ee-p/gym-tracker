/// How recovered each muscle is: a rough picture, not a measurement. Pure
/// Dart; what it rests on is in `docs/BODY.md` § 9.
library;

import 'dart:math' as math;

import 'body_region.dart';

/// Sets a muscle got at a moment.
typedef MuscleWork = ({DateTime at, Map<BodyRegion, double> sets});

enum RecoveryStage {
  recovered,
  recovering,
  tired;

  static RecoveryStage of(double fatigue) => fatigue < .25
      ? recovered
      : fatigue < .6
      ? recovering
      : tired;
}

class MuscleRecovery {
  const MuscleRecovery._();

  /// Sets in one go after which a muscle is as tired as it gets here.
  static const _fullSession = 8;

  /// Hours after which two thirds of the tiredness are gone.
  static const _small = 36.0;
  static const _large = 54.0;

  /// Longer after a short night or on a drained day.
  static const _slowed = 1.15;

  static const _largeOnes = {
    BodyRegion.chest,
    BodyRegion.lats,
    BodyRegion.lowerBack,
    BodyRegion.glutes,
    BodyRegion.quads,
    BodyRegion.hamstrings,
    BodyRegion.adductors,
  };

  /// What is left at [now] of the tiredness of [work], 0 to 1. [isSlow] after
  /// a short night or on a drained day.
  static double fatigue(
    BodyRegion region,
    Iterable<MuscleWork> work, {
    required DateTime now,
    bool isSlow = false,
  }) {
    final hours =
        (_largeOnes.contains(region) ? _large : _small) *
        (isSlow ? _slowed : 1);
    var left = 0.0;
    for (final (:at, :sets) in work) {
      final done = sets[region] ?? 0;
      if (done <= 0 || at.isAfter(now)) continue;
      final since = now.difference(at).inMinutes / 60;
      left += math.min(1, done / _fullSession) * math.exp(-since / hours);
    }
    return math.min(1, left);
  }

  /// When [region] was last worked; null when it wasn't.
  static DateTime? lastWorked(
    BodyRegion region,
    Iterable<MuscleWork> work, {
    DateTime? now,
  }) {
    DateTime? last;
    for (final (:at, :sets) in work) {
      if ((sets[region] ?? 0) <= 0) continue;
      if (now != null && at.isAfter(now)) continue;
      if (last == null || at.isAfter(last)) last = at;
    }
    return last;
  }
}
