/// What came before a lift in its workout (docs/COACH.md § 19): how many
/// working sets had already trained its muscles, and what such sets have
/// cost this lifter so far. The plan can then expect less of a lift done
/// late than of the same lift done first. Calibrated from the lifter's own
/// history, like the check-in (§ 14). Pure Dart like the rest of
/// `lib/coach/`.
library;

import 'dart:math' as math;

import '../metrics/metrics.dart' show estimateOneRepMax, repsPerSide;
import 'coach_models.dart';
import 'today_plan.dart' show calendarDaysBetween;

/// The place of one lift in one workout, from the working sets logged before
/// its own first one. In a superset, only those before it started.
class WorkoutContext {
  const WorkoutContext({
    required this.position,
    this.sameMuscleSets = 0,
    this.weightedSets = 0,
  });

  /// The n-th exercise started, from 1.
  final int position;

  /// Earlier sets that share a muscle group with the lift, counted whole:
  /// the number to show.
  final int sameMuscleSets;

  /// [sameMuscleSets], each weighted by the share of the lift's groups it
  /// trained: the number to calculate with. 0 for a lift with no groups.
  final double weightedSets;

  /// The context [exerciseId] has after [logged], the exercise of each
  /// working set (warm-ups dropped) in the order they were logged: of its
  /// own first set when it has one, of a set now otherwise. [muscleGroups]
  /// are the groups as they are now, so an edited list also applies to past
  /// workouts.
  static WorkoutContext of(
    int exerciseId,
    Iterable<int> logged,
    Map<int, List<String>> muscleGroups,
  ) {
    final own = {...?muscleGroups[exerciseId]};
    final started = <int>{};
    var same = 0;
    var weighted = 0.0;
    for (final id in logged) {
      if (id == exerciseId) break;
      started.add(id);
      final shared = own.intersection({...?muscleGroups[id]}).length;
      if (shared == 0) continue;
      same++;
      weighted += shared / own.length;
    }
    return WorkoutContext(
      position: started.length + 1,
      sameMuscleSets: same,
      weightedSets: weighted,
    );
  }

  /// The context of every exercise in one workout, by exercise id.
  static Map<int, WorkoutContext> ofWorkout(
    List<int> logged,
    Map<int, List<String>> muscleGroups,
  ) => {for (final id in logged.toSet()) id: of(id, logged, muscleGroups)};

  @override
  String toString() =>
      'WorkoutContext(#$position, $sameMuscleSets same-muscle sets)';
}

class ContextConfig {
  const ContextConfig({
    this.enabled = true,
    this.levelSessions = 3,
    this.lookbackDays = 42,
    this.repCap = 20,
    this.outlier = 0.2,
    this.variedSets = 1.5,
    this.minVaried = 12,
    this.minCertainty = 2,
    this.liftPrior = 60,
    this.lighterAt = 0.5,
    this.heavierAt = 1,
  });

  /// On because the backtest says it helps (docs/COACH.md § 19).
  final bool enabled;

  /// A session is compared with the lift's mean over this many before it...
  final int levelSessions;

  /// ...that are at most this many days older.
  final int lookbackDays;

  /// Sets with more reps say little about strength and aren't compared.
  final int repCap;

  /// A change larger than this is something else (a light day, a typo).
  final double outlier;

  /// Contexts this many weighted sets apart are clearly different.
  final double variedSets;

  /// Sessions in a clearly different context needed before any shift.
  final int minVaried;

  /// How many standard errors the measured cost must be away from zero.
  final double minCertainty;

  /// How much a lift's own numbers must vary (sum of squared differences in
  /// sets) to count as much as what all the lifts say together.
  final double liftPrior;

  /// The expected change, as a share of the load step, that moves the
  /// target by that step. Half a step is the nearest weight; more weight
  /// than the plan's has to be worth the whole step.
  final double lighterAt;
  final double heavierAt;
}

/// One lift in one past workout, for [ContextModel.calibrate].
class ContextSession {
  const ContextSession({
    required this.exerciseId,
    required this.date,
    required this.sets,
    required this.context,
    this.repsBothSides = false,
  });

  final int exerciseId;
  final DateTime date;

  /// Working sets, on effective load for a bodyweight or assisted lift.
  final List<CoachSet> sets;
  final WorkoutContext context;

  /// The reps are totals of two sides.
  final bool repsBothSides;
}

/// How one session compared with the lift's recent ones: [sets] more
/// weighted same-muscle sets before it, and its e1RM off by [change]
/// (−0.03 = 3% weaker).
typedef ContextEffect = ({
  int exerciseId,
  DateTime date,
  double sets,
  double change,
});

/// What earlier same-muscle sets have cost this lifter.
class ContextCalibration {
  const ContextCalibration({
    this.changePerSet = 0,
    this.certainty = 0,
    this.varied = 0,
    this.workouts = 0,
    this.byLift = const {},
    this.shifts = false,
  });

  /// Change of e1RM per weighted set, over all lifts (−0.01 = 1% a set).
  final double changePerSet;

  /// [changePerSet] in standard errors away from zero, positive when more
  /// earlier work means weaker.
  final double certainty;

  /// Sessions in a clearly different context from the ones before them.
  final int varied;

