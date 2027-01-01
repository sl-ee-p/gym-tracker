// `dart run tool/coach_backtest.dart --own <backup.json> <report.md>`: what
// the coach asks on the lifts that have a rep range of the lifter's own
// (docs/COACH.md § 21), beside what it would ask without one, for every
// workout from the sessions before it.
//
// The report holds personal training data: write it outside the repository.
import 'dart:io';

import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';

import 'backtest_data.dart';

void runOwnBacktest(List<String> args) {
  if (args.length < 2) {
    stderr.writeln(
      'usage: dart run tool/coach_backtest.dart --own <backup.json> '
      '<report.md>',
    );
    exit(64);
  }
  final data = BacktestData.load(args[0]);
  final bodyWeights = data.bodyWeights;
  final lifts = [
    for (final e in data.exercises.values)
      if (e.ownReps != null && e.exposures.length > 1) e,
  ]..sort((a, b) => a.name.compareTo(b.name));
  if (lifts.isEmpty) {
    stderr.writeln('No exercise of ${args[0]} has a rep range of its own.');
    exit(1);
  }

  const engine = ProgressionEngine();
  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  String kg(double v) => v.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
  String ask(CoachSuggestion s) =>
      '${s.action.name} ${kg(s.weight)}×'
      '${s.repsMin == s.repsMax ? s.repsMin : '${s.repsMin}–${s.repsMax}'}';

  final rows = StringBuffer();
  final summary = StringBuffer();
  for (final e in lifts) {
    final own = RepRange.chosen(e.ownReps!, bothSides: e.repsBothSides);
    var targets = 0, moved = 0, inside = 0;
    final table = StringBuffer();
    for (var i = 1; i < e.exposures.length; i++) {
      final x = e.exposures[i];
      final history = e.exposures.sublist(0, i);
      CoachSuggestion? plan(OwnReps? ownReps) {
        final load = BodyLoad.of(
          e.loadType,
          history: history,
          bodyWeightKg: BodyLoad.bodyWeightAt(x.date, bodyWeights),
          unit: 'kg',
          config: engine.config,
          ownReps: ownReps,
        );
        final made = engine.analyze(
          load?.historyToEngine(history) ?? history,
          now: x.date,
          unit: 'kg',
          equipment: load?.equipment ?? e.equipment,
          deloadWeeks: data.plannedDeloadWeeks,
          repsBothSides: e.repsBothSides,
          ownReps: ownReps,
        );
        return (load?.reportToLogged(made) ?? made).suggestion;
      }

      final without = plan(null), chosen = plan(e.ownReps);
      if (without == null || chosen == null) continue;
      targets++;
      if (ask(without) != ask(chosen)) moved++;
      if (chosen.repsMin >= own.lo && chosen.repsMax <= own.hi) inside++;
      table.writeln(
        '| ${day(x.date)} | '
        '${kg(history.last.sets.first.weightKg)}×'
        '${history.last.sets.first.reps} | '
        '${ask(without)} | ${ask(chosen)} |',
      );
    }
    summary.writeln(
      '| ${e.name} | ${own.lo}–${own.hi} | $targets | $moved | $inside |',
    );
    rows
      ..writeln()
      ..writeln('## ${e.name} (${e.loadType.name}), ${own.lo}–${own.hi}')
      ..writeln()
      ..writeln('| Date | Last first set | Without | With |')
      ..writeln('|---|---|---|---|')
      ..write(table);
  }

  final out = StringBuffer()
    ..writeln("# Coach backtest: rep ranges of the lifter's own")
    ..writeln()
    ..writeln('Engine version: $engineVersion.')
    ..writeln()
    ..writeln(
      'Backup: `${args[0].split('/').last}`. Weights in kg: added load for a '
      'bodyweight lift, assistance for an assisted one. The lifter never saw '
      'these targets, so what was lifted follows no range.',
    )
    ..writeln()
    ..writeln('| Lift | Range | Targets | Moved | Inside it |')
    ..writeln('|---|---|---|---|---|')
    ..write(summary)
    ..write(rows);
  File(args[1]).writeAsStringSync('$out');
  stdout.writeln('Wrote ${args[1]} (${lifts.length} lifts).');
}
