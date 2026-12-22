// Replays a backup day by day the way the app would have shown it: each
// lift's report, the deload weeks and the Today hub's review, from only what
// was logged by then. Used by the --review and --deload modes of
// tool/coach_backtest.dart.
//
// CoachService and CoachToday need Flutter, which a pure-Dart tool can't
// import, so this composes the same engines the same way;
// test/services/coach_replay_test.dart holds it to the real service. Not
// replayed, because the backup doesn't date them: dismissed nudges, training
// blocks, and templates or exercises as they were before their last edit.
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/weekly_review.dart';

import 'backtest_data.dart';
import 'coach_backtest_sets.dart' show priorFrom;

/// What the Coach tab showed at one moment.
class ReplayedDay {
  const ReplayedDay({
    required this.review,
    required this.pick,
    required this.activeDeloadWeek,
    required this.deloadAdvice,
  });

  final WeeklyReview review;
  final NextWorkoutPick? pick;
  final DeloadWindow? activeDeloadWeek;
  final DeloadWeekAdvice? deloadAdvice;
}

class CoachReplay {
  CoachReplay(this.data, {this.engine = const ProgressionEngine()});

  final BacktestData data;
  final ProgressionEngine engine;

  static const _planner = DeloadWeekPlanner();

  late final Map<int, List<String>> _muscles = {
    for (final MapEntry(key: id, value: e) in data.library.entries)
      id: e.muscleGroups,
  };

  List<CoachExposure> _until(BacktestExercise e, DateTime now) => [
    for (final x in e.exposures)
      if (!x.date.isAfter(now)) x,
  ];

  /// Each lift's light sessions up to [now], by exercise id.
  Map<int, List<DateTime>> lightDates(DateTime now) => {
    for (final e in data.exercises.values)
      if (_until(e, now) case final history when history.isNotEmpty)
        e.id: engine.lightSessionDates(history),
  };

  /// Each lift's sessions up to [now], by exercise id.
  Map<int, List<DateTime>> sessionDates(DateTime now) => {
    for (final e in data.exercises.values)
      if (_until(e, now) case final history when history.isNotEmpty)
        e.id: [for (final x in history) x.date],
  };

  /// CoachService.detectedDeloadWeeks at [now].
  List<DeloadWindow> detectedWeeks(DateTime now) => _planner.detect(
    lightDates: lightDates(now),
    sessionDates: sessionDates(now),
  );

  /// The planned weeks started by [now] and the detected ones.
  List<DeloadWindow> deloadWeeks(DateTime now) => _planner.merge([
    for (final w in data.plannedDeloadWeeks)
      if (!w.start.isAfter(now)) w,
  ], detectedWeeks(now));

  /// CoachService.analyse at [now]; null for a bodyweight lift without a
  /// body weight.
  CoachReport? report(
    BacktestExercise e,
    DateTime now,
    List<DeloadWindow> weeks,
  ) {
    final logged = _until(e, now);
    BodyLoad? bodyLoad;
    if (e.loadType != LoadType.external) {
      bodyLoad = BodyLoad.of(
        e.loadType,
        history: logged,
        bodyWeightKg: BodyLoad.bodyWeightAt(now, [
          for (final w in data.bodyWeights)
            if (!w.date.isAfter(now)) w,
        ], fallbackKg: data.profileBodyWeightKg),
        unit: 'kg',
        config: engine.config,
      );
      if (bodyLoad == null) return null;
    }
    final earlier = [
      for (final r in data.ratings)
        if (!r.feedback.date.isAfter(now)) r,
    ];
    final feedback = [
      for (final r in earlier)
        if (r.exerciseId == e.id) r.feedback,
    ]..sort((a, b) => a.date.compareTo(b.date));
    final others = [
      for (final r in earlier)
        if (r.exerciseId != e.id && r.feedback.action != CoachAction.deload) r,
    ]..sort((a, b) => b.feedback.date.compareTo(a.feedback.date));
    final report = engine.analyze(
      bodyLoad?.historyToEngine(logged) ?? logged,
      now: now,
      unit: 'kg',
      equipment: bodyLoad == null ? e.equipment : const CoachEquipment.stack(),
      repsBothSides: e.repsBothSides,
      feedback: bodyLoad?.feedbackToEngine(feedback) ?? feedback,
      prior: priorFrom([
        for (final r in others.take(20)) r.feedback.rating.value,
      ], engine.config),
      deloadWeeks: weeks,
    );
    return bodyLoad?.reportToLogged(report) ?? report;
  }

  /// CoachToday.of at [now].
  ReplayedDay today(DateTime now) {
    final since = DateTime(now.year, now.month, now.day - todayWindowDays);
    bool inWindow(DateTime d) => !d.isBefore(since) && !d.isAfter(now);
    final sessions = [
      for (final s in data.sessions)
        if (inWindow(s.date)) s,
    ];
    final weeks = deloadWeeks(now);
    final activeWeek = _planner.active(weeks, now);
    const reviewer = WeeklyReviewer();

    final first = reviewer.review(
      sessions: sessions,
      muscleGroups: _muscles,
      now: now,
      deloadWeek: activeWeek != null,
    );
    final pick = const TodayPlanner().pick(
      templates: data.templates,
      sessions: sessions,
      muscleGroups: _muscles,
      now: now,
      volumeGaps: first.volumeGaps,
      rotation: data.templateRotation,
    );

    bool steered(int id) => data.exercises[id]?.archived == false;
    final trained = {for (final s in sessions) ...s.exerciseIds.where(steered)};
    final deloads = <DeloadCandidate>[];
    final statuses = <int, CoachStatus?>{};
    for (final id in trained) {
      final r = report(data.exercises[id]!, now, weeks);
      statuses[id] = r?.status;
      if (r != null && r.status == CoachStatus.stalled && r.deload != null) {
        deloads.add(
          DeloadCandidate(exerciseId: id, stalledSessions: r.stalledSessions),
        );
      }
    }
    final advice = _planner.recommend(
      mainLifts: _planner.mainLifts(sessions, steered),
      statuses: statuses,
      weeks: weeks,
      now: now,
      stalledNeeded: engine.config.deloadWeekStalled,
    );
    return ReplayedDay(
      review: reviewer.review(
        sessions: sessions,
        muscleGroups: _muscles,
        now: now,
        records: [
          for (final r in data.records)
            if (inWindow(r.date)) r,
        ],
        // The deload-week banner already says it.
        deloads: advice == null ? deloads : const [],
        nextTemplateId: pick?.templateId,
        templateIds: {for (final t in data.templates) t.id},
        deloadWeek: activeWeek != null,
      ),
      pick: pick,
      activeDeloadWeek: activeWeek,
      deloadAdvice: advice,
    );
  }
}
