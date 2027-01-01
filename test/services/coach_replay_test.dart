// tool/coach_replay.dart composes the coach's engines the way CoachService
// and CoachToday do, because a pure-Dart tool can't import them. These run
// the real ones on the coach guard's second fixture, cut at a few days or at
// the start of a few workouts, and hold the replay (which sees the whole
// backup) to the same answers. Once more with the lifter's own rep ranges.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/confidence.dart';
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/weekly_review.dart';
import 'package:gym_app/coach/workout_context.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/coach_review_store.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/services/workout_template_repository.dart';
import 'package:gym_app/widgets/coach/coach_today.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../tool/backtest_data.dart';
import '../../tool/coach_replay.dart';
import '../../tool/synthetic_own.dart';

/// All the next set reads of a workout, RPE included.
String _sets(CoachExposure x) => [
  x.date,
  x.workoutSessionId,
  for (final s in x.sets) (s.weightKg, s.reps, s.rpe),
].join(' ');

/// The backup a test replays.
late String _fixture;

/// The guard's second fixture, or the same lifter with rep ranges of their
/// own, which the repository doesn't hold.
void _use({required bool own}) {
  _fixture = 'test/fixtures/synthetic_varied.json';
  if (!own) return;
  final dir = Directory.systemTemp.createTempSync('gym_app_replay_own');
  addTearDown(() => dir.deleteSync(recursive: true));
  _fixture = p.join(dir.path, 'own.json');
  File(_fixture).writeAsStringSync(jsonEncode(syntheticOwnBackup()));
}

/// The backup as it would have been at [now]. Only the profile's weight is
/// from later, as in the replay.
Map<String, dynamic> _cutAt(DateTime now) {
  final backup =
      jsonDecode(File(_fixture).readAsStringSync()) as Map<String, dynamic>;
  final tables = backup['tables'] as Map<String, dynamic>;
  bool before(Object? row) =>
      !DateTime.parse((row as Map)['date'] as String).isAfter(now);
  final workouts = (tables['workout_sessions'] as List)..retainWhere(before);
  (tables['weight_entries'] as List).retainWhere(before);
  final ids = {for (final w in workouts) (w as Map)['id']};
  for (final table in ['exercise_sets', 'coach_feedback', 'readiness']) {
    (tables[table] as List).retainWhere(
      (row) => ids.contains((row as Map)['workoutSessionId']),
    );
  }
  return backup;
}

/// The backup as workout [id] was started, after its check-in.
Map<String, dynamic> _cutAtStart(int id) {
  final all = jsonDecode(File(_fixture).readAsStringSync()) as Map;
  final live = ((all['tables'] as Map)['workout_sessions'] as List)
      .cast<Map>()
      .firstWhere((w) => w['id'] == id);
  final backup = _cutAt(DateTime.parse(live['date'] as String));
  final tables = backup['tables'] as Map<String, dynamic>;
  for (final w in (tables['workout_sessions'] as List).cast<Map>()) {
    if (w['id'] == id) w['isCompleted'] = 0;
  }
  for (final table in ['exercise_sets', 'coach_feedback']) {
    (tables[table] as List).removeWhere(
      (row) => (row as Map)['workoutSessionId'] == id,
    );
  }
  return backup;
}

String _report(CoachReport? r) {
  final s = r?.suggestion;
  return r == null
      ? 'none'
      : '${r.status.name} ${r.exposures} ${r.range.lo}-${r.range.hi} '
            'step ${r.step} stalled ${r.stalledSessions} '
            'cal ${r.calibration} (${r.feedbackCount}) '
            'deload ${r.deload != null} change ${r.changePercent} '
            'last ${r.lastTopSet?.weightKg}x${r.lastTopSet?.reps} '
            '${s?.action.name} ${s?.weightKg} ${s?.repsMin}-${s?.repsMax} '
            '${s?.reasons.map((x) => x.code.name)}';
}

String _confidence(Confidence? c) =>
    '${c?.level.name} ${c?.reasons.map((r) => '${r.code.name} '
        '${r.sessions} ${r.days} ${r.weeks}')}';

String _week(DeloadWindow w) => '${w.start} ${w.end}';

