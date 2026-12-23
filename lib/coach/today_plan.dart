/// The Coach tab's Today hub: which template to train next, and in what
/// order the lift board lists the lifter's exercises. Pure Dart like the rest
/// of `lib/coach/`; the UI turns the numbers into text. See docs/COACH.md § 11.
library;

import 'coach_models.dart';

/// How far back the hub looks: the lift board's "trained recently" window and
/// the history the next-workout pick reads.
const int todayWindowDays = 56;

/// A template as the planner sees it.
class PlanTemplate {
  const PlanTemplate({
    required this.id,
    required this.name,
    required this.exerciseIds,
    this.setCounts = const {},
  });

  final int id;
  final String name;
  final List<int> exerciseIds;

  /// Exercise id → its planned working sets, where the template says.
  final Map<int, int> setCounts;
}

/// One completed workout inside the window: its name and what was trained.
class TrainedSession {
  const TrainedSession({
    required this.date,
    required this.name,
    required this.workingSets,
    this.workoutId,
    this.templateId,
  });

  final DateTime date;
  final String? name;

  /// Exercise id → working sets (warm-ups excluded) logged in this workout.
  final Map<int, int> workingSets;

  /// The workout's row id, so a review suggestion can repeat it.
  final int? workoutId;

  /// The template it was started from (schema v15), if any.
  final int? templateId;

  Iterable<int> get exerciseIds => workingSets.keys;
}

/// The template the coach suggests for today, and why.
class NextWorkoutPick {
  const NextWorkoutPick({
    required this.templateId,
    required this.daysSinceDone,
    required this.restDays,
  });

  final int templateId;

  /// Calendar days since a workout with this template's name, or null when
  /// none falls inside the window.
  final int? daysSinceDone;

  /// Mean days of rest of the template's muscle groups, capped at
  /// [TodayPlanner.restCapDays]; null when its exercises name no group.
  final int? restDays;
}

class TodayPlanner {
  const TodayPlanner();

  /// A muscle group rested this long counts as fully recovered.
  static const int restCapDays = 7;

  /// An unnamed workout needs this many of a template's exercises (and at
  /// least half of them) to count as that template.
  static const int minSharedExercises = 2;

  /// A template not done inside the window scores as if done this long ago.
  static const int unusedTemplateDays = 14;

  /// What a template whose groups are all fully behind this week (gap 1)
  /// adds to its score, in days. See [WeeklyReview.volumeGaps].
  static const double gapWeightDays = 3;

