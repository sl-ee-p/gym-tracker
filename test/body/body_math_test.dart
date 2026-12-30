import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_math.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/body/photo_measure.dart';

/// The perimeter of an ellipse, summed from short chords.
double _walk(double width, double depth) {
  const steps = 20000;
  var length = 0.0;
  for (var i = 0; i < steps; i++) {
    final a = 2 * math.pi * i / steps, b = 2 * math.pi * (i + 1) / steps;
    final dx = (math.cos(b) - math.cos(a)) * width / 2;
    final dy = (math.sin(b) - math.sin(a)) * depth / 2;
    length += math.sqrt(dx * dx + dy * dy);
  }
  return length;
}

void main() {
  test('the ellipse formula agrees with walking round it', () {
    for (final (w, d) in [(30.0, 30.0), (38.0, 24.0), (45.0, 20.0)]) {
      expect(ellipsePerimeter(w, d) / _walk(w, d), closeTo(1, .001));
    }
  });

  group('twelve weeks on', () {
    final man = BodyShape.resolve(heightCm: 180, weightKg: 95);

    test('leaner: at most half a percent a week, off the waist first', () {
      final next = forecast(man, goal: ForecastGoal.leaner);
      expect(next.weightKg, closeTo(95 * .94, .3));
      expect(next[BodyGirth.waist], lessThan(man[BodyGirth.waist] - 4));
      expect(next[BodyGirth.arm], man[BodyGirth.arm]);
      expect(next.bodyFat, lessThan(man.bodyFat));
    });

    test('never aims under BMI 21, and transitions smoothly across it', () {
      final lean = BodyShape.resolve(heightCm: 180, weightKg: 69);
      final next = forecast(lean, goal: ForecastGoal.leaner);
      expect(next.bodyMassIndex, greaterThanOrEqualTo(20.9));
      final leaner = BodyShape.resolve(heightCm: 180, weightKg: 60);
      expect(forecast(leaner, goal: ForecastGoal.leaner).weightKg, 60);

      // No cliff right across BMI 21 (65.05 kg at 176 cm).
      final justUnder = BodyShape.resolve(heightCm: 176, weightKg: 65.0);
      final justOver = BodyShape.resolve(heightCm: 176, weightKg: 65.1);
      final a = forecast(justUnder, goal: ForecastGoal.leaner);
      final b = forecast(justOver, goal: ForecastGoal.leaner);
      for (final girth in BodyGirth.values) {
        expect((a[girth] - b[girth]).abs(), lessThanOrEqualTo(.5));
      }
    });

    test('leaner by the energy: less than a straight line, capped', () {
      double lost(double maintenance, double intake) =>
          95 -
          forecast(
            man,
            goal: ForecastGoal.leaner,
            maintenance: maintenance,
            intake: intake,
          ).weightKg;
      // 450 kcal less a day are 4.9 kg on paper, 4.3 on a lighter body.
      expect(lost(3000, 2550), closeTo(4.3, .3));
      expect(lost(3000, 3000), 0);
      expect(lost(2500, 2600), 0, reason: 'no loss, but no gain either');
      expect(lost(4000, 1000), closeTo(95 * .12, .3));
    });

    test('muscle: half as much for someone who has trained for a year', () {
      final fresh = forecast(man, goal: ForecastGoal.muscle);
      final trained = forecast(
        man,
        goal: ForecastGoal.muscle,
        experienced: true,
      );
      expect(fresh[BodyGirth.arm] - man[BodyGirth.arm], closeTo(1, .26));
      expect(trained[BodyGirth.arm] - man[BodyGirth.arm], closeTo(.5, .26));
      expect(trained.weightKg, lessThan(fresh.weightKg));
    });

    test('steady: a slim waist stays as it is', () {
      final slim = BodyShape.resolve(
        heightCm: 180,
        weightKg: 72,
        girths: const {BodyGirth.waist: 76},
      );
      expect(forecast(slim, goal: ForecastGoal.steady)[BodyGirth.waist], 76);
      final wide = BodyShape.resolve(
        heightCm: 180,
        weightKg: 85,
        girths: const {BodyGirth.waist: 92},
      );
      expect(forecast(wide, goal: ForecastGoal.steady)[BodyGirth.waist], 90.5);
    });

    test('a logged body fat moves with the tape, not to it', () {
      final logged = BodyShape.resolve(
        heightCm: 180,
        weightKg: 95,
        bodyFatPercent: 18,
      );
      final next = forecast(logged, goal: ForecastGoal.leaner);
      expect(next.bodyFatPercent, lessThan(18));
      expect(next.bodyFatPercent, greaterThan(11));
    });
  });

  group('energy (Mifflin-St Jeor)', () {
    EnergyNeeds? needs({
      BodySex sex = BodySex.male,
      int age = 30,
      ForecastGoal goal = ForecastGoal.steady,
      double weight = 80,
      double height = 180,
    }) => EnergyNeeds.estimate(
      sex: sex,
      heightCm: height,
      weightKg: weight,
      age: age,
      trainingDays: 3,
      goal: goal,
      protein: const ProteinNeed.perKg(1.6),
    );

    test('matches the formula by hand', () {
      // 10 × 80 + 6.25 × 180 − 5 × 30 + 5 = 1780; × 1.5 = 2670.
      expect(needs()!.basal, 1780);
      expect(needs()!.maintenance, 2650);
      // The same for a woman: 1780 − 166 = 1614.
      expect(needs(sex: BodySex.female)!.basal, 1610);
      // 1.6 × 80 = 128.
      expect(needs()!.protein, 130);
    });

    test('a deficit never goes under the basal rate', () {
      for (final weight in [55.0, 70.0, 90.0, 140.0]) {
        final n = needs(goal: ForecastGoal.leaner, weight: weight)!;
        expect(n.target, greaterThanOrEqualTo(n.basal - 50));
      }
    });

    test('steps move it, both ways and not too far', () {
      double at(double? steps) => EnergyNeeds.estimate(
        sex: BodySex.male,
        heightCm: 180,
        weightKg: 80,
        age: 30,
        trainingDays: 3,
        goal: ForecastGoal.steady,
        protein: const ProteinNeed.perKg(1.6),
        dailySteps: steps,
      )!.maintenance.toDouble();
      expect(at(8000), at(null));
      // 5,000 more at 40 kcal a thousand.
      expect(at(13000) - at(8000), 200);
      expect(at(3000) - at(8000), -200);
      expect(at(100000), 1780 * 2 - 10);
      expect(at(1), greaterThanOrEqualTo(1780 * 1.3 - 25));
    });

    test('no target under 1,200 or 1,500 kcal', () {
      for (final (sex, least) in [
        (BodySex.female, 1200),
        (BodySex.male, 1500),
      ]) {
        final small = EnergyNeeds.estimate(
          sex: sex,
          heightCm: 150,
          weightKg: 48,
          age: 85,
          trainingDays: 2,
          goal: ForecastGoal.leaner,
          protein: const ProteinNeed.perKg(2),
        )!;
        expect(small.target, greaterThanOrEqualTo(least));
        expect(EnergyNeeds.least(sex), least);
      }
    });

    test('nobody underweight is told to eat less', () {
      final n = needs(goal: ForecastGoal.leaner, weight: 57)!;
      expect(n.target, greaterThan(n.maintenance));
    });

    test('nothing for under 18s', () => expect(needs(age: 17), isNull));

    test('protein stops counting weight over BMI 25', () {
      int grams(ProteinNeed need, double kg) =>
          need.gramsFor(heightCm: 180, weightKg: kg);
      expect(grams(const ProteinNeed.perKg(1.6), 140), 130);
      expect(grams(const ProteinNeed.perKg(2), 80), 160);
      // 2.4 g for each fat-free kg, whatever the rest weighs.
      expect(grams(const ProteinNeed.ofLean(64), 80), 155);
      expect(grams(const ProteinNeed.ofLean(64), 140), 155);
    });
  });

  group('the day out of 100', () {
    int points(
      int done,
      int planned,
      List<double> habits, {
      bool rest = false,
    }) => DayScore(
      setsDone: done,
      setsPlanned: planned,
      habits: habits,
      isRestDay: rest,
    ).points;

    test('60 for the sets, 40 for the habits', () {
      expect(points(0, 16, [0, 0, 0, 0]), 0);
      expect(points(16, 16, [0, 0, 0, 0]), 60);
      expect(points(0, 16, [1, 1, 1, 1]), 40);
      expect(points(8, 16, [1, .5, .5, 0]), 50);
      expect(points(40, 16, [1, 1, 1, 1]), 100);
    });

    test('on a rest day the habits are all of it', () {
      expect(points(0, 16, [1, 1, 1, 1], rest: true), 100);
      expect(points(0, 0, [.5, .5]), 50);
    });
  });

  test('one set already glows, and the glow stops at full', () {
    expect(GlowPeriod.today.heat(0), 0);
    expect(GlowPeriod.today.heat(1), greaterThan(.35));
    expect(GlowPeriod.week.heat(100), 1);
  });

  test('muscles behind this week: none before the first set', () {
    expect(behindThisWeek(const {}), isEmpty);
    final behind = behindThisWeek({
      BodyRegion.chest: 12,
      BodyRegion.lats: 10,
      BodyRegion.quads: 4,
      BodyRegion.biceps: 1,
    });
    expect(behind, hasLength(4));
    expect(behind, isNot(contains(BodyRegion.chest)));
    expect(behind, isNot(contains(BodyRegion.shins)));
  });

  group('photos', () {
    test('widths come from the height in the photo', () {
      // 180 cm over .9 of the photo's height, which is 2 units per cm wide.
      final points = PhotoPoints(
        head: (x: .5, y: .05),
        feet: (x: .5, y: .95),
        levels: const {PhotoLevel.waist: ((x: .4, y: .4), (x: .6, y: .4))},
      );
      final widths = points.widths(heightCm: 180, aspect: .75);
      expect(widths[PhotoLevel.waist], closeTo(.2 * .75 / .9 * 180, 1e-9));
    });

    test('the lean of the shoulders, also with crossed points', () {
      PhotoPoints with_(PhotoPoint a, PhotoPoint b) => PhotoPoints(
        head: (x: .5, y: .05),
        feet: (x: .5, y: .95),
        levels: {PhotoLevel.shoulders: (a, b)},
      );
      const high = (x: .35, y: .20), low = (x: .65, y: .22);
      final lean = with_(high, low).tilt(PhotoLevel.shoulders, aspect: 1)!;
      expect(lean, closeTo(3.81, .01));
      expect(with_(low, high).tilt(PhotoLevel.shoulders, aspect: 1), lean);
      expect(with_(high, low).tilt(PhotoLevel.hips, aspect: 1), isNull);
    });

    test('a front and a side photo give a girth; one alone assumes depth', () {
      const front = {
        PhotoLevel.chest: 34.0,
        PhotoLevel.waist: 29.0,
        PhotoLevel.hips: 34.0,
      };
      final both = PhotoGirths.from(
        front: front,
        side: const {
          PhotoLevel.chest: 24,
          PhotoLevel.waist: 22,
          PhotoLevel.hips: 25,
        },
      );
      expect(both.hasDepth, isTrue);
      expect(both.isPlausible, isTrue);
      expect(both.girths[BodyGirth.waist], closeTo(80.5, .3));
      final one = PhotoGirths.from(front: front);
      expect(one.hasDepth, isFalse);
      expect(one.isPlausible, isTrue);
      final partialSide = PhotoGirths.from(
        front: front,
        side: const {PhotoLevel.chest: 24, PhotoLevel.waist: 22},
      );
      expect(partialSide.hasDepth, isFalse);
      expect(
        PhotoGirths.from(
          front: const {
            PhotoLevel.chest: 34,
            PhotoLevel.waist: 90,
            PhotoLevel.hips: 34,
          },
        ).isPlausible,
        isFalse,
      );
    });

    test('head and feet never meet: they are the ruler', () {
      final start = PhotoPoints.initial(PhotoView.front);
      final moved = start.withHead((x: .5, y: .99));
      expect(moved.feet.y - moved.head.y, greaterThan(.09));
      final up = start.withFeet((x: .5, y: 0));
      expect(up.feet.y - up.head.y, greaterThan(.09));
    });

    test('points survive storage, and nonsense falls back', () {
      final points = PhotoPoints.initial(PhotoView.front)
          .withLevel(PhotoLevel.waist, left: (x: .33, y: .44));
      final read = PhotoPoints.fromJson(PhotoView.front, points.toJson());
      expect(read.toJson(), points.toJson());
      final broken = PhotoPoints.fromJson(PhotoView.side, {
        'head': 'x',
        'waist': [1, 2],
      });
      expect(broken.toJson(), PhotoPoints.initial(PhotoView.side).toJson());
    });
  });
}
