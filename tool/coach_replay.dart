// Replays a backup day by day the way the app would have shown it: each
// lift's report, the deload weeks and the Today hub's review, from only what
// was logged by then; and the target each workout started from. Used by the
// --review, --deload and --outcomes modes of tool/coach_backtest.dart.
//
// CoachService and CoachToday need Flutter, which a pure-Dart tool can't
// import, so this composes the same engines the same way;
// test/services/coach_replay_test.dart holds it to the real service. Not
// replayed, because the backup doesn't date them: dismissed nudges, training
// blocks, and templates or exercises as they were before their last edit.
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/confidence.dart';
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/weekly_review.dart';
import 'package:gym_app/coach/workout_context.dart';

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

/// A lift's report and how much history stands behind it.
/// [engineReport] is the report before it goes back to logged weights.
typedef ReplayedReport = ({
  CoachReport report,
  CoachReport engineReport,
  Confidence confidence,
});

class CoachReplay {
  CoachReplay(this.data, {this.engine = const ProgressionEngine()});

  final BacktestData data;
  final ProgressionEngine engine;

  static const _planner = DeloadWeekPlanner();

  late final Map<int, List<String>> _muscles = {
    for (final MapEntry(key: id, value: e) in data.library.entries)
      id: e.muscleGroups,
  };

  // Everything about a workout (its sets, ratings and check-in) is dated
  // with its start. With [starting], [now] is the start of a workout that
  // isn't in the history yet, so what is dated then doesn't count.
  static bool _known(DateTime date, DateTime now, bool starting) =>
      starting ? date.isBefore(now) : !date.isAfter(now);

  List<CoachExposure> _until(
    BacktestExercise e,
    DateTime now, {
    bool starting = false,
  }) => [
    for (final x in e.exposures)
      if (_known(x.date, now, starting)) x,
  ];

  /// CoachService's steered lifts up to [now]: each history on effective
  /// load, by exercise id.
  Map<int, List<CoachExposure>> _steeredLifts(
    DateTime now, {
    bool starting = false,
  }) => {
    for (final e in data.exercises.values)
      if (BodyLoad.acrossLifts(
            e.loadType,
            _until(e, now, starting: starting),
            _bodyWeights(now),
            fallbackKg: data.profileBodyWeightKg,
          )
          case final history? when history.isNotEmpty)
        e.id: history,
  };

  List<BodyWeightEntry> _bodyWeights(DateTime now) => [
    for (final w in data.bodyWeights)
      if (!w.date.isAfter(now)) w,
  ];

  /// Each lift's light sessions up to [now], by exercise id.
  Map<int, List<DateTime>> lightDates(DateTime now, {bool starting = false}) =>
      {
        for (final MapEntry(key: id, value: history) in _steeredLifts(
          now,
          starting: starting,
        ).entries)
          id: engine.lightSessionDates(
            history,
            repsBothSides: data.exercises[id]!.repsBothSides,
            ownReps: data.exercises[id]!.ownReps,
          ),
      };

  /// Each lift's sessions up to [now], by exercise id.
  Map<int, List<DateTime>> sessionDates(
    DateTime now, {
    bool starting = false,
  }) => {
    for (final MapEntry(key: id, value: history) in _steeredLifts(
      now,
      starting: starting,
    ).entries)
      id: [for (final x in history) x.date],
  };

  /// CoachService.detectedDeloadWeeks at [now].
  List<DeloadWindow> detectedWeeks(DateTime now, {bool starting = false}) =>
      _planner.detect(
        lightDates: lightDates(now, starting: starting),
        sessionDates: sessionDates(now, starting: starting),
      );

  /// The planned weeks started by [now] and the detected ones.
  List<DeloadWindow> deloadWeeks(DateTime now, {bool starting = false}) =>
      _planner.merge([
        for (final w in data.plannedDeloadWeeks)
          if (!w.start.isAfter(now)) w,
      ], detectedWeeks(now, starting: starting));

  /// CoachService.analyse at [now]; null for a bodyweight lift without a
  /// body weight.
  CoachReport? report(
    BacktestExercise e,
    DateTime now,
    List<DeloadWindow> weeks,
  ) => analysis(e, now, weeks)?.report;

  /// [report] with its confidence and the engine's side of it.
  ReplayedReport? analysis(
    BacktestExercise e,
    DateTime now,
    List<DeloadWindow> weeks,
  ) => _analyse(e, now, weeks);

  /// CoachProvider.sessionReportFor as the workout [workoutId] starts at
  /// [start]: [report] without anything of that workout but its check-in.
  /// [weeks] are the [deloadWeeks] at [start], also `starting`.
  CoachReport? startReport(
    BacktestExercise e,
    int workoutId,
    DateTime start,
    List<DeloadWindow> weeks,
  ) => startAnalysis(e, workoutId, start, weeks)?.report;

  /// [startReport] with the confidence the app shows next to it
  /// (CoachAnalysis.confidence).
  ReplayedReport? startAnalysis(
    BacktestExercise e,
    int workoutId,
    DateTime start,
    List<DeloadWindow> weeks,
  ) => _analyse(
    e,
    start,
    weeks,
    starting: true,
    checkIn: data.checkIns[workoutId],
    context: data.contexts[workoutId]?[e.id],
  );

  final _contextCalibrations = <DateTime, ContextCalibration>{};

