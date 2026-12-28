// The limits of the Body screen's fields hold in inches and pounds too, where
// they aren't round numbers.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/utils/length_format.dart';
import 'package:gym_app/utils/weight_format.dart';
import 'package:gym_app/widgets/body/number_sheet.dart';

void main() {
  test('a limit shown in the field is accepted, a step past it is not', () {
    final ranges = [
      for (final girth in BodyGirth.values)
        for (final unit in ['cm', 'in'])
          (cmToUnit(girth.min, unit), cmToUnit(girth.max, unit)),
      (
        cmToUnit(BodyShape.minHeight, 'in'),
        cmToUnit(BodyShape.maxHeight, 'in'),
      ),
      (
        kgToUnit(BodyShape.minWeight, 'lbs'),
        kgToUnit(BodyShape.maxWeight, 'lbs'),
      ),
    ];
    for (final (min, max) in ranges) {
      final field = NumberField(label: '', unit: '', min: min, max: max);
      expect(field.parse(formatDecimal(min)), isNotNull, reason: '$min');
      expect(field.parse(formatDecimal(max)), isNotNull, reason: '$max');
      expect(field.parse(formatDecimal(min - .02)), isNull, reason: '$min');
      expect(field.parse(formatDecimal(max + .02)), isNull, reason: '$max');
    }
  });
}
