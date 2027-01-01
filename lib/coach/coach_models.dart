/// Data types for the progressive-overload coach.
///
/// Everything in `lib/coach/` is pure Dart (no Flutter imports) so that
/// `tool/coach_backtest.dart` can replay real history with `dart run`. The
/// engine never produces text: it returns [CoachReason] codes with numbers,
/// and the UI turns them into localised strings. See docs/COACH.md.
library;

import 'training_block.dart';
import '../models/exercise.dart' show LoadType;

export '../models/exercise.dart' show LoadType;

/// Same factor as `lib/utils/weight_format.dart`, which can't be imported
/// here because it pulls in `flutter/services`.
const double coachLbsPerKg = 2.20462;

/// One working set: never a warm-up, and partial reps are not counted.
class CoachSet {
  const CoachSet({required this.weightKg, required this.reps, this.rpe});

  final double weightKg;
  final int reps;

  /// The lifter's RPE for the set, when they logged one. Only the in-workout
  /// layer reads it ([NextSetAdvice]); the session rules ignore it.
  final double? rpe;

  @override
  String toString() => '${weightKg}x$reps';
}

/// One completed workout's working sets for a single exercise, in the order
/// they were logged.
class CoachExposure {
  const CoachExposure({
    required this.date,
    required this.sets,
    this.workoutSessionId,
  });

  final DateTime date;
  final List<CoachSet> sets;

  /// The workout, when known: how a rating finds its session when two
  /// workouts share a day.
  final int? workoutSessionId;
}

/// A session's top set, with its date.
typedef DatedTopSet = ({DateTime date, CoachSet set});

/// How weight goes on the exercise, which decides how suggestions round.
class CoachEquipment {
  /// Machines, cables and dumbbells: steps are learned from the weights the
  /// lifter has actually used.
  const CoachEquipment.stack({this.minWeightKg = 0, this.maxWeightKg})
    : plateLoaded = false,
      barWeightKg = 0;

  /// Barbell-style lifts: suggestions are rounded down to what the bar plus
  /// the standard plate set can load.
  const CoachEquipment.plates({required this.barWeightKg})
    : plateLoaded = true,
      minWeightKg = 0,
      maxWeightKg = null;

  final bool plateLoaded;
  final double barWeightKg;

  /// Nothing lighter can be lifted: body weight for a bodyweight lift
  /// ([BodyLoad]). A bar is its own floor.
  final double minWeightKg;

  /// Nothing heavier makes sense: body weight for an assisted lift, which
  /// then has no assistance left.
  final double? maxWeightKg;
}

enum CoachStatus {
  /// No usable sets logged yet.
  noData,

  /// Weights are placeholders (e.g. 0.1 kg for a bodyweight pull-up), so
  /// weight suggestions would be meaningless.
  unsupported,

  /// Fewer than [CoachConfig.baselineExposures] sessions: no trend or stall.
  baseline,

  /// A new best in one of the last few sessions.
  progressing,

  /// No recent best, but not stalled either.
  holding,

  /// Stalled or regressing: a deload is recommended ([CoachReport.deload]).
  stalled,

  /// In the middle of a deload.
  deloading,
}

enum CoachAction {
  baseline,
  addWeight,
  addReps,
  repeat,
  stepBack,
  deload,
  resume,
}

/// Why the coach said what it said. Which fields are set depends on [code].
enum CoachReasonCode {
  /// sessions = logged so far, target = sessions needed.
  baselineSessions,

  /// weight, reps (top set), target = top of the rep range.
  hitTopOfRange,

  /// reps = 2nd set reps, target = what it needs to reach.
  secondSetShort,

  /// reps (top set), target = top of the rep range.
  climbingReps,

  /// reps (top set), target = bottom of the rep range.
  belowRange,

  /// target = bottom of the rep range; missed twice in a row at this weight.
  missedTwice,

  /// step, target = extended top of the range: the weight jump is big
  /// relative to the load, so reps come first.
  bigStepRepsFirst,

  /// sessions = sessions without a new best.
  stalled,

  /// percent = how far the last two sessions fell below the recent best.
  regressed,

  /// sessions = deload sessions done, target = deload length.
  deloadContinue,

  /// weight = the working weight before the deload.
  deloadDone,

  /// weight = the light session's top weight, ignored as a one-off.
  lightSessionIgnored,

  /// days since the last session, percent = reduction applied; null when
  /// nothing lighter can be loaded, so the reps restart at the bottom of
  /// the range instead.
  welcomeBack,

  /// reps (top set) under target = bottom of the range, once: the ratings
  /// lean "too hard", so the coach steps back without waiting for a 2nd miss.
  missedEaseOff,

  /// The lifter's own rep range is above anything they did lately: the
  /// weight goes straight to one that fits it. weight, reps = the last top
  /// set, target = bottom of the range.
  ownRangeLighter,