  /// Picks the template to train next.
  ///
  /// Templates the lifter used inside the window are the rotation; the rest
  /// only compete when none was used. Each candidate scores the days since it
  /// was last done (capped at [unusedTemplateDays]) plus the mean rest of its
  /// muscle groups (capped at [restCapDays]), plus [gapWeightDays] times the
  /// mean of its groups' [volumeGaps]; the highest score wins and ties
  /// go to the template listed first. A workout counts as a template's when
  /// its name matches (ignoring case and outer spaces, which is how
  /// `WorkoutProvider.startWorkoutFromTemplate` names it) or when it trained
  /// at least half of the template's exercises, and at least
  /// [minSharedExercises]: a lifter who repeats past workouts instead of
  /// starting templates leaves them unnamed. A workout started from a
  /// template that still exists (its templateId) counts as that one's only,
  /// so of two similar templates the other isn't done too.
  ///
  /// With [rotation] on (plan 4 T4) the pick is simply the template after
  /// the one done last, in [templates]' order, wrapping around; the first
  /// one when none was done inside the window.
  NextWorkoutPick? pick({
    required List<PlanTemplate> templates,
    required List<TrainedSession> sessions,
    required Map<int, List<String>> muscleGroups,
    required DateTime now,
    Map<String, double> volumeGaps = const {},
    bool rotation = false,
  }) {
    final usable = [
      for (final t in templates)
        if (t.exerciseIds.isNotEmpty) t,
    ];
    if (usable.isEmpty) return null;

    final ids = {for (final t in templates) t.id};
    bool matches(TrainedSession s, PlanTemplate t) => ids.contains(s.templateId)
        ? s.templateId == t.id
        : sessionMatchesTemplate(s, t);

    int? lastDone(PlanTemplate t) {
      int? best;
      for (final s in sessions) {
        if (!matches(s, t)) continue;
        final days = calendarDaysBetween(s.date, now);
        if (days < 0) continue;
        if (best == null || days < best) best = days;
      }
      return best;
    }

    final groupLastTrained = <String, int>{};
    for (final s in sessions) {
      final days = calendarDaysBetween(s.date, now);
      if (days < 0) continue;
      for (final id in s.exerciseIds) {
        for (final group in muscleGroups[id] ?? const <String>[]) {
          final known = groupLastTrained[group];
          if (known == null || days < known) groupLastTrained[group] = days;
        }
      }
    }

    double? meanRest(PlanTemplate t) {
      final groups = {for (final id in t.exerciseIds) ...?muscleGroups[id]};
      if (groups.isEmpty) return null;
      var sum = 0;
      for (final g in groups) {
        final days = groupLastTrained[g] ?? restCapDays;
        sum += days > restCapDays ? restCapDays : days;
      }
      return sum / groups.length;
    }

    double meanGap(PlanTemplate t) {
      if (volumeGaps.isEmpty) return 0;
      final groups = {for (final id in t.exerciseIds) ...?muscleGroups[id]};
      if (groups.isEmpty) return 0;
      var sum = 0.0;
      for (final g in groups) {
        sum += volumeGaps[g] ?? 0;
      }
      return sum / groups.length;
    }

    final done = {for (final t in usable) t.id: lastDone(t)};

    if (rotation) {
      // The latest workout that counts as one of the templates: its own
      // template if it was started from one, else the first that matches.
      TrainedSession? latest;
      PlanTemplate? latestTemplate;
      for (final s in sessions) {
        if (calendarDaysBetween(s.date, now) < 0) continue;
        if (latest != null && !s.date.isAfter(latest.date)) continue;
        final own = usable.where((t) => t.id == s.templateId);
        final t = own.isNotEmpty
            ? own.first
            : usable.where((t) => matches(s, t)).firstOrNull;
        if (t == null) continue;
        latest = s;
        latestTemplate = t;
      }
      final next = latestTemplate == null
          ? usable.first
          : usable[(usable.indexOf(latestTemplate) + 1) % usable.length];
      return NextWorkoutPick(
        templateId: next.id,
        daysSinceDone: done[next.id],
        restDays: meanRest(next)?.round(),
      );
    }

    final rotationSet = [
      for (final t in usable)
        if (done[t.id] != null) t,
    ];
    final candidates = rotationSet.isEmpty ? usable : rotationSet;

    PlanTemplate? best;
    double bestScore = double.negativeInfinity;
    double? bestRest;
    for (final t in candidates) {
      final since = done[t.id];
      final rest = meanRest(t);
      final score =
          (since == null || since > unusedTemplateDays
              ? unusedTemplateDays
              : since) +
          (rest ?? restCapDays / 2) +
          gapWeightDays * meanGap(t);
      if (score > bestScore) {
        best = t;
        bestScore = score;
        bestRest = rest;
      }
    }
    return NextWorkoutPick(
      templateId: best!.id,
      daysSinceDone: done[best.id],
      restDays: bestRest?.round(),
    );
  }

  /// Where a lift goes on the board: lower comes first, null leaves it off
  /// (no data, or the coach can't steer it).
  ///
  /// Order: deload due, deloading, stalled, welcome back, progressing,
  /// holding, baseline.
  static int? boardRank(CoachReport report) {
    final welcomeBack =
        report.suggestion?.reasons.any(
          (r) => r.code == CoachReasonCode.welcomeBack,
        ) ??
        false;
    return switch (report.status) {
      CoachStatus.noData || CoachStatus.unsupported => null,
      CoachStatus.stalled when report.deload != null => 0,
      CoachStatus.deloading => 1,
      CoachStatus.stalled => 2,
      _ when welcomeBack => 3,
      CoachStatus.progressing => 4,
      CoachStatus.holding => 5,
      CoachStatus.baseline => 6,
    };
  }

  /// Whether [s] counts as template [t]'s (the rule in [pick]'s doc). Also
  /// names unnamed workouts in history (`lib/utils/workout_naming.dart`).
  static bool sessionMatchesTemplate(TrainedSession s, PlanTemplate t) {
    if (s.templateId != null && s.templateId == t.id) return true;
    final named = s.name != null && _nameKey(s.name!) == _nameKey(t.name);
    return named || _coversTemplate(s, t);
  }

  static String _nameKey(String name) => name.trim().toLowerCase();

  static bool _coversTemplate(TrainedSession s, PlanTemplate t) {
    final ids = t.exerciseIds.toSet();
    final shared = ids.where(s.workingSets.containsKey).length;
    return shared >= minSharedExercises && shared * 2 >= ids.length;
  }
}

/// Whole calendar days from [from] to [to], by their local dates, so a
/// daylight-saving change never shifts the count (same idea as
/// `lib/utils/app_date.dart`, which pure Dart here can't import).
int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
