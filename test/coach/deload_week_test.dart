// The deload-week planner (docs/COACH.md § 13): main lifts, the
// recommendation and its cooldown, detecting past deload weeks, merging
// planned and detected weeks.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/today_plan.dart';

const _planner = DeloadWeekPlanner();
final _now = DateTime(2026, 12, 11, 18);

TrainedSession _s(int month, int day, List<int> ids) => TrainedSession(
  date: DateTime(2026, month, day, 18),
  name: null,
  workingSets: {for (final id in ids) id: 3},
);

void main() {
  test('main lifts: most trained, then most recent, unsupported out', () {
    final sessions = [
      _s(12, 1, [1, 2, 3, 9]),
      _s(12, 3, [1, 2, 4, 9]),
      _s(12, 5, [1, 5, 6, 7, 9]),
      _s(12, 8, [8, 3]),
    ];
    // 9 is a timed plank: not steered.
    final main = _planner.mainLifts(sessions, (id) => id != 9);
    expect(main, [1, 3, 2, 8, 5, 6]); // 3 beats 2 on recency; 4 and 7 out
  });

  group('recommendation', () {
    final main = [1, 2, 3, 4, 5, 6];
    Map<int, CoachStatus?> statuses(List<int> stalled) => {
      for (final id in main)
        id: stalled.contains(id) ? CoachStatus.stalled : CoachStatus.holding,
    };

    test('three stalled main lifts call for a deload week', () {
      final advice = _planner.recommend(
        mainLifts: main,
        statuses: statuses([2, 5, 6]),
        weeks: const [],
        now: _now,
      );
      expect(advice!.stalledLifts, [2, 5, 6]);
      expect(advice.mainLifts, 6);
    });

    test('two are not enough; loading reports do not count', () {
      expect(
        _planner.recommend(
          mainLifts: main,
          statuses: {
            ...statuses([2, 5]),
            6: null,
          },
          weeks: const [],
          now: _now,
        ),
        isNull,
      );
    });

    test('nothing during a deload week or within 4 weeks after one', () {
      for (final (start, expected) in [
        (DateTime(2026, 12, 8), false), // running
        (DateTime(2026, 11, 10), false), // ended 24 days ago
        (DateTime(2026, 11, 1), true), // ended 33 days ago
        (DateTime(2026, 12, 14), true), // planned for later: no effect
      ]) {
        final advice = _planner.recommend(
          mainLifts: main,
          statuses: statuses([1, 2, 3]),
          weeks: [_planner.startingOn(start)],
          now: _now,
        );
        expect(advice != null, expected, reason: '$start');
      }
    });

    test('a week called off within two days holds nothing back', () {
      for (final (days, expected) in [(0, true), (2, true), (3, false)]) {
        final start = DateTime(2026, 11, 24);
        final advice = _planner.recommend(
          mainLifts: main,
          statuses: statuses([1, 2, 3]),
          weeks: [DeloadWindow(start, DateTime(2026, 11, 24 + days))],
          now: _now,
        );
        expect(advice != null, expected, reason: '$days days');
      }
    });
  });

  group('detecting past deload weeks', () {
    DateTime d(int month, int day) => DateTime(2026, month, day, 18);

    test('three of five lifts light in one week', () {
      final weeks = _planner.detect(
        lightDates: {
          1: [d(11, 24)],
          2: [d(11, 25)],
          3: [d(11, 27)],
          4: [d(10, 6)], // alone in its week
        },
        sessionDates: {
          for (final id in [1, 2, 3, 4, 5]) id: [d(11, 24), d(10, 6)],
        },
      );
      expect(weeks, [
        DeloadWindow(DateTime(2026, 11, 23), DateTime(2026, 11, 30)),
      ]);
    });

    test('three light lifts among many trained is not a deload week', () {
      final weeks = _planner.detect(
        lightDates: {
          1: [d(11, 24)],
          2: [d(11, 24)],
          3: [d(11, 24)],
        },
        sessionDates: {
          for (var id = 1; id <= 10; id++) id: [d(11, 24)],
        },
      );
      expect(weeks, isEmpty);
    });
  });

  test('merge keeps planned weeks over overlapping detected ones', () {
    final planned = _planner.startingOn(DateTime(2026, 11, 26));
    final overlapping = DeloadWindow(
      DateTime(2026, 11, 23),
      DateTime(2026, 11, 30),
    );
    final older = DeloadWindow(DateTime(2026, 9, 7), DateTime(2026, 9, 14));
    expect(_planner.merge([planned], [overlapping, older]), [older, planned]);
    expect(
      _planner.active([older, planned], DateTime(2026, 12, 2, 9)),
      planned,
    );
    expect(_planner.active([older, planned], DateTime(2026, 12, 3, 9)), isNull);
  });
}
