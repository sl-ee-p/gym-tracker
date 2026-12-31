// The energy estimate against made-up lifters whose real expenditure is
// known: their weight follows from it, with water and typing noise on top.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/adaptive_energy.dart';
import 'package:gym_app/body/weight_trend.dart';

const _monday = 20090; // The one the estimate is made on.
const _prior = 2600.0;
const _basal = 1750.0;

typedef _Life = ({Map<int, double> eaten, List<DayWeight> weighIns});

/// [days] of someone who uses [uses] kcal and eats [eats], up to the day
/// before [_monday].
_Life _live({
  required double uses,
  required double eats,
  int days = 84,
  int weighEvery = 1,
  double water = 0,
  double noise = 0,
  int seed = 1,
  bool Function(int day)? logsFood,
  double Function(int day, double kcal)? logged,
}) {
  final random = math.Random(seed);
  double gauss() {
    var sum = 0.0;
    for (var i = 0; i < 12; i++) {
      sum += random.nextDouble();
    }
    return sum - 6;
  }

  final eaten = <int, double>{};
  final weighIns = <DayWeight>[];
  var kg = 80.0;
  for (var i = 0; i < days; i++) {
    final day = _monday - days + i;
    if (i % weighEvery == 0) {
      weighIns.add((
        day: day,
        kg: kg + water * math.sin(2 * math.pi * i / 7) + noise * gauss(),
      ));
    }
    final kcal = eats + (noise == 0 ? 0 : 250 * gauss());
    if (logsFood?.call(i) ?? true) {
      eaten[day] = logged?.call(i, kcal) ?? kcal;
    }
    kg += (kcal - uses) / kcalPerKg;
  }
  return (eaten: eaten, weighIns: weighIns);
}

EnergyEstimate? _estimate(_Life life, {int monday = _monday}) => estimateEnergy(
  eaten: life.eaten,
  trend: weightTrend(life.weighIns),
  prior: _prior,
  basal: _basal,
  monday: monday,
);

