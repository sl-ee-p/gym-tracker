// Plan 3 H3: the workout being logged after the fact gets the coach's plan
// as of its date; every other report (the Coach tab, a live workout) stays
// as of now.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeService extends CoachService {
  final asOfs = <DateTime?>[];
  final rated = <int, DateTime>{};

  @override
  Future<void> rate({
    required int workoutId,
    required int exerciseId,
    required CoachFeedback feedback,
  }) async => rated[workoutId] = feedback.date;

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async {
    asOfs.add(asOf);
    return CoachAnalysis(
      report: CoachReport(
        status: CoachStatus.holding,
        range: const RepRange(6, 8, learned: true),
        step: 2.5,
        unit: 'kg',
        // Tells the two reports apart.
        exposures: asOf == null ? 9 : 4,
      ),
    );
  }

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => const [];
}

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  final exercise = Exercise(id: 1, name: 'Chest Press', categoryId: 1);
  final start = DateTime(2026, 12, 5, 18);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the backfill workout plans as of its date, the rest as of now',
      () async {
    final service = _FakeService();
    final coach = CoachProvider(service: service)
      ..update(
        unit: 'kg',
        defaultBarWeightKg: 20,
        backfillWorkoutId: 7,
        backfillStart: start,
      );
    coach.sessionReportFor(exercise, 7);
    coach.reportFor(exercise);
    await _settle();
    expect(service.asOfs, containsAll([start, null]));
    expect(coach.sessionReportFor(exercise, 7)?.exposures, 4);
    expect(coach.reportFor(exercise)?.exposures, 9);
    expect(coach.sessionReportFor(exercise, 8)?.exposures, 9,
        reason: 'another workout is not the backfill');
  });

  test('a rating given while logging a past workout is from that day',
      () async {
    final service = _FakeService();
    final coach = CoachProvider(service: service)
      ..update(
        unit: 'kg',
        defaultBarWeightKg: 20,
        backfillWorkoutId: 7,
        backfillStart: start,
      );
    const suggestion = CoachSuggestion(
      action: CoachAction.repeat,
      weight: 60,
      weightKg: 60,
      repsMin: 6,
      repsMax: 8,
      reasons: [],
    );
    await coach.rate(7, 1, suggestion, CoachRating.right);
    await coach.rate(8, 1, suggestion, CoachRating.right);
    expect(service.rated[7], start);
    expect(service.rated[8]!.isAfter(start), isTrue);
  });
}
