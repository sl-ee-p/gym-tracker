// `dart run tool/coach_backtest.dart --context <backup.json> <report.md>
// [holdout from]`: how much each lift's place in the workout varies, what
// earlier same-muscle sets cost, and whether moving the target for it helps
// (docs/COACH.md § 19). Every target is made from what was logged before its
// workout, the calibration included. The sessions before [holdout from] (an
// ISO date; default: the last quarter of the history) are for choosing the
// thresholds, the rest for checking the choice. The report holds personal
// training data: write it outside the repository.
import 'dart:io';

import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/workout_context.dart';
import 'package:gym_app/metrics/metrics.dart' show repsPerSide;

import 'backtest_data.dart';
import 'coach_replay.dart';

/// One lift in one workout: the target it started with and its top set, both
/// on effective load.
class _Scored {
  const _Scored({
    required this.date,
    required this.target,
    required this.top,
    required this.bothSides,
  });

  final DateTime date;
  final CoachSuggestion target;
  final CoachSet top;
  final bool bothSides;

  bool _has(CoachReasonCode code) => target.reasons.any((r) => r.code == code);
  bool get lighter => _has(CoachReasonCode.contextLighter);
  bool get heavier => _has(CoachReasonCode.contextHeavier);

  bool get exact => (target.weightKg - top.weightKg).abs() < 0.01;
  bool get repsNear =>
      top.reps >= target.repsMin - 1 && top.reps <= target.repsMax + 1;

  /// The reps the top set was worth at the target's weight, whatever weight
  /// was lifted: the same yardstick for a target with and without the shift.
  double get _worth {
    final reps = repsPerSide(top.reps, bothSides: bothSides);
    final worth = 30 * (top.weightKg * (1 + reps / 30) / target.weightKg - 1);
    return bothSides ? worth * 2 : worth;
  }

  bool get tooHard => _worth <= target.repsMin - 1.5;
  bool get tooLight => _worth >= target.repsMax + 1.5;
}

List<_Scored> _replay(CoachReplay replay) {
  final data = replay.data;
  // In hindsight: a week detected at its end was a deload week throughout.
  final hindsight = replay.deloadWeeks(data.last);
  final weeksAt = <DateTime, List<DeloadWindow>>{};
  final scored = <_Scored>[];
  for (final e in data.exercises.values) {
    for (final x in e.exposures) {
      final weeks = weeksAt[x.date] ??= replay.deloadWeeks(
        x.date,
        starting: true,
      );
      final before = replay
          .startAnalysis(e, data.workoutOf[x]!, x.date, weeks)
          ?.engineReport;
      final target = before?.suggestion;
      if (before == null ||
          target == null ||
          target.action == CoachAction.deload ||
          before.status == CoachStatus.baseline ||
          hindsight.any((w) => w.contains(x.date))) {
        continue;
      }
      final after = replay.analysis(e, x.date, weeks)!.engineReport;
      // No set of the day counts as a working set.
      if (after.exposures == before.exposures) continue;
      scored.add(
        _Scored(
          date: x.date,
          target: target,
          top: after.lastTopSet!,
          bothSides: e.repsBothSides,
        ),
      );
    }
  }
  return scored;
}

const _off = 'off';
const _variants = [
  (_off, ContextConfig(enabled: false)),
  ('**on**', ContextConfig()),
  ('lighter at 0.75 step', ContextConfig(lighterAt: 0.75)),
  ('lighter at 1 step', ContextConfig(lighterAt: 1)),
  ('heavier at 0.5 step', ContextConfig(heavierAt: 0.5)),
  ('heavier at 0.75 step', ContextConfig(heavierAt: 0.75)),
];

