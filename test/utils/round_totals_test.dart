import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/achievement.dart';
import 'package:gym_app/utils/round_totals.dart';

typedef _Work = ({DateTime date, int sets, double volumeKg});

/// A workout a day from 1 January on, 10 sets and 1,000 kg each.
List<_Work> _days(int count, {int sets = 10, double kg = 1000}) => [
  for (var i = 0; i < count; i++)
    (date: DateTime(2026, 1, 1 + i), sets: sets, volumeKg: kg),
];

List<Achievement> _of(List<_Work> work) =>
    roundTotals(work, inUnit: (kg) => kg);

String _say(Achievement a) =>
    '${a.date.month}/${a.date.day} ${a.workouts ?? '-'} ${a.sets ?? '-'} '
    '${a.volume ?? '-'}';

void main() {
  test('each total belongs to the workout that crossed it, newest first', () {
    expect(_of(_days(25)).map(_say), [
      '1/25 - 250 -',
      '1/25 25 - -',
      '1/10 - - 10000',
      '1/10 - 100 -',
      '1/10 10 - -',
    ]);
    expect(_of(_days(9)), isEmpty);
    expect(_of(const []), isEmpty);
  });

  test('a workout added to the past moves them, a deleted one takes them', () {
    final before = _days(10);
    expect(_of(before.sublist(1)), isEmpty);
    final more = [
      (date: DateTime(2025, 12, 1), sets: 0, volumeKg: 0.0),
      ...before,
    ];
    final workouts = _of(more).firstWhere((each) => each.workouts == 10);
    expect(workouts.date, DateTime(2026, 1, 9));
  });

  test('one long workout can cross several', () {
    final passed = _of(_days(1, sets: 600, kg: 120000));
    expect(passed.map((each) => each.sets).nonNulls, [500, 250, 100]);
    expect(passed.map((each) => each.volume).nonNulls, [100000, 50000, 10000]);
  });

  test('round in the lifter’s own unit, tenths of a kilo or not', () {
    final pounds = roundTotals(_days(5), inUnit: (kg) => kg * 2.20462);
    expect(pounds.single.volume, 10000);
    expect(pounds.single.date, DateTime(2026, 1, 5));
    // 0.8 added up 12,500 times comes to 9999.9999999997.
    final tenths = _of(_days(12500, sets: 0, kg: .8));
    expect(
      tenths.firstWhere((each) => each.volume == 10000).date,
      DateTime(2026, 1, 12500),
    );
  });
}
