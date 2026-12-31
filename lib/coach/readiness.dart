/// The readiness check-in (docs/COACH.md § 14): three answers before a
/// workout, a score, and whether a low score should start the session one
/// step lighter. Calibrated like the ratings (§ 8b): the lifter's own low
/// days, judged by what they lifted and how they rated it, decide whether
/// a low answer still means "go lighter". Pure Dart like the rest of
/// `lib/coach/`.
library;

import '../metrics/metrics.dart';

import 'dart:math' as math;

import 'coach_models.dart';
import 'today_plan.dart' show calendarDaysBetween;

/// Answers are 1 (bad: slept badly, very sore, low energy) to 3 (good).
class ReadinessCheckIn {
  const ReadinessCheckIn({
    required this.date,
    required this.sleep,
    required this.soreness,
    required this.energy,
  });

  final DateTime date;
  final int sleep;
  final int soreness;
  final int energy;

  static const int lowest = 1;
  static const int highest = 3;

  int answer(ReadinessItem item) => switch (item) {
    ReadinessItem.sleep => sleep,
    ReadinessItem.soreness => soreness,
    ReadinessItem.energy => energy,
  };

  /// −2 … +2: the three answers around their middle, summed and capped.
  int get score => (sleep + soreness + energy - 6).clamp(-2, 2);

  /// The answer to name on a low day: the only bad one, or null when
  /// several are bad.
  ReadinessItem? get lowItem {
    final bad = [
      for (final item in ReadinessItem.values)
        if (answer(item) == lowest) item,
    ];
    return bad.length == 1 ? bad.single : null;
  }
}

class ReadinessConfig {
  const ReadinessConfig({
    this.lowScore = -1,
    this.gapScale = 0.03,
    this.ratingWeight = 0.5,
    this.recencyDecay = 0.75,
    this.window = 6,
    this.fullCount = 3,
    this.prior = 1,
    this.lookbackDays = 42,
  });

  /// A score at or below this is a low day.
  final int lowScore;

  /// A low day lifting this much below the lifter's other days (as a
  /// fraction of e1RM) counts fully as "it hurt".
  final double gapScale;

  /// How much a "too easy" / "too hard" rating that day moves the evidence.
  final double ratingWeight;

  /// Each older low day weighs this much of the next one.
  final double recencyDecay;

  /// The most recent low days counted.
  final int window;

  /// Low days needed before the evidence fully replaces the prior.
  final int fullCount;

  /// What the coach believes before any evidence: +1, a low day hurts.
  final double prior;

  /// A session is compared with the same lift's previous one only when
  /// that one is at most this many days older.
  final int lookbackDays;
}

/// One past check-in with what came of it.
class ReadinessOutcome {
  const ReadinessOutcome({
    required this.checkIn,
    this.performance,
    this.ratings = const [],
  });

  final ReadinessCheckIn checkIn;

  /// Mean change of each lift's top-set e1RM against its previous session
  /// (0.02 = 2% stronger), or null when no lift had a previous session.
  final double? performance;

  /// The ratings given in that workout.
  final List<CoachRating> ratings;
}

/// One lift's working sets in one completed workout, for [ReadinessModel.
/// performance]: on effective load for a bodyweight or assisted lift.
class ReadinessSession {
  const ReadinessSession({
    required this.workoutId,
    required this.exerciseId,
    required this.date,
    required this.sets,
    this.repsBothSides = false,
    this.light = false,
  });

  final int workoutId;
  final int exerciseId;
  final DateTime date;
  final List<CoachSet> sets;

  /// The reps are totals of two sides.
  final bool repsBothSides;

  /// Light for this lift ([ProgressionEngine.lightSessionDates]). On a low day
  /// that is what the day did, so it counts; the next session isn't stronger
  /// for coming after it.
  final bool light;
}

/// What the lifter's low days have shown so far.
class ReadinessCalibration {
  const ReadinessCalibration({
    required this.belief,
    required this.lowDays,
    this.meanChange,
    this.measuredLowDays = 0,
  });

  /// −1 (low days go fine) … +1 (low days hurt).
  final double belief;

  /// Low days with an outcome that counted.
  final int lowDays;

  /// Mean e1RM difference on the counted low days against the lifter's other
  /// check-in days (−0.026 = 2.6% less), or null with fewer than
  /// [ReadinessConfig.fullCount] measured low days. Output only: no rule
  /// reads it.
  final double? meanChange;

  /// Counted low days that had lift performance data (the sample behind
  /// [meanChange]). Output only: no rule reads it.
  final int measuredLowDays;

