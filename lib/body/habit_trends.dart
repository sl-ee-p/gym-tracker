/// The habits over weeks: running averages, short nights, and what the
/// readiness check-in can take from the day. Pure Dart; `docs/BODY.md` § 6.
library;

/// The average of the logged days in each week that ends on a day from [from]
/// to [to], for the days whose week has at least [atLeast]. A day without a
/// value was not logged, which is not a 0.
List<({int day, double value})> weeklyAverages(
  double? Function(int day) valueOn, {
  required int from,
  required int to,
  int atLeast = 3,
}) {
  // Each day is asked for once, not for each of the seven weeks it is in.
  final values = [for (var day = from - 6; day <= to; day++) valueOn(day)];
  final result = <({int day, double value})>[];
  for (var day = from; day <= to; day++) {
    var logged = 0;
    var sum = 0.0;
    for (var i = 0; i < 7; i++) {
      if (values[day - from + 6 - i] case final value?) {
        logged++;
        sum += value;
      }
    }
    if (logged < atLeast) continue;
    result.add((day: day, value: sum / logged));
  }
  return result;
}

/// The last seven nights.
class SleepWeek {
  const SleepWeek({
    required this.nights,
    required this.average,
    required this.short,
    required this.inARow,
  });

  /// Logged ones.
  final int nights;
  final double average;

  /// Under the [enough] hours adults need.
  final int short;

  /// Nights in a row, up to the last one logged, under [tooShort].
  final int inARow;

  static const enough = 7.0;
  static const tooShort = 6.5;

  /// Two short nights in a row show in heavy compound lifts.
  bool get isWearing => inARow >= 2;

  /// Null without a night. Last night may not be logged yet: the row then ends
  /// with the one before.
  static SleepWeek? of(
    double? Function(int day) hoursOn, {
    required int today,
  }) {
    final hours = [for (var i = 0; i < 7; i++) hoursOn(today - i)];
    final logged = hours.nonNulls.toList();
    if (logged.isEmpty) return null;
    var inARow = 0;
    for (final (i, night) in hours.indexed) {
      if (night == null && i == 0) continue;
      if (night == null || night >= tooShort) break;
      inARow++;
    }
    return SleepWeek(
      nights: logged.length,
      average: logged.reduce((a, b) => a + b) / logged.length,
      short: logged.where((night) => night < enough).length,
      inARow: inARow,
    );
  }
}

/// The check-in's answer about sleep, 1 to 3, from the hours logged, against
/// the lifter's own [target].
int sleepAnswer(double hours, {required double target}) => hours < target - 1.5
    ? 1
    : hours < target - .5
    ? 2
    : 3;

/// The check-in's answer about energy, 1 to 3, from the day's 1 to 5.
int energyAnswer(int energy) => energy <= 2
    ? 1
    : energy == 3
    ? 2
    : 3;

/// The day's energy, 1 to 5, from the check-in's answer. [energyAnswer] gives
/// the same answer back.
int energyOfAnswer(int answer) => answer + 1;
