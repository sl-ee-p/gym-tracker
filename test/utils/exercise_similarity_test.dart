// Plan 13 A1: pure-Dart similarity ranking for swapping an exercise.
// Verifies main-muscle priority, candidate specificity (Full Body doesn't beat
// focused matches), favourites tie-breaking, unmapped muscle fallback, and
// exclusion of the swapped exercise itself.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/utils/exercise_similarity.dart';

void main() {
  Exercise lift(
    int id,
    String name,
    List<String> muscles, {
    bool favorite = false,
  }) => Exercise(
    id: id,
    name: name,
    categoryId: 1,
    muscleGroups: muscles,
    isFavorite: favorite,
  );

  group('ExerciseSimilarity.rank', () {
    test('ranks main muscle matches above secondary-only matches', () {
      final bench = lift(1, 'Bench Press', ['Chest', 'Triceps', 'Shoulders']);
      final exact = lift(2, 'Incline Bench', ['Chest', 'Triceps', 'Shoulders']);
      final chestOnly = lift(3, 'Chest Fly', ['Chest']);
      final dips = lift(4, 'Dips', ['Triceps', 'Chest']);
      final ohp = lift(5, 'Overhead Press', ['Shoulders', 'Triceps']);
      final tricepsOnly = lift(6, 'Tricep Extensions', ['Triceps']);
      final squat = lift(7, 'Squat', ['Quadriceps', 'Glutes']);

      final ranked = ExerciseSimilarity.rank(bench, [
        squat,
        tricepsOnly,
        ohp,
        dips,
        chestOnly,
        exact,
      ]);

      expect(
        ranked.map((e) => e.name).toList(),
        [
          'Incline Bench',
          'Chest Fly',
          'Dips',
          'Overhead Press',
          'Tricep Extensions',
          'Squat',
        ],
      );
      // Matching the target's main muscle as a candidate's secondary (Dips)
      // outranks matching only secondary muscles (Overhead Press).
      expect(
        ExerciseSimilarity.score(bench, dips),
        greaterThan(ExerciseSimilarity.score(bench, ohp)),
      );
    });

    test('prefers candidate with matching main muscle over secondary', () {
      final chestFly = lift(1, 'Chest Fly', ['Chest']);
      final bench = lift(2, 'Bench Press', ['Chest', 'Triceps']);
      final dips = lift(3, 'Dips', ['Triceps', 'Chest']);

      final ranked = ExerciseSimilarity.rank(chestFly, [dips, bench]);
      expect(ranked.map((e) => e.name).toList(), ['Bench Press', 'Dips']);
    });

    test('penalises unfocused Full Body matches below focused main matches', () {
      final bench = lift(1, 'Bench Press', ['Chest', 'Triceps', 'Shoulders']);
      final chestFly = lift(2, 'Chest Fly', ['Chest']);
      final dips = lift(3, 'Dips', ['Triceps', 'Chest']);
      final burpees = lift(4, 'Burpees', ['Full Body']);

      final ranked = ExerciseSimilarity.rank(bench, [burpees, dips, chestFly]);
      expect(
        ranked.map((e) => e.name).toList(),
        ['Chest Fly', 'Dips', 'Burpees'],
      );
    });

    test('breaks equal similarity ties with favourites first, then name', () {
      final bench = lift(1, 'Bench Press', ['Chest', 'Triceps', 'Shoulders']);
      final incline = lift(2, 'Incline Bench Press', [
        'Chest',
        'Triceps',
        'Shoulders',
      ]);
      final pushups = lift(
        3,
        'Push-ups',
        ['Chest', 'Triceps', 'Shoulders'],
        favorite: true,
      );
      final dbPress = lift(
        4,
        'Dumbbell Press',
        ['Chest', 'Triceps', 'Shoulders'],
        favorite: true,
      );
      final fly = lift(5, 'Chest Fly', ['Chest'], favorite: true);
      // Unrelated exercises: zero similarity, still favourites before others.
      final squat = lift(6, 'Squat', ['Quadriceps', 'Glutes'], favorite: true);
      final calves = lift(7, 'Calf Raises', ['Calves']);

      final ranked = ExerciseSimilarity.rank(bench, [
        calves,
        squat,
        fly,
        incline,
        pushups,
        dbPress,
      ]);

      expect(
        ranked.map((e) => e.name).toList(),
        [
          // Exact-match band: favourites alphabetically, then non-favourites.
          'Dumbbell Press',
          'Push-ups',
          'Incline Bench Press',
          // Lower similarity band even though favourite.
          'Chest Fly',
          // Zero-similarity band: favourite first, then alphabetical.
          'Squat',
          'Calf Raises',
        ],
      );
    });

    test('handles unmapped muscles and first-known main muscle rule', () {
      // Unmapped target: every candidate scores 0, favourites then A-Z.
      final customOnly = lift(1, 'Custom Move', ['Wingspan Stabilizers']);
      final a = lift(2, 'Bench Press', ['Chest']);
      final b = lift(3, 'Squat', ['Quadriceps'], favorite: true);
      final c = lift(4, 'Another Custom', ['Wingspan Stabilizers']);

      final unmappedRanked = ExerciseSimilarity.rank(customOnly, [c, a, b]);
      expect(
        unmappedRanked.map((e) => e.name).toList(),
        ['Squat', 'Another Custom', 'Bench Press'],
      );
      for (final candidate in [a, b, c]) {
        expect(ExerciseSimilarity.score(customOnly, candidate), 0.0);
      }

      // First word unknown, second word known: matches setCountsOf's rule
      // where the first KNOWN group is the main muscle.
      final prefixed = lift(10, 'Custom Press', ['Grip', 'Chest', 'Triceps']);
      final chest = lift(11, 'Chest Fly', ['Chest']);
      final triceps = lift(12, 'Tricep Extensions', ['Triceps']);
      expect(
        ExerciseSimilarity.rank(prefixed, [triceps, chest])
            .map((e) => e.name)
            .toList(),
        ['Chest Fly', 'Tricep Extensions'],
      );
    });

    test('excludes target itself by id or identity', () {
      final bench = lift(1, 'Bench Press', ['Chest', 'Triceps']);
      final copyOfBench = lift(1, 'Bench Press', ['Chest', 'Triceps']);
      final fly = lift(2, 'Chest Fly', ['Chest']);
      final unsaved = Exercise(name: 'Unsaved', categoryId: 1, muscleGroups: ['Chest']);

      expect(
        ExerciseSimilarity.rank(bench, [bench, copyOfBench, fly])
            .map((e) => e.id)
            .toList(),
        [2],
      );
      expect(
        ExerciseSimilarity.rank(unsaved, [unsaved, fly])
            .map((e) => e.name)
            .toList(),
        ['Chest Fly'],
      );
    });

    test('ranks default exercises sensibly and keeps scores in [0, 1]', () {
      final defaults = [
        for (var i = 0; i < Exercise.getDefaultExercises().length; i++)
          Exercise.getDefaultExercises()[i].copyWith(id: i + 1),
      ];
      final bench = defaults.firstWhere((e) => e.name == 'Bench Press');
      final ranked = ExerciseSimilarity.rank(bench, defaults);

      expect(ranked.any((e) => e.id == bench.id), isFalse);
      // Top 3 replacements for Bench Press are the other Chest/Triceps/Shoulders lifts.
      expect(
        ranked.take(3).map((e) => e.name).toSet(),
        {'Dumbbell Press', 'Incline Bench Press', 'Push-ups'},
      );
      // Dips follows before Overhead Press and Full Body lifts.
      expect(ranked[3].name, 'Dips');

      for (final candidate in ranked) {
        final s = ExerciseSimilarity.score(bench, candidate);
        expect(s, inInclusiveRange(0.0, 1.0));
      }
      // Ranking order is monotonically non-increasing in score.
      for (var i = 1; i < ranked.length; i++) {
        expect(
          ExerciseSimilarity.score(bench, ranked[i - 1]),
          greaterThanOrEqualTo(ExerciseSimilarity.score(bench, ranked[i])),
        );
      }
    });
  });
}
