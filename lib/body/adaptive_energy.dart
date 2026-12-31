/// What the lifter really uses in a day, from what they ate and what their
/// weight did. Pure Dart; the reasons are in `docs/BODY.md` § 7.
///
/// Nothing is stored: every estimate is worked out again from the logs, week
/// after week from half a year back, so a restore or a corrected day can't
/// leave it wrong.
library;

import 'dart:math' as math;

import 'weight_trend.dart';

/// A kilo of body weight, mostly fat, in kcal.
const double kcalPerKg = 7700;

/// Less used in a day for each kilo lost: a lighter body, and one that has
/// adapted (Hall 2011: 100 kJ).
const double kcalPerKgLighter = 24;

/// The days each estimate looks at: four weekly weigh-ins fit.
const int energyWindow = 28;

/// The weeks replayed.
const int energyWeeks = 26;

/// What an estimate needs within the window.
const int neededFoodDays = 10;
const int neededWeighIns = 4;
const int neededSpan = 14;

/// Days of food at which the logs are believed in full.
const int _fullTrust = 21;

/// The most an estimate moves in a week: water isn't energy.
const double _mostAWeek = 100;

/// Weeks without enough logged before the old estimate is dropped.
const int _keptWeeks = 4;

/// What was worked out on a Monday from the four weeks before it.
class EnergyEstimate {
  const EnergyEstimate({
    required this.maintenance,
    required this.eaten,
    required this.foodDays,
    required this.weeklyKg,
    required this.until,
  });

  /// kcal a day that would keep the weight where it is.
  final double maintenance;

  /// kcal a day, on average over the [foodDays] that count.
  final double eaten;
  final int foodDays;

  /// The change of weight that went with it.
  final double weeklyKg;

  /// The Monday whose four weeks it was worked out from: an earlier one than
  /// this week's while too little is logged.
  final int until;
}

/// How far the logs of the last four weeks are from an estimate.
class EnergyProgress {
  const EnergyProgress({
    required this.foodDays,
    required this.weighIns,
    required this.span,
    required this.isEnough,
  });

  final int foodDays;
  final int weighIns;

  /// Days between the first weigh-in and the last.
  final int span;

  /// Whether next Monday has an estimate even if nothing more is logged.
  final bool isEnough;
}

/// The estimate of the Monday [monday] (days since the epoch), or null when
/// the logs don't hold one. [eaten] is each logged day's kcal, [trend] the
/// weight's ([weightTrend]), [prior] what the formula says and [basal] what
/// the body uses at rest.
EnergyEstimate? estimateEnergy({
  required Map<int, double> eaten,
  required List<DayWeight> trend,
  required double prior,
  required double basal,
  required int monday,
}) => energyHistory(
  eaten: eaten,
  trend: trend,
  prior: prior,
  basal: basal,
  monday: monday,
).now;

/// The estimate of every Monday with enough logged, oldest first, and the one
/// in use [now]: the last of them, until it is too old.
typedef EnergyHistory = ({List<EnergyEstimate> weeks, EnergyEstimate? now});

/// Weeks with an estimate before a curve of them says anything.
const int neededWeeks = 3;

/// [estimateEnergy] with the half a year it went through on the way.
EnergyHistory energyHistory({
  required Map<int, double> eaten,
  required List<DayWeight> trend,
  required double prior,
  required double basal,
  required int monday,
}) {
  final weeks = <EnergyEstimate>[];
  EnergyEstimate? last;
  var missing = 0;
  for (var week = energyWeeks - 1; week >= 0; week--) {
    final fresh = _measure(
      eaten,
      trend,
      basal: basal,
      until: monday - 7 * week,
    );
    if (fresh == null) {
      if (last != null && ++missing > _keptWeeks) last = null;
      continue;
    }
    missing = 0;
    // The fewer the days, the more the formula counts.
    final trust = math.min(1, fresh.foodDays / _fullTrust);
    var kcal = trust * fresh.maintenance + (1 - trust) * prior;
    // A typing error, or half the food left out for weeks.
    kcal = kcal.clamp(.6 * prior, 1.5 * prior);
    final before = last?.maintenance;
    if (before != null) {
      kcal = kcal.clamp(before - _mostAWeek, before + _mostAWeek);
    }
    last = EnergyEstimate(
      maintenance: kcal,
      eaten: fresh.eaten,
      foodDays: fresh.foodDays,
      weeklyKg: fresh.weeklyKg,
      until: fresh.until,
    );
    weeks.add(last);
  }
  return (weeks: weeks, now: last);
}

/// What there is of what an estimate needs, today included. [monday] is the
/// next one.
EnergyProgress energyProgress({
  required Map<int, double> eaten,
  required List<DayWeight> trend,
  required double basal,
  required int today,
  required int monday,
}) {
  final from = today - energyWindow + 1;
  final weighed = trendBetween(trend, from, today);
  return EnergyProgress(
    foodDays: _whole(eaten, basal: basal, from: from, to: today).length,
    weighIns: weighed.length,
    span: weighed.isEmpty ? 0 : weighed.last.day - weighed.first.day,
    isEnough: _measure(eaten, trend, basal: basal, until: monday) != null,
  );
}

/// Food in, less what went into the body or came out of it, over the window
/// that ends the day before [until].
EnergyEstimate? _measure(
  Map<int, double> eaten,
  List<DayWeight> trend, {
  required double basal,
  required int until,
}) {
  final recent = trendBetween(trend, until - energyWindow, until - 1);
  if (recent.length < neededWeighIns ||
      recent.last.day - recent.first.day < neededSpan) {
    return null;
  }
  // Only what was eaten between the weigh-ins moved them.
  final food = _whole(
    eaten,
    basal: basal,
    from: recent.first.day,
    to: recent.last.day,
  );
  if (food.length < neededFoodDays) return null;
  final weekly = weeklyRate(recent, today: until, days: energyWindow);
  if (weekly == null) return null;
  final mean = food.reduce((a, b) => a + b) / food.length;
  return EnergyEstimate(
    maintenance: mean - kcalPerKg * weekly / 7,
    eaten: mean,
    foodDays: food.length,
    weeklyKg: weekly,
    until: until,
  );
}

/// The kcal of the days that look logged to the end: a day under four tenths
/// of the basal rate, or under half of the usual day, has a meal missing.
List<double> _whole(
  Map<int, double> eaten, {
  required double basal,
  required int from,
  required int to,
}) {
  final days = [
    for (var day = from; day <= to; day++)
      if (eaten[day] case final kcal? when kcal >= .4 * basal) kcal,
  ]..sort();
  if (days.isEmpty) return days;
  final usual = days[days.length ~/ 2];
  return [
    for (final kcal in days)
      if (kcal >= usual / 2) kcal,
  ];
}

/// The change of weight after [weeks] of eating [intake] kcal a day against a
/// [maintenance]: less every week, as a lighter body uses less.
double weightChange({
  required double intake,
  required double maintenance,
  required int weeks,
}) {
  var change = 0.0;
  for (var week = 0; week < weeks; week++) {
    final used = maintenance + kcalPerKgLighter * change;
    change += 7 * (intake - used) / kcalPerKg;
  }
  return change;
}

/// The change after [weeks] when the last week's was [weeklyKg] and the food
/// stays the same.
double changeAtThisPace(double weeklyKg, {required int weeks}) => weightChange(
  intake: weeklyKg * kcalPerKg / 7,
  maintenance: 0,
  weeks: weeks,
);
