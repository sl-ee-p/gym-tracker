// The rule that changed with engine version 5 (docs/COACH.md § 18): a
// bodyweight lift never done with added load, back from a break or on a day
// that takes a step off, repeats at body weight. On a light body a small cut
// left part of the step, which came out as "add 2.5 kg".

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';

const _engine = ProgressionEngine();

CoachExposure _ex(int day, int reps) => CoachExposure(
  date: DateTime(2026, 11, 1 + day, 18),
  sets: [for (var i = 0; i < 2; i++) CoachSet(weightKg: 0, reps: reps)],
);

/// The plan [daysOff] days after the last of [history].
CoachSuggestion _plan(
  List<CoachExposure> history, {
  required double bodyWeightKg,
  required int daysOff,
  bool low = false,
}) {
  final load = BodyLoad.of(
    LoadType.bodyweight,
    history: history,
    bodyWeightKg: bodyWeightKg,
    unit: 'kg',
    config: _engine.config,
  )!;
  final effective = load.historyToEngine(history);
  var report = _engine.analyze(
    effective,
    now: history.last.date.add(Duration(days: daysOff)),
    unit: 'kg',
    equipment: load.equipment,
  );
  if (low) {
    report = _engine.withReadiness(
      report,
      ReadinessAdjustment(
        checkIn: ReadinessCheckIn(
          date: history.last.date,
          sleep: 1,
          soreness: 1,
          energy: 1,
        ),
        calibration: const ReadinessCalibration(belief: 1, lowDays: 8),
      ),
      history: effective,
      equipment: load.equipment,
    );
  }
  return load.reportToLogged(report).suggestion!;
}

void main() {
  // The top of the range with reps to spare: two steps are earned.
  final strong = [for (var i = 0; i < 4; i++) _ex(3 * i, 8), _ex(12, 11)];

  for (final kg in [35.0, 40.0, 60.0, 80.0, 110.0]) {
    test('back after three weeks at $kg kg: body weight, fewer reps', () {
      final s = _plan(strong, bodyWeightKg: kg, daysOff: 21);
      expect(s.action, CoachAction.repeat);
      expect((s.weight, s.weightKg), (0, 0));
      expect(s.repsMin, lessThanOrEqualTo(11));
      final back = s.reasons.singleWhere(
        (r) => r.code == CoachReasonCode.welcomeBack,
      );
      // "Start 5% lighter" can't be done at body weight.
      expect(back.percent, isNull);
      expect(back.days, 21);
      expect(
        [for (final r in s.reasons) r.code],
        isNot(contains(CoachReasonCode.hitTopOfRange)),
      );
    });

    test('and so on a low day', () {
      final s = _plan(strong, bodyWeightKg: kg, daysOff: 3, low: true);
      expect((s.action, s.weight), (CoachAction.repeat, 0));
    });
  }

  test('past the most reps asked for, added weight is still the way', () {
    final past = [for (var i = 0; i < 5; i++) _ex(3 * i, 18)];
    final s = _plan(past, bodyWeightKg: 60, daysOff: 3);
    expect(s.action, CoachAction.addWeight);
    expect(s.weight, greaterThan(0));
  });
}