String _review(WeeklyReview r) => [
  'week ${r.weekStart} day ${r.daysElapsed}: ${r.sessions} of '
      '${r.usualSessions} (${r.trainedWeeks})',
  for (final g in r.groups) '${g.group} ${g.sets} of ${g.usual}',
  'gaps ${r.volumeGaps}',
  for (final x in r.records) 'record ${x.exerciseName} ${x.weightKg}x${x.reps}',
  for (final s in r.suggestions)
    '${s.dismissKeys} ${s.action.name} ${s.severity} ${s.sets} ${s.usual} '
        '${s.sessions} ${s.daysLeft} ${s.count} ${s.stalledSessions} '
        '${s.exerciseId} ${s.workoutId} ${s.templateId}',
].join('\n');

String _day(
  WeeklyReview? review,
  NextWorkoutPick? pick,
  DeloadWindow? active,
  DeloadWeekAdvice? advice,
) => [
  review == null ? 'no review' : _review(review),
  'pick ${pick?.templateId} ${pick?.daysSinceDone} ${pick?.restDays}',
  'active ${active == null ? null : _week(active)}',
  'advice ${advice?.stalledLifts} of ${advice?.mainLifts}',
].join('\n');

/// Hands the hub what the real service answered, without waiting for SQLite
/// inside a widget test.
class _Answered extends CoachService {
  _Answered(this.sessions, this.records, this.detected, this.analyses);

  final List<TrainedSession> sessions;
  final List<WeekRecord> records;
  final List<DeloadWindow> detected;
  final Map<int, CoachAnalysis> analyses;

  @override
  Future<List<TrainedSession>> recentSessions({DateTime? now}) async =>
      sessions;

  @override
  Future<List<WeekRecord>> recentRecords({DateTime? now}) async => records;

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => detected;

  @override
  Future<ContextHistory> contextHistory({
    List<DeloadWindow> deloadWeeks = const [],
  }) async => const ContextHistory(
    muscleGroups: {},
    past: {},
    setCounts: {},
    calibration: ContextCalibration(),
  );

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async => analyses[exercise.id]!;
}

/// The real service on the day a workout started.
class _OnTheDay extends CoachService {
  _OnTheDay(this.start);
  final DateTime start;

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) => super.analyse(
    exercise,
    unit: unit,
    defaultBarWeightKg: defaultBarWeightKg,
    now: start,
    deloadWeeks: deloadWeeks,
    asOf: asOf,
  );
}

class _Workouts extends WorkoutProvider {
  _Workouts(this._templates);
  final List<WorkoutTemplate> _templates;

  @override
  List<WorkoutTemplate> get templates => _templates;
}

class _Exercises extends ExerciseProvider {
  _Exercises(this._exercises);
  final List<Exercise> _exercises;

  @override
  List<Exercise> get exercises => _exercises;
}

