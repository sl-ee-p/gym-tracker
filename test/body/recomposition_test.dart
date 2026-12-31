import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/recomposition.dart';
import 'package:gym_app/body/weight_trend.dart';

WeightAndWaist? _over(
  double kg,
  double cm, {
  int days = 84,
  List<DayWeight>? trend,
}) => WeightAndWaist.of(
  waists: [
    (day: 100, value: 90),
    (day: 100 + days ~/ 2, value: 70),
    (day: 100 + days, value: 90 + cm),
  ],
  trend: trend ?? [(day: 97, kg: 80), (day: 98 + days, kg: 80 + kg)],
);

void main() {
  test('from the first waist to the last, whatever is between', () {
    final both = _over(-3, -4)!;
    expect((both.weeks, both.days), (12, 84));
    expect(both.kg, closeTo(-3, 1e-9));
    expect(both.waistCm, closeTo(-4, 1e-9));
  });

  test('what the two mean together, and when they mean nothing', () {
    for (final (kg, cm, meaning) in [
      (0.0, -3.0, Recomposition.fatForMuscle),
      (.7, -2.0, Recomposition.fatForMuscle),
      (2.0, 1.0, Recomposition.gainWithoutWaist),
      (2.0, -1.9, Recomposition.gainWithoutWaist),
      (-3.0, -4.0, Recomposition.fatLoss),
      (0.0, 0.0, null),
      (0.0, 3.0, null),
      (2.0, 3.0, null),
      (2.0, -3.0, null),
      (-3.0, 0.0, null),
      (-3.0, 3.0, null),
    ]) {
      expect(_over(kg, cm)!.meaning, meaning, reason: '$kg kg, $cm cm');
    }
  });

  test('steady is under 1% of the weight and under 2 cm, as shown', () {
    expect(_over(.79, 0)!.isWeightSteady, isTrue);
    expect(_over(-.81, 0)!.isWeightSteady, isFalse);
    expect(_over(0, -1.94)!.isWaistSteady, isTrue);
    // Shown as 2.
    expect(_over(0, -1.96)!.isWaistSteady, isFalse);
  });

  test('two waists six weeks apart, each with a weigh-in within a week', () {
    expect(_over(0, -3, days: 41), isNull);
    expect(_over(0, -3, days: 42), isNotNull);
    expect(_over(0, -3, trend: const []), isNull);
    expect(_over(0, -3, trend: [(day: 100, kg: 80)]), isNull);
    expect(
      _over(0, -3, trend: [(day: 92, kg: 80), (day: 184, kg: 80)]),
      isNull,
    );
    expect(
      _over(0, -3, trend: [(day: 93, kg: 80), (day: 191, kg: 80)]),
      isNotNull,
    );
    expect(
      WeightAndWaist.of(waists: [(day: 1, value: 90)], trend: const []),
      isNull,
    );
  });

  test('of two as near, the later one: as between two photos', () {
    final both = _over(
      0,
      -3,
      trend: [(day: 99, kg: 82), (day: 101, kg: 80), (day: 184, kg: 80)],
    )!;
    expect(both.fromKg, 80);
  });

  test('the nearest weigh-in is the one that counts', () {
    final both = _over(
      0,
      -3,
      trend: [
        (day: 95, kg: 99),
        (day: 101, kg: 80),
        (day: 106, kg: 99),
        (day: 184, kg: 81),
      ],
    )!;
    expect(both.fromKg, 80);
    expect(both.kg, closeTo(1, 1e-9));
  });
}
