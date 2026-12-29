// The weekly review's pure rules (docs/COACH.md § 12): week boundaries, the
// usual from trained weeks only, the suggestions and their actions, merging,
// dismissals and the cap. Today is Friday 11 Dec 2026; the week starts on
// Monday 7 Dec.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/deload_week.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/weekly_review.dart';

final _now = DateTime(2026, 12, 11, 18);

const _muscles = {
  1: ['Chest'],
  2: ['Triceps'],
  3: ['Back'],
  4: ['Biceps'],
  5: <String>[],
};

var _nextId = 1;

TrainedSession _s(int month, int day, Map<int, int> sets, {String? name}) =>
    TrainedSession(
      date: DateTime(2026, month, day, 18),
      name: name,
      workingSets: sets,
      workoutId: _nextId++,
    );

TrainedSession _push(int month, int day) => _s(month, day, {1: 8, 2: 6});
TrainedSession _pull(int month, int day) => _s(month, day, {3: 8, 4: 6});

/// Push on Monday and Thursday, Pull on Tuesday and Friday, in each of the
/// four weeks before this one: usual 4 sessions, 16 chest/back sets and 12
/// triceps/biceps sets a week.
List<TrainedSession> _fourWeeks() => [
  for (final monday in [
    DateTime(2026, 11, 9),
    DateTime(2026, 11, 16),
    DateTime(2026, 11, 23),
    DateTime(2026, 11, 30),
  ]) ...[
    _push(monday.month, monday.day),
    _pull(monday.month, monday.day + 1),
    _push(monday.month, monday.day + 3),
    _pull(monday.month, monday.day + 4),
  ],
];

WeeklyReview _review(
  List<TrainedSession> sessions, {
  DateTime? now,
  List<WeekRecord> records = const [],
  List<DeloadCandidate> deloads = const [],
  int? nextTemplateId,
  Set<String> dismissed = const {},
  int firstWeekday = DateTime.monday,
  List<DeloadWindow> deloadWeeks = const [],
}) => const WeeklyReviewer().review(
  sessions: sessions,
  muscleGroups: _muscles,
  now: now ?? _now,
  records: records,
  deloads: deloads,
  nextTemplateId: nextTemplateId,
  dismissed: dismissed,
  firstWeekday: firstWeekday,
  deloadWeeks: deloadWeeks,
);

