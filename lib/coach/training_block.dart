/// A training block (docs/COACH.md § 15): a few weeks of normal training
/// that end in a deload week. Pure Dart; the deload week itself runs
/// through the deload-week path of § 13.
library;

import 'coach_models.dart';
import 'today_plan.dart';

class TrainingBlock {
  const TrainingBlock(this.start, this.weeks, {this.linear = false});

  /// The block starting on [day]'s midnight.
  factory TrainingBlock.startingOn(
    DateTime day,
    int weeks, {
    bool linear = false,
  }) => TrainingBlock(
    DateTime(day.year, day.month, day.day),
    weeks,
    linear: linear,
  );

  static const int minWeeks = 4;
  static const int maxWeeks = 6;
  static const int defaultWeeks = 5;
  static const List<int> lengths = [4, 5, 6];

  /// Midnight of the first day.
  final DateTime start;

  /// Weeks in all, the deload week included.
  final int weeks;

  /// The main lifts get fewer reps and more weight by the week
  /// ([LinearBlock]); otherwise the weeks are normal training.
  final bool linear;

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
      other is TrainingBlock &&
      other.start == start &&
      other.weeks == weeks &&
      other.linear == linear;

  @override
  int get hashCode => Object.hash(start, weeks, linear);
}

/// What a week of a [LinearBlock] asks for: [reps] against the top of the
/// lift's range, [easier] in reps against its best of the last six weeks
/// (1 = a rep to spare, −1 = one rep better).
typedef LinearWeek = ({int reps, int easier});

/// The weeks before the deload week of a linear training block
/// (docs/COACH.md § 20), running or done. Done ones are kept a while: their
/// sessions, light and heavy on purpose, stay in the history the coach reads.
class LinearBlock {
  const LinearBlock(this.start, this.weeks, this.end);

  /// The linear weeks of [block].
  LinearBlock.of(TrainingBlock block)
    : start = block.start,
      weeks = block.weeks,
      end = block.deloadWeek.start;

  /// Midnight of the first day.
  final DateTime start;

  /// Weeks in all, the deload week included.
  final int weeks;

  /// The first day after them: the deload week's, or the day the block was
  /// ended early.
  final DateTime end;

  /// By the weeks in all, the numbers the owner agreed to.
  static const Map<int, List<LinearWeek>> plan = {
    4: [(reps: 2, easier: 1), (reps: 0, easier: 0), (reps: -2, easier: -1)],
    5: [
      (reps: 2, easier: 1),
      (reps: 0, easier: 0),
      (reps: -2, easier: 0),
      (reps: -3, easier: -1),
    ],
    6: [
      (reps: 2, easier: 1),
      (reps: 1, easier: 1),
      (reps: 0, easier: 0),
      (reps: -2, easier: 0),
      (reps: -3, easier: -1),
    ],
  };

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  /// The week [d] is in, 1-based; null outside of them.
  int? weekAt(DateTime d) =>
      contains(d) ? calendarDaysBetween(start, d) ~/ 7 + 1 : null;

  /// What the week of [d] asks for; null outside of them.
  LinearWeek? stepAt(DateTime d) => switch (weekAt(d)) {
    null => null,
    final week => plan[weeks]?.elementAtOrNull(week - 1),
  };

  @override
  bool operator ==(Object other) =>
      other is LinearBlock &&
      other.start == start &&
      other.weeks == weeks &&
      other.end == end;

  @override
  int get hashCode => Object.hash(start, weeks, end);
}
