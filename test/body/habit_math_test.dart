import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/body/habit_math.dart';

void main() {
  test('the days done this week', () {
    expect(doneThisWeek((day) => day.isEven, monday: 100, today: 104), 3);
    expect(doneThisWeek((_) => true, monday: 100, today: 100), 1);
  });

  group('lately', () {
    test('out of thirty, or of the days since it was begun', () {
      expect(recentDays((day) => day % 3 != 0, today: 200, since: 1), (
        done: 20,
        days: 30,
      ));
      expect(recentDays((_) => true, today: 200, since: 196), (
        done: 5,
        days: 5,
      ));
      expect(recentDays((_) => true, today: 200, since: null).days, 0);
    });

    test('today counts once it is done, and one miss costs one day', () {
      bool all(int day) => day != 200;
      expect(recentDays(all, today: 200, since: 1), (done: 30, days: 30));
      bool missed(int day) => day != 190;
      expect(recentDays(missed, today: 200, since: 1), (done: 29, days: 30));
      expect(recentDays((_) => false, today: 200, since: 200).days, 0);
    });
  });

  test('water to start from', () {
    expect(suggestedWaterMl(weightKg: 75), 2100);
    expect(suggestedWaterMl(weightKg: 45), 1600);
    expect(suggestedWaterMl(weightKg: 180), 4000);
    expect(suggestedWaterMl(sex: BodySex.female), 1600);
    expect(suggestedWaterMl(), 2000);
  });

  test('steps to start from', () {
    expect(suggestedSteps(null), 8000);
    expect(suggestedSteps(59), 8000);
    expect(suggestedSteps(60), 7000);
  });
}
