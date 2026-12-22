import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/load_grid.dart';

void main() {
  group('LoadGrid.learnStep', () {
    final cases = <(String, List<double>, String, double)>[
      ('too few weights: kg default', [20, 22.5], 'kg', 2.5),
      ('too few weights: lb default', [50], 'lbs', 5),
      ('cable stack in 2.5 kg', [22.5, 25, 27.5, 30, 32.5], 'kg', 2.5),
      ('dumbbells in 2 kg', [16, 18, 20], 'kg', 2),
      ('odd add-on weight does not win', [25, 26.5, 27.5, 30, 32.5], 'kg', 2.5),
      ('tie goes to the smaller gap', [15, 16, 17.5], 'kg', 1),
      ('5 kg machine', [40, 45, 50, 55], 'kg', 5),
      ('lb stack in 10s', [70, 80, 90, 100], 'lbs', 10),
      ('lb stack in 15s, one pin skipped', [40, 55, 85, 100], 'lbs', 15),
      ('kg stack in 7.5s', [15, 22.5, 30, 37.5], 'kg', 7.5),
      ('10 kg jumps, but a 5 seen once', [40, 50, 60, 65, 75], 'kg', 5),
      ('three weights are too few for a coarse step', [40, 50, 60], 'kg', 5),
      ('kg history seen in lb snaps to 5 lb', [66.14, 71.65, 77.16], 'lbs', 5),
    ];
    for (final (name, ladder, unit, step) in cases) {
      test(name, () => expect(LoadGrid.learnStep(ladder, unit), step));
    }
  });

  group('LoadGrid stack rounding', () {
    LoadGrid grid(List<double> used) => LoadGrid.learn(
      usedWeights: used,
      unit: 'kg',
      equipment: const CoachEquipment.stack(),
    );

    final cases =
        <(String, LoadGrid Function(), double Function(LoadGrid), double)>[
          (
            'up goes to the next used weight',
            () => grid([25, 26.5, 27.5, 30, 32.5]),
            (g) => g.up(25),
            26.5,
          ),
          (
            'up past the ladder adds a step',
            () => grid([25, 27.5, 30]),
            (g) => g.up(30),
            32.5,
          ),
          (
            'two steps ignore the ladder',
            () => grid([25, 27.5, 30]),
            (g) => g.up(25, steps: 2),
            30,
          ),
          (
            'two steps take a used weight just under them',
            () => grid([22.5, 25, 27.5, 29, 32.5]),
            (g) => g.up(25, steps: 2),
            29,
          ),
          (
            'down picks a used weight under the target',
            () => grid([16, 18, 20]),
            (g) => g.down(20, 18.5),
            18,
          ),
          (
            'down without a used weight counts whole steps',
            () => grid([90]),
            (g) => g.down(90, 81),
            80,
          ),
          (
            'down never goes to zero: the lightest used weight',
            () => grid([1, 2.5]),
            (g) => g.down(2.5, -1),
            1,
          ),
          (
            'down with nothing lighter stays',
            () => grid([2.5]),
            (g) => g.down(2.5, 1),
            2.5,
          ),
        ];
    for (final (name, make, op, expected) in cases) {
      test(name, () => expect(op(make()), closeTo(expected, 0.001)));
    }
  });

  group('LoadGrid plates', () {
    test('kg: step is two of the smallest plate, rounding down', () {
      final g = LoadGrid.learn(
        usedWeights: const [100],
        unit: 'kg',
        equipment: const CoachEquipment.plates(barWeightKg: 20),
      );
      expect(g.step, 2.5);
      expect(g.up(100), 102.5);
      expect(g.down(100, 91), 90); // 91 isn't loadable; 90 is.
    });

    test('an empty bar is the floor, and down never goes up', () {
      final g = LoadGrid.learn(
        usedWeights: const [20],
        unit: 'kg',
        equipment: const CoachEquipment.plates(barWeightKg: 20),
      );
      expect(g.down(20, 18), 20);
      // Logged without the bar.
      expect(g.down(10, 9), 10);
    });

    test('lb: 5 lb step, a 20 kg bar is the 45 lb one', () {
      final g = LoadGrid.learn(
        usedWeights: const [],
        unit: 'lbs',
        equipment: const CoachEquipment.plates(barWeightKg: 20),
      );
      expect(g.step, 5);
      expect(g.down(230, 226), 225);
    });
  });

  group('LoadGrid with a floor (body weight)', () {
    LoadGrid grid(List<double> used, {String unit = 'kg'}) => LoadGrid.learn(
      usedWeights: used,
      unit: unit,
      equipment: const CoachEquipment.stack(minWeightKg: 80),
    );

    test('down stops at it', () {
      expect(grid([80, 85, 90]).down(85, 76.5), 80);
      expect(grid([80]).down(80, 72), 80);
      expect(grid([82]).down(82, 80.5), 80);
    });

    test('in lb, the same number the engine works in', () {
      expect(grid([176.37], unit: 'lbs').down(176.37, 170), 176.37);
    });
  });

  test('including adds weights to the ladder, keeping the step', () {
    final g = LoadGrid.learn(
      usedWeights: const [20, 25, 30],
      unit: 'kg',
      equipment: const CoachEquipment.stack(),
    );
    final today = g.including(const [26.5]);
    expect(today.step, g.step);
    expect(today.ladder, [20, 25, 26.5, 30]);
    expect(today.down(30, 27), 26.5);
    expect(g.down(30, 27), 25);
  });
}
