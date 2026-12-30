import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_math.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/muscle_recovery.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/utils/body_regions.dart';

void main() {
  group('sets for a muscle and sets that helped it', () {
    Exercise lift(int id, List<String> groups) =>
        Exercise(id: id, name: '$id', categoryId: 1, muscleGroups: groups);
    final library = {
      1: lift(1, ['Chest', 'Triceps', 'Shoulders']),
      2: lift(2, ['Triceps', 'Chest']),
      3: lift(3, ['Back', 'Biceps']),
      4: lift(4, ['my own word', 'Quads', 'Glutes']),
      5: lift(5, const []),
      6: lift(6, ['Full Body']),
    };

    test('the first one listed is what it is for', () {
      final counts = setCountsPerRegion({1: 4, 2: 3}, library);
      final chest = counts[BodyRegion.chest]!;
      expect((chest.direct, chest.indirect), (4, 3));
      expect((chest.effective, chest.total), (5.5, 7));
      expect(counts[BodyRegion.triceps]!.effective, 5);
      expect(counts[BodyRegion.shoulders]!.effective, 2);
      expect(counts[BodyRegion.quads], isNull);
    });

    test('a group of two areas is for both', () {
      final counts = setCountsPerRegion({3: 4}, library);
      expect(counts[BodyRegion.lats]!.direct, 4);
      expect(counts[BodyRegion.traps]!.direct, 4);
      expect(counts[BodyRegion.biceps]!.indirect, 4);
      expect(
        setCountsPerRegion(
          {6: 2},
          library,
        ).values.every((count) => count.direct == 2 && count.indirect == 0),
        isTrue,
      );
    });

    test('a word nobody knows is passed over', () {
      final counts = setCountsPerRegion({4: 3, 5: 2, 99: 9}, library);
      expect(counts[BodyRegion.quads]!.direct, 3);
      expect(counts[BodyRegion.glutes]!.indirect, 3);
      expect(counts, hasLength(2));
    });
  });

  test('the zones of a week', () {
    expect(
      [
        for (final sets in [0.0, 4.5, 5.0, 9.5, 10.0, 20.0, 20.5])
          VolumeZone.of(sets).name,
      ],
      ['little', 'little', 'some', 'some', 'solid', 'solid', 'plenty'],
    );
  });

  group('recovery', () {
    final now = DateTime(2026, 12, 30, 18);
    MuscleWork work(double hoursAgo, Map<BodyRegion, double> sets) => (
      at: now.subtract(Duration(minutes: (hoursAgo * 60).round())),
      sets: sets,
    );
    double at(BodyRegion region, double hours, {bool slow = false}) =>
        MuscleRecovery.fatigue(
          region,
          [
            work(hours, {region: 8}),
          ],
          now: now,
          isSlow: slow,
        );

    test('from 1 down, never up, and never under 0', () {
      for (final region in BodyRegion.values) {
        var before = 1.01;
        for (var hours = 0.0; hours <= 240; hours += 6) {
          final left = at(region, hours);
          expect(left, lessThan(before));
          expect(left, inInclusiveRange(0, 1));
          before = left;
        }
      }
    });

    test('small muscles are back after two days, large ones after three', () {
      RecoveryStage stage(BodyRegion region, double hours) =>
          RecoveryStage.of(at(region, hours));
      expect(stage(BodyRegion.biceps, 2), RecoveryStage.tired);
      expect(stage(BodyRegion.biceps, 24), RecoveryStage.recovering);
      expect(stage(BodyRegion.biceps, 50), RecoveryStage.recovered);
      expect(stage(BodyRegion.quads, 50), RecoveryStage.recovering);
      expect(stage(BodyRegion.quads, 75), RecoveryStage.recovered);
    });

    test('a short night slows it, few sets tire less, two workouts add up', () {
      expect(
        at(BodyRegion.chest, 48, slow: true),
        greaterThan(at(BodyRegion.chest, 48)),
      );
      double of(List<MuscleWork> work) =>
          MuscleRecovery.fatigue(BodyRegion.chest, work, now: now);
      expect(
        of([
          work(0, {BodyRegion.chest: 2}),
        ]),
        .25,
      );
      expect(
        of([
          work(24, {BodyRegion.chest: 4}),
          work(0, {BodyRegion.chest: 2}),
        ]),
        closeTo(.25 + .32, .01),
      );
      expect(
        of([
          work(0, {BodyRegion.chest: 90}),
          work(1, {BodyRegion.chest: 9}),
        ]),
        1,
      );
      expect(
        of([
          work(-3, {BodyRegion.chest: 8}),
        ]),
        0,
        reason: 'not yet',
      );
      expect(of(const []), 0);
    });

    test('when it was last worked', () {
      final all = [
        work(30, {BodyRegion.chest: 3}),
        work(80, {BodyRegion.chest: 3}),
        work(2, {BodyRegion.lats: 3}),
      ];
      expect(
        MuscleRecovery.lastWorked(BodyRegion.chest, all),
        now.subtract(const Duration(hours: 30)),
      );
      expect(MuscleRecovery.lastWorked(BodyRegion.abs, all), isNull);
    });
  });
}
