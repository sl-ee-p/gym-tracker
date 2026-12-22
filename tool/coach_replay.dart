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
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';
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

  List<CoachExposure>? _effectiveHistory(
    BacktestExercise e,
    DateTime now, {
    bool starting = false,
  }) {
    final logged = _until(e, now, starting: starting);
    if (logged.isEmpty) return null;
    if (e.loadType == LoadType.external) return logged;
    final bw = BodyLoad.bodyWeightAt(logged.last.date, [
      for (final w in data.bodyWeights)
        if (!w.date.isAfter(now)) w,
    ], fallbackKg: data.profileBodyWeightKg);
    final load = BodyLoad.of(
      e.loadType,
      history: logged,
      bodyWeightKg: bw,
      unit: 'kg',
      config: engine.config,
    );
    return load?.historyToEngine(logged);
  }

  /// Each lift's light sessions up to [now], by exercise id.
  Map<int, List<DateTime>> lightDates(DateTime now, {bool starting = false}) =>
      {
        for (final e in data.exercises.values)
          if (_effectiveHistory(e, now, starting: starting)
              case final history?)
            e.id: engine.lightSessionDates(history),
      };

  /// Each lift's sessions up to [now], by exercise id.
  Map<int, List<DateTime>> sessionDates(
    DateTime now, {
    bool starting = false,
  }) => {
    for (final e in data.exercises.values)
      if (_effectiveHistory(e, now, starting: starting) case final history?)
        e.id: [for (final x in history) x.date],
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
  ) => _report(e, now, weeks);

  /// CoachProvider.sessionReportFor as the workout [workoutId] starts at
  /// [start]: [report] without anything of that workout but its check-in.
  /// [weeks] are the [deloadWeeks] at [start], also `starting`.
  CoachReport? startReport(
    BacktestExercise e,
    int workoutId,
    DateTime start,
    List<DeloadWindow> weeks,
  ) => _report(
    e,
    start,
    weeks,
    starting: true,
    checkIn: data.checkIns[workoutId],
  );

  static const _readiness = ReadinessModel();

  /// CoachService.readinessCalibration as a workout starts at [start].
  ReadinessCalibration readinessCalibration(DateTime start) {
    final past = [
      for (final MapEntry(key: id, value: c) in data.checkIns.entries)
        if (c.date.isBefore(start)) (id, c),
    ];
    if (past.isEmpty) return _readiness.calibrate(const []);
    final bwEntries = [
      for (final w in data.bodyWeights)
        if (!w.date.isAfter(start)) w,
    ];
    final sessions = <ReadinessSession>[];
    for (final e in data.exercises.values) {
      final logged = _until(e, start, starting: true);
      if (logged.isEmpty) continue;
      BodyLoad? load;
      if (e.loadType != LoadType.external) {
        final bw = BodyLoad.bodyWeightAt(
          logged.last.date,
          bwEntries,
          fallbackKg: data.profileBodyWeightKg,
        );
        if (bw == null) continue;
        load = BodyLoad(type: e.loadType, bodyWeightKg: bw, unit: 'kg');
      }
      for (final x in logged) {
        sessions.add(
          ReadinessSession(
            workoutId: data.workoutOf[x]!,
            exerciseId: e.id,
            date: x.date,
            sets: load?.setsToEngine(x.sets) ?? x.sets,
            repsBothSides: e.repsBothSides,
          ),
        );
      }
    }
    return _readiness.calibrate([
      for (final (id, checkIn) in past)
        ReadinessOutcome(
          checkIn: checkIn,
          performance: _readiness.performance(id, sessions),
          ratings: [
            for (final r in data.ratings)
              if (r.workoutId == id && r.feedback.action != CoachAction.deload)
                r.feedback.rating,
          ],
        ),
    ]);
  }

  CoachReport? _report(
    BacktestExercise e,
    DateTime now,
    List<DeloadWindow> weeks, {
    bool starting = false,
    ReadinessCheckIn? checkIn,
  }) {
    final logged = _until(e, now, starting: starting);
    final bwEntries = [
      for (final w in data.bodyWeights)
        if (!w.date.isAfter(now)) w,
    ];
    final bw = BodyLoad.bodyWeightAt(
      now,
      bwEntries,
      fallbackKg: data.profileBodyWeightKg,
    );
    final bwRate = BodyLoad.weeklyWeightChangeFraction(now, bwEntries);
    BodyLoad? bodyLoad;
    if (e.loadType != LoadType.external) {
      bodyLoad = BodyLoad.of(
        e.loadType,
        history: logged,
        bodyWeightKg: bw,
        unit: 'kg',
        config: engine.config,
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
    final equipment = bodyLoad == null
        ? e.equipment
        : const CoachEquipment.stack();
    var report = engine.analyze(
      history,
      now: now,
      unit: 'kg',
      equipment: equipment,
      repsBothSides: e.repsBothSides,
      feedback: bodyLoad?.feedbackToEngine(feedback) ?? feedback,
      prior: priorFrom([
        for (final r in others.take(20)) r.feedback.rating.value,
      ], engine.config),
      deloadWeeks: weeks,
      minWeight: bodyLoad?.minEngineWeightUnit ?? 0,
      bodyWeightKg: bw,
      bodyWeightWeeklyRate: bwRate,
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
        minWeight: bodyLoad?.minEngineWeightUnit ?? 0,
      );
    }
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