  /// A week of a linear training block (docs/COACH.md § 20): sessions = the
  /// week, target = the weeks in all, direction = -1 a light week, 0 as good
  /// as the lifter's best, 1 a rep better.
  blockWeek,

  /// Two sessions of the block in a row fell short, so its weights are a step
  /// lighter from then on.
  blockShort,

  /// A linear block is over: weight = its last top weight; the target is what
  /// the strength of the last weeks is worth at the lift's own reps.
  blockDone,

  /// The lifter's ratings changed the rules. sessions = recent ratings
  /// counted, reps = how many of them pointed in [CoachReason.direction]
  /// (1 = too easy, so the coach pushes; -1 = too hard, so it eases off);
  /// 0 when only the logged reps did.
  feedbackAdjusted,

  /// The last session was rated: direction 1 = too easy (weight goes up
  /// now), -1 = too hard (the weight holds). weight, reps = its top set.
  /// Replaces the reason of the rule it overrode.
  lastRating,

  /// Inside a deload week across lifts ([DeloadWindow]): days = days left
  /// after today, weight = the normal working weight.
  deloadWeek,

  /// A deload week ended and this lift wasn't stalled before it: weight =
  /// the working weight it resumes at.
  deloadWeekDone,

  /// Today's readiness check-in was low, so the session starts one step
  /// lighter (docs/COACH.md § 14). item = the low answer (null when
  /// several were), weight = the weight planned before the shift.
  readinessLighter,

  /// Today's check-in was low but the lifter's low days usually go fine,
  /// so the plan stays. item as above, sessions = low days counted.
  readinessIgnored,

  /// A bodyweight lift never done with added load reached the top of its
  /// range: one more rep instead of weight (docs/COACH.md § 16). reps = the
  /// top set, target = the next goal, sessions = the rep cap.
  bodyweightMoreReps,

  /// A bodyweight lift reached the rep cap with no added load: weight goes
  /// on now (a belt or a vest). reps = the top set, target = the cap.
  bodyweightAddLoad,

  /// An assisted lift needs no more assistance: the next step is the lift
  /// itself, as a bodyweight lift. weight = the last assistance used.
  assistanceDone,

  /// More sets for the same muscles come before this lift today than in the
  /// session the plan builds on, so it starts one step lighter (docs/COACH.md
  /// § 19). sets = the ones done today, lastSets = the ones done then, weight
  /// = the weight planned before the shift.
  contextLighter,

  /// The opposite: fewer than then, so one step heavier. Fields as above.
  contextHeavier,

  /// A clearly different place in the workout that changes nothing, because
  /// the history doesn't show it matters enough. Fields as above, no weight.
  contextIgnored,
}

/// The three questions of the readiness check-in.
enum ReadinessItem { sleep, soreness, energy }

/// A deload week across lifts (docs/COACH.md § 13), from local midnight
/// [start] (inclusive) to [end] (exclusive). Either planned by the lifter
/// or recognised from the history.
class DeloadWindow {
  const DeloadWindow(this.start, this.end);

  final DateTime start;
  final DateTime end;

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  @override
  bool operator ==(Object other) =>
      other is DeloadWindow && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'DeloadWindow($start, $end)';
}

class CoachReason {
  const CoachReason(
    this.code, {
    this.weight,
    this.step,
    this.reps,
    this.target,
    this.sessions,
    this.days,
    this.percent,
    this.direction,
    this.item,
    this.sets,
    this.lastSets,
  });

  final CoachReasonCode code;

  /// Weights are in the display unit.
  final double? weight;
  final double? step;
  final int? reps;
  final int? target;
  final int? sessions;
  final int? days;
  final double? percent;
  final int? direction;

  /// The readiness answer behind a readiness reason.
  final ReadinessItem? item;

  /// Earlier same-muscle sets today and in the session the plan builds on.
  final int? sets;
  final int? lastSets;

  @override
  String toString() => 'CoachReason(${code.name})';
}

/// How a suggestion felt, as the lifter rated it after their sets.
enum CoachRating {
  tooEasy(1),
  right(0),
  tooHard(-1);

  const CoachRating(this.value);

  /// Stored in the database; also the direction of the signal.
  final int value;

  static CoachRating fromValue(int value) =>
      values.firstWhere((r) => r.value == value, orElse: () => right);
}

/// One rating, with the suggestion it was about. [workoutSessionId] is the
/// rated workout, which is how the engine finds what was actually lifted;
/// without it, by [date], the workout's date.
class CoachFeedback {
  const CoachFeedback({
    required this.date,
    required this.action,
    required this.weightKg,
    required this.repsMin,
    required this.repsMax,
    required this.rating,
    this.workoutSessionId,
  });