  /// CoachService.contextCalibration as a workout starts at [start].
  ContextCalibration contextCalibration(DateTime start) =>
      _contextCalibrations[start] ??= () {
        final model = ContextModel(engine.config.context);
        return model.calibrate(
          model.effects(contextSessions(start, starting: true)),
        );
      }();

  /// CoachService's comparable sessions up to [now]: no light ones, none in
  /// a deload week.
  List<ContextSession> contextSessions(DateTime now, {bool starting = false}) {
    final lifts = _steeredLifts(now, starting: starting);
    final weeks = deloadWeeks(now, starting: starting);
    return [
      for (final MapEntry(key: id, value: history) in lifts.entries)
        ...engine.contextSessions(
          exerciseId: id,
          history: history,
          contexts: {
            for (final x in history)
              x.workoutSessionId!: ?data.contexts[x.workoutSessionId]?[id],
          },
          deloadWeeks: weeks,
          repsBothSides: data.exercises[id]!.repsBothSides,
          ownReps: data.exercises[id]!.ownReps,
        ),
    ];
  }

  static const _readiness = ReadinessModel();

  /// CoachService.readinessCalibration as a workout starts at [start].
  ReadinessCalibration readinessCalibration(DateTime start) {
    final weeks = deloadWeeks(start, starting: true);
    final past = [
      for (final MapEntry(key: id, value: c) in data.checkIns.entries)
        if (c.date.isBefore(start)) (id, c),
    ];
    final performances = _readiness.performances([
      for (final MapEntry(key: id, value: history) in _steeredLifts(
        start,
        starting: true,
      ).entries)
        ...engine.readinessSessions(
          exerciseId: id,
          history: history,
          deloadWeeks: weeks,
          repsBothSides: data.exercises[id]!.repsBothSides,
          ownReps: data.exercises[id]!.ownReps,
        ),
    ]);
    return _readiness.calibrate([
      for (final (id, checkIn) in past)
        ReadinessOutcome(
          checkIn: checkIn,
          performance: performances[id],
          ratings: [
            for (final r in data.ratings)
              if (r.workoutId == id && r.feedback.action != CoachAction.deload)
                r.feedback.rating,
          ],
        ),
    ]);
  }

  ReplayedReport? _analyse(
    BacktestExercise e,
    DateTime now,
    List<DeloadWindow> weeks, {
    bool starting = false,
    ReadinessCheckIn? checkIn,
    WorkoutContext? context,
  }) {
    final logged = _until(e, now, starting: starting);
    BodyLoad? bodyLoad;
    BodyWeightEntry? weighed;
    if (e.loadType != LoadType.external) {
      weighed = BodyLoad.bodyWeightEntryAt(now, _bodyWeights(now));
      bodyLoad = BodyLoad.of(
        e.loadType,
        history: logged,
        bodyWeightKg: weighed?.kg ?? data.profileBodyWeightKg,
        unit: 'kg',
        config: engine.config,
        ownReps: e.ownReps,
      );
      if (bodyLoad == null) return null;
    }
    final earlier = [
      for (final r in data.ratings)
        if (_known(r.feedback.date, now, starting)) r,
    ];
    final feedback = [
      for (final r in earlier)
        if (r.exerciseId == e.id) r.feedback,
    ]..sort((a, b) => a.date.compareTo(b.date));
    final others = [
      for (final r in earlier)
        if (r.exerciseId != e.id && r.feedback.action != CoachAction.deload) r,
    ]..sort((a, b) => b.feedback.date.compareTo(a.feedback.date));
    final history = bodyLoad?.historyToEngine(logged) ?? logged;
    final equipment = bodyLoad?.equipment ?? e.equipment;
    final ratings = bodyLoad?.feedbackToEngine(feedback) ?? feedback;
    var report = engine.analyze(
      history,
      now: now,
      unit: 'kg',
      equipment: equipment,
      repsBothSides: e.repsBothSides,
      ownReps: e.ownReps,
      feedback: ratings,
      prior: priorFrom([
        for (final r in others.take(20)) r.feedback.rating.value,
      ], engine.config),
      deloadWeeks: weeks,
    );
    final confidence = const ConfidenceModel().of(
      report,
      topSets: engine.topSets(history),
      now: now,
      ratings: ratings,
      bodyWeight: bodyLoad == null ? null : (date: weighed?.date),
    );
    if (checkIn != null && _readiness.isLow(checkIn)) {
      report = engine.withReadiness(
        report,
        ReadinessAdjustment(
          checkIn: checkIn,
          calibration: readinessCalibration(now),
        ),
        history: history,
        equipment: equipment,
      );
    }
    if (context != null && engine.config.context.enabled) {
      report = engine.withContext(
        report,
        ContextAdjustment(
          exerciseId: e.id,
          today: context,
          past: {
            for (final x in history)
              x.workoutSessionId!: ?data.contexts[x.workoutSessionId]?[e.id],
          },
          calibration: contextCalibration(now),
        ),
        history: history,
        equipment: equipment,
      );
    }
    return (
      report: bodyLoad?.reportToLogged(report) ?? report,
      engineReport: report,
      confidence: confidence,
    );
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
      deloadWeeks: weeks,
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
        deloadWeeks: weeks,
      ),
      pick: pick,
      activeDeloadWeek: activeWeek,
      deloadAdvice: advice,
    );
  }
}
