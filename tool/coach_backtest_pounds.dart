// `dart run tool/coach_backtest.dart --pounds <backup.json> <report.md>`:
// what the coach asks of a lifter who went over from kilograms to pounds
// (docs/COACH.md § 5). Every target from the first workout in pounds on, made
// from the sessions before it, has to be a weight that pounds can load, and
// one that repeats a weight at most half a step from it.
//
// The report holds personal training data: write it outside the repository.
import 'dart:io';
import 'dart:math' as math;

import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/load_grid.dart';
import 'package:gym_app/coach/progression_engine.dart';

import 'backtest_data.dart';

void runPoundsBacktest(List<String> args) {
  if (args.length < 2) {
    stderr.writeln(
      'usage: dart run tool/coach_backtest.dart --pounds <backup.json> '
      '<report.md>',
    );
    exit(64);
  }
  final data = BacktestData.load(args[0]);
  final bodyWeights = data.bodyWeights;
  bool inPounds(CoachExposure x) =>
      x.sets.any((s) => LoadGrid.loggedInPounds(s.weightKg));
  final lifts = [
    for (final e in data.exercises.values)
      if (e.exposures.any(inPounds)) e,
  ]..sort((a, b) => a.name.compareTo(b.name));
  if (lifts.isEmpty) {
    stderr.writeln('No set of ${args[0]} was logged in pounds.');
    exit(1);
  }
  final from = lifts
      .map((e) => e.exposures.firstWhere(inPounds).date)
      .reduce((a, b) => a.isBefore(b) ? a : b);

  const engine = ProgressionEngine();
  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  String lb(double v) => v.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
  double shown(double kg) => (kg * coachLbsPerKg * 100).roundToDouble() / 100;

  final rows = StringBuffer();
  var targets = 0, loadable = 0, held = 0, exact = 0, repsHit = 0;
  var furthest = 0.0;
  for (final e in lifts) {
    rows
      ..writeln()
      ..writeln('## ${e.name} (${e.loadType.name})')
      ..writeln()
      ..writeln('| Date | Last top set | Target | Step | Lifted |')
      ..writeln('|---|---|---|---|---|');
    for (var i = 1; i < e.exposures.length; i++) {
      final x = e.exposures[i];
      if (x.date.isBefore(from)) continue;
      final history = e.exposures.sublist(0, i);
      final load = BodyLoad.of(
        e.loadType,
        history: history,
        bodyWeightKg: BodyLoad.bodyWeightAt(x.date, bodyWeights),
        unit: 'lbs',
        config: engine.config,
      );
      final made = engine.analyze(
        load?.historyToEngine(history) ?? history,
        now: x.date,
        unit: 'lbs',
        equipment: load?.equipment ?? e.equipment,
        deloadWeeks: data.plannedDeloadWeeks,
        repsBothSides: e.repsBothSides,
      );
      final report = load?.reportToLogged(made) ?? made;
      final s = report.suggestion;
      if (s == null) continue;
      targets++;
      if ((s.weight * 4 - (s.weight * 4).round()).abs() < 1e-9) loadable++;
      final last = history.last;
      final top = last.sets.reduce(
        (a, b) => _harder(b.weightKg, a.weightKg, e.loadType) ? b : a,
      );
      if (s.action == CoachAction.repeat || s.action == CoachAction.addReps) {
        final basis = report.basisWorkoutId == last.workoutSessionId;
        if (basis) {
          held++;
          furthest = math.max(
            furthest,
            (s.weight - shown(top.weightKg)).abs() / report.step,
          );
        }
      }
      final lifted = x.sets.first;
      if ((s.weight - shown(lifted.weightKg)).abs() < 0.02) {
        exact++;
        if (lifted.reps >= s.repsMin - 1 && lifted.reps <= s.repsMax + 1) {
          repsHit++;
        }
      }
      rows.writeln(
        '| ${day(x.date)} | ${lb(shown(top.weightKg))}×${top.reps} | '
        '${s.action.name} ${lb(s.weight)}×'
        '${s.repsMin == s.repsMax ? s.repsMin : '${s.repsMin}–${s.repsMax}'} | '
        '${lb(report.step)} | '
        '${lb(shown(lifted.weightKg))}×${lifted.reps} |',
      );
    }
  }

  String pct(int n, int d) => d == 0 ? '-' : '${(100 * n / d).round()}%';
  final out = StringBuffer()
    ..writeln('# Coach backtest: from kilograms to pounds')
    ..writeln()
    ..writeln('Engine version: $engineVersion.')
    ..writeln()
    ..writeln(
      'Backup: `${args[0].split('/').last}`, in pounds from ${day(from)}. '
      'Weights are in pounds: added load for a bodyweight lift, assistance '
      'for an assisted one.',
    )
    ..writeln()
    ..writeln(
      '| Targets | Loadable | Weight kept | Furthest from it, in steps | '
      'Weight exact | Reps in target ±1 |',
    )
    ..writeln('|---|---|---|---|---|---|')
    ..writeln(
      '| $targets | $loadable | $held | ${furthest.toStringAsFixed(2)} | '
      '${pct(exact, targets)} | ${pct(repsHit, exact)} |',
    )
    ..write(rows);
  File(args[1]).writeAsStringSync('$out');
  stdout.writeln('Wrote ${args[1]} ($targets targets, $loadable loadable).');
}

bool _harder(double a, double b, LoadType type) =>
    type == LoadType.assisted ? a < b : a > b;
