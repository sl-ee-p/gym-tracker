import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_models.dart';
import '../../coach/deload_week.dart';
import '../../coach/today_plan.dart';
import '../../coach/training_block.dart';
import '../../coach/weekly_review.dart';
import '../../models/exercise.dart';
import '../../providers/coach_provider.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/workout_provider.dart';
import '../../services/coach_service.dart';

/// What the Coach tab's cards share: the library, the templates, the recent
/// workouts, the next-workout pick and the weekly review. Built from the
/// providers on every build (the maths is pure and cheap); the cards watch
/// the same providers, so they rebuild together.
class CoachToday {
  CoachToday._({
    required this.library,
    required this.muscleGroups,
    required this.templates,
    required this.sessions,
    required this.records,
    required this.pick,
    required this.review,
    required this.reportsReady,
    this.stalledLifts = 0,
    this.deloadWeeks,
    this.activeDeloadWeek,
    this.deloadAdvice,
    this.trainingBlock,
  });

  /// Active (non-archived) exercises: id → exercise.
  final Map<int, Exercise> library;

  /// All exercises (including archived): id → muscle groups, so weekly
  /// volume and 4-week balance keep archived exercises' recent sets.
  final Map<int, List<String>> muscleGroups;

  /// Templates with the exercises still in the library.
  final List<PlanTemplate> templates;

  /// Null while the recent workouts load.
  final List<TrainedSession>? sessions;

  /// Null while the recent PR records load.
  final List<WeekRecord>? records;

  /// Null with no usable template, or while loading.
  final NextWorkoutPick? pick;

  /// Null while the recent workouts, records or dismissals load.
  final WeeklyReview? review;

  /// False while the report of a lift trained in the window still loads,
  /// so the review's deload nudge isn't final yet.
  final bool reportsReady;

  /// Lifts trained in the window whose report says stalled (loaded so far).
  final int stalledLifts;

  /// Deload weeks across lifts, planned or detected; null while loading.
  final List<DeloadWindow>? deloadWeeks;

  /// The deload week running today, if any.
  final DeloadWindow? activeDeloadWeek;

  /// "Take a deload week", when most main lifts are stalled.
  final DeloadWeekAdvice? deloadAdvice;

  /// The training block the lifter started, running or not; null with none
  /// or while loading.
  final TrainingBlock? trainingBlock;

  bool get hasTemplates => templates.any((t) => t.exerciseIds.isNotEmpty);

