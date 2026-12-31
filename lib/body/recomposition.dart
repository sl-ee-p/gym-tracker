/// The weight against the waist: what the two say together that neither says
/// alone. Pure Dart; the limits and their sources are in `docs/BODY.md` § 5.
library;

import 'weight_trend.dart';

/// Days between the two waists compared, at least.
const int recompositionDays = 42;

/// A waist measured at home is this exact, in cm: less than it is no change.
const double waistNoise = 2;

/// Under this share of the weight a change of it is none.
const double weightNoise = .01;

/// Days between a waist and the weigh-in it goes with, at most.
const int _nearest = 7;

/// What the weight and the waist did together, when that means something.
enum Recomposition { fatForMuscle, gainWithoutWaist, fatLoss }

/// From the first waist of a stretch to the last.
class WeightAndWaist {
  const WeightAndWaist({
    required this.days,
    required this.fromKg,
    required this.kg,
    required this.waistCm,
  });

  final int days;

  /// The trend at the first waist.
  final double fromKg;

  /// The change of the trend, and that of the waist.
  final double kg;
  final double waistCm;

  int get weeks => (days / 7).round();

  // The tenth on show decides: no "steady (+2 cm)".
  bool get isWaistSteady => (waistCm.abs() * 10).round() < waistNoise * 10;
  bool get isWeightSteady => kg.abs() < weightNoise * fromKg;

  /// Null when the figures have to do without a word.
  Recomposition? get meaning {
    if (isWeightSteady) {
      return !isWaistSteady && waistCm < 0 ? Recomposition.fatForMuscle : null;
    }
    if (kg > 0) return isWaistSteady ? Recomposition.gainWithoutWaist : null;
    return !isWaistSteady && waistCm < 0 ? Recomposition.fatLoss : null;
  }

  /// The first and the last of [waists] (oldest first), with the [trend] of
  /// the weight at each; null when they are too close, or one has no weigh-in
  /// near it.
  static WeightAndWaist? of({
    required List<({int day, double value})> waists,
    required List<DayWeight> trend,
  }) {
    if (waists.length < 2) return null;
    final first = waists.first, last = waists.last;
    if (last.day - first.day < recompositionDays) return null;
    final from = _at(trend, first.day), to = _at(trend, last.day);
    if (from == null || to == null) return null;
    return WeightAndWaist(
      days: last.day - first.day,
      fromKg: from,
      kg: to - from,
      waistCm: last.value - first.value,
    );
  }

  static double? _at(List<DayWeight> trend, int day) {
    DayWeight? best;
    for (final each in trendBetween(trend, day - _nearest, day + _nearest)) {
      // Of two as near, the later one, as between two photos.
      if (best == null || (each.day - day).abs() <= (best.day - day).abs()) {
        best = each;
      }
    }
    return best?.kg;
  }
}