String _date(DateTime d) => d.toIso8601String().substring(0, 10);

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('the prefs key is the app one', () {
    expect(deloadWeeksPref, CoachReviewStore.deloadKey);
  });

  for (final (what, now, own) in [
    ('volume and lift nudges', DateTime(2026, 1, 8, 12), false),
    ('a detected deload week', DateTime(2026, 2, 14, 23, 59), false),
    ('two weeks off', DateTime(2026, 3, 17, 23, 59), false),
    ('a deload week advised', DateTime(2026, 5, 25, 23, 59), false),
    ('a planned deload week', DateTime(2026, 6, 6, 23, 59), false),
    ('the last day', DateTime(2026, 6, 30, 23, 59), false),
    ('own ranges, a detected deload week', DateTime(2026, 2, 14, 23), true),
    ('own ranges, the last day', DateTime(2026, 6, 30, 23, 59), true),
  ]) {
    testWidgets('replays what the app shows: $what', (tester) async {
      _use(own: own);
      final data = BacktestData.load(_fixture);
      final replay = CoachReplay(data);
      final planned = [
        for (final w in data.plannedDeloadWeeks)
          if (!w.start.isAfter(now)) w,
      ];
      final weeks = replay.deloadWeeks(now);

      late List<Exercise> exercises;
      late List<WorkoutTemplate> templates;
      late _Answered answered;
      await tester.runAsync(() async {
        final dir = Directory.systemTemp.createTempSync('gym_app_replay');
        final db = await DatabaseHelper().openDatabaseAt(
          p.join(dir.path, 'gym_tracker.db'),
        );
        DatabaseHelper.setDatabaseForTesting(db);
        try {
          await DatabaseHelper().importAllTables(_cutAt(now));
          // As the app has it: the history read once for every lift.
          final service = CoachService()
            ..profileBodyWeightKg = data.profileBodyWeightKg
            ..generation = 1;
          final direct = CoachService()
            ..profileBodyWeightKg = data.profileBodyWeightKg;
          exercises = await ExerciseRepository().getAllExercises();
          templates = await WorkoutTemplateRepository().getAllTemplates();
          final detected = await service.detectedDeloadWeeks();
          expect(replay.detectedWeeks(now).map(_week), detected.map(_week));
          expect(
            weeks.map(_week),
            const DeloadWeekPlanner().merge(planned, detected).map(_week),
          );
          answered = _Answered(
            await service.recentSessions(now: now),
            await service.recentRecords(now: now),
            detected,
            {
              for (final e in exercises)
                e.id!: await service.analyse(
                  e,
                  unit: 'kg',
                  defaultBarWeightKg: 20,
                  now: now,
                  deloadWeeks: weeks,
                ),
            },
          );
          // Lift by lift from the database it is the same, also for a workout
          // logged after the fact.
          final before = now.subtract(const Duration(days: 40));
          for (final e in exercises.where(CoachService.supports)) {
            for (final asOf in [null, before]) {
              Future<CoachAnalysis> ask(CoachService from) => from.analyse(
                e,
                unit: 'kg',
                defaultBarWeightKg: 20,
                now: now,
                deloadWeeks: weeks,
                asOf: asOf,
              );
              final kept = await ask(service), read = await ask(direct);
              expect(_report(kept.report), _report(read.report));
              expect(kept.confidence.level, read.confidence.level);
              expect(kept.history.map(_sets), read.history.map(_sets));
            }
          }
        } finally {
          DatabaseHelper.setDatabaseForTesting(null);
          await db.close();
          dir.deleteSync(recursive: true);
        }
      });
      for (final e in exercises.where(CoachService.supports)) {
        expect(
          _report(replay.report(data.exercises[e.id]!, now, weeks)),
          _report(answered.analyses[e.id]!.report),
          reason: e.name,
        );
      }

      SharedPreferences.setMockInitialValues({
        CoachReviewStore.deloadKey: [
          for (final w in planned) '${_date(w.start)}|${_date(w.end)}',
        ],
      });
      late CoachToday shown;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CoachProvider>(
              create: (_) => CoachProvider(service: answered),
            ),
            ChangeNotifierProvider<WorkoutProvider>(
              create: (_) => _Workouts(templates),
            ),
            ChangeNotifierProvider<ExerciseProvider>(
              create: (_) => _Exercises(exercises),
            ),
          ],
          child: Builder(
            builder: (context) {
              shown = CoachToday.of(context, now: now);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(shown.reportsReady, isTrue);

      final replayed = replay.today(now);
      expect(
        _day(
          replayed.review,
          replayed.pick,
          replayed.activeDeloadWeek,
          replayed.deloadAdvice,
        ),
        _day(
          shown.review,
          shown.pick,
          shown.activeDeloadWeek,
          shown.deloadAdvice,
        ),
      );
    });
  }

  for (final (what, workoutId, lighter, own) in [
    ('without a check-in', 1, false, false),
    ('the first low day', 23, true, false),
    ('a low day after a deload week', 46, true, false),
    ('two weeks off, not a low day', 58, false, false),
    ('a planned deload week', 99, false, false),
    ('a low day late in the history', 112, true, false),
    ('own ranges, a low day after a deload week', 46, true, true),
    ('own ranges, a low day late in the history', 112, true, true),
  ]) {
    test('starts a workout with the target the app shows: $what', () async {
      _use(own: own);
      final data = BacktestData.load(_fixture);
      final replay = CoachReplay(data);
      final start = DateTime.parse(
        (((data.backup['tables'] as Map)['workout_sessions'] as List)
                .cast<Map>()
                .firstWhere((w) => w['id'] == workoutId))['date']
            as String,
      );
      final planned = [
        for (final w in data.plannedDeloadWeeks)
          if (!w.start.isAfter(start)) w,
      ];
      SharedPreferences.setMockInitialValues({
        CoachReviewStore.deloadKey: [
          for (final w in planned) '${_date(w.start)}|${_date(w.end)}',
        ],
      });
      final dir = Directory.systemTemp.createTempSync('gym_app_replay');
      final db = await DatabaseHelper().openDatabaseAt(
        p.join(dir.path, 'gym_tracker.db'),
      );
      DatabaseHelper.setDatabaseForTesting(db);
      final coach = CoachProvider(service: _OnTheDay(start));
      addTearDown(() async {
        coach.dispose();
        DatabaseHelper.setDatabaseForTesting(null);
        await db.close();
        dir.deleteSync(recursive: true);
      });
      await DatabaseHelper().importAllTables(_cutAtStart(workoutId));
      coach.update(
        unit: 'kg',
        defaultBarWeightKg: 20,
        bodyWeightKg: data.profileBodyWeightKg,
        historyVersion: 1,
      );
      final lifts = (await ExerciseRepository().getAllExercises())
          .where(CoachService.supports)
          .toList();
      bool ready() {
        // Every one of these starts its own load.
        final reports = [
          for (final e in lifts) coach.sessionReportFor(e, workoutId),
        ];
        return coach.contextLoaded &&
            coach.readinessCalibration() != null &&
            coach.readinessLoaded(workoutId) &&
            !reports.contains(null);
      }

      for (var i = 0; i < 500 && !ready(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(ready(), isTrue);

      final weeks = replay.deloadWeeks(start, starting: true);
      expect(weeks.map(_week), coach.deloadWeeks()!.map(_week));
      String costs(ContextCalibration c) =>
          '${c.changePerSet} ${c.certainty} ${c.varied} ${c.workouts} ${c.shifts} '
          '${(c.byLift.entries.toList()..sort((a, b) => a.key - b.key))}';
      expect(
        costs(replay.contextCalibration(start)),
        costs(coach.contextCalibration!),
      );
      String lowDays(ReadinessCalibration c) =>
          '${c.belief} ${c.lowDays} ${c.meanChange} ${c.measuredLowDays}';
      expect(
        lowDays(replay.readinessCalibration(start)),
        lowDays(coach.readinessCalibration()!),
      );
      // Nothing logged is known yet: every lift, with only the check-in.
      final before = CoachReplay(
        data,
        engine: const ProgressionEngine(
          CoachConfig(context: ContextConfig(enabled: false)),
        ),
      );
      for (final e in lifts) {
        expect(
          _report(
            before.startReport(data.exercises[e.id]!, workoutId, start, weeks),
          ),
          _report(coach.sessionReportFor(e, workoutId)),
          reason: e.name,
        );
      }

      // Then each lift at the place it was really done.
      final sets = [
        for (final s
            in ((data.backup['tables'] as Map)['exercise_sets'] as List)
                .cast<Map>())
          if (s['workoutSessionId'] == workoutId)
            ExerciseSet.fromMap(s.cast<String, dynamic>()),
      ];
      final done = {for (final s in sets) s.exerciseId};
      coach.update(
        unit: 'kg',
        defaultBarWeightKg: 20,
        bodyWeightKg: data.profileBodyWeightKg,
        historyVersion: 1,
        activeWorkoutId: workoutId,
        // Not in logged order, as WorkoutProvider may hold them.
        activeSets: sets.reversed.toList(),
      );
      var shifted = 0;
      for (final e in lifts.where((e) => done.contains(e.id))) {
        final shown = coach.sessionReportFor(e, workoutId);
        expect(
          _report(
            replay.startReport(data.exercises[e.id]!, workoutId, start, weeks),
          ),
          _report(shown),
          reason: e.name,
        );
        expect(
          _confidence(
            replay
                .startAnalysis(data.exercises[e.id]!, workoutId, start, weeks)
                ?.confidence,
          ),
          _confidence(coach.confidenceFor(e, workoutId: workoutId)),
          reason: e.name,
        );
        if (shown!.suggestion?.reasons.any(
              (r) => r.code == CoachReasonCode.readinessLighter,
            ) ??
            false) {
          shifted++;
        }
      }
      expect(shifted, lighter ? greaterThan(0) : 0);
    });
  }
}