  PlanTemplate? templateById(int? id) {
    for (final t in templates) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// Lifts trained in the window that the coach can steer, with their last
  /// workout date, in no particular order.
  Map<Exercise, DateTime> get trainedLifts {
    final last = <Exercise, DateTime>{};
    for (final s in sessions ?? const <TrainedSession>[]) {
      for (final id in s.exerciseIds) {
        final e = library[id];
        if (e == null || !CoachService.supports(e)) continue;
        final known = last[e];
        if (known == null || s.date.isAfter(known)) last[e] = s.date;
      }
    }
    return last;
  }

  /// The time the cards plan for. Tests pin it to a known weekday.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// The time the Coach tab's cards plan for ([clock]).
  static DateTime now() => clock();

  /// Reads an enclosing [CoachTodayScope] when [now] is null so the Coach
  /// tab's cards share one computation per build; falls back to computing on
  /// demand (e.g. standalone card widget tests).
  static CoachToday of(BuildContext context, {DateTime? now}) {
    if (now == null) {
      final scoped = context
          .dependOnInheritedWidgetOfExactType<CoachTodayScope>();
      if (scoped != null) return scoped.today;
    }
    return compute(context, now: now);
  }

  static CoachToday compute(BuildContext context, {DateTime? now}) {
    final coach = context.watch<CoachProvider>();
    final workouts = context.watch<WorkoutProvider>();
    // Nullable lookup: some card tests build the tab without a UserProvider.
    final rotation =
        Provider.of<UserProvider?>(context)?.templateRotation ?? false;
    final exercises = context.watch<ExerciseProvider>().exercises;
    // Archived exercises leave the plan and the board, but their sets
    // still count toward each muscle group's weekly volume.
    final library = {
      for (final e in exercises)
        if (e.id != null && !e.isArchived) e.id!: e,
    };
    final templates = [
      for (final t in workouts.templates)
        if (t.id != null)
          PlanTemplate(
            id: t.id!,
            name: t.name,
            exerciseIds: t.exerciseIds.where(library.containsKey).toList(),
          ),
    ];
    final today = now ?? clock();
    final muscles = {
      for (final e in exercises)
        if (e.id != null) e.id!: e.muscleGroups,
    };
    final sessions = coach.recentSessions();
    final records = coach.recentRecords();
    final weeks = coach.deloadWeeks();
    final block = weeks == null ? null : coach.trainingBlock;
    const planner = DeloadWeekPlanner();
    final activeWeek = weeks == null ? null : planner.active(weeks, today);
    DeloadWeekAdvice? advice;

    // The pick needs the review's volume gaps, and the review's sessions
    // nudge needs the pick, so the review runs twice (both are pure).
    WeeklyReview? review;
    NextWorkoutPick? pick;
    var reportsReady = true;
    var stalled = 0;
    if (sessions != null) {
      final first = const WeeklyReviewer().review(
        sessions: sessions,
        muscleGroups: muscles,
        now: today,
        deloadWeek: activeWeek != null,
        deloadWeeks: weeks ?? const [],
      );
      pick = const TodayPlanner().pick(
        templates: templates,
        sessions: sessions,
        muscleGroups: muscles,
        now: today,
        volumeGaps: first.volumeGaps,
        rotation: rotation,
      );
      final deloads = <DeloadCandidate>[];
      final statuses = <int, CoachStatus?>{};
      final partial = CoachToday._(
        library: library,
        muscleGroups: muscles,
        templates: templates,
        sessions: sessions,
        records: records,
        pick: pick,
        review: null,
        reportsReady: false,
      );
      for (final e in partial.trainedLifts.keys) {
        final report = coach.reportFor(e);
        statuses[e.id!] = report?.status;
        if (report == null) {
          reportsReady = false;
          continue;
        }
        if (report.status == CoachStatus.stalled) stalled++;
        if (report.status == CoachStatus.stalled && report.deload != null) {
          deloads.add(
            DeloadCandidate(
              exerciseId: e.id!,
              stalledSessions: report.stalledSessions,
            ),
          );
        }
      }
      final dismissed = coach.reviewDismissed(first.weekStart);
      if (weeks != null &&
          dismissed != null &&
          !dismissed.contains(deloadWeekKey)) {
        advice = planner.recommend(
          mainLifts: planner.mainLifts(
            sessions,
            (id) => library[id] != null && CoachService.supports(library[id]!),
          ),
          statuses: statuses,
          weeks: weeks,
          now: today,
          stalledNeeded: coach.config.deloadWeekStalled,
          blockRunning: block?.weekAt(today) != null,
        );
      }
      if (records != null && dismissed != null) {
        review = const WeeklyReviewer().review(
          sessions: sessions,
          muscleGroups: muscles,
          now: today,
          records: records,
          // The deload-week banner already says it.
          deloads: advice == null ? deloads : const [],
          nextTemplateId: pick?.templateId,
          templateIds: {for (final t in templates) t.id},
          dismissed: dismissed,
          deloadWeek: activeWeek != null,
          deloadWeeks: weeks ?? const [],
        );
      }
    }
    return CoachToday._(
      library: library,
      muscleGroups: muscles,
      templates: templates,
      sessions: sessions,
      records: records,
      pick: pick,
      review: review,
      reportsReady: reportsReady,
      stalledLifts: stalled,
      deloadWeeks: weeks,
      activeDeloadWeek: activeWeek,
      deloadAdvice: advice,
      trainingBlock: block,
    );
  }

  /// The dismissal key of the deload-week advice ("Not now"), kept with the
  /// review's for the week.
  static const String deloadWeekKey = 'deloadWeek';
}

/// Provides a single [CoachToday] instance to all cards in the Coach tab so
/// [WeeklyReviewer.review], [TodayPlanner.pick] and [DeloadWeekPlanner] run
/// once per build instead of once per card.
class CoachTodayScope extends InheritedWidget {
  const CoachTodayScope({
    super.key,
    required this.today,
    required super.child,
  });

  final CoachToday today;

  @override
  bool updateShouldNotify(CoachTodayScope oldWidget) =>
      !identical(today, oldWidget.today);
}
