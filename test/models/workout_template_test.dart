// Covers WorkoutTemplate's exerciseGroupIds encoding and the exerciseGroups
// getter derived from it — the metadata that lets a template carry
// supersets/circuits over into a workout started from it.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/workout_template.dart';

void main() {
  WorkoutTemplate template({
    List<int> exerciseIds = const [],
    List<int?>? exerciseGroupIds,
  }) =>
      WorkoutTemplate(
        name: 'Push Day',
        exerciseIds: exerciseIds,
        exerciseGroupIds: exerciseGroupIds,
        createdDate: DateTime(2026, 1, 1),
      );

  group('exerciseGroupIds default', () {
    test('is an all-null list the same length as exerciseIds when omitted', () {
      final t = template(exerciseIds: [1, 2, 3]);

      expect(t.exerciseGroupIds, [null, null, null]);
    });

    test('is empty when exerciseIds is empty', () {
      final t = template();

      expect(t.exerciseGroupIds, isEmpty);
    });
  });

  group('toMap/fromMap round trip', () {
    test('preserves exerciseGroupIds, including nulls and shared anchors', () {
      final t = template(
        exerciseIds: [1, 2, 3, 4],
        exerciseGroupIds: [1, 1, null, 4],
      );

      final restored = WorkoutTemplate.fromMap(t.toMap());

      expect(restored.exerciseIds, [1, 2, 3, 4]);
      expect(restored.exerciseGroupIds, [1, 1, null, 4]);
    });

    test('round-trips an all-null exerciseGroupIds list', () {
      final t = template(exerciseIds: [5, 6]);

      final restored = WorkoutTemplate.fromMap(t.toMap());

      expect(restored.exerciseGroupIds, [null, null]);
    });

    test(
        'defaults to an all-null list when the column is absent (a pre-v7 row)',
        () {
      final map = template(exerciseIds: [7, 8]).toMap()
        ..remove('exerciseGroupIds');

      final restored = WorkoutTemplate.fromMap(map);

      expect(restored.exerciseGroupIds, [null, null]);
    });

    test('defaults to an all-null list when the column is null', () {
      final map = template(exerciseIds: [7, 8]).toMap();
      map['exerciseGroupIds'] = null;

      final restored = WorkoutTemplate.fromMap(map);

      expect(restored.exerciseGroupIds, [null, null]);
    });
  });

  group('copyWith', () {
    test('updates exerciseGroupIds when passed', () {
      final t = template(exerciseIds: [1, 2]);

      final updated = t.copyWith(exerciseGroupIds: [1, 1]);

      expect(updated.exerciseGroupIds, [1, 1]);
    });

    test('keeps the existing exerciseGroupIds when omitted', () {
      final t = template(exerciseIds: [1, 2], exerciseGroupIds: [1, 1]);

      final updated = t.copyWith(name: 'New name');

      expect(updated.exerciseGroupIds, [1, 1]);
    });
  });

  group('exerciseGroups', () {
    test('is empty for a template with no groups', () {
      final t = template(exerciseIds: [1, 2, 3]);

      expect(t.exerciseGroups, isEmpty);
    });

    test('is empty when the column is null/absent', () {
      final t = template(exerciseIds: [1, 2, 3]);

      expect(t.exerciseGroups, isEmpty);
    });

    test('groups members sharing an anchor, in template order', () {
      final t = template(
        exerciseIds: [1, 2, 3, 4],
        exerciseGroupIds: [1, null, 1, null],
      );

      expect(t.exerciseGroups, [
        [1, 3],
      ]);
    });

    test('supports more than one group, ordered by first appearance', () {
      final t = template(
        exerciseIds: [1, 2, 3, 4, 5],
        exerciseGroupIds: [null, 2, 4, 2, 4],
      );

      expect(t.exerciseGroups, [
        [2, 4],
        [3, 5],
      ]);
    });

    test('omits a would-be group left with fewer than 2 valid members', () {
      // Anchor 1 has only itself — no other exerciseId points at it.
      final t = template(
        exerciseIds: [1, 2, 3],
        exerciseGroupIds: [1, null, null],
      );

      expect(t.exerciseGroups, isEmpty);
    });

    test('a group of 3+ members stays a single row', () {
      final t = template(
        exerciseIds: [1, 2, 3, 4],
        exerciseGroupIds: [1, 1, 1, null],
      );

      expect(t.exerciseGroups, [
        [1, 2, 3],
      ]);
    });
  });

  group('setCounts (schema v15)', () {
    test('defaults to all null, stored as NULL', () {
      final t = template(exerciseIds: [1, 2]);
      expect(t.setCounts, [null, null]);
      expect(t.toMap()['setCounts'], isNull);
      expect(t.setCountFor(2), isNull);
    });

    test('round-trips with gaps and answers per exercise', () {
      final t = WorkoutTemplate(
        name: 'Pull',
        exerciseIds: [4, 5, 6],
        setCounts: [3, null, 2],
        sortOrder: 1,
        createdDate: DateTime(2026, 1, 1),
      );
      final map = t.toMap();
      expect(map['setCounts'], '3,,2');
      final back = WorkoutTemplate.fromMap(map);
      expect(back.setCounts, [3, null, 2]);
      expect(back.sortOrder, 1);
      expect(back.setCountFor(4), 3);
      expect(back.setCountFor(5), isNull);
      expect(back.setCountFor(6), 2);
      expect(back.setCountFor(99), isNull);
    });

    test('a short or missing column reads as null for the rest', () {
      final back = WorkoutTemplate.fromMap({
        'name': 'Pull',
        'exerciseIds': '4,5,6',
        'setCounts': '3',
        'createdDate': DateTime(2026, 1, 1).toIso8601String(),
      });
      expect(back.setCounts, [3, null, null]);
    });
  });

  test('an unreadable entry goes with its own group and set count', () {
    final back = WorkoutTemplate.fromMap({
      'name': 'Pull',
      'exerciseIds': '4,x, 5,6',
      'exerciseGroupIds': ',9,5,5',
      'setCounts': '3,1,4,',
      'createdDate': DateTime(2026, 1, 1).toIso8601String(),
    });
    expect(back.exerciseIds, [4, 5, 6]);
    expect(back.exerciseGroupIds, [null, 5, 5]);
    expect(back.setCounts, [3, 4, null]);
  });

  test('a group column shorter than the exercises is filled up', () {
    final back = WorkoutTemplate.fromMap({
      'name': 'Pull',
      'exerciseIds': '4,5,6',
      'exerciseGroupIds': '4,4',
      'createdDate': DateTime(2026, 1, 1).toIso8601String(),
    });
    expect(back.exerciseGroupIds, [4, 4, null]);
  });
}
