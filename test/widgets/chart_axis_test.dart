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

  test('two ticks never read the same', () {
    List<String> ticks(
      List<double> values, {
      bool startAtZero = false,
      bool whole = false,
      bool k = false,
    }) {
      final axis = computeNiceAxis(
        values,
        startAtZero: startAtZero,
        wholeNumbers: whole,
      );
      return [
        for (var y = axis.minY; y <= axis.maxY + 1e-9; y += axis.interval)
          formatChartAxisValue(
            y,
            interval: axis.interval,
            abbreviateThousands: k,
          ),
      ];
    }

    // A goal of two workouts a week read 0, 1, 1, 2, 2, 3.
    for (final goal in [1.0, 2.0, 3.0, 5.0, 12.0]) {
      final labels = ticks([0, goal], startAtZero: true, whole: true);
      expect(labels.toSet(), hasLength(labels.length), reason: '$labels');
      expect(labels, everyElement(isNot(contains('.'))));
    }
    for (final values in [
      [80.0, 80.1],
      [80.02, 80.04],
      [70.0, 95.0],
    ]) {
      final labels = ticks(values);
      expect(labels.toSet(), hasLength(labels.length), reason: '$labels');
    }
    final thousands = ticks([1010, 1150], k: true);
    expect(thousands.toSet(), hasLength(thousands.length));
  });

  test('a value that is no number is left out', () {
    final axis = computeNiceAxis([double.nan, 10, double.infinity, 20]);
    expect(axis.maxY, lessThan(100));
    expect(computeNiceAxis([double.nan]).maxY, 10);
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
