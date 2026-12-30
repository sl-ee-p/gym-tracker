/// The body weight behind the daily ups and downs. Pure Dart; the numbers
/// and their sources are in `docs/BODY.md` § 5.
library;

import 'dart:math' as math;

import 'body_math.dart';

/// A weight on a calendar day, counted in days since the epoch.
typedef DayWeight = ({int day, double kg});

/// Days after which a change of weight has reached the trend by two thirds.
const double trendDays = 7;

/// How far back the weekly rate looks, and what it needs to say anything.
const int rateDays = 21;
const int _rateSpan = 10;
const int _rateCount = 4;

/// [weighIns] smoothed: each moves the trend by a share that grows with the
/// days since the one before. Oldest first, one a day.
///
/// An average like this runs a week behind a steady change. Started on the
/// first weigh-in it would first have to fall behind, and show too small a
/// change for a month: so it starts as far behind as it is going to be, by
/// the line through the first two weeks.
List<DayWeight> weightTrend(List<DayWeight> weighIns) {
  if (weighIns.isEmpty) return const [];
  final first = weighIns.first.day;
  final start = _line([
    for (final each in weighIns)
      if (each.day - first < 2 * trendDays) each,
  ]);
  var kg = start == null
      ? weighIns.first.kg
      : start.at(first) - start.slope * trendDays;
  var before = first;
  return [
    for (final each in weighIns)
      () {
        if (each.day > before) {
          final share = 1 - math.exp(-(each.day - before) / trendDays);
          kg += share * (each.kg - kg);
          before = each.day;
        }
        return (day: each.day, kg: kg);
      }(),
  ];
}

/// The part of [trend] from day [from] to day [to], both included, found
/// without looking at the years before it.
List<DayWeight> trendBetween(List<DayWeight> trend, int from, int to) {
  /// The first one on [day] or later.
  int first(int day) {
    var low = 0, high = trend.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (trend[middle].day < day) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  final start = first(from);
  return trend.sublist(start, math.max(start, first(to + 1)));
}

/// The change in kg a week over the last [days] up to [today]: the slope of
/// the [trend], half as shaky as that of the weigh-ins. Null with fewer than
/// four of them, or less than ten days between the first and the last.
double? weeklyRate(
  List<DayWeight> trend, {
  required int today,
  int days = rateDays,
}) {
  final line = _line(trendBetween(trend, today - days, today));
  return line == null ? null : line.slope * 7;
}

/// The line that fits [points] best, or null when they are too few or too
/// close together to have one.
({double slope, double Function(int day) at})? _line(List<DayWeight> points) {
  if (points.length < _rateCount ||
      points.last.day - points.first.day < _rateSpan) {
    return null;
  }
  // Counted from the first day: the epoch's own numbers lose digits squared.
  final from = points.first.day;
  var x = 0.0, y = 0.0;
  for (final each in points) {
    x += each.day - from;
    y += each.kg;
  }
  x /= points.length;
  y /= points.length;
  var xy = 0.0, xx = 0.0;
  for (final each in points) {
    final dx = each.day - from - x;
    xy += dx * (each.kg - y);
    xx += dx * dx;
  }
  final slope = xy / xx;
  return (slope: slope, at: (day) => y + slope * (day - from - x));
}

/// How a week's change compares with what the goal asks for.
enum WeightPace {
  /// Losing over 1% a week: muscle goes with it.
  losingFast,

  /// Quicker than the goal needs, or slower.
  over,
  under,
  onTrack;

  /// The change, in percent of body weight a week, that suits [goal].
  /// [experienced] lifters gain muscle more slowly, so a surplus is mostly
  /// fat sooner.
  static (double, double) zoneOf(
    ForecastGoal goal, {
    bool experienced = false,
  }) => switch (goal) {
    ForecastGoal.leaner => (-.8, -.4),
    ForecastGoal.muscle => experienced ? (.15, .35) : (.25, .5),
    ForecastGoal.steady => (-.25, .25),
  };

  static WeightPace of(
    double percentAWeek,
    ForecastGoal goal, {
    bool experienced = false,
  }) {
    final percent = percentAWeek;
    if (percent < -1) return losingFast;
    // No more exact than the weigh-ins are: a hair outside is in.
    final (from, to) = zoneOf(goal, experienced: experienced);
    final (low, high) = (from - .05, to + .05);
    // A quicker loss is "over" for whoever wants one.
    final losing = goal == ForecastGoal.leaner;
    if (percent < low) return losing ? over : under;
    if (percent > high) return losing ? under : over;
    return onTrack;
  }
}
