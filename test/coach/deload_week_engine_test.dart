// The engine inside and after a deload week across lifts (docs/COACH.md
// § 13): every suggestion becomes the deload while the week runs, light
// sessions in it are deloads (never "the new normal"), and afterwards a lift
// that was stalled restarts a step lower while the others pick up where they
// were. Plus the light-session dates the week detector reads.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';

final _day0 = DateTime(2026, 7, 1);

DateTime _d(int day) => _day0.add(Duration(days: day));

CoachExposure _ex(int day, List<(double, int)> sets) => CoachExposure(
  date: _d(day),
  sets: [for (final (w, r) in sets) CoachSet(weightKg: w, reps: r)],
);

/// Weekly, 85 → 87.5 → 90 kg with the top set at 8: progressing.
final _climb = [
  _ex(0, [(85, 8), (85, 7)]),
  _ex(7, [(87.5, 8), (87.5, 7)]),
  _ex(14, [(90, 8), (90, 7)]),
];

/// Ten flat weekly sessions at 90 kg: stalled (days 0–63).
final _stalled = [
  for (var i = 0; i < 10; i++) _ex(7 * i, [(90, 8), (90, 6)]),
];

const _engine = ProgressionEngine();

CoachReport _analyze(
  List<CoachExposure> history,
  int nowDay, [
  List<DeloadWindow> weeks = const [],
]) => _engine.analyze(
  history,
  now: _d(nowDay).add(const Duration(hours: 18)),
  unit: 'kg',
  deloadWeeks: weeks,
);

void main() {
  final week = DeloadWindow(_d(17), _d(24));

  test('without deload weeks nothing changes', () {
    final plain = _analyze(_climb, 17);
    final empty = _analyze(_climb, 17, const []);
    expect(empty.status, plain.status);
    expect(empty.suggestion!.weight, plain.suggestion!.weight);
    expect(plain.status, CoachStatus.progressing);
  });

  test('a week that has started: the suggestion is the deload', () {
    final r = _analyze(_climb, 17, [week]);
    expect(r.status, CoachStatus.deloading);
    expect(r.suggestion!.action, CoachAction.deload);
    expect(r.suggestion!.weight, lessThanOrEqualTo(90 * 0.9));
    expect(r.suggestion!.repsMin, r.range.lo);
    expect(r.suggestion!.repsMax, r.range.lo);
    final reason = r.suggestion!.reasons.single;
    expect(reason.code, CoachReasonCode.deloadWeek);
    // Day 1 of 7: 6 days left after today (last day is 0).
    expect(reason.days, 6);
    expect(reason.weight, 90);
    expect(r.deload, isNull);
  });

  test('a week not started yet, or over with no light session, is inert', () {
    expect(_analyze(_climb, 16, [week]).status, CoachStatus.progressing);
    expect(_analyze(_climb, 24, [week]).status, CoachStatus.progressing);
  });

  test('a light session inside the week keeps the deload going', () {
    final history = [
      ..._climb,
      _ex(18, [(80, 6), (80, 6)]),
    ];
    final r = _analyze(history, 20, [week]);
    expect(r.status, CoachStatus.deloading);
    expect(r.suggestion!.weight, 80);
    expect(r.suggestion!.reasons.single.days, 3);
    // On the last day (day 23 of [17, 24)), days left is 0 ("last day").
    expect(_analyze(history, 23, [week]).suggestion!.reasons.single.days, 0);
  });

  test('after the week a lift that was fine resumes at its weight', () {
    final history = [
      ..._climb,
      _ex(18, [(80, 6), (80, 6)]),
      _ex(21, [(80, 6), (80, 6)]),
    ];
    final r = _analyze(history, 25, [week]);
    expect(r.status, CoachStatus.holding);
    expect(r.suggestion!.action, CoachAction.resume);
    expect(r.suggestion!.weight, 90);
    expect(r.suggestion!.reasons.single.code, CoachReasonCode.deloadWeekDone);

    // Without the week, two light sessions in a row are the new normal.
    final plain = _analyze(history, 25);
    expect(plain.suggestion!.weight, lessThan(90));
  });

  test('after the week a stalled lift restarts a step lower', () {
    final stalledWeek = DeloadWindow(_d(65), _d(72));
    expect(_analyze(_stalled, 64).status, CoachStatus.stalled);
    final history = [
      ..._stalled,
      _ex(66, [(80, 6), (80, 6)]),
    ];
    final r = _analyze(history, 73, [stalledWeek]);
    expect(r.suggestion!.action, CoachAction.resume);
    expect(r.suggestion!.weight, lessThan(90));
    expect(r.suggestion!.reasons.single.code, CoachReasonCode.deloadDone);
  });

  test('a lift resuming after its own deload joins a running week', () {
    // Its own one-session deload on day 66, then a week starts on day 70:
    // it would resume now, but deloads with the other lifts instead.
    final history = [
      ..._stalled,
      _ex(66, [(80, 6), (80, 6)]),
    ];
    expect(_analyze(history, 70).suggestion!.action, CoachAction.resume);
    final r = _analyze(history, 70, [DeloadWindow(_d(70), _d(77))]);
    expect(r.status, CoachStatus.deloading);
    expect(r.suggestion!.action, CoachAction.deload);
    expect(r.suggestion!.reasons.single.code, CoachReasonCode.deloadWeek);
    expect(r.suggestion!.weight, lessThan(85));
  });

  test('a deload week replaces the welcome-back cut', () {
    // 30 days off, then the week starts: one deload, not a deload plus a
    // layoff cut.
    final late = DeloadWindow(_d(44), _d(51));
    final r = _analyze(_climb, 44, [late]);
    expect(r.suggestion!.reasons.map((x) => x.code), [
      CoachReasonCode.deloadWeek,
    ]);
  });

  group('light session dates', () {
    test('a light session after steady training counts', () {
      final history = [
        for (var i = 0; i < 4; i++) _ex(7 * i, [(90, 8)]),
        _ex(28, [(80, 8)]),
      ];
      expect(_engine.lightSessionDates(history), [_d(28)]);
    });

    test('ramping back after a break does not', () {
      final history = [
        for (var i = 0; i < 4; i++) _ex(7 * i, [(90, 8)]),
        _ex(55, [(75, 8)]), // 34 days off
        _ex(58, [(80, 8)]),
        _ex(62, [(82.5, 8)]),
      ];
      expect(_engine.lightSessionDates(history), isEmpty);
    });
  });
}
