// CoachProvider and deload weeks (docs/COACH.md § 13): every analysis gets
// the planned and detected weeks; starting a week re-plans the reports and
// remembers it; ending it early shortens it to today.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/services/coach_review_store.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeService extends CoachService {
  _FakeService(this.detected);

  final List<DeloadWindow> detected;
  final calls = <List<DeloadWindow>>[];

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async {
    calls.add(deloadWeeks);
    return const CoachAnalysis(
      report: CoachReport(
        status: CoachStatus.holding,
        range: RepRange(6, 8, learned: true),
        step: 2.5,
        unit: 'kg',
        exposures: 6,
      ),
    );
  }

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => detected;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  final exercise = Exercise(id: 1, name: 'Chest Press', categoryId: 1);
  final old = DeloadWindow(DateTime(2026, 9, 7), DateTime(2026, 9, 14));
  final today = DateTime(2026, 12, 11, 18);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('analyses get the detected weeks; starting one adds it', () async {
    final service = _FakeService([old]);
    final coach = CoachProvider(service: service)
      ..update(unit: 'kg', defaultBarWeightKg: 20);
    coach.reportFor(exercise);
    for (var i = 0; i < 5; i++) {
      await _settle();
    }
    expect(service.calls.last, [old]);
    expect(coach.deloadWeeks(), [old]);

    await coach.startDeloadWeek(now: today);
    coach.reportFor(exercise);
    for (var i = 0; i < 5; i++) {
      await _settle();
    }
    final week = DeloadWindow(DateTime(2026, 12, 11), DateTime(2026, 12, 18));
    expect(service.calls.last, [old, week]);
    expect(coach.plannedDeloadWeeks, [week]);
    expect(await CoachReviewStore().plannedDeloadWeeks(), [week]);

    await coach.endDeloadWeek(week, now: DateTime(2026, 12, 14, 7));
    coach.reportFor(exercise);
    for (var i = 0; i < 5; i++) {
      await _settle();
    }
    expect(service.calls.last.last.end, DateTime(2026, 12, 14));
  });

  test('one called off on the day it began never was', () async {
    final coach = CoachProvider(service: _FakeService(const []))
      ..update(unit: 'kg', defaultBarWeightKg: 20);
    await coach.startDeloadWeek(now: today);
    final week = (await CoachReviewStore().plannedDeloadWeeks()).single;
    await coach.endDeloadWeek(week, now: DateTime(2026, 12, 11, 21));
    // Not a week of no days, which the replay's data would trip over.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(CoachReviewStore.deloadKey), isEmpty);
    expect(await CoachReviewStore().plannedDeloadWeeks(), isEmpty);
  });

  test("ending a block's deload week early ends the block", () async {
    final coach = CoachProvider(service: _FakeService(const []))
      ..update(unit: 'kg', defaultBarWeightKg: 20);
    await coach.startTrainingBlock(4, now: today);
    final block = (await CoachReviewStore().trainingBlock())!;

    // Another week's end leaves it alone.
    final other = DeloadWindow(DateTime(2026, 11, 2), DateTime(2026, 11, 9));
    await coach.endDeloadWeek(other, now: DateTime(2026, 11, 5));
    expect(await CoachReviewStore().trainingBlock(), block);

    final start = block.deloadWeek.start;
    await coach.endDeloadWeek(
      block.deloadWeek,
      now: DateTime(start.year, start.month, start.day + 2, 9),
    );
    expect(await CoachReviewStore().trainingBlock(), isNull);
    coach.deloadWeeks();
    for (var i = 0; i < 5; i++) {
      await _settle();
    }
    expect(coach.trainingBlock, isNull);
  });

  test('the store forgets weeks older than half a year', () async {
    final store = CoachReviewStore();
    await store.saveDeloadWeek(old, now: today);
    final later = DateTime(2027, 6, 1);
    final next = DeloadWindow(DateTime(2027, 5, 25), DateTime(2027, 6, 1));
    await store.saveDeloadWeek(next, now: later);
    expect(await store.plannedDeloadWeeks(), [next]);
  });
}
