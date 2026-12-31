import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/habit_patterns.dart';
import 'package:gym_app/body/habit_trends.dart';

void main() {
  test('a week’s average leaves out the days that weren’t logged', () {
    final hours = {10: 6.0, 11: 8.0, 13: 7.0, 20: 5.0};
    final averages = weeklyAverages((day) => hours[day], from: 10, to: 20);
    expect(averages.first, (day: 13, value: 7.0));
    // From the 18th on fewer than three of the week are there.
    expect(averages.last.day, 16);
  });

  test('each day is asked for once, and the weeks are what they were', () {
    final random = math.Random(3);
    final values = {
      for (var day = 0; day < 200; day++)
        if (random.nextInt(4) > 0) day: random.nextDouble() * 9,
    };
    final asked = <int>[];
    final averages = weeklyAverages(
      (day) {
        asked.add(day);
        return values[day];
      },
      from: 6,
      to: 199,
    );
    expect(asked, [for (var day = 0; day < 200; day++) day]);
    expect(averages, [
      for (var day = 6; day < 200; day++)
        if ([for (var i = 0; i < 7; i++) ?values[day - i]] case final week
            when week.length >= 3)
          (day: day, value: week.reduce((a, b) => a + b) / week.length),
    ]);
  });

  group('the last nights', () {
    SleepWeek? of(List<double?> nights) =>
        SleepWeek.of((day) => nights.elementAtOrNull(100 - day), today: 100);

    test('average, short ones, and how many in a row', () {
      final week = of([6, 6.4, 8, 6, 7, 6.9, 7.5])!;
      expect(week.nights, 7);
      expect(week.average, closeTo(6.83, .01));
      expect(week.short, 4);
      expect(week.inARow, 2);
      expect(week.isWearing, isTrue);
    });

    test('last night may not be logged yet; a gap ends the row', () {
      expect(of([null, 6, 6, 8])!.inARow, 2);
      expect(of([6, null, 6, 6])!.inARow, 1);
      expect(of([6.5, 6, 6])!.isWearing, isFalse);
      expect(of([null, null]), isNull);
    });
  });

  test('the check-in’s answers from the day, and back', () {
    expect(
      [
        for (final h in [6.0, 6.5, 7.25, 7.5, 9.0]) sleepAnswer(h, target: 8),
      ],
      [1, 2, 2, 3, 3],
    );
    // Someone who aims at 7 did well with 6.5.
    expect(sleepAnswer(6.5, target: 7), 3);
    expect([for (var e = 1; e <= 5; e++) energyAnswer(e)], [1, 1, 2, 3, 3]);
    for (var answer = 1; answer <= 3; answer++) {
      expect(energyAnswer(energyOfAnswer(answer)), answer);
    }
  });

  group('patterns', () {
    List<TrainedDay> days(int good, int poor, {double gap = .02}) => [
      for (var i = 0; i < good; i++)
        TrainedDay(change: gap + (i.isEven ? .005 : -.005), sets: 16, sleep: 8),
      for (var i = 0; i < poor; i++)
        TrainedDay(change: i.isEven ? .005 : -.005, sets: 12, sleep: 6),
    ];

    test('need twelve workouts, and four of each', () {
      expect(habitPatterns(const []), isEmpty);
      expect(habitPatterns(days(7, 4)), isEmpty);
      expect(habitPatterns(days(20, 3)), isEmpty);
      final pattern = habitPatterns(days(8, 4)).single;
      expect(pattern.kind, PatternKind.sleep);
      expect((pattern.good.workouts, pattern.poor.workouts), (8, 4));
      expect((pattern.good.sets, pattern.poor.sets), (16, 12));
      expect(pattern.good.change, closeTo(.02, 1e-9));
      expect(pattern.isClear, isTrue);
    });

    test('days in between are in neither group', () {
      final pattern = habitPatterns([
        ...days(8, 4),
        for (var i = 0; i < 9; i++)
          const TrainedDay(change: .5, sets: 1, sleep: 6.75),
      ]).single;
      expect((pattern.good.workouts, pattern.poor.workouts), (8, 4));
    });

    test('chance alone is seldom called a difference', () {
      final random = math.Random(5);
      var called = 0;
      for (var run = 0; run < 400; run++) {
        final pattern = habitPatterns([
          for (var i = 0; i < 24; i++)
            TrainedDay(
              change: (random.nextDouble() - .5) * .08,
              sets: 15,
              energy: i < 8 ? 1 : 5,
              protein: i.isEven ? 1 : .5,
            ),
        ]);
        expect(pattern, hasLength(2));
        called += pattern.where((p) => p.isClear).length;
      }
      expect(called / 800, lessThan(.09));
    });
  });

  group('training days against rest days', () {
    // Every other day a workout, from day 0 on.
    TrainingSplit? of(double? Function(int day) valueOn, {int today = 100}) =>
        TrainingSplit.of(valueOn, trainedOn: (day) => day.isEven, today: today);

    test('the average of the logged days of each', () {
      final split = of((day) => day % 3 == 0 ? null : (day.isEven ? 8 : 6))!;
      expect((split.training, split.rest), (8, 6));
    });

    test('eight of each, or nothing', () {
      expect(of((day) => day >= 84 ? 7 : null), isNotNull);
      expect(of((day) => day >= 85 ? 7 : null), isNull);
      expect(of((day) => day >= 84 && day != 85 ? 7 : null), isNull);
    });

    test('twelve weeks back, without today', () {
      final asked = <int>[];
      of((day) {
        asked.add(day);
        return null;
      });
      expect((asked.first, asked.last), (16, 99));
    });
  });
}