  /// A low day starts one step lighter.
  bool get shifts => belief > 0;
}

/// What today's check-in does to the session.
class ReadinessAdjustment {
  const ReadinessAdjustment({required this.checkIn, required this.calibration});

  final ReadinessCheckIn checkIn;
  final ReadinessCalibration calibration;
}

class ReadinessModel {
  const ReadinessModel([this.config = const ReadinessConfig()]);

  final ReadinessConfig config;

  bool isLow(ReadinessCheckIn c) => c.score <= config.lowScore;

  /// Mean change of each lift's top-set e1RM against that lift's previous
  /// session that wasn't light, by workout; [sessions] in any order. A
  /// workout with nothing to compare isn't in it.
  Map<int, double> performances(List<ReadinessSession> sessions) {
    final byLift = <int, List<ReadinessSession>>{};
    for (final s in sessions) {
      byLift.putIfAbsent(s.exerciseId, () => []).add(s);
    }
    final changes = <int, List<double>>{};
    for (final list in byLift.values) {
      list.sort((a, b) => a.date.compareTo(b.date));
      ReadinessSession? before;
      for (final today in list) {
        if (before != null &&
            calendarDaysBetween(before.date, today.date) <=
                config.lookbackDays) {
          final now = _topE1rm(today);
          final then = _topE1rm(before);
          if (now != null && then != null) {
            (changes[today.workoutId] ??= []).add(now / then - 1);
          }
        }
        if (!today.light) before = today;
      }
    }
    return {
      for (final MapEntry(key: id, value: list) in changes.entries)
        id: list.reduce((a, b) => a + b) / list.length,
    };
  }

  static double? _topE1rm(ReadinessSession session) {
    double? best;
    for (final s in session.sets) {
      final reps = repsPerSide(s.reps, bothSides: session.repsBothSides);
      if (s.weightKg <= 0 || reps < 1) continue;
      final e = s.weightKg * (1 + reps / 30);
      if (best == null || e > best) best = e;
    }
    return best;
  }

  /// The belief from past check-ins (any order). Each low day is evidence
  /// from −1 (went better than the lifter's other days) to +1 (went worse
  /// by [ReadinessConfig.gapScale] or more), moved by that day's ratings;
  /// the recency-weighted mean of the last [ReadinessConfig.window] is
  /// blended with the prior by confidence `min(1, n / fullCount)`.
  ReadinessCalibration calibrate(List<ReadinessOutcome> outcomes) {
    final sorted = [...outcomes]
      ..sort((a, b) => a.checkIn.date.compareTo(b.checkIn.date));
    final others = [
      for (final o in sorted)
        if (!isLow(o.checkIn) && o.performance != null) o.performance!,
    ];
    final baseline = others.length >= 2
        ? others.reduce((a, b) => a + b) / others.length
        : 0.0;
    final evidence = <({double value, double? delta})>[];
    for (final o in sorted) {
      if (!isLow(o.checkIn)) continue;
      if (o.performance == null && o.ratings.isEmpty) continue;
      var e = o.performance == null
          ? 0.0
          : ((baseline - o.performance!) / config.gapScale).clamp(-1.0, 1.0);
      if (o.ratings.isNotEmpty) {
        final mean =
            o.ratings.map((r) => r.value).reduce((a, b) => a + b) /
            o.ratings.length;
        // "Too easy" (+1) says the low day didn't hurt.
        e = (e - config.ratingWeight * mean).clamp(-1.0, 1.0);
      }
      evidence.add((
        value: e,
        delta: o.performance == null ? null : o.performance! - baseline,
      ));
    }
    if (evidence.isEmpty) {
      return ReadinessCalibration(belief: config.prior, lowDays: 0);
    }
    final recent = evidence.reversed.take(config.window).toList();
    var weight = 1.0, sum = 0.0, total = 0.0;
    for (final e in recent) {
      sum += weight * e.value;
      total += weight;
      weight *= config.recencyDecay;
    }
    final mean = sum / total;
    final confidence = math.min(1.0, recent.length / config.fullCount);
    final deltas = [
      for (final e in recent)
        if (e.delta != null) e.delta!,
    ];
    return ReadinessCalibration(
      belief: confidence * mean + (1 - confidence) * config.prior,
      lowDays: recent.length,
      meanChange: deltas.length >= config.fullCount
          ? deltas.reduce((a, b) => a + b) / deltas.length
          : null,
      measuredLowDays: deltas.length,
    );
  }
}
