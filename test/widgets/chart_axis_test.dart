// The axis helpers every chart shares: numbers in the app's language, and
// date labels that don't print over each other.

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/widgets/chart_axis.dart';

void main() {
  tearDown(AppLocale.reset);

  test('flat data that is never negative stays on a non-negative axis', () {
    for (final value in [0.0, 0.5, 20.0]) {
      final axis = computeNiceAxis([value, value]);
      expect(axis.minY, greaterThanOrEqualTo(0), reason: '$value');
      expect(axis.maxY, greaterThan(value));
    }
    expect(computeNiceAxis([-5, -5]).minY, lessThan(-5));
  });

  test('ticks use the decimal separator of the language', () {
    expect(formatChartAxisValue(2.5, interval: 0.5), '2.5');
    expect(formatChartAxisValue(20, interval: 5), '20');
    AppLocale.update(const Locale('it'));
    expect(formatChartAxisValue(2.5, interval: 0.5), '2,5');
    expect(
      formatChartAxisValue(1200, interval: 500, abbreviateThousands: true),
      '1,2k',
    );
  });

  test('the last date label keeps its distance from the one before', () {
    List<int> shown(int length, int step) => [
      for (var i = 0; i < length; i++)
        if (shouldShowChartXLabel(i, length, step)) i,
    ];
    expect(shown(11, 3), [0, 3, 6, 10]);
    expect(shown(10, 3), [0, 3, 6, 9]);
    expect(shown(3, 1), [0, 1, 2]);
    expect(shown(1, 1), [0]);
  });
}
