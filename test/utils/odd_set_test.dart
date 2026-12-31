// When a typed weight or rep count is so far over the lift's own history that
// the app asks (plan 13, A7).

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/utils/odd_set.dart';

void main() {
  test('slips of the finger are odd', () {
    for (final (kg, best) in [
      (1000.0, 100.0),
      (825.0, 82.5),
      (125.0, 12.5),
      (25.0, 2.5),
      (100110.0, 100.0),
    ]) {
      expect(isOddWeight(kg, best), isTrue, reason: '$kg after $best');
    }
    expect(isOddReps(88, 8), isTrue);
    expect(isOddReps(100, 10), isTrue);
  });

  test('what people do is not', () {
    for (final (kg, best) in [
      (105.0, 100.0),
      (300.0, 100.0),
      // A dip belt, lateral raises.
      (10.0, 2.5),
      (14.0, 4.0),
      (40.0, null),
      (500.0, null),
    ]) {
      expect(isOddWeight(kg, best), isFalse, reason: '$kg after $best');
    }
    expect(isOddReps(20, 5), isFalse);
    expect(isOddReps(30, 10), isFalse);
    // A first time has nothing to be measured by.
    expect(isOddReps(100, null), isFalse);
  });

  test('over 500 kg is odd until the lift has been there', () {
    expect(isOddWeight(501, null), isTrue);
    expect(isOddWeight(510, 480), isTrue);
    expect(isOddWeight(530, 510), isFalse);
  });
}
