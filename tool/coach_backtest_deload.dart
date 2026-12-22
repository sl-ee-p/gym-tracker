// `dart run tool/coach_backtest.dart --deload <backup.json> <report.md>`:
// the weeks the coach takes for deload weeks (DeloadWeekPlanner.detect over
// the whole backup), with every week that had a light session, so a near
// miss shows too. The report holds personal training data: write it outside
// the repository.
import 'dart:io';

import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';

import 'backtest_data.dart';
import 'coach_replay.dart';

void runDeloadBacktest(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'usage: dart run tool/coach_backtest.dart --deload <backup.json> '
      '<report.md>',
    );
    exit(64);
  }
  final data = BacktestData.load(args[0]);
  final replay = CoachReplay(data);
  final now = data.last;

  DateTime weekOf(DateTime d) =>
      DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));
  Map<DateTime, Set<String>> byWeek(Map<int, List<DateTime>> dates) {
    final weeks = <DateTime, Set<String>>{};
    dates.forEach((id, list) {
      for (final d in list) {
        weeks.putIfAbsent(weekOf(d), () => {}).add(data.exercises[id]!.name);
      }
    });
    return weeks;
  }

  final trained = byWeek(replay.sessionDates(now));
  final light = byWeek(replay.lightDates(now));
  final detected = replay.detectedWeeks(now);
  final planned = data.plannedDeloadWeeks;
  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  bool overlaps(DeloadWindow w, DateTime monday) =>
      w.start.isBefore(DateTime(monday.year, monday.month, monday.day + 7)) &&
      w.end.isAfter(monday);

  final out = StringBuffer()
    ..writeln('# Coach backtest: deload weeks')
    ..writeln()
    ..writeln('Engine version: $engineVersion.')
    ..writeln()
    ..writeln(
      'Backup: `${args[0].split('/').last}`. ${trained.length} trained weeks, '
      '${detected.length} detected, ${planned.length} planned.',
    )
    ..writeln()
    ..writeln('## Weeks with a light session')
    ..writeln()
    ..writeln('| Week | Light | Trained | Share | Detected | Planned | Lifts |')
    ..writeln('|---|---|---|---|---|---|---|');
  for (final week in light.keys.toList()..sort()) {
    final lifts = light[week]!.toList()..sort();
    final of = trained[week]!.length;
    out.writeln(
      '| ${day(week)} | ${lifts.length} | $of '
      '| ${(100 * lifts.length / of).round()}% '
      '| ${detected.any((w) => overlaps(w, week)) ? 'yes' : ''} '
      '| ${planned.any((w) => overlaps(w, week)) ? 'yes' : ''} '
      '| ${lifts.join(', ')} |',
    );
  }
  out
    ..writeln()
    ..writeln('## Deload weeks the coach uses')
    ..writeln()
    ..writeln('| From | Until (excluded) | Source |')
    ..writeln('|---|---|---|');
  for (final w in replay.deloadWeeks(now)) {
    out.writeln(
      '| ${day(w.start)} | ${day(w.end)} '
      '| ${planned.contains(w) ? 'planned' : 'detected'} |',
    );
  }
  File(args[1])
    ..createSync(recursive: true)
    ..writeAsStringSync(out.toString());
  stdout.writeln('Wrote ${args[1]} (${detected.length} weeks detected).');
}