  final DateTime date;
  final CoachAction action;
  final double weightKg;
  final int repsMin;
  final int repsMax;
  final CoachRating rating;
  final int? workoutSessionId;
}

class CoachSuggestion {
  const CoachSuggestion({
    required this.action,
    required this.weight,
    required this.weightKg,
    required this.repsMin,
    required this.repsMax,
    this.secondSetReps,
    this.reasons = const [],
  });

  final CoachAction action;

  /// In the display unit, already rounded to something loadable.
  final double weight;
  final double weightKg;
  final int repsMin;
  final int repsMax;

  /// Target for the second set at the same weight, when the rule sets one.
  final int? secondSetReps;
  final List<CoachReason> reasons;

  @override
  String toString() =>
      'CoachSuggestion(${action.name} $weight x $repsMin-$repsMax'
      '${secondSetReps == null ? '' : ', then x $secondSetReps'})';
}

class DeloadAdvice {
  const DeloadAdvice({
    required this.weight,
    required this.weightKg,
    required this.reps,
    required this.sessions,
    required this.trigger,
  });

  /// In the display unit, rounded down to something loadable.
  final double weight;
  final double weightKg;
  final int reps;

  /// How many sessions the deload lasts.
  final int sessions;
  final CoachReason trigger;
}

class CoachTrendPoint {
  const CoachTrendPoint({
    required this.date,
    required this.valueKg,
    required this.averageKg,
  });

  final DateTime date;

  /// Session e1RM (or strength index for high-rep work), in kg.
  final double valueKg;

  /// Moving average over the last few sessions, in kg.
  final double averageKg;
}

/// The rep range a lifter chose for an exercise (docs/COACH.md § 21), on
/// each side of a lift whose reps count both.
typedef OwnReps = ({int lo, int hi});

class RepRange {
  const RepRange(
    this.lo,
    this.hi, {
    required this.learned,
    this.usualHi,
    this.bothSides = false,
    this.own = false,
    this.blockWeek = false,
  });

  /// The lifter's [own] range, in logged reps.
  RepRange.chosen(OwnReps own, {required this.bothSides})
    : lo = own.lo * (bothSides ? 2 : 1),
      hi = own.hi * (bothSides ? 2 : 1),
      learned = true,
      usualHi = null,
      own = true,
      blockWeek = false;

  final int lo;
  final int hi;

  /// False when there was too little history and the default was used.
  final bool learned;

  /// Chosen by the lifter: neither learned nor moved by the goal.
  final bool own;

  /// This week's, from a linear training block (docs/COACH.md § 20).
  final bool blockWeek;

  /// Set when the training goal moved the range: the top it had before.
  final int? usualHi;

  bool get goalAdjusted => usualHi != null;

  /// The reps count both sides: the range was made per side, and [lo] and
  /// [hi] are totals, as logged (always even).
  final bool bothSides;

  @override
  String toString() => '$lo-$hi';
}

class CoachReport {
  const CoachReport({
    required this.status,
    required this.range,
    required this.step,
    required this.unit,
    required this.exposures,
    this.suggestion,
    this.deload,
    this.trend = const [],
    this.showsOneRepMax = true,
    this.changePercent,
    this.changeDays,
    this.lastTopSet,
    this.stalledSessions = 0,
    this.calibration = 0,
    this.feedbackCount = 0,
    this.loadType = LoadType.external,
    this.basisWorkoutId,
    this.setAside = const {},
    this.blocks = const [],
  });

  final CoachStatus status;
  final CoachSuggestion? suggestion;

  /// Set when a new deload is recommended (status [CoachStatus.stalled]).
  final DeloadAdvice? deload;
  final RepRange range;

  /// Weight step in the display unit.
  final double step;
  final String unit;
  final int exposures;
  final List<CoachTrendPoint> trend;

  /// False for high-rep exercises: the trend is then a relative strength
  /// index and the UI shows the best set and a percentage, not a 1RM.
  final bool showsOneRepMax;

  /// Change of the moving average versus about four weeks earlier, as a
  /// fraction (0.03 = +3%).
  final double? changePercent;

  /// The days [changePercent] really spans: less with a short history, more
  /// when the lift is trained rarely.
  final int? changeDays;
  final CoachSet? lastTopSet;
  final int stalledSessions;

  /// How the lifter's ratings tune this exercise, from -2 (ease off) to 2
  /// (push harder). 0 without feedback. See docs/COACH.md § Feedback.
  final double calibration;

  /// Ratings for this exercise that the calibration counted.
  final int feedbackCount;

  /// What the report's weights mean: the load, or for a bodyweight or
  /// assisted lift the added load or the assistance ([BodyLoad]). The trend
  /// is on effective load either way.
  final LoadType loadType;

