// When the coach's reports go stale: finished workouts, weigh-ins and
// settings, not every set logged. And that a result overtaken by a change is
// dropped, not shown.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/weekly_review.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeService extends CoachService {
  final analysed = <String>[];
  var sessionLoads = 0;

  /// When set, [analyse] waits for it.
  Completer<void>? gate;

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async {
    analysed.add('${exercise.name} $unit');
    await gate?.future;
    return CoachAnalysis(
      report: CoachReport(
        status: CoachStatus.holding,
        range: const RepRange(6, 8, learned: true),
        step: 2.5,
        unit: unit,
        exposures: 9,
      ),
    );
  }

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => const [];

  @override
  Future<List<TrainedSession>> recentSessions({DateTime? now}) async {
    sessionLoads++;
    return const [];
  }

  var performanceLoads = 0;
  bool performancesFail = false;

  @override
  Future<Map<int, double>> workoutPerformances({
    List<DeloadWindow> deloadWeeks = const [],
  }) async {
    performanceLoads++;
    if (performancesFail) throw StateError('no database');
    return {1: .02};
  }

  @override
  Future<List<WeekRecord>> recentRecords({DateTime? now}) async => const [];

  @override
  Future<ReadinessCalibration> readinessCalibration({
    List<DeloadWindow> deloadWeeks = const [],
  }) async => model.calibrate(const []);
}

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  final press = Exercise(id: 1, name: 'Press', categoryId: 1);
  late _FakeService service;
  late CoachProvider coach;
  Exercise? shown;

  void update({
    int history = 1,
    int weighIns = 1,
    double? bodyWeight = 80,
    String unit = 'kg',
    DateTime? backfill,
    List<Exercise> exercises = const [],
  }) => coach.update(
    exercises: exercises,
    unit: unit,
    defaultBarWeightKg: 20,
    bodyWeightKg: bodyWeight,
    historyVersion: history,
    weighInVersion: weighIns,
    backfillWorkoutId: backfill == null ? null : 7,
    backfillStart: backfill,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    service = _FakeService();
    coach = CoachProvider(service: service);
    update();
    shown = press;
    // A screen: it asks again whenever the coach says something.
    coach
      ..addListener(() {
        if (shown case final lift?) coach.reportFor(lift);
      })
      ..reportFor(press);
    await _settle();
    service.analysed.clear();
  });

  test('a lift that is no longer on screen waits until it is again', () async {
    shown = null;
    update(history: 2);
    await _settle();
    update(history: 3);
    await _settle();
    expect(service.analysed, isEmpty);
    // The old report shows until the new one is there.
    expect(coach.reportFor(press), isNotNull);
    await _settle();
    expect(service.analysed, ['Press kg']);
  });

  test('a set in the running workout reloads nothing', () async {
    update();
    update();
    await _settle();
    expect(service.analysed, isEmpty);
    expect(coach.reportFor(press), isNotNull);
  });

  test('finished workouts, weigh-ins and settings reload', () async {
    update(history: 2);
    await _settle();
    expect(service.analysed, ['Press kg']);

    update(history: 2, weighIns: 2);
    await _settle();
    expect(
      service.analysed,
      hasLength(2),
      reason: 'an old weigh-in was edited, the latest is still 80',
    );

    update(history: 2, weighIns: 2, bodyWeight: 81);
    await _settle();
    expect(service.analysed, hasLength(3));

    update(history: 2, weighIns: 2, bodyWeight: 81, unit: 'lbs');
    await _settle();
    expect(service.analysed.last, 'Press lbs');
  });

  test('an edit of what a lift is reloads what is read across lifts', () async {
    update(exercises: [press]);
    await _settle();
    service.analysed.clear();
    update(exercises: [press.copyWith(isFavorite: true)]);
    await _settle();
    expect(service.analysed, isEmpty);
    update(exercises: [press.copyWith(loadType: LoadType.assisted)]);
    await _settle();
    expect(service.analysed, hasLength(1));
    update(
      exercises: [
        press.copyWith(loadType: LoadType.assisted, repsBothSides: true),
      ],
    );
    await _settle();
    expect(service.analysed, hasLength(2));
  });

  test('another unit is told even with no report to reload', () async {
    final idle = CoachProvider(service: service)
      ..update(unit: 'kg', defaultBarWeightKg: 20);
    await _settle();
    var told = 0;
    idle
      ..addListener(() => told++)
      ..update(unit: 'lbs', defaultBarWeightKg: 20);
    await _settle();
    expect(told, 1);
  });

  test('so is a changed history or weigh-in: the charts only watch', () async {
    final idle = CoachProvider(service: service)
      ..update(
        unit: 'kg',
        defaultBarWeightKg: 20,
        historyVersion: 1,
        weighInVersion: 1,
      );
    await _settle();
    var told = 0;
    void update(int history, int weighIns) => idle.update(
      unit: 'kg',
      defaultBarWeightKg: 20,
      historyVersion: history,
      weighInVersion: weighIns,
    );
    idle.addListener(() => told++);
    update(2, 1);
    await _settle();
    expect(told, 1);
    update(2, 2);
    await _settle();
    expect(told, 2);
    update(2, 2);
    await _settle();
    expect(told, 2);
  });

  test('a result overtaken by a unit change is not shown', () async {
    service.gate = Completer<void>();
    update(history: 2);
    await _settle();
    update(history: 2, unit: 'lbs');
    await _settle();
    final shown = <String>[];
    coach.addListener(() => shown.add(coach.reportFor(press)?.unit ?? '-'));
    service.gate!.complete();
    await _settle();
    expect(shown, isNot(contains('kg')));
    expect(coach.reportFor(press)!.unit, 'lbs');
  });

  test('an edited exercise is not loaded under its old settings', () async {
    final edited = shown = press.copyWith(usesPlateCalculator: true);
    coach.reportFor(edited);
    await _settle();
    service.analysed.clear();
    update(history: 2);
    await _settle();
    expect(service.analysed, hasLength(1));
  });

  test('how workouts went is worked out once per change', () async {
    service.performancesFail = true;
    await expectLater(coach.workoutPerformances(), throwsStateError);
    service.performancesFail = false;
    expect(await coach.workoutPerformances(), {1: .02});
    await coach.workoutPerformances();
    expect(service.performanceLoads, 2);
    update(history: 2);
    await coach.workoutPerformances();
    expect(service.performanceLoads, 3);
  });

  test('a finished backfill plan is let go', () async {
    final start = DateTime(2026, 12, 5, 18);
    update(backfill: start);
    coach.sessionReportFor(press, 7);
    await _settle();
    service.analysed.clear();
    update(history: 2);
    await _settle();
    expect(service.analysed, hasLength(1), reason: 'only the live report');
  });

  test('reset forgets the reports and the workouts', () async {
    coach.recentSessions();
    await _settle();
    expect(coach.recentSessions(), isNotNull);
    coach.reset();
    expect(coach.reportFor(press), isNull);
    expect(coach.recentSessions(), isNull);
    await _settle();
    expect(coach.reportFor(press), isNotNull);
    expect(service.sessionLoads, 2);
  });
}