  /// Completed workouts whose sessions were compared. Output only: no rule
  /// reads it.
  final int workouts;

  /// [changePerSet] for each lift, pulled toward the overall one while it
  /// has little to say. Never positive: earlier work doesn't make stronger.
  final Map<int, double> byLift;

  /// The history says enough for the context to move a target.
  final bool shifts;

  /// Learned [changePerSet] when the lifter's own history carries it
  /// ([shifts] and at least one compared workout), or null otherwise. Output
  /// only: no rule reads it.
  double? get learnedChangePerSet =>
      shifts && workouts > 0 ? changePerSet : null;

  double changeFor(int exerciseId) =>
      byLift[exerciseId] ?? math.min(0, changePerSet);
}

/// What today's place in the workout does to a lift's target.
class ContextAdjustment {
  const ContextAdjustment({
    required this.exerciseId,
    required this.today,
    required this.past,
    required this.calibration,
  });

  final int exerciseId;
  final WorkoutContext today;

  /// The lift's context in each past workout, by workout id.
  final Map<int, WorkoutContext> past;
  final ContextCalibration calibration;
}

class ContextModel {
  const ContextModel([this.config = const ContextConfig()]);

  final ContextConfig config;

  /// Each session of [sessions] (any order) against the lift's recent ones.
  List<ContextEffect> effects(List<ContextSession> sessions) {
    final byLift = <int, List<ContextSession>>{};
    for (final s in sessions) {
      byLift.putIfAbsent(s.exerciseId, () => []).add(s);
    }
    final out = <ContextEffect>[];
    for (final list in byLift.values) {
      list.sort((a, b) => a.date.compareTo(b.date));
      final scored = [
        for (final s in list)
          if (_topE1rm(s) case final e?) (session: s, e1rm: e),
      ];
      for (var i = 1; i < scored.length; i++) {
        final now = scored[i];
        final before = [
          for (var j = i - 1; j >= 0 && j >= i - config.levelSessions; j--)
            if (calendarDaysBetween(scored[j].session.date, now.session.date) <=
                config.lookbackDays)
              scored[j],
        ];
        if (before.isEmpty) continue;
        final level = _mean([for (final b in before) b.e1rm]);
        final change = now.e1rm / level - 1;
        if (change.abs() > config.outlier) continue;
        out.add((
          exerciseId: now.session.exerciseId,
          date: now.session.date,
          sets:
              now.session.context.weightedSets -
              _mean([for (final b in before) b.session.context.weightedSets]),
          change: change,
        ));
      }
    }
    // By lift within a workout, so that the sums don't depend on how the
    // sessions were read.
    return out..sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      return byDate != 0 ? byDate : a.exerciseId.compareTo(b.exerciseId);
    });
  }

  /// A line through [effects]: how much weaker per earlier same-muscle set,
  /// whatever the lifter gains from session to session.
  ContextCalibration calibrate(List<ContextEffect> effects) {
    final workouts = {for (final e in effects) e.date}.length;
    final varied = effects
        .where((e) => e.sets.abs() >= config.variedSets)
        .length;
    if (effects.length < 3) {
      return ContextCalibration(varied: varied, workouts: workouts);
    }
    final meanSets = _mean([for (final e in effects) e.sets]);
    final meanChange = _mean([for (final e in effects) e.change]);
    var sxx = 0.0, sxy = 0.0;
    final lifts = <int, ({double sxx, double sxy})>{};
    for (final e in effects) {
      final x = e.sets - meanSets;
      final xy = x * (e.change - meanChange);
      sxx += x * x;
      sxy += xy;
      final l = lifts[e.exerciseId] ?? (sxx: 0.0, sxy: 0.0);
      lifts[e.exerciseId] = (sxx: l.sxx + x * x, sxy: l.sxy + xy);
    }
    if (sxx < 1e-9) {
      return ContextCalibration(varied: varied, workouts: workouts);
    }
    final slope = sxy / sxx;
    var residual = 0.0;
    for (final e in effects) {
      final r = e.change - meanChange - slope * (e.sets - meanSets);
      residual += r * r;
    }
    final error = math.sqrt(residual / (effects.length - 2) / sxx);
    final certainty = error < 1e-12 ? double.infinity : -slope / error;
    return ContextCalibration(
      changePerSet: slope,
      certainty: slope == 0 ? 0 : certainty,
      varied: varied,
      workouts: workouts,
      byLift: {
        for (final MapEntry(key: id, value: l) in lifts.entries)
          id: math.min(
            0,
            (l.sxy + config.liftPrior * slope) / (l.sxx + config.liftPrior),
          ),
      },
      shifts:
          slope < 0 &&
          varied >= config.minVaried &&
          certainty >= config.minCertainty,
    );
  }

  double? _topE1rm(ContextSession session) {
    double? best;
    for (final s in session.sets) {
      if (s.weightKg <= 0) continue;
      final e = estimateOneRepMax(
        s.weightKg,
        repsPerSide(s.reps, bothSides: session.repsBothSides),
        maxMeaningfulReps: config.repCap,
      );
      if (e != null && (best == null || e > best)) best = e;
    }
    return best;
  }

  static double _mean(List<double> xs) =>
      xs.reduce((a, b) => a + b) / xs.length;
}
