import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/muscle_balance.dart';
import 'package:gym_app/body/muscle_regions.dart';

PairSets _chest(double chest, double back) => PairSets.of(
  MusclePair.chestAndBack,
  {BodyRegion.chest: chest, BodyRegion.lats: back},
);

void main() {
  test('a set for the back counts once, though it lights two areas', () {
    final counts = setCountsOf(['Back'], 12);
    final pair = PairSets.of(MusclePair.chestAndBack, {
      for (final each in counts.entries) each.key: each.value.effective,
    });
    expect((pair.first, pair.second), (0, 12));
    // Shrugs and upper back alone are the back too.
    expect(
      PairSets.of(MusclePair.chestAndBack, {BodyRegion.traps: 6}).second,
      6,
    );
  });

  test('a lift for both sides of a pair counts for both', () {
    final counts = setCountsOf(['Quadriceps', 'Hamstrings'], 10);
    final pair = PairSets.of(MusclePair.quadsAndHamstrings, {
      for (final each in counts.entries) each.key: each.value.effective,
    });
    expect((pair.first, pair.second), (10, 5));
    expect(pair.isUneven, isFalse);
  });

  test('uneven is under half, with ten sets in all', () {
    expect(_chest(8, 4).isUneven, isFalse);
    expect(_chest(8, 3.5).isUneven, isTrue);
    expect(_chest(3.5, 8).isUneven, isTrue);
    expect(_chest(9.5, 0).isUneven, isFalse);
    expect(_chest(10, 0).isUneven, isTrue);
    expect(_chest(0, 0).isUneven, isFalse);
  });

  test('the figure turns to the one with fewer', () {
    expect(_chest(8, 4).fewer, BodyRegion.lats);
    expect(_chest(4, 8).fewer, BodyRegion.chest);
    expect(
      PairSets.of(MusclePair.shoulders, {BodyRegion.shoulders: 5}).fewer,
      BodyRegion.rearDelts,
    );
  });
}