void main() {
  test('steady weight: what is eaten is what is used', () {
    final estimate = _estimate(_live(uses: 2600, eats: 2600))!;
    expect(estimate.maintenance, closeTo(2600, 1));
    expect(estimate.weeklyKg, closeTo(0, 1e-9));
    expect(estimate.foodDays, 28);
  });

  test('gaining on 300 more, whatever the formula thinks', () {
    final estimate = _estimate(_live(uses: 2300, eats: 2600))!;
    expect(estimate.maintenance, closeTo(2300, 10));
    expect(estimate.eaten, 2600);
  });

  test('a real deficit of 500, through 1.2 kg of water and noisy days', () {
    var worst = 0.0;
    for (var seed = 0; seed < 40; seed++) {
      final estimate = _estimate(
        _live(uses: 2900, eats: 2400, water: 1.2, noise: .4, seed: seed),
      )!;
      worst = math.max(worst, (estimate.maintenance - 2900).abs());
    }
    expect(worst, lessThan(260));
  });

  test('the first one is right within a month, not a third short', () {
    final estimate = _estimate(_live(uses: 2900, eats: 2400, days: 28))!;
    expect(estimate.maintenance, closeTo(2900, 15));
  });

  test('one weigh-in a week is enough', () {
    final estimate = _estimate(_live(uses: 2300, eats: 2600, weighEvery: 7))!;
    // 21 days between the first and the last of four.
    expect(estimate.maintenance, closeTo(2300, 15));
  });

  test('few days of food: the formula still counts', () {
    // Every other day over four weeks.
    final estimate = _estimate(
      _live(uses: 2000, eats: 2000, days: 28, logsFood: (day) => day.isEven),
    )!;
    expect(estimate.foodDays, 14);
    expect(estimate.maintenance, closeTo(2000 * 2 / 3 + _prior / 3, 1));
  });

  test('a dinner forgotten now and then changes little', () {
    final estimate = _estimate(
      _live(
        uses: 2500,
        eats: 2500,
        // A quarter of the days stop at 1,100 kcal, one at a coffee.
        logged: (day, kcal) => day % 4 == 0
            ? 1100
            : day == 81
            ? 100
            : kcal,
      ),
    )!;
    expect(estimate.maintenance, closeTo(2500, 10));
    expect(estimate.foodDays, 20);
  });

  test('ten days without logging keep the estimate, two months drop it', () {
    final holiday = _live(
      uses: 2300,
      eats: 2500,
      logsFood: (day) => day < 60 || day >= 70,
    );
    // 18 days are left in the window: a seventh of the formula comes back.
    expect(_estimate(holiday)!.maintenance, closeTo(2300 + 300 / 7, 1));
    final life = _live(uses: 2300, eats: 2500);
    expect(
      _estimate(life, monday: _monday + 28)!.maintenance,
      closeTo(2300, 25),
    );
    expect(_estimate(life, monday: _monday + 70), isNull);
    // It says which weeks it is from: a week on, there were still enough.
    expect(_estimate(life)!.until, _monday);
    expect(_estimate(life, monday: _monday + 28)!.until, _monday + 7);
  });

  test('it moves by a hundred a week at most', () {
    // The same food, but the weight starts to climb: 700 kcal less used.
    final before = _live(uses: 2700, eats: 2700, days: 84);
    final weighIns = [...before.weighIns];
    final eaten = {...before.eaten};
    for (var i = 0; i < 28; i++) {
      weighIns.add((day: _monday + i, kg: 80 + i * 700 / kcalPerKg));
      eaten[_monday + i] = 2700;
    }
    final life = (eaten: eaten, weighIns: weighIns);
    var last = _estimate(life)!.maintenance;
    for (var week = 1; week <= 4; week++) {
      final next = _estimate(life, monday: _monday + 7 * week)!.maintenance;
      expect((next - last).abs(), lessThanOrEqualTo(100.001));
      last = next;
    }
    expect(last, lessThan(2450));
  });

  test('nothing to say with too little', () {
    expect(_estimate(_live(uses: 2300, eats: 2500, days: 13)), isNull);
    expect(
      _estimate(_live(uses: 2300, eats: 2500, logsFood: (day) => day % 4 == 0)),
      isNull,
    );
    expect(_estimate(_live(uses: 2300, eats: 2500, weighEvery: 14)), isNull);
    expect(_estimate((eaten: {}, weighIns: [])), isNull);
  });

  test('impossible logs stay near the formula', () {
    final estimate = _estimate(_live(uses: 9000, eats: 9000))!;
    expect(estimate.maintenance, 1.5 * _prior);
  });

  test('how far there is to go', () {
    final life = _live(uses: 2300, eats: 2500, days: 6, weighEvery: 3);
    final progress = energyProgress(
      eaten: life.eaten,
      trend: weightTrend(life.weighIns),
      basal: _basal,
      today: _monday,
      monday: _monday + 7,
    );
    expect((progress.foodDays, progress.weighIns), (6, 2));
    expect((progress.span, progress.isEnough), (3, false));
  });

  test('"next Monday" is said only when that Monday has an estimate', () {
    for (var days = 1; days <= 40; days++) {
      for (final weighEvery in [1, 3, 5, 7]) {
        final life = _live(
          uses: 2300,
          eats: 2500,
          days: days,
          weighEvery: weighEvery,
        );
        for (var today = _monday - 1; today < _monday + 6; today++) {
          final progress = energyProgress(
            eaten: life.eaten,
            trend: weightTrend(life.weighIns),
            basal: _basal,
            today: today,
            monday: _monday + 7,
          );
          expect(
            progress.isEnough,
            _estimate(life, monday: _monday + 7)?.until == _monday + 7,
          );
        }
      }
    }
  });

  group('weeks ahead', () {
    test('a deficit takes off less every week', () {
      final month = weightChange(intake: 2200, maintenance: 2700, weeks: 4);
      final quarter = weightChange(intake: 2200, maintenance: 2700, weeks: 12);
      expect(month, closeTo(-1.76, .02));
      // Not the 5.45 kg of 7,700 kcal a kilo and nothing else.
      expect(quarter, closeTo(-4.83, .05));
      // In the end, a kilo for each 24 kcal.
      expect(
        weightChange(intake: 2200, maintenance: 2700, weeks: 2000),
        closeTo(-500 / 24, .01),
      );
    });

    test('the present pace, slowing down', () {
      expect(changeAtThisPace(-.5, weeks: 1), closeTo(-.5, 1e-9));
      expect(changeAtThisPace(-.5, weeks: 12), closeTo(-5.3, .1));
      expect(changeAtThisPace(0, weeks: 12), 0);
    });
  });

  test('half a year in a few milliseconds', () {
    final life = _live(uses: 2400, eats: 2500, days: 210);
    _estimate(life);
    var best = 1 << 30;
    for (var i = 0; i < 5; i++) {
      final watch = Stopwatch()..start();
      _estimate(life);
      best = math.min(best, watch.elapsedMicroseconds);
    }
    expect(best, lessThan(5000));
  });

  group('over time', () {
    EnergyHistory history(_Life life) => energyHistory(
      eaten: life.eaten,
      trend: weightTrend(life.weighIns),
      prior: _prior,
      basal: _basal,
      monday: _monday,
    );

    test('the last week is the estimate, on every life here', () {
      for (var seed = 0; seed < 20; seed++) {
        final life = _live(
          uses: 2200 + 40.0 * seed,
          eats: 2500,
          days: 30 + 9 * seed,
          weighEvery: 1 + seed % 7,
          water: 1,
          noise: .3,
          seed: seed,
          logsFood: (day) => (day + seed) % 5 != 0,
        );
        final over = history(life);
        final estimate = _estimate(life);
        expect(over.now?.maintenance, estimate?.maintenance, reason: '$seed');
        if (estimate == null) continue;
        expect(identical(over.weeks.last, over.now), isTrue);
        expect(over.weeks.last.until, estimate.until);
        // Oldest first, a week or more apart, and never a jump.
        for (var i = 1; i < over.weeks.length; i++) {
          final a = over.weeks[i - 1], b = over.weeks[i];
          expect((b.until - a.until) % 7, 0);
          expect(b.until, greaterThan(a.until));
          if (b.until - a.until == 7) {
            expect((b.maintenance - a.maintenance).abs(), lessThan(100.001));
          }
        }
      }
    });

    test('weeks with too little logged are missing, not made up', () {
      // Half a year with nothing eaten for six weeks in the middle.
      final over = history(
        _live(
          uses: 2600,
          eats: 2600,
          days: 182,
          logsFood: (day) => day < 70 || day >= 112,
        ),
      );
      final apart = [
        for (var i = 1; i < over.weeks.length; i++)
          over.weeks[i].until - over.weeks[i - 1].until,
      ];
      expect(apart.where((days) => days > 7), hasLength(1));
      expect(apart.every((days) => days >= 7), isTrue);
      expect(over.weeks.length, greaterThan(neededWeeks));
      expect(over.weeks.length, lessThan(energyWeeks));
    });

    test('an old curve stays when there is no estimate any more', () {
      final over = history(
        _live(uses: 2600, eats: 2600, days: 182, logsFood: (day) => day < 100),
      );
      expect(over.now, isNull);
      expect(over.weeks, isNotEmpty);
    });
  });
}
