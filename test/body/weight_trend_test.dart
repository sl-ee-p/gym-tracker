import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_math.dart';
import 'package:gym_app/body/weight_trend.dart';

List<DayWeight> _days(
  int count,
  double Function(int day) kg, {
  int every = 1,
}) => [
  for (var day = 0; day <= count; day += every)
    // Real days are numbered in the tens of thousands.
    (day: 20000 + day, kg: kg(day)),
];

void main() {
  test('nothing in, nothing out; one weigh-in is its own trend', () {
    expect(weightTrend(const []), isEmpty);
    expect(weightTrend([(day: 20000, kg: 80)]).single.kg, 80);
  });

  test('a new day moves it by 13%, a fortnight by 86%', () {
    double after(int days) =>
        weightTrend([(day: 20000, kg: 80), (day: 20000 + days, kg: 81)])
            .last
            .kg;
    expect(after(1), closeTo(80.133, .001));
    expect(after(14), closeTo(80.865, .001));
  });

  test('a kilo and a half of water for a day hardly shows', () {
    final trend = weightTrend(_days(40, (d) => d == 30 ? 81.5 : 80));
    expect(trend[30].kg, closeTo(80.2, .01));
    expect(trend.last.kg, closeTo(80.05, .01));
  });

  test('a weekly swing is smoothed to a sixth', () {
    final trend = weightTrend(
      _days(70, (d) => 80 + math.sin(2 * math.pi * d / 7)),
    ).skip(28);
    for (final each in trend) {
      expect(each.kg, closeTo(80, .18));
    }
  });

  test('a real step is followed within weeks', () {
    final trend = weightTrend(_days(60, (d) => d < 30 ? 80 : 78));
    expect(trend[37].kg, closeTo(78.64, .05));
    expect(trend.last.kg, closeTo(78, .05));
  });

  for (final every in [1, 3]) {
    test('the change over a month is whole, a weigh-in every $every days', () {
      final trend = weightTrend(_days(30, (d) => 80 - .07 * d, every: every));
      expect(trend.last.kg - trend.first.kg, closeTo(-2.1, .1));
    });
  }

  group('the rate', () {
    test('is the slope, whatever the start', () {
      for (final count in [12, 21, 90]) {
        expect(
          weeklyRate(_days(count, (d) => 80 - .1 * d), today: 20000 + count),
          closeTo(-.7, 1e-9),
        );
      }
    });

    test('looks at three weeks only', () {
      final days = _days(60, (d) => d < 39 ? 80 + .2 * d : 90);
      expect(weeklyRate(days, today: 20060), closeTo(0, 1e-9));
    });

    test('needs four weigh-ins over ten days, and recent ones', () {
      expect(weeklyRate(_days(9, (d) => 80), today: 20009), isNull);
      expect(weeklyRate(_days(18, (d) => 80, every: 9), today: 20018), isNull);
      expect(weeklyRate(_days(12, (d) => 80), today: 20012), 0);
      expect(weeklyRate(_days(12, (d) => 80), today: 20040), isNull);
    });
  });

  test('a part of the trend is the days asked for, gaps and all', () {
    final random = math.Random(5);
    var day = 100;
    final trend = [
      for (var i = 0; i < 60; i++) (day: day += 1 + random.nextInt(4), kg: 80.0),
    ];
    for (var from = 95; from < day + 5; from += 3) {
      for (final to in [from - 2, from, from + 1, from + 20, day + 9]) {
        expect(trendBetween(trend, from, to), [
          for (final each in trend)
            if (each.day >= from && each.day <= to) each,
        ]);
      }
    }
    expect(trendBetween(const [], 0, 10), isEmpty);
  });

  test('the pace against the goal', () {
    WeightPace pace(
      double percent,
      ForecastGoal goal, {
      bool trained = false,
    }) => WeightPace.of(percent, goal, experienced: trained);
    expect(pace(-.6, ForecastGoal.leaner), WeightPace.onTrack);
    expect(pace(-.4, ForecastGoal.leaner), WeightPace.onTrack);
    expect(pace(-.9, ForecastGoal.leaner), WeightPace.over);
    expect(pace(-.1, ForecastGoal.leaner), WeightPace.under);
    expect(pace(.3, ForecastGoal.leaner), WeightPace.under);
    for (final goal in ForecastGoal.values) {
      expect(pace(-1.2, goal), WeightPace.losingFast);
    }
    expect(pace(.45, ForecastGoal.muscle), WeightPace.onTrack);
    expect(pace(.45, ForecastGoal.muscle, trained: true), WeightPace.over);
    expect(pace(0, ForecastGoal.muscle), WeightPace.under);
    expect(pace(-.2, ForecastGoal.steady), WeightPace.onTrack);
    expect(pace(.35, ForecastGoal.steady), WeightPace.over);
    // A hair outside the zone is in it.
    expect(pace(-.39, ForecastGoal.leaner), WeightPace.onTrack);
  });
}
