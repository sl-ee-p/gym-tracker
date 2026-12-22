// The Today hub's pure rules: which template comes next, and the lift
// board's order. See docs/COACH.md § 11.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/today_plan.dart';

final _now = DateTime(2026, 12, 11, 18);

DateTime _daysAgo(int days) => DateTime(2026, 12, 11 - days, 9);

const _push = PlanTemplate(id: 1, name: 'Push', exerciseIds: [10, 11]);
const _pull = PlanTemplate(id: 2, name: 'Pull', exerciseIds: [20, 21]);
const _legs = PlanTemplate(id: 3, name: 'Legs', exerciseIds: [30]);

const _muscles = {
  10: ['Chest', 'Triceps'],
  11: ['Shoulders'],
  20: ['Back'],
  21: ['Biceps'],
  30: ['Quads', 'Glutes'],
};

TrainedSession _session(int daysAgo, String? name, Set<int> ids) =>
    TrainedSession(
      date: _daysAgo(daysAgo),
      name: name,
      workingSets: {for (final id in ids) id: 3},
    );

NextWorkoutPick? _pick(
  List<PlanTemplate> templates,
  List<TrainedSession> sessions,
) => const TodayPlanner().pick(
  templates: templates,
  sessions: sessions,
  muscleGroups: _muscles,
  now: _now,
);

CoachReport _report(
  CoachStatus status, {
  DeloadAdvice? deload,
  List<CoachReason> reasons = const [],
}) => CoachReport(
  status: status,
  range: const RepRange(6, 8, learned: true),
  step: 2.5,
  unit: 'kg',
  exposures: 6,
  deload: deload,
  suggestion: CoachSuggestion(
    action: CoachAction.repeat,
    weight: 50,
    weightKg: 50,
    repsMin: 6,
    repsMax: 8,
    reasons: reasons,
  ),
);