void runContextBacktest(List<String> args) {
  if (args.length < 2) {
    stderr.writeln(
      'usage: dart run tool/coach_backtest.dart --context <backup.json> '
      '<report.md> [holdout from]',
    );
    exit(64);
  }
  final data = BacktestData.load(args[0]);
  if (data.sessions.isEmpty) {
    stderr.writeln('No completed workouts in ${args[0]}.');
    exit(65);
  }
  final first = data.sessions.first.date, last = data.last;
  final holdout = args.length > 2
      ? DateTime.parse(args[2])
      : DateTime(
          last.year,
          last.month,
          last.day - last.difference(first).inDays ~/ 4,
        );

  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  String pct(int n, int of) => of == 0 ? '-' : '${(100 * n / of).round()}%';
  String percent(double x) {
    final s = (100 * x).toStringAsFixed(1);
    return s == '-0.0' ? '0.0%' : '$s%';
  }

  final base = CoachReplay(data);
  final model = ContextModel(base.engine.config.context);
  final sessions = base.contextSessions(last);
  final effects = model.effects(sessions);
  final now = model.calibrate(effects);

  final out = StringBuffer()
    ..writeln('# Coach backtest: workout context')
    ..writeln()
    ..writeln('Engine version: $engineVersion.')
    ..writeln()
    ..writeln(
      'Backup: `${args[0].split('/').last}`. Tuning ${day(first)} to '
      '${day(holdout.subtract(const Duration(hours: 1)))}, holdout '
      '${day(holdout)} to ${day(last)}.',
    )
    ..writeln()
    ..writeln(
      'Earlier sets are the working sets before the lift started that share '
      'a muscle group with it, weighted by the share of its groups they '
      'trained. Light sessions and deload weeks are left out.',
    )
    ..writeln()
    ..writeln('## Variation')
    ..writeln()
    ..writeln(
      '"Different" is ${model.config.variedSets}+ earlier sets away from the '
      "lift's last ${model.config.levelSessions} sessions.",
    )
    ..writeln()
    ..writeln(
      '| Exercise | Sessions | Positions | Earlier sets | Compared '
      '| Different | Change per set |',
    )
    ..writeln('|---|---|---|---|---|---|---|');
  final lifts = data.exercises.values.toList()
    ..sort((a, b) => b.exposures.length.compareTo(a.exposures.length));
  for (final e in lifts) {
    final own = sessions.where((s) => s.exerciseId == e.id).toList();
    if (own.length < 3) continue;
    final compared = effects.where((x) => x.exerciseId == e.id);
    final sets = [for (final s in own) s.context.weightedSets]..sort();
    final positions = {for (final s in own) s.context.position}.toList()
      ..sort();
    out.writeln(
      '| ${e.name} | ${own.length} | ${positions.join(', ')} '
      '| ${sets.first.toStringAsFixed(1)}–${sets.last.toStringAsFixed(1)} '
      '| ${compared.length} '
      '| ${compared.where((x) => x.sets.abs() >= model.config.variedSets).length} '
      '| ${compared.isEmpty ? '-' : percent(now.changeFor(e.id))} |',
    );
  }

  out
    ..writeln()
    ..writeln('## Effect')
    ..writeln()
    ..writeln(
      "The top set's e1RM against the lift's recent level, by how many more "
      '(or fewer) earlier sets came before it.',
    )
    ..writeln()
    ..writeln('| Earlier sets | Sessions | Mean change |')
    ..writeln('|---|---|---|');
  final v = model.config.variedSets;
  for (final (name, test) in <(String, bool Function(double))>[
    ('4.5+ fewer', (x) => x <= -4.5),
    ('$v–4.5 fewer', (x) => x > -4.5 && x <= -v),
    ('about the same', (x) => x.abs() < v),
    ('$v–4.5 more', (x) => x >= v && x < 4.5),
    ('4.5+ more', (x) => x >= 4.5),
  ]) {
    final group = [
      for (final e in effects)
        if (test(e.sets)) e.change,
    ];
    out.writeln(
      '| $name | ${group.length} | ${group.isEmpty ? '-' : percent(group.reduce((a, b) => a + b) / group.length)} |',
    );
  }
  out
    ..writeln()
    ..writeln(
      '| History up to | Change per set | Std errors | Different | Shifts |',
    )
    ..writeln('|---|---|---|---|---|');
  void calibration(String name, ContextCalibration c) => out.writeln(
    '| $name | ${percent(c.changePerSet)} | ${c.certainty.toStringAsFixed(1)} '
    '| ${c.varied} | ${c.shifts ? 'yes' : 'no'} |',
  );
  calibration('the holdout', base.contextCalibration(holdout));
  calibration('the end', now);

  out
    ..writeln()
    ..writeln('## Targets')
    ..writeln()
    ..writeln(
      '**Fits, too hard, too light:** the reps the top set was worth at the '
      "target's weight, against the target ±1. Weight exact follows habit: "
      'the lifter was not shown these targets. "Moved" rows score only the '
      'sessions the shift changes, before and after it.',
    );
  final scored = {
    for (final (name, config) in _variants)
      name: _replay(
        CoachReplay(
          data,
          engine: ProgressionEngine(CoachConfig(context: config)),
        ),
      ),
  };
  final plain = scored[_off]!;
  for (final (window, inside) in <(String, bool Function(DateTime))>[
    ('Tuning', (d) => d.isBefore(holdout)),
    ('Holdout', (d) => !d.isBefore(holdout)),
  ]) {
    out
      ..writeln()
      ..writeln('### $window')
      ..writeln()
      ..writeln(
        '| Shift | Sessions | Lighter | Heavier | Weight exact '
        '| Reps in target ±1 | Fits | Too hard | Too light |',
      )
      ..writeln('|---|---|---|---|---|---|---|---|---|');
    void row(String name, List<_Scored> rows) {
      final n = rows.length;
      final exact = rows.where((r) => r.exact).toList();
      final hard = rows.where((r) => r.tooHard).length;
      final light = rows.where((r) => r.tooLight).length;
      out.writeln(
        '| $name | $n | ${rows.where((r) => r.lighter).length} '
        '| ${rows.where((r) => r.heavier).length} '
        '| ${pct(exact.length, n)} '
        '| ${pct(exact.where((r) => r.repsNear).length, exact.length)} '
        '| ${pct(n - hard - light, n)} | ${pct(hard, n)} | ${pct(light, n)} |',
      );
    }

    for (final (name, _) in _variants) {
      final all = scored[name]!;
      row(name, [
        for (final r in all)
          if (inside(r.date)) r,
      ]);
      if (name == _off) continue;
      for (final (kind, moved) in <(String, bool Function(_Scored))>[
        ('lighter', (r) => r.lighter),
        ('heavier', (r) => r.heavier),
      ]) {
        final at = [
          for (final (i, r) in all.indexed)
            if (inside(r.date) && moved(r)) i,
        ];
        if (at.isEmpty) continue;
        row('- moved $kind, before', [for (final i in at) plain[i]]);
        row('- moved $kind, after', [for (final i in at) all[i]]);
      }
    }
  }

  File(args[1])
    ..createSync(recursive: true)
    ..writeAsStringSync(out.toString());
  stdout.writeln('Wrote ${args[1]} (${plain.length} scored sessions).');
}
