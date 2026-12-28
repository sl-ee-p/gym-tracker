import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/training_plan.dart';
import 'package:gym_app/models/body_settings.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_category.dart';
import 'package:gym_app/utils/body_regions.dart';

void main() {
  test('as many days as asked, each lift once a day', () {
    for (var days = 2; days <= 6; days++) {
      for (final equipment in Equipment.values) {
        final week = trainingWeek(
          settings: BodySettings(trainingDays: days, equipment: equipment),
        );
        expect(week, hasLength(days));
        for (final (day, lifts) in week) {
          final names = [for (final lift in lifts) lift.name];
          expect(names.toSet(), hasLength(names.length), reason: '$day');
          expect(
            lifts.fold(0, (sum, lift) => sum + lift.sets),
            inInclusiveRange(10, 24),
          );
        }
      }
    }
  });

  test('every week trains the big muscles', () {
    for (var days = 2; days <= 6; days++) {
      final trained = {
        for (final (_, lifts) in trainingWeek(
          settings: BodySettings(trainingDays: days),
        ))
          for (final lift in lifts) ...lift.movement.works,
      };
      expect(
        trained,
        containsAll([
          BodyRegion.chest,
          BodyRegion.lats,
          BodyRegion.shoulders,
          BodyRegion.quads,
          BodyRegion.hamstrings,
          BodyRegion.glutes,
        ]),
        reason: '$days days',
      );
    }
  });

  test(
    'takes the lift the lifter does, then one they have, then a new one',
    () {
      final week = trainingWeek(
        settings: const BodySettings(trainingDays: 4),
        library: [
          (id: 1, name: 'Bench Press', lastDone: DateTime(2026, 11, 1)),
          (id: 2, name: ' chest press', lastDone: DateTime(2026, 12, 20)),
          (id: 3, name: 'Lat Machine', lastDone: null),
        ],
      );
      PlannedLift find(Movement movement) => [
        for (final (_, lifts) in week)
          for (final lift in lifts)
            if (lift.movement == movement) lift,
      ].first;
      expect(find(Movement.press).exerciseId, 2);
      expect(find(Movement.pulldown).exerciseId, 3);
      expect(find(Movement.row).exerciseId, isNull);
      expect(find(Movement.row).name, 'Bent-over Row');
    },
  );

  test('priority muscles get a set more, strength goes heavier', () {
    PlannedLift press(BodySettings settings) =>
        trainingWeek(settings: settings).first.$2
            .firstWhere((lift) => lift.movement == Movement.press);
    const base = BodySettings(trainingDays: 4, goal: BodyGoal.muscle);
    expect(press(base).sets, 4);
    expect(press(base).repsMin, 8);
    expect(press(base.copyWith(priorities: {BodyRegion.chest})).sets, 5);
    final heavy = press(base.copyWith(goal: BodyGoal.strength));
    expect((heavy.repsMin, heavy.repsMax), (4, 6));
    expect(heavy.rest, const Duration(minutes: 3));
    expect(press(base.copyWith(equipment: Equipment.none)).repsMin, isNull);
  });

  test('prioritizableRegions matches the muscles that can gain a set', () {
    const base = BodySettings(trainingDays: 6, goal: BodyGoal.muscle);
    int totalSets(BodySettings settings) =>
        trainingWeek(settings: settings)
            .fold(0, (sum, day) => sum + day.$2.fold(0, (s, l) => s + l.sets));
    final baseline = totalSets(base);
    for (final region in BodyRegion.values) {
      final boosted = totalSets(base.copyWith(priorities: {region}));
      expect(
        boosted > baseline,
        prioritizableRegions.contains(region),
        reason: region.name,
      );
    }
  });

  test('a tired day drops one set, never under two', () {
    expect(setsForEnergy(4, null), 4);
    expect(setsForEnergy(4, 3), 4);
    expect(setsForEnergy(4, 2), 3);
    expect(setsForEnergy(2, 1), 2);
    expect(setsForEnergy(1, 1), 1);
  });

  test('new exercises fit the library: known categories and groups', () {
    final categories = {
      for (final c in ExerciseCategory.getDefaultCategories()) c.name,
    };
    for (final movement in Movement.values) {
      expect(categories, contains(movement.category));
      expect(
        bodyRegionsOf(movement.muscleGroups),
        contains(movement.works.first),
        reason: movement.name,
      );
    }
  });

  test('every default exercise lights something; presses spare rear delts', () {
    for (final exercise in Exercise.getDefaultExercises()) {
      final regions = bodyRegionsOf(exercise.muscleGroups);
      expect(regions, isNotEmpty, reason: exercise.name);
      if (exercise.name.contains('Bench')) {
        expect(regions, isNot(contains(BodyRegion.rearDelts)));
      }
    }
    expect(bodyRegionsOf(const [' Lower  Back']), {BodyRegion.lowerBack});
    expect(bodyRegionsOf(const ['Wingspan']), isEmpty);
  });
}
