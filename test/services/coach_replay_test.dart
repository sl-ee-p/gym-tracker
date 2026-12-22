// tool/coach_replay.dart composes the coach's engines the way CoachService
// and CoachToday do, because a pure-Dart tool can't import them. These run
// the real ones on the coach guard's second fixture, cut at a few days, and
// hold the replay (which sees the whole backup) to the same answers.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/weekly_review.dart';
import 'package:gym_app/models/exercise.dart';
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

const _fixture = 'test/fixtures/synthetic_varied.json';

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
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async => analyses[exercise.id]!;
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

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('the prefs key is the app one', () {
    expect(deloadWeeksPref, CoachReviewStore.deloadKey);
  });

  for (final (what, now) in [
    ('volume and lift nudges', DateTime(2026, 1, 8, 12)),
    ('a detected deload week', DateTime(2026, 2, 14, 23, 59)),
    ('two weeks off', DateTime(2026, 3, 17, 23, 59)),
    ('a deload week advised', DateTime(2026, 5, 25, 23, 59)),
    ('a planned deload week', DateTime(2026, 6, 6, 23, 59)),
    ('the last day', DateTime(2026, 6, 30, 23, 59)),
  ]) {
    testWidgets('replays what the app shows: $what', (tester) async {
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
          final service = CoachService()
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

      String date(DateTime d) => d.toIso8601String().substring(0, 10);
      SharedPreferences.setMockInitialValues({
        CoachReviewStore.deloadKey: [
          for (final w in planned) '${date(w.start)}|${date(w.end)}',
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
}
