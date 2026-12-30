// CoachProvider and the training goal (docs/COACH.md § 15): a new goal
// swaps the engine's rules and re-analyses; a block's deload week is
// dropped or cut short when the block ends; the store round-trips a block.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/training_block.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/services/coach_review_store.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeService extends CoachService {
  final configs = <CoachConfig>[];

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async {
    configs.add(engine.config);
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
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => const [];
}

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  final exercise = Exercise(id: 1, name: 'Chest Press', categoryId: 1);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a new goal swaps the rules and re-analyses', () async {
    final service = _FakeService();
    final coach = CoachProvider(service: service)
      ..update(unit: 'kg', defaultBarWeightKg: 20);
    coach
      // A screen that shows it.
      ..addListener(() => coach.reportFor(exercise))
      ..reportFor(exercise);
    await _settle();
    expect(service.configs.last.deloadWeekStalled, 3);
    final before = service.configs.length;

    coach.update(unit: 'kg', defaultBarWeightKg: 20, goal: CoachGoal.strength);
    await _settle();
    expect(coach.goal, CoachGoal.strength);
    expect(service.configs.length, greaterThan(before));
    expect(service.configs.last.deloadWeekStalled, 2);
    expect(service.configs.last.rangeMaxHi, 8);
    // Until the report reloads the old one stays shown, then it's replaced.
    expect(coach.reportFor(exercise), isNotNull);
  });

  test('ending a block before its deload week drops the week', () async {
    final store = CoachReviewStore();
    final coach = CoachProvider(service: _FakeService())
      ..update(unit: 'kg', defaultBarWeightKg: 20);
    await coach.startTrainingBlock(5, now: DateTime(2026, 12, 11, 9));
    expect(
      await store.trainingBlock(),
      TrainingBlock(DateTime(2026, 12, 11), 5),
    );
    expect(await store.plannedDeloadWeeks(), [
      DeloadWindow(DateTime(2027, 1, 8), DateTime(2027, 1, 15)),
    ]);

    await coach.endTrainingBlock(now: DateTime(2026, 12, 20));
    expect(await store.trainingBlock(), isNull);
    expect(await store.plannedDeloadWeeks(), isEmpty);
  });

  test('ending a block in its deload week ends the week today', () async {
    final store = CoachReviewStore();
    final coach = CoachProvider(service: _FakeService())
      ..update(unit: 'kg', defaultBarWeightKg: 20);
    await coach.startTrainingBlock(4, now: DateTime(2026, 12, 1));
    await coach.endTrainingBlock(now: DateTime(2026, 12, 24, 18));
    expect(await store.plannedDeloadWeeks(), [
      DeloadWindow(DateTime(2026, 12, 22), DateTime(2026, 12, 24)),
    ]);
  });

  test('a new block replaces the old one and its deload week', () async {
    final store = CoachReviewStore();
    final coach = CoachProvider(service: _FakeService())
      ..update(unit: 'kg', defaultBarWeightKg: 20);
    await coach.startTrainingBlock(6, now: DateTime(2026, 12, 1));
    await coach.startTrainingBlock(4, now: DateTime(2026, 12, 11));
    expect(
      await store.trainingBlock(),
      TrainingBlock(DateTime(2026, 12, 11), 4),
    );
    expect(await store.plannedDeloadWeeks(), [
      DeloadWindow(DateTime(2027, 1, 1), DateTime(2027, 1, 8)),
    ]);
  });

  test('a malformed stored block reads as none', () async {
    SharedPreferences.setMockInitialValues({
      CoachReviewStore.blockKey: '2026-12-11|9',
    });
    expect(await CoachReviewStore().trainingBlock(), isNull);
  });
}