void main() {
  test('the week starts on Monday; today counts as elapsed', () {
    final r = _review([_pull(12, 6), _pull(12, 7)]);
    expect(r.weekStart, DateTime(2026, 12, 7));
    expect(r.daysElapsed, 5);
    expect(r.daysLeft, 3);
    expect(r.sessions, 1); // Sunday 6 Dec belongs to last week

    final sunday = _review([_pull(12, 6)], firstWeekday: DateTime.sunday);
    expect(sunday.weekStart, DateTime(2026, 12, 6));
    expect(sunday.sessions, 1);
  });

  test('the usual counts trained weeks only, so a break week is ignored', () {
    final sessions = _fourWeeks()
      ..removeWhere((s) => s.date.month == 11 && s.date.day ~/ 7 == 2);
    // Week of 16 Nov removed: three trained weeks of 4 sessions each.
    final r = _review(sessions);
    expect(r.trainedWeeks, 3);
    expect(r.usualSessions, 4);
    final chest = r.groups.firstWhere((g) => g.group == 'Chest');
    expect(chest.usual, 16);
    expect(chest.sets, 0);
  });

  test('without two trained weeks there is no usual and no nudge', () {
    final r = _review([_push(11, 30), _pull(12, 1)]);
    expect(r.trainedWeeks, 1);
    expect(r.usualSessions, isNull);
    expect(r.groups.every((g) => g.usual == null), isTrue);
    expect(r.suggestions, isEmpty);
  });

  test('a group behind its pace: repeat the latest workout that trains it', () {
    final sessions = [..._fourWeeks(), _pull(12, 8), _pull(12, 10)];
    final r = _review(sessions);
    final s = r.suggestions.single;
    expect(s.kind, ReviewSuggestionKind.volumeBehind);
    expect(s.action, ReviewActionKind.repeatWorkout);
    expect(s.group, 'Chest'); // 16 usual beats Triceps' 12 on a tie
    expect(s.alsoGroups, ['Triceps']); // the same Push workout trains it
    expect(s.dismissKeys, ['volume:Chest', 'volume:Triceps']);
    expect(s.sets, 0);
    expect(s.workoutDate, DateTime(2026, 12, 3, 18)); // last Push
    expect(r.volumeGaps['Chest'], closeTo(5 / 7, 1e-9));
    expect(r.volumeGaps['Back'], 0);
  });

  test('a group behind whose last workout came from a template starts that '
      'template (plan 4 T3)', () {
    final weeks = _fourWeeks();
    final lastPush = weeks.lastWhere((s) => s.workingSets.containsKey(1));
    weeks[weeks.indexOf(lastPush)] = TrainedSession(
      date: lastPush.date,
      name: 'Push',
      workingSets: lastPush.workingSets,
      workoutId: lastPush.workoutId,
      templateId: 42,
    );
    final sessions = [...weeks, _pull(12, 8), _pull(12, 10)];

    final fromTemplate = const WeeklyReviewer().review(
      sessions: sessions,
      muscleGroups: _muscles,
      now: _now,
      templateIds: {42},
    );
    final s = fromTemplate.suggestions.single;
    expect(s.action, ReviewActionKind.startTemplate);
    expect(s.templateId, 42);
    expect(s.alsoGroups, ['Triceps']);

    // A deleted template: repeat the workout, as before.
    final deleted = const WeeklyReviewer().review(
      sessions: sessions,
      muscleGroups: _muscles,
      now: _now,
      templateIds: {7},
    );
    expect(deleted.suggestions.single.action, ReviewActionKind.repeatWorkout);
    expect(deleted.suggestions.single.templateId, isNull);
  });

  test('two groups from two workouts of one template are one nudge', () {
    // Chest last in one Push, Triceps in a later one, both from template 42.
    TrainedSession push(DateTime day, Map<int, int> sets) => TrainedSession(
      date: day,
      name: 'Push',
      workingSets: sets,
      workoutId: _nextId++,
      templateId: 42,
    );
    final sessions = [
      for (final s in _fourWeeks())
        if (s.workingSets.containsKey(1))
          push(s.date, s.date.weekday == DateTime.monday ? {1: 16} : {2: 12})
        else
          s,
      _pull(12, 8),
      _pull(12, 10),
    ];
    final r = const WeeklyReviewer().review(
      sessions: sessions,
      muscleGroups: _muscles,
      now: _now,
      templateIds: {42},
    );
    final s = r.suggestions.single;
    expect(s.templateId, 42);
    expect([s.group, ...s.alsoGroups], unorderedEquals(['Chest', 'Triceps']));
  });

  test('on Monday nothing is behind yet', () {
    final r = _review(_fourWeeks(), now: DateTime(2026, 12, 7, 9));
    expect(r.daysElapsed, 1);
    expect(r.suggestions, isEmpty);
  });

  test('a small gap is not a nudge', () {
    // Wednesday evening, Push done and a short Pull: Back has 4 of a 16
    // usual against a pace of 6.9, inside the margin.
    final r = _review([
      ..._fourWeeks(),
      _push(12, 7),
      _s(12, 8, {3: 4, 4: 3}),
    ], now: DateTime(2026, 12, 9, 20));
    expect(r.daysElapsed, 3);
    expect(r.suggestions, isEmpty);
  });

  test('sessions behind with volume on pace: start the next template', () {
    // One long workout covered every group, but it's one of 4 sessions.
    final sessions = [
      ..._fourWeeks(),
      _s(12, 9, {1: 16, 2: 12, 3: 16, 4: 12}),
    ];
    final withTemplate = _review(sessions, nextTemplateId: 42);
    final s = withTemplate.suggestions.single;
    expect(s.kind, ReviewSuggestionKind.sessionsBehind);
    expect(s.action, ReviewActionKind.startTemplate);
    expect(s.templateId, 42);
    expect(s.sessions, 1);
    expect(s.usual, 4);
    expect(s.daysLeft, 3);

    final without = _review(sessions).suggestions.single;
    expect(without.action, ReviewActionKind.repeatWorkout);
    expect(without.workoutDate, DateTime(2026, 12, 9, 18));
  });

  test('dismissed suggestions stay hidden and nothing replaces them', () {
    final sessions = [..._fourWeeks(), _pull(12, 8)];
    final r = _review(sessions, dismissed: {'volume:Chest'});
    // Triceps is still behind, on its own now.
    expect(r.suggestions.single.group, 'Triceps');
    expect(r.suggestions.single.alsoGroups, isEmpty);

    final none = _review(
      sessions,
      dismissed: {'volume:Chest', 'volume:Triceps'},
    );
    // No sessions nudge either: the volume gap was the same news.
    expect(none.suggestions, isEmpty);
  });

  test('deload nudge names the lift stalled longest; ranked and capped', () {
    final sessions = [
      ..._fourWeeks(),
      // Nothing this week, and Back's last workout is a different one, so
      // the gaps don't merge into one.
      _s(12, 5, {3: 8, 4: 6}),
    ];
    final r = _review(
      sessions,
      deloads: const [
        DeloadCandidate(exerciseId: 7, stalledSessions: 4),
        DeloadCandidate(exerciseId: 9, stalledSessions: 6),
      ],
    );
    expect(r.suggestions.length, WeeklyReviewer.maxSuggestions);
    expect(r.suggestions.map((s) => s.kind), [
      ReviewSuggestionKind.volumeBehind,
      ReviewSuggestionKind.volumeBehind,
      ReviewSuggestionKind.deloadDue,
    ]);
    final deload = r.suggestions.last;
    expect(deload.exerciseId, 9);
    expect(deload.count, 2);
    expect(deload.action, ReviewActionKind.openExercise);
  });

  test('records: only this week', () {
    final r = _review(
      _fourWeeks(),
      records: [
        WeekRecord(
          date: DateTime(2026, 12, 4),
          exerciseId: 1,
          weightKg: 90,
          reps: 8,
        ),
        WeekRecord(
          date: DateTime(2026, 12, 8),
          exerciseId: 1,
          weightKg: 92.5,
          reps: 8,
        ),
      ],
    );
    expect(r.records.single.weightKg, 92.5);
  });

  test('untagged exercises count as sessions, not as a group', () {
    final r = _review([
      _s(12, 8, {5: 3}),
    ]);
    expect(r.sessions, 1);
    expect(r.groups, isEmpty);
  });

  test("the volume gap tips the next workout's tie", () {
    const push = PlanTemplate(id: 1, name: 'Push', exerciseIds: [1, 2]);
    const pull = PlanTemplate(id: 2, name: 'Pull', exerciseIds: [3, 4]);
    final sessions = [_push(12, 3), _pull(12, 3)];
    NextWorkoutPick? pick(Map<String, double> gaps) =>
        const TodayPlanner().pick(
          templates: [push, pull],
          sessions: sessions,
          muscleGroups: _muscles,
          now: _now,
          volumeGaps: gaps,
        );
    expect(pick(const {})!.templateId, push.id); // listed first
    expect(pick(const {'Back': 1, 'Biceps': 0.5})!.templateId, pull.id);
  });

  group('deload weeks', () {
    DeloadWindow week(int month, int day) =>
        const DeloadWeekPlanner().startingOn(DateTime(2026, month, day));

    /// [_fourWeeks] with the week of 23 Nov at half the sets and half the
    /// workouts.
    List<TrainedSession> withLightWeek() => [
      for (final s in _fourWeeks())
        if (s.date.month != 11 || s.date.day < 23 || s.date.day > 29) s,
      _s(11, 23, {1: 4, 2: 3}),
      _s(11, 24, {3: 4, 4: 3}),
    ];
    double? chest(WeeklyReview r) =>
        r.groups.firstWhere((g) => g.group == 'Chest').usual;

    test('are left out of the usual', () {
      final counted = _review(withLightWeek());
      expect(chest(counted), 13);
      expect(counted.usualSessions, 3.5);
      expect(counted.deloadWeeksLeftOut, 0);

      final r = _review(withLightWeek(), deloadWeeks: [week(11, 23)]);
      expect(chest(r), 16);
      expect(r.usualSessions, 4);
      expect(r.trainedWeeks, 3);
      expect(r.deloadWeeksLeftOut, 1);
    });

    test('an older week takes their place', () {
      final r = _review(
        [_push(11, 2), ...withLightWeek()],
        deloadWeeks: [week(11, 23)],
      );
      expect(r.trainedWeeks, 4);
      expect(chest(r), (3 * 16 + 8) / 4);
      // Without a deload week the usual never looks that far back.
      expect(_review([_push(11, 2), ..._fourWeeks()]).trainedWeeks, 4);
      expect(chest(_review([_push(11, 2), ..._fourWeeks()])), 16);
    });

    test('one from the middle of a week takes out a single week', () {
      // Thursday 26 Nov to Wednesday 2 Dec: four days of the first week,
      // three of the second.
      final r = _review(_fourWeeks(), deloadWeeks: [week(11, 26)]);
      expect(r.trainedWeeks, 3);
      expect(r.deloadWeeksLeftOut, 1);
    });

    test('without two other trained weeks there is no usual', () {
      final r = _review(
        [_push(11, 24), _push(12, 1)],
        deloadWeeks: [week(11, 23)],
      );
      expect(r.usualSessions, isNull);
      expect(r.deloadWeeksLeftOut, 1);
      expect(r.suggestions, isEmpty);
    });

    test('one nobody trained in is not mentioned', () {
      final r = _review(
        [
          for (final s in _fourWeeks())
            if (s.date.month != 11 || s.date.day < 23 || s.date.day > 29) s,
        ],
        deloadWeeks: [week(11, 23)],
      );
      expect(r.deloadWeeksLeftOut, 0);
      expect(r.usualSessions, 4);
    });

    test('their workouts are only repeated when nothing else fits', () {
      final sessions = _fourWeeks();
      final before = sessions.lastWhere(
        (s) => s.workingSets.containsKey(1) && s.date.day == 26,
      );
      final r = _review(sessions, deloadWeeks: [week(11, 30)]);
      final nudge = r.suggestions.firstWhere((s) => s.group == 'Chest');
      expect(nudge.workoutId, before.workoutId);
    });
  });

  group('a group trained on one day a week', () {
    /// Back on Thursdays, chest on Mondays.
    List<TrainedSession> thursdays() => [
      for (final monday in [9, 16, 23, 30]) ...[
        _s(11, monday, {1: 12}),
        _s(11, monday + 3, {3: 12}),
      ],
      _s(12, 7, {1: 12}),
    ];
    Iterable<String?> behind(List<TrainedSession> sessions, int day) => _review(
      sessions,
      now: DateTime(2026, 12, day, 9),
    ).suggestions.where((s) => s.group != null).map((s) => s.group);

    test('is not behind before that day', () {
      expect(behind(thursdays(), 9), isEmpty); // Wednesday
      expect(behind(thursdays(), 10), ['Back']); // Thursday
      expect(behind(thursdays(), 13), ['Back']);
    });

    test('its gap still counts toward the next workout', () {
      final r = _review(thursdays(), now: DateTime(2026, 12, 9, 9));
      expect(r.volumeGaps['Back'], closeTo(3 / 7, 1e-9));
    });

    test('trained twice in any week, the pace decides again', () {
      final sessions = [
        ...thursdays(),
        _s(11, 24, {3: 4}),
      ];
      expect(behind(sessions, 9), ['Back']);
    });
  });
}
