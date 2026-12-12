/// A training block (docs/COACH.md § 15): a few weeks of normal training
/// that end in a deload week. Pure Dart; the deload week itself runs
/// through the deload-week path of § 13.
library;

import 'coach_models.dart';
import 'today_plan.dart';

class TrainingBlock {
  const TrainingBlock(this.start, this.weeks);

  /// The block starting on [day]'s midnight.
  factory TrainingBlock.startingOn(DateTime day, int weeks) =>
      TrainingBlock(DateTime(day.year, day.month, day.day), weeks);

  static const int minWeeks = 4;
  static const int maxWeeks = 6;
  static const int defaultWeeks = 5;
  static const List<int> lengths = [4, 5, 6];

  /// Midnight of the first day.
  final DateTime start;

  /// Weeks in all, the deload week included.
  final int weeks;

  DateTime _day(int offset) =>
      DateTime(start.year, start.month, start.day + offset);

  /// The day after the block.
  DateTime get end => _day(weeks * 7);

  /// The last week, a deload week.
  DeloadWindow get deloadWeek => DeloadWindow(_day((weeks - 1) * 7), end);

  /// The block's week at [now], 1-based; null before or after the block.
  int? weekAt(DateTime now) {
    if (now.isBefore(start) || !now.isBefore(end)) return null;
    return calendarDaysBetween(start, now) ~/ 7 + 1;
  }

  /// True before the deload week starts: the stretch the block card shows
  /// (from the deload week on, the deload planner does).
  bool buildingAt(DateTime now) {
    final week = weekAt(now);
    return week != null && week < weeks;
  }

  @override
  bool operator ==(Object other) =>
      other is TrainingBlock && other.start == start && other.weeks == weeks;

  @override
  int get hashCode => Object.hash(start, weeks);
}
