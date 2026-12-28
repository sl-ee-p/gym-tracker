import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_shape.dart';

void main() {
  test('Navy body fat matches worked examples', () {
    // 495 / (1.0324 - .19077 log10(waist - neck) + .15456 log10(height)) - 450
    expect(
      navyBodyFat(
        sex: BodySex.male,
        heightCm: 178,
        neckCm: 38,
        waistCm: 85,
        hipsCm: 0,
      ),
      closeTo(16.43, .02),
    );
    expect(
      navyBodyFat(
        sex: BodySex.female,
        heightCm: 165,
        neckCm: 32,
        waistCm: 72,
        hipsCm: 98,
      ),
      closeTo(27.43, .02),
    );
  });

  test('Navy body fat agrees with the inch form the US military publishes', () {
    double log10(double x) => math.log(x) / math.ln10;
    for (final (neck, waist, height) in [
      (36.0, 76.0, 170.0),
      (38.0, 85.0, 178.0),
      (42.0, 104.0, 186.0),
    ]) {
      final published =
          86.010 * log10((waist - neck) / 2.54) -
          70.041 * log10(height / 2.54) +
          36.76;
      expect(
        navyBodyFat(
          sex: BodySex.male,
          heightCm: height,
          neckCm: neck,
          waistCm: waist,
          hipsCm: 0,
        ),
        closeTo(published, .6),
      );
    }
    for (final (neck, waist, hips, height) in [
      (31.0, 68.0, 94.0, 160.0),
      (32.0, 72.0, 98.0, 165.0),
      (36.0, 92.0, 112.0, 172.0),
    ]) {
      final published =
          163.205 * log10((waist + hips - neck) / 2.54) -
          97.684 * log10(height / 2.54) -
          78.387;
      expect(
        navyBodyFat(
          sex: BodySex.female,
          heightCm: height,
          neckCm: neck,
          waistCm: waist,
          hipsCm: hips,
        ),
        closeTo(published, .9),
      );
    }
  });

  test('estimates stay close to the average person of ANSUR II', () {
    // Means of the survey: 4,082 men, 1,986 women. The survey's arm is
    // flexed and its waist is at the navel (docs/BODY.md).
    final man = BodyShape.estimate(
      sex: BodySex.male,
      heightCm: 175.6,
      weightKg: 85.5,
    );
    final woman = BodyShape.estimate(
      sex: BodySex.female,
      heightCm: 162.8,
      weightKg: 67.8,
    );
    expect(man[BodyGirth.neck], closeTo(39.8, .6));
    expect(man[BodyGirth.chest], closeTo(105.9, .6));
    expect(man[BodyGirth.waist], closeTo(94.1, .6));
    expect(man[BodyGirth.hips], closeTo(102, .6));
    expect(man[BodyGirth.arm], closeTo(35.8 - 1.4, .6));
    expect(man[BodyGirth.thigh], closeTo(62.5, .6));
    expect(man[BodyGirth.calf], closeTo(39.2, .6));
    expect(woman[BodyGirth.neck], closeTo(33, .6));
    expect(woman[BodyGirth.chest], closeTo(94.7, .6));
    expect(woman[BodyGirth.waist], closeTo(86.1 - 7.5, .6));
    expect(woman[BodyGirth.hips], closeTo(102.1, .6));
    expect(woman[BodyGirth.arm], closeTo(30.6 - 1.4, .6));
    expect(woman[BodyGirth.thigh], closeTo(61.6, .6));
    expect(woman[BodyGirth.calf], closeTo(37.3, .6));
  });

  test('impossible tape readings stay in range', () {
    for (final sex in BodySex.values) {
      final fat = navyBodyFat(
        sex: sex,
        heightCm: 180,
        neckCm: 60,
        waistCm: 45,
        hipsCm: 60,
      );
      expect(fat, inInclusiveRange(4, 55));
    }
  });

  test('measured girths are kept, the others estimated', () {
    final shape = BodyShape.resolve(
      heightCm: 179,
      weightKg: 78,
      girths: const {BodyGirth.chest: 103, BodyGirth.waist: 84},
    );
    expect(shape[BodyGirth.chest], 103);
    expect(shape.measured, {BodyGirth.chest, BodyGirth.waist});
    expect(shape[BodyGirth.thigh], closeTo(59, .01));
    expect(shape.hasTapeBodyFat, isFalse);
  });

  test('a half-typed number does not deform the figure', () {
    final shape = BodyShape.resolve(
      heightCm: 17,
      weightKg: 7,
      girths: const {BodyGirth.waist: 8},
    );
    expect(shape.heightCm, 176);
    expect(shape.weightKg, 74);
    expect(shape.measured, isEmpty);
  });

  test('a logged body fat wins over the tape and survives copyWith', () {
    final shape = BodyShape.resolve(bodyFatPercent: 12);
    expect(shape.bodyFat, 12);
    expect(shape.copyWith(weightKg: 76).bodyFatPercent, 12);
    expect(shape.copyWith(clearBodyFat: true).bodyFatPercent, isNull);
  });

  test('women need the hips for the tape formula', () {
    const girths = {BodyGirth.neck: 32.0, BodyGirth.waist: 72.0};
    expect(BodyShape.resolve(girths: girths).hasTapeBodyFat, isTrue);
    expect(
      BodyShape.resolve(sex: BodySex.female, girths: girths).hasTapeBodyFat,
      isFalse,
    );
  });
}