void main() {
  group('next workout', () {
    test('no templates, or only empty ones: no pick', () {
      expect(_pick([], []), isNull);
      expect(
        _pick([const PlanTemplate(id: 9, name: 'Empty', exerciseIds: [])], []),
        isNull,
      );
    });

    test('a push/pull/legs rotation picks the one done longest ago', () {
      final pick = _pick(
        [_push, _pull, _legs],
        [
          _session(1, 'Pull', {20, 21}),
          _session(3, 'Push', {10, 11}),
          _session(5, 'Legs', {30}),
        ],
      );
      expect(pick!.templateId, _legs.id);
      expect(pick.daysSinceDone, 5);
      expect(pick.restDays, 5);
    });

    test('template names match ignoring case and outer spaces', () {
      final pick = _pick(
        [_push, _pull],
        [
          _session(6, '  push ', {10, 11}),
          _session(2, 'PULL', {20, 21}),
        ],
      );
      expect(pick!.templateId, _push.id);
      expect(pick.daysSinceDone, 6);
    });

    test(
      'an unnamed workout with half the exercises counts as the template',
      () {
        const pull = PlanTemplate(
          id: 2,
          name: 'Pull',
          exerciseIds: [20, 21, 22, 23],
        );
        final pick = _pick(
          [pull],
          [
            _session(5, null, {20, 21, 30}), // half of Pull: counts
            _session(1, null, {20, 30, 10}), // one of four: doesn't
            _session(2, 'Legs', {30}),
          ],
        );
        expect(pick!.daysSinceDone, 5);

        // A one-exercise overlap never counts, even on a 2-exercise template.
        final small = _pick(
          [
            const PlanTemplate(id: 3, name: 'Arms', exerciseIds: [20, 21]),
          ],
          [
            _session(1, null, {20}),
          ],
        );
        expect(small!.daysSinceDone, isNull);
      },
    );

    test('of two similar templates only the one started counts as done', () {
      const a = PlanTemplate(id: 1, name: 'Full A', exerciseIds: [10, 20, 30]);
      const b = PlanTemplate(id: 2, name: 'Full B', exerciseIds: [10, 20, 11]);
      TrainedSession from(int daysAgo, PlanTemplate t) => TrainedSession(
        date: _daysAgo(daysAgo),
        name: null,
        workingSets: {for (final id in t.exerciseIds) id: 3},
        templateId: t.id,
      );
      final sessions = [from(5, b), from(1, a)];
      final pick = _pick([a, b], sessions);
      expect(pick!.templateId, 2);
      expect(pick.daysSinceDone, 5);

      // Full A deleted: its workouts go by their exercises again.
      expect(_pick([b], sessions)!.daysSinceDone, 1);
    });

    test('templates outside the rotation only compete when none is used', () {
      // Legs was never done in the window: the rotation is Push and Pull.
      final inRotation = _pick(
        [_push, _pull, _legs],
        [
          _session(4, 'Push', {10, 11}),
          _session(2, 'Pull', {20, 21}),
        ],
      );
      expect(inRotation!.templateId, _push.id);

      // No template used at all: the most rested muscles win.
      final fresh = _pick(
        [_push, _pull, _legs],
        [
          _session(1, 'Free session', {10, 20}),
        ],
      );
      expect(fresh!.templateId, _legs.id);
      expect(fresh.daysSinceDone, isNull);
      expect(fresh.restDays, TodayPlanner.restCapDays);
    });

    test('muscle rest breaks a tie on days since done', () {
      // Both done 4 days ago, but chest was hit yesterday in a free session.
      final pick = _pick(
        [_push, _pull],
        [
          _session(4, 'Push', {10, 11}),
          _session(4, 'Pull', {20, 21}),
          _session(1, 'Extra', {10}),
        ],
      );
      expect(pick!.templateId, _pull.id);
    });

    test('a full tie goes to the template listed first', () {
      final pick = _pick(
        [_pull, _push],
        [
          _session(3, 'Push', {10, 11}),
          _session(3, 'Pull', {20, 21}),
        ],
      );
      expect(pick!.templateId, _pull.id);
    });

    test('exercises without muscle groups still get a pick', () {
      const bare = PlanTemplate(id: 7, name: 'Bare', exerciseIds: [99]);
      final pick = _pick(
        [bare],
        [
          _session(2, 'Bare', {99}),
        ],
      );
      expect(pick!.templateId, bare.id);
      expect(pick.restDays, isNull);
    });
  });

  group('lift board order', () {
    const deload = DeloadAdvice(
      weight: 45,
      weightKg: 45,
      reps: 8,
      sessions: 1,
      trigger: CoachReason(CoachReasonCode.stalled, sessions: 5),
    );

    test('ranks what needs attention first', () {
      final ranks = [
        TodayPlanner.boardRank(_report(CoachStatus.stalled, deload: deload)),
        TodayPlanner.boardRank(_report(CoachStatus.deloading)),
        TodayPlanner.boardRank(_report(CoachStatus.stalled)),
        TodayPlanner.boardRank(
          _report(
            CoachStatus.holding,
            reasons: const [
              CoachReason(CoachReasonCode.welcomeBack, days: 20, percent: 10),
            ],
          ),
        ),
        TodayPlanner.boardRank(_report(CoachStatus.progressing)),
        TodayPlanner.boardRank(_report(CoachStatus.holding)),
        TodayPlanner.boardRank(_report(CoachStatus.baseline)),
      ];
      expect(ranks, [0, 1, 2, 3, 4, 5, 6]);
    });

    test('leaves off lifts the coach cannot steer', () {
      expect(TodayPlanner.boardRank(_report(CoachStatus.noData)), isNull);
      expect(TodayPlanner.boardRank(_report(CoachStatus.unsupported)), isNull);
    });
  });

  test('calendar days ignore the time of day', () {
    expect(
      calendarDaysBetween(DateTime(2026, 3, 28, 23), DateTime(2026, 3, 30, 1)),
      2,
    );
  });

  group('rotation (plan 4 T4)', () {
    NextWorkoutPick? rotate(
      List<PlanTemplate> templates,
      List<TrainedSession> sessions,
    ) => const TodayPlanner().pick(
      templates: templates,
      sessions: sessions,
      muscleGroups: _muscles,
      now: _now,
      rotation: true,
    );

    test('the template after the one done last, wrapping around', () {
      final order = [_push, _pull, _legs];
      expect(rotate(order, [_session(3, 'Push', {10, 11})])!.templateId, 2);
      expect(
        rotate(order, [
          _session(3, 'Push', {10, 11}),
          _session(1, 'Pull', {20, 21}),
        ])!.templateId,
        3,
      );
      // Legs done last: back to the top.
      expect(
        rotate(order, [
          _session(5, 'Pull', {20, 21}),
          _session(2, 'Legs', {30}),
        ])!.templateId,
        1,
      );
    });

    test('follows the list order, not the scores', () {
      // Without rotation, Legs (never done) loses to the rested Push; with
      // it, Pull done last means Legs is next.
      final sessions = [
        _session(9, 'Push', {10, 11}),
        _session(1, 'Pull', {20, 21}),
      ];
      expect(rotate([_push, _pull, _legs], sessions)!.templateId, 3);
      // Reordered: Legs before Pull means Push comes after Pull.
      expect(rotate([_legs, _push, _pull], sessions)!.templateId, 3);
      expect(rotate([_pull, _push, _legs], sessions)!.templateId, 1);
    });

    test('a workout out of order moves the rotation on from there', () {
      // Push, then Legs out of turn: next is the one after Legs.
      final sessions = [
        _session(4, 'Push', {10, 11}),
        _session(1, 'Legs', {30}),
      ];
      expect(rotate([_push, _pull, _legs], sessions)!.templateId, 1);
    });

    test('nothing done yet, or only free workouts: the first template', () {
      expect(rotate([_pull, _push], const [])!.templateId, 2);
      expect(
        rotate([_pull, _push], [_session(1, null, {99})])!.templateId,
        2,
      );
    });

    test('a deleted template in the middle is skipped', () {
      // Pull deleted: the list is Push, Legs.
      final sessions = [_session(2, 'Push', {10, 11})];
      expect(rotate([_push, _legs], sessions)!.templateId, 3);
    });

    test('a workout started from a template counts as that one exactly', () {
      // Named oddly and overlapping Push's exercises, but started from Pull.
      final sessions = [
        TrainedSession(
          date: _daysAgo(1),
          name: 'Monday',
          workingSets: const {10: 3, 11: 3},
          templateId: 2,
        ),
      ];
      expect(rotate([_push, _pull, _legs], sessions)!.templateId, 3);
      // The scored pick also credits the template it was started from,
      // though neither the name nor the exercises match it.
      expect(_pick([_pull], sessions)!.daysSinceDone, 1);
    });
  });
}
