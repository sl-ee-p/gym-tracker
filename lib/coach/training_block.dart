/// A training block (docs/COACH.md § 15): a few weeks of normal training
/// that end in a deload week. Pure Dart; the deload week itself runs
/// through the deload-week path of § 13.
library;

import 'coach_goal.dart';
import 'coach_models.dart';
import 'today_plan.dart';
import 'weekly_review.dart' show WeekRecord;

/// Summary of what the lifter accomplished across a completed [TrainingBlock].
class BlockSummary {
  const BlockSummary({
    required this.weeks,
    required this.workouts,
    required this.workingSets,
    required this.records,
  });

  final int weeks;
  final int workouts;
  final int workingSets;
  final int records;
}

/// Which phase of a mesocycle [TrainingBlock] is currently in.
enum BlockPhase {
  /// Opening weeks: establish baseline volume and rhythm.
  accumulation,

  /// Middle weeks: progressive overload at working volume.
  intensification,

  /// Final building week before deload: peak stimulus (heavier for Strength,
  /// +1 volume set for Size).
  peaking,

  /// Final week: planned deload.
  deload,
}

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

  /// The mesocycle phase at [now], or null outside the block.
  BlockPhase? phaseAt(DateTime now) {
    final w = weekAt(now);
    if (w == null) return null;
    if (w == weeks) return BlockPhase.deload;
    if (w == weeks - 1) return BlockPhase.peaking;
    if (w == 1) return BlockPhase.accumulation;
    return BlockPhase.intensification;
  }

  /// Suggested set-count adjustment during [now] for [goal]: Size blocks add
  /// +1 overreaching set in the peaking week before deload.
  int setDeltaAt(DateTime now, CoachGoal goal) {
    final phase = phaseAt(now);
    if (goal == CoachGoal.size && phase == BlockPhase.peaking) return 1;
    return 0;
  }

  /// Suggested rep-range top offset during [now] for [goal]: Strength blocks
  /// taper top reps by -1 in the peaking week to push heavier loads.
  int repTopOffsetAt(DateTime now, CoachGoal goal) {
    final phase = phaseAt(now);
    if (goal == CoachGoal.strength && phase == BlockPhase.peaking) return -1;
    return 0;
  }

  /// True before the deload week starts: the stretch the block card shows
  /// (from the deload week on, the deload planner does).
  bool buildingAt(DateTime now) {
    final week = weekAt(now);
    return week != null && week < weeks;
  }

  /// True for [windowDays] days right after the block finishes (including its
  /// deload week), so the Coach tab can show an end-of-block recap before
  /// reverting to the idle "Plan a block" card.
  bool justFinishedAt(DateTime now, {int windowDays = 7}) {
    if (now.isBefore(end)) return false;
    return calendarDaysBetween(end, now) < windowDays;
  }

  /// Summarizes workouts, working sets, and PRs logged during `[start, end)`.
  BlockSummary summarize({
    required List<TrainedSession> sessions,
    List<WeekRecord> records = const [],
  }) {
    var workouts = 0;
    var sets = 0;
    for (final s in sessions) {
      if (s.date.isBefore(start) || !s.date.isBefore(end)) continue;
      workouts++;
      for (final count in s.workingSets.values) {
        sets += count;
      }
    }
    var prs = 0;
    for (final r in records) {
      if (r.date.isBefore(start) || !r.date.isBefore(end)) continue;
      prs++;
    }
    return BlockSummary(
      weeks: weeks,
      workouts: workouts,
      workingSets: sets,
      records: prs,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TrainingBlock && other.start == start && other.weeks == weeks;

  @override
  int get hashCode => Object.hash(start, weeks);
}
