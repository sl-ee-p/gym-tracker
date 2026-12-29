import 'dart:math' as math;

import '../l10n/app_locale.dart';

/// Vertical-axis maths shared by every chart in the app.
///
/// Lives outside progress_screen.dart because the Analytics tab's charts need
/// exactly the same "give me round numbers and few of them" behaviour — and a
/// second, slightly different copy is how axes drift apart.

/// Resolved vertical-axis bounds for a chart: a padded, "nice"-rounded range
/// with an interval that yields a small number of evenly spaced gridlines.
class ChartAxis {
  final double minY;
  final double maxY;
  final double interval;

  const ChartAxis({
    required this.minY,
    required this.maxY,
    required this.interval,
  });
}

/// Formats a Y-axis tick value using the active locale's decimal separator
/// (`.` in English, `,` in Italian), optionally abbreviating >= 1000 as `1.2k`.
String formatChartAxisValue(
  double value, {
  required double interval,
  bool abbreviateThousands = false,
}) {
  final sep = AppLocale.decimalSeparator;
  if (abbreviateThousands && value.abs() >= 1000) {
    final decimals = math.max(1, _decimalsFor(interval / 1000));
    final text = '${(value / 1000).toStringAsFixed(decimals)}k';
    return text.replaceAll('.', sep);
  }
  final decimals = _decimalsFor(interval);
  final normalized = value.abs() < 1e-9 ? 0.0 : value;
  return normalized.toStringAsFixed(decimals).replaceAll('.', sep);
}

/// The decimals that tell two ticks [interval] apart from each other.
int _decimalsFor(double interval) {
  var decimals = 0;
  for (var step = interval; step < 1 - 1e-9 && decimals < 3; step *= 10) {
    decimals++;
  }
  return decimals;
}

/// Whether X-axis label at [index] (out of [length] points with spacing [step])
/// should be drawn, preventing the last boundary label from colliding with an
/// adjacent regular tick.
bool shouldShowChartXLabel(int index, int length, int step) {
  if (index < 0 || index >= length) return false;
  if (length <= 1 || step <= 1) return true;
  if (index == length - 1) return true;
  if (index % step != 0) return false;
  // Drop the last regular tick when it sits too close to the boundary label.
  return (length - 1 - index) >= math.max(2, (step / 2).ceil());
}

/// Computes clean axis bounds for [values]. When [startAtZero] is false the
/// range hugs the data (so progress is easy to read instead of being squashed
/// against a zero baseline), while still padding the line away from the edges.
/// With [wholeNumbers] (workouts, sets, reps) no line falls between two of
/// them: a tick at 1.5 would read as a second 1 or 2.
ChartAxis computeNiceAxis(
  List<double> values, {
  bool startAtZero = false,
  bool wholeNumbers = false,
}) {
  values = [
    for (final v in values)
      if (v.isFinite) v,
  ];
  if (values.isEmpty) {
    return const ChartAxis(minY: 0, maxY: 10, interval: 2.5);
  }

  var dataMin = values.reduce((a, b) => a < b ? a : b);
  var dataMax = values.reduce((a, b) => a > b ? a : b);
  // Capture non-negativity BEFORE expanding flat data, otherwise `[0.0]` or
  // `[0.5]` expands to `-1.0`/`-0.5` and leaks negative Y-axis ticks.
  final allNonNegative = dataMin >= 0;
  if (startAtZero) dataMin = 0;

  if (dataMin == dataMax) {
    // Single value (or all equal): build a band around it.
    final v = dataMin;
    final span = v.abs() < 1 ? 1.0 : v.abs() * 0.1;
    dataMin = startAtZero ? 0 : (allNonNegative ? math.max(0.0, v - span) : v - span);
    dataMax = v + span;
  }

  var range = dataMax - dataMin;
  if (range <= 0) range = 1;

  final pad = range * 0.15;
  var lo = startAtZero ? 0.0 : dataMin - pad;
  var hi = dataMax + pad;
  // Keep non-negative data on a non-negative axis.
  if (lo < 0 && allNonNegative) lo = 0;

  var interval = _niceNumber((hi - lo) / 4, round: true);
  if (wholeNumbers && interval < 1) interval = 1;

  // Snap bounds outward to whole intervals so labels are round numbers.
  lo = (lo / interval).floorToDouble() * interval;
  hi = (hi / interval).ceilToDouble() * interval;
  if (lo < 0 && allNonNegative) lo = 0;
  if (hi <= lo) hi = lo + interval;

  return ChartAxis(minY: lo, maxY: hi, interval: interval);
}

/// Rounds [value] to a "nice" number (1, 2, 5 × 10ⁿ) for axis intervals.
double _niceNumber(double value, {required bool round}) {
  if (value <= 0) return 1;
  final exponent = (math.log(value) / math.ln10).floor();
  final fraction = value / math.pow(10, exponent);
  double niceFraction;
  if (round) {
    if (fraction < 1.5) {
      niceFraction = 1;
    } else if (fraction < 3) {
      niceFraction = 2;
    } else if (fraction < 7) {
      niceFraction = 5;
    } else {
      niceFraction = 10;
    }
  } else {
    if (fraction <= 1) {
      niceFraction = 1;
    } else if (fraction <= 2) {
      niceFraction = 2;
    } else if (fraction <= 5) {
      niceFraction = 5;
    } else {
      niceFraction = 10;
    }
  }
  return niceFraction * math.pow(10, exponent).toDouble();
}
