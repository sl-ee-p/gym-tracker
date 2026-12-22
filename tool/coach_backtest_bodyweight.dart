// `dart run tool/coach_backtest.dart --bodyweight <backup.json> <report.md>
// [name...]`: replays bodyweight lifts through the coach the way the app
// runs them (docs/COACH.md § 16): effective load on the logged body weight,
// suggestions back in added kg. Each session's plan, made from the sessions
// before it, is compared with what was lifted.
//
// The lifts are the named ones, or else every exercise stored as
// bodyweight or assisted, or else (a backup from before v17) every one
// whose working sets were all logged under 1 kg, read as bodyweight. The
// report holds personal training data: write it outside the repository.
import 'dart:io';

import 'package:gym_app/coach/body_load.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';

import 'backtest_data.dart';

void runBodyweightBacktest(List<String> args) {
  if (args.length < 2) {
    stderr.writeln(
      'usage: dart run tool/coach_backtest.dart --bodyweight <backup.json> '
      '<report.md> [exercise name...]',
    );
    exit(64);
  }
  final data = BacktestData.load(args[0]);
  final names = args.sublist(2).map((n) => n.toLowerCase()).toSet();
  final bodyWeights = data.bodyWeights;

  final lifts = <(BacktestExercise, LoadType)>[];
  for (final e in data.exercises.values) {
    if (e.exposures.isEmpty) continue;
    final placeholder = e.exposures.every(
      (x) => x.sets.every((s) => s.weightKg < BodyLoad.placeholderKg),
    );
    if (names.isNotEmpty) {
      if (!names.contains(e.name.toLowerCase())) continue;
    } else if (e.loadType == LoadType.external && !placeholder) {
      continue;
    }
    lifts.add((
      e,
      e.loadType == LoadType.external ? LoadType.bodyweight : e.loadType,
    ));
  }
  lifts.sort((a, b) => a.$1.name.compareTo(b.$1.name));

  const engine = ProgressionEngine();
  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  String kg(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  String top(CoachSet s) => '${kg(s.weightKg)}×${s.reps}';

  final out = StringBuffer()
    ..writeln('# Coach backtest: bodyweight lifts')
    ..writeln()
    ..writeln('Engine version: $engineVersion.')
    ..writeln()
    ..writeln(
      'Backup: `${args[0].split('/').last}`. Body-weight entries: '
      '${bodyWeights.length}. Weights are **added** kg (assistance for an '
      'assisted lift); the engine ran on body weight ± that.',
    )
    ..writeln();
  var scored = 0, repsHit = 0, repsNear = 0, weightSame = 0;

  for (final (e, type) in lifts) {
    out
      ..writeln('## ${e.name} (${type.name})')
      ..writeln()
      ..writeln('| Date | BW | Last top | Plan | Why | Lifted | Reps |')
      ..writeln('|---|---|---|---|---|---|---|');
    for (var i = 1; i < e.exposures.length; i++) {
      final x = e.exposures[i];
      final history = e.exposures.sublist(0, i);
      final bw = BodyLoad.bodyWeightAt(x.date, bodyWeights);
      if (bw == null) continue;
      final load = BodyLoad.of(
        type,
        history: history,
        bodyWeightKg: bw,
        unit: 'kg',
        config: engine.config,
      )!;
      final report = load.reportToLogged(
        engine.analyze(load.historyToEngine(history), now: x.date, unit: 'kg'),
      );
      final s = report.suggestion;
      final prev = report.lastTopSet;
      final lifted = x.sets.reduce(
        (a, b) =>
            load.engineKg(b.weightKg) > load.engineKg(a.weightKg) ||
                (b.weightKg == a.weightKg && b.reps > a.reps)
            ? b
            : a,
      );
      final actual = CoachSet(
        weightKg: load.loggedKg(load.engineKg(lifted.weightKg)),
        reps: lifted.reps,
      );
      if (s == null || prev == null) {
        out.writeln(
          '| ${day(x.date)} | ${kg(bw)} | - | ${report.status.name} | | '
          '${top(actual)} | |',
        );
        continue;
      }
      scored++;
      final sameWeight = (s.weightKg - actual.weightKg).abs() < 0.01;
      if (sameWeight) weightSame++;
      final hit = sameWeight && actual.reps >= s.repsMin;
      final near = sameWeight && actual.reps >= s.repsMin - 1;
      if (hit) repsHit++;
      if (near) repsNear++;
      final range = s.repsMin == s.repsMax
          ? '${s.repsMin}'
          : '${s.repsMin}–${s.repsMax}';
      out.writeln(
        '| ${day(x.date)} | ${kg(bw)} | ${top(prev)} | '
        '${s.action.name} ${kg(s.weight)}×$range | '
        '${s.reasons.map((r) => r.code.name).join(', ')} | ${top(actual)} | '
        '${!sameWeight
            ? 'other weight'
            : hit
            ? 'hit'
            : near
            ? '−1'
            : 'short'} |',
      );
    }
    out.writeln();
  }

  String pct(int n, int d) => d == 0 ? '-' : '${(100 * n / d).round()}%';
  out
    ..writeln('## Summary')
    ..writeln()
    ..writeln('| Scored sessions | Same weight | Reps hit | Within 1 rep |')
    ..writeln('|---|---|---|---|')
    ..writeln(
      '| $scored | ${pct(weightSame, scored)} | ${pct(repsHit, weightSame)} '
      '| ${pct(repsNear, weightSame)} |',
    );
  File(args[1]).writeAsStringSync(out.toString());
  stdout.writeln(
    'Wrote ${args[1]} (${lifts.length} lifts, $scored scored sessions).',
  );
}