  /// The workout [suggestion] builds on, when known: the last one, or the
  /// one before a light session or a deload.
  final int? basisWorkoutId;

  /// The dates of the sessions the rules left aside as light on purpose:
  /// deloads, and a light one on its own. For [ConfidenceModel].
  final Set<DateTime> setAside;

  double? get latestValueKg => trend.isEmpty ? null : trend.last.valueKg;

  /// This report with [suggestion] in place of its own (the readiness and
  /// The linear blocks of this lift ([ProgressionEngine.analyze]), for what
  /// shifts the plan afterwards and reads the history again.
  final List<LinearBlock> blocks;

  /// context shifts, docs/COACH.md §§ 14 and 19).
  CoachReport withSuggestion(CoachSuggestion suggestion) => CoachReport(
    status: status,
    range: range,
    step: step,
    unit: unit,
    exposures: exposures,
    suggestion: suggestion,
    deload: deload,
    trend: trend,
    showsOneRepMax: showsOneRepMax,
    changePercent: changePercent,
    changeDays: changeDays,
    lastTopSet: lastTopSet,
    stalledSessions: stalledSessions,
    calibration: calibration,
    feedbackCount: feedbackCount,
    loadType: loadType,
    basisWorkoutId: basisWorkoutId,
    setAside: setAside,
    blocks: blocks,
  );
}

/// Why the in-workout layer said what it said (docs/COACH.md § 10). Kept
/// apart from [CoachReasonCode], which explains the session suggestion.
enum SetReasonCode {
  /// Set 1 went as planned, so set 2 keeps the session plan's own target.
  /// target = set 2's reps.
  setOnPlan,

  /// reps = what the set got, target = the next set's reps after the
  /// lifter's usual drop from set to set.
  setFatigueExpected,

  /// reps, target: the set reached the top of the range and felt easy (RPE
  /// well under the lifter's usual, or rated "too easy").
  setFeltEasy,

  /// reps, target: the set felt harder than usual (RPE above the lifter's
  /// usual, or rated "too hard"), so the target allows one more rep of drop.
  setFeltHard,

  /// reps = what the set got, target = what it was meant to get (the plan,
  /// or the bottom of the range when the lifter chose another weight).
  setTooHard,

  /// reps: a failed set (under half the bottom of the range), so the next
  /// one goes lighter and the rest longer.
  setFailed,

  /// weight = the lighter weight, step = how much lighter.
  setStepDown,

  /// weight = the heavier weight: the plan was a cautious cut and the set
  /// felt easy, so it goes back up once.
  setStepUp,

  /// sets = the lifter's usual number of working sets, now done. The rest of
  /// the advice is for an optional extra set.
  plannedSetsDone,
}

class SetReason {
  const SetReason(
    this.code, {
    this.weight,
    this.step,
    this.reps,
    this.target,
    this.sets,
  });

  final SetReasonCode code;

  /// Weights are in the display unit.
  final double? weight;
  final double? step;
  final int? reps;
  final int? target;
  final int? sets;

  @override
  String toString() => 'SetReason(${code.name})';
}

enum NextSetAction { hold, stepDown, stepUp }

/// How long to rest before the next set, as a category: the UI turns it
/// into seconds for the exercise (docs/COACH_V2.md A6).
enum NextSetRest { short, normal, long }

/// The coach's advice for the next working set of an exercise, re-planned
/// from the sets logged so far today.
class NextSetAdvice {
  const NextSetAdvice({
    required this.setNumber,
    required this.action,
    required this.weight,
    required this.weightKg,
    required this.repsMin,
    this.repsMax,
    required this.rest,
    required this.plannedSets,
    this.plannedByTemplate = false,
    required this.typicalDrop,
    required this.dropLearned,
    this.reasons = const [],
  });

  /// 1-based number of the working set this advice is for.
  final int setNumber;
  final NextSetAction action;

  /// In the display unit, always something loadable.
  final double weight;
  final double weightKg;
  final int repsMin;

  /// Null for an open target: at least [repsMin] ("× 7+").
  final int? repsMax;
  final NextSetRest rest;

  /// The lifter's usual number of working sets for this exercise, or the
  /// workout template's count when [plannedByTemplate].
  final int plannedSets;
  final bool plannedByTemplate;

  /// The rep drop expected from the last set to this one, at the same
  /// weight; [dropLearned] is false when it is the default.
  final double typicalDrop;
  final bool dropLearned;
  final List<SetReason> reasons;

  /// True once the usual number of sets is done: this advice is then for
  /// an optional extra set.
  bool get setsDone => setNumber > plannedSets;

  @override
  String toString() =>
      'NextSetAdvice(set $setNumber ${action.name} $weight x $repsMin'
      '${repsMax == null ? '+' : '-$repsMax'})';
}
