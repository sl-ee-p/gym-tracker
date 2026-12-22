// The --sets mode of tool/coach_backtest.dart: replays every scored workout
// set by set, asks ProgressionEngine.nextSet for the next set after each
// working set, and compares the advice with what the lifter really did next.
// The plan each replay starts from is what the app would have shown that
// day: the session suggestion from earlier history and earlier ratings.
// See docs/COACH.md § 10.
import 'dart:io';
import 'dart:math' as math;

import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/next_set.dart';
import 'package:gym_app/coach/progression_engine.dart';

import 'backtest_data.dart';

enum _Decision { up, hold, down }

_Decision _decide(double kg, double from) => kg > from + 0.01
    ? _Decision.up
    : kg < from - 0.01
    ? _Decision.down
    : _Decision.hold;

/// What a set was asked for, in kg. A null [repsMax] is an open target
/// ("× 7+").
typedef _Ask = ({double kg, int repsMin, int? repsMax});

/// Scores one ask against what the lifter did next.
class _Score {
  _Score(this.asked, this.next, this.prev, this.actual, this.step);

  /// What the set just done was asked for, and the ask for the next one.
  final _Ask asked;
  final _Ask next;
  final CoachSet prev;
  final CoachSet actual;
  final double step;

  _Decision get suggested => _decide(next.kg, prev.weightKg);
  _Decision get done => _decide(actual.weightKg, prev.weightKg);
  bool get agrees => suggested == done;
  bool get exact => (next.kg - actual.weightKg).abs() < 0.01;
  bool get withinStep => (next.kg - actual.weightKg).abs() <= step + 0.01;

  /// Open targets: within a rep of the target; ranges: within a rep of it.
  bool get repsClose => next.repsMax == null
      ? (actual.reps - next.repsMin).abs() <= 1
      : actual.reps >= next.repsMin - 1 && actual.reps <= next.repsMax! + 1;
  bool get repsMet => actual.reps >= next.repsMin;

  /// The set just done was at its asked weight and missed it by more than a
  /// rep, and the next ask is the same weight for as many reps.
  bool get repeatedMiss =>
      (prev.weightKg - asked.kg).abs() < 0.01 &&
      prev.reps < asked.repsMin - 1 &&
      (next.kg - asked.kg).abs() < 0.01 &&
      next.repsMin >= asked.repsMin;
}

class _Row {
  _Row({
    required this.exercise,
    required this.date,
    required this.k,
    required this.report,
    required this.advice,
    required this.score,
    required this.v1,
    required this.rpeClass,
  });

  final String exercise;
  final DateTime date;

  /// 0-based index of the set just done; the advice is for set k + 2.
  final int k;
  final CoachReport report;
  final NextSetAdvice advice;
  final _Score score;

  /// The same transition scored with what the v1 row shows: the plan's
  /// weight and reps for every set (set 2: the plan's 2nd-set target).
  final _Score v1;

  /// easy / normal / hard against the lifter's usual RPE for that set; null
  /// without an RPE.
  final String? rpeClass;

  /// Of the exercise's recent sessions with a set after this one, the share
  /// where the lifter went lighter; null with fewer than 3.
  double? habitLighter;

  /// The rule that decided the advice.
  String get rule {
    final codes = advice.reasons.map((r) => r.code).toSet();
    final lighter = advice.action == NextSetAction.stepDown;
    if (codes.contains(SetReasonCode.setFailed)) {
      return lighter ? 'failed, lighter' : 'failed, same';
    }
    if (codes.contains(SetReasonCode.setTooHard)) {
      return lighter ? 'short, lighter' : 'short, same';
    }
    if (lighter) return 'next set predicted short, lighter';
    return codes
        .firstWhere(
          (c) => c != SetReasonCode.plannedSetsDone,
          orElse: () => codes.first,
        )
        .name;
  }
}

class _Skipped {
  int deload = 0;
  int noPlan = 0;
}

class _Variant {
  const _Variant(this.name, this.config);
  final String name;
  final NextSetConfig config;
}

const _variants = [
  _Variant('default', NextSetConfig()),
  _Variant(
    'A3 table as first written',
    NextSetConfig(
      honestTargets: false,
      decideOnPrediction: false,
      failedHolds: false,
    ),
  ),
  _Variant(
    'targets never under the range',
    NextSetConfig(honestTargets: false),
  ),
  _Variant(
    'lighter only after a set under the range',
    NextSetConfig(decideOnPrediction: false),
  ),
  _Variant('failed sets two steps lighter', NextSetConfig(failedHolds: false)),
  _Variant('Epley steps', NextSetConfig(epleySteps: true)),
  _Variant('hold slack 0', NextSetConfig(predictedSlack: 0)),
  _Variant('hold slack 2', NextSetConfig(predictedSlack: 2)),
  _Variant('2 steps from 3 short', NextSetConfig(bigMiss: 3)),
  _Variant('RPE ignored', NextSetConfig(useRpe: false)),
  _Variant('RPE never hard', NextSetConfig(hardRpeGap: 99)),
  _Variant('fatigue not learned', NextSetConfig(minDropSamples: 1 << 20)),
  _Variant('fatigue window 6', NextSetConfig(fatigueWindow: 6)),
];

void runSetsBacktest(List<String> args) {
  if (args.length < 2) {
    stderr.writeln(
      'usage: dart run tool/coach_backtest.dart --sets <backup.json> <report.md> [from] [to]',
    );
    exit(64);
  }
  final data = BacktestData.load(args[0]);
  final to = args.length > 3 ? DateTime.parse(args[3]) : data.last;
  final from = args.length > 2
      ? DateTime.parse(args[2])
      : DateTime(to.year, to.month, to.day).subtract(const Duration(days: 92));

  final skipped = _Skipped();
  final rows = _run(data, const NextSetConfig(), from, to, skipped);

  String pct(int n, int d) => d == 0 ? '-' : '${(100 * n / d).round()}%';
  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  String w(double kg) => kg == kg.roundToDouble()
      ? kg.toStringAsFixed(0)
      : '$kg'.replaceAll(RegExp(r'0+$'), '');
  String set(CoachSet s) =>
      '${w(s.weightKg)}×${s.reps}${s.rpe == null ? '' : '@${w(s.rpe!)}'}';
  String ask(_Ask a) =>
      '${w(a.kg)}×${a.repsMin}'
      '${a.repsMax == null
          ? '+'
          : a.repsMax == a.repsMin
          ? ''
          : '–${a.repsMax}'}';

  String metrics(List<_Score> s) {
    final exact = s.where((x) => x.exact).toList();
    final downs = s.where((x) => x.suggested == _Decision.down).toList();
    return '| ${s.length} '
        '| ${pct(s.where((x) => x.agrees).length, s.length)} '
        '| ${pct(exact.length, s.length)} '
        '| ${pct(s.where((x) => x.withinStep).length, s.length)} '
        '| ${pct(exact.where((x) => x.repsClose).length, exact.length)} '
        '| ${pct(exact.where((x) => x.repsMet).length, exact.length)} '
        '| ${downs.length} (${pct(downs.where((x) => x.done == _Decision.down).length, downs.length)}) '
        '| ${s.where((x) => x.repeatedMiss).length} |';
  }

  final withRpe = rows.where((r) => r.score.prev.rpe != null).length;
  final out = StringBuffer()
    ..writeln('# Coach backtest: next set')
    ..writeln()
    ..writeln('Engine version: $engineVersion.')
    ..writeln()
    ..writeln('Backup: `${args[0]}` (exported ${data.backup['exportedAt']}).')
    ..writeln(
      'Scored workouts: ${day(from)} to ${day(to)}; earlier sessions are history only.',
    )
    ..writeln()
    ..writeln(
      'Each row is one transition: after working set k the coach advises set '
      'k+1 from the plan the app showed that day and the sets so far, and '
      'the advice is compared with the set the lifter actually did. '
      '${rows.length} transitions, ${pct(withRpe, rows.length)} of them after '
      'a set with an RPE. Skipped workouts: ${skipped.deload} deloads, '
      '${skipped.noPlan} without a plan (first session, bodyweight).',
    )
    ..writeln()
    ..writeln('Columns:')
    ..writeln(
      '- **Decision agrees**: the advice and the lifter both went lighter, '
      'stayed, or went heavier than the set before.',
    )
    ..writeln(
      '- **Weight exact / ±1 step**: the advised weight versus the weight '
      'lifted next.',
    )
    ..writeln(
      '- **Reps ±1** and **reps met**, at the exact weight only: open targets '
      '("8+") count as close within a rep of the number, ranges within a rep '
      'of either end; "met" means at least the target.',
    )
    ..writeln(
      '- **Lighter advised (followed)**: how often the advice was to go '
      'lighter, and how often the lifter went lighter too.',
    )
    ..writeln(
      '- **Repeated misses**: the set was done at its target weight and '
      'missed it by more than a rep, and the next advice asked for the same '
      'again. Must be 0.',
    )
    ..writeln()
    ..writeln('## Variants')
    ..writeln()
    ..writeln(
      '| Variant | Transitions | Decision agrees | Weight exact | Weight ±1 step | Reps ±1 | Reps met | Lighter advised (followed) | Repeated misses |',
    )
    ..writeln('|---|---|---|---|---|---|---|---|---|')
    ..writeln(
      '| *v1 row (shown today)* ${metrics([for (final r in rows) r.v1])}',
    );
  for (final v in _variants) {
    final rs = identical(v, _variants.first)
        ? rows
        : _run(data, v.config, from, to, _Skipped());
    out.writeln('| ${v.name} ${metrics([for (final r in rs) r.score])}');
  }

  out
    ..writeln()
    ..writeln('## Default: advised vs actual decision')
    ..writeln()
    ..writeln('| Advised \\ actual | heavier | same | lighter |')
    ..writeln('|---|---|---|---|');
  for (final sd in _Decision.values) {
    out.write('| ${_name(sd)} ');
    for (final ad in _Decision.values) {
      out.write(
        '| ${rows.where((r) => r.score.suggested == sd && r.score.done == ad).length} ',
      );
    }
    out.writeln('|');
  }

  out
    ..writeln()
    ..writeln('## Default: by deciding rule')
    ..writeln()
    ..writeln(
      '| Rule | Transitions | Actual heavier | Actual same | Actual lighter | Weight exact | Reps ±1 | Reps met |',
    )
    ..writeln('|---|---|---|---|---|---|---|---|');
  final byRule = <String, List<_Row>>{};
  for (final r in rows) {
    byRule.putIfAbsent(r.rule, () => []).add(r);
  }
  for (final MapEntry(key: code, value: rs) in byRule.entries) {
    int n(_Decision d) => rs.where((r) => r.score.done == d).length;
    final exact = rs.where((r) => r.score.exact).toList();
    out.writeln(
      '| $code | ${rs.length} '
      '| ${n(_Decision.up)} | ${n(_Decision.hold)} | ${n(_Decision.down)} '
      '| ${pct(exact.length, rs.length)} '
      '| ${pct(exact.where((r) => r.score.repsClose).length, exact.length)} '
      '| ${pct(exact.where((r) => r.score.repsMet).length, exact.length)} |',
    );
  }

  // The owner's case: a set at its target weight that landed 2+ reps short.
  final misses = rows
      .where(
        (r) =>
            (r.score.prev.weightKg - r.score.asked.kg).abs() < 0.01 &&
            r.score.prev.reps <= r.score.asked.repsMin - 2,
      )
      .toList();
  out
    ..writeln()
    ..writeln('## Sets that landed 2+ reps short of their target')
    ..writeln()
    ..writeln(
      '${misses.length} transitions. The v1 row repeated the same target '
      '${misses.where((r) => r.v1.repeatedMiss).length} times; the new advice '
      '${misses.where((r) => r.score.repeatedMiss).length} times. After these '
      'sets the lifter went lighter '
      '${misses.where((r) => r.score.done == _Decision.down).length} times and '
      'stayed ${misses.where((r) => r.score.done == _Decision.hold).length} '
      'times.',
    )
    ..writeln()
    ..writeln(
      '| Date | Exercise | Set | Asked | Done | v1 row next | Advice next | Actually next |',
    )
    ..writeln('|---|---|---|---|---|---|---|---|');
  for (final r in misses) {
    out.writeln(
      '| ${day(r.date)} | ${r.exercise} | ${r.k + 1} '
      '| ${ask(r.score.asked)} | ${set(r.score.prev)} '
      '| ${ask(r.v1.next)} | ${ask(r.score.next)} | ${set(r.score.actual)} |',
    );
  }

  out
    ..writeln()
    ..writeln('## Going lighter')
    ..writeln()
    ..writeln(
      '- Advised lighter: ${rows.where((r) => r.score.suggested == _Decision.down).length}; '
      'the lifter went lighter in '
      '${rows.where((r) => r.score.suggested == _Decision.down && r.score.done == _Decision.down).length}, '
      'to exactly the advised weight in '
      '${rows.where((r) => r.score.suggested == _Decision.down && r.score.exact).length}.',
    )
    ..writeln(
      '- The lifter went lighter: ${rows.where((r) => r.score.done == _Decision.down).length}; '
      'the advice had said so in '
      '${rows.where((r) => r.score.done == _Decision.down && r.score.suggested == _Decision.down).length}.',
    );
  final steps = <int, int>{};
  for (final r in rows.where((r) => r.score.done == _Decision.down)) {
    final n = ((r.score.prev.weightKg - r.score.actual.weightKg) / r.score.step)
        .round();
    steps[n] = (steps[n] ?? 0) + 1;
  }
  out.writeln(
    '- How far the lifter went, in steps: '
    '${(steps.keys.toList()..sort()).map((k) => '$k: ${steps[k]}').join(', ')}.',
  );

  out
    ..writeln()
    ..writeln('## RPE')
    ..writeln()
    ..writeln(
      'An RPE is easy at ${const NextSetConfig().easyRpeGap} or more under the '
      "lifter's usual for that set (the median of the last "
      '${const NextSetConfig().fatigueWindow} sessions), hard at '
      '${const NextSetConfig().hardRpeGap} or more over it.',
    )
    ..writeln()
    ..writeln(
      '| Effort | Transitions | Decision agrees | Weight exact | Reps ±1 |',
    )
    ..writeln('|---|---|---|---|---|');
  for (final c in ['easy', 'normal', 'hard', null]) {
    final rs = rows.where((r) => r.rpeClass == c).toList();
    final exact = rs.where((r) => r.score.exact).toList();
    out.writeln(
      '| ${c ?? 'no RPE'} | ${rs.length} '
      '| ${pct(rs.where((r) => r.score.agrees).length, rs.length)} '
      '| ${pct(exact.length, rs.length)} '
      '| ${pct(exact.where((r) => r.score.repsClose).length, exact.length)} |',
    );
  }

  out
    ..writeln()
    ..writeln('## Back-off habits (measured, not used)')
    ..writeln()
    ..writeln(
      'How often the lifter went lighter after this set number in the '
      "exercise's recent sessions (3 or more), against today's transition. "
      'A habit-aware rule ("you usually go lighter for set 2") is not part '
      'of the engine; this shows whether one would help.',
    )
    ..writeln()
    ..writeln(
      '| Habit | Transitions | Advice lighter | Lifter lighter | Decision agrees |',
    )
    ..writeln('|---|---|---|---|---|');
  for (final (label, test) in [
    ('usually lighter (≥ 2/3)', (double h) => h >= 2 / 3),
    ('mixed', (double h) => h > 1 / 3 && h < 2 / 3),
    ('usually same (≤ 1/3)', (double h) => h <= 1 / 3),
  ]) {
    final rs = rows
        .where((r) => r.habitLighter != null && test(r.habitLighter!))
        .toList();
    out.writeln(
      '| $label | ${rs.length} '
      '| ${pct(rs.where((r) => r.score.suggested == _Decision.down).length, rs.length)} '
      '| ${pct(rs.where((r) => r.score.done == _Decision.down).length, rs.length)} '
      '| ${pct(rs.where((r) => r.score.agrees).length, rs.length)} |',
    );
  }

  final extra = rows.where((r) => r.advice.setsDone).toList();
  out
    ..writeln()
    ..writeln('## Sets past the usual count')
    ..writeln()
    ..writeln(
      '${extra.length} transitions went past the usual number of sets '
      '(the advice says "planned sets done" and offers the extra set). '
      'Decision agrees ${pct(extra.where((r) => r.score.agrees).length, extra.length)}, '
      'weight exact ${pct(extra.where((r) => r.score.exact).length, extra.length)}.',
    );

  out
    ..writeln()
    ..writeln('## Per exercise')
    ..writeln()
    ..writeln(
      '| Exercise | Transitions | Drop 1→2 | Drop 2→3 | Usual sets | Usual RPE 1, 2 | Decision agrees | Weight exact | Reps ±1 |',
    )
    ..writeln('|---|---|---|---|---|---|---|---|---|');
  final byEx = <String, List<_Row>>{};
  for (final r in rows) {
    byEx.putIfAbsent(r.exercise, () => []).add(r);
  }
  final names = byEx.keys.toList()
    ..sort((a, b) => byEx[b]!.length.compareTo(byEx[a]!.length));
  for (final name in names) {
    final rs = byEx[name]!;
    final e = data.exercises.values.firstWhere((e) => e.name == name);
    final model = FatigueModel.learn(
      e.exposures.where((x) => !x.date.isAfter(to)).toList(),
      const NextSetConfig(),
    );
    String drop(int i) =>
        '${w(model.dropAfter(i, 8))}${model.dropLearnedAt(i) ? '' : ' (default)'}';
    final exact = rs.where((r) => r.score.exact).toList();
    out.writeln(
      '| $name | ${rs.length} | ${drop(0)} | ${drop(1)} | ${model.usualSets} '
      '| ${w(model.usualRpeAt(0))}, ${w(model.usualRpeAt(1))} '
      '| ${pct(rs.where((r) => r.score.agrees).length, rs.length)} '
      '| ${pct(exact.length, rs.length)} '
      '| ${pct(exact.where((r) => r.score.repsClose).length, exact.length)} |',
    );
  }

  _signals(out, data, from, to, day, set, ask);

  out
    ..writeln()
    ..writeln('## Disagreements (default)')
    ..writeln()
    ..writeln(
      'Transitions where the decision differs, the weight is more than a step '
      'off, or the reps are more than a rep off the target.',
    )
    ..writeln()
    ..writeln(
      '| Date | Exercise | Set | Asked | Done | Advice next | Actually next | Reasons |',
    )
    ..writeln('|---|---|---|---|---|---|---|---|');
  for (final r in rows.where(
    (r) =>
        !r.score.agrees ||
        !r.score.withinStep ||
        (r.score.exact && !r.score.repsClose),
  )) {
    out.writeln(
      '| ${day(r.date)} | ${r.exercise} | ${r.k + 1} '
      '| ${ask(r.score.asked)} | ${set(r.score.prev)}'
      '${r.rpeClass == null || r.rpeClass == 'normal' ? '' : ' (${r.rpeClass})'} '
      '| ${ask(r.score.next)} | ${set(r.score.actual)} '
      '| ${r.advice.reasons.map((x) => x.code.name).join(', ')} |',
    );
  }

  File(args[1])
    ..createSync(recursive: true)
    ..writeAsStringSync(out.toString());
  stdout.writeln('Wrote ${args[1]} (${rows.length} transitions).');
}

String _name(_Decision d) => switch (d) {
  _Decision.up => 'heavier',
  _Decision.hold => 'same',
  _Decision.down => 'lighter',
};

/// Half of what the lifter's recent ratings on other exercises would make
/// the calibration: the same formula as CoachService.priorFrom, which this
/// pure-Dart tool can't import.
double priorFrom(List<int> ratings, CoachConfig config) {
  if (ratings.isEmpty) return 0;
  final mean = ratings.reduce((a, b) => a + b) / ratings.length;
  final confidence = math.min(1.0, ratings.length / config.feedbackFullCount);
  return 0.5 * 2 * mean * confidence;
}

/// The plan the app would have shown before [x], as [analyze] saw it: the
/// earlier history and the ratings given before that day.
CoachReport _plan(
  ProgressionEngine engine,
  BacktestData data,
  BacktestExercise e,
  int i,
) {
  final x = e.exposures[i];
  final earlier = data.ratings.where((r) => r.feedback.date.isBefore(x.date));
  final others =
      earlier
          .where(
            (r) =>
                r.exerciseId != e.id && r.feedback.action != CoachAction.deload,
          )
          .toList()
        ..sort((a, b) => b.feedback.date.compareTo(a.feedback.date));
  return engine.analyze(
    e.exposures.sublist(0, i),
    now: x.date,
    unit: 'kg',
    equipment: e.equipment,
    feedback: [
      for (final r in earlier)
        if (r.exerciseId == e.id) r.feedback,
    ],
    prior: priorFrom([
      for (final r in others.take(20)) r.feedback.rating.value,
    ], engine.config),
  );
}

double? _habit(List<CoachExposure> history, int k, int window) {
  final recent = history.length > window
      ? history.sublist(history.length - window)
      : history;
  var n = 0, lighter = 0;
  for (final e in recent) {
    final sets = validSets(e.sets);
    if (sets.length <= k + 1) continue;
    n++;
    if (sets[k + 1].weightKg < sets[k].weightKg - 0.01) lighter++;
  }
  return n < 3 ? null : lighter / n;
}

bool _inWindow(DateTime d, DateTime from, DateTime to) =>
    !d.isBefore(from) && !d.isAfter(to.add(const Duration(days: 1)));

List<_Row> _run(
  BacktestData data,
  NextSetConfig config,
  DateTime from,
  DateTime to,
  _Skipped skipped,
) {
  final engine = ProgressionEngine(CoachConfig(nextSet: config));
  final rows = <_Row>[];
  for (final e in data.exercises.values) {
    for (var i = 1; i < e.exposures.length; i++) {
      final x = e.exposures[i];
      if (!_inWindow(x.date, from, to)) continue;
      final report = _plan(engine, data, e, i);
      final s = report.suggestion;
      if (s == null) {
        skipped.noPlan++;
        continue;
      }
      if (s.action == CoachAction.deload) {
        skipped.deload++;
        continue;
      }
      final workout = data.workoutOf[x];
      final rating = data.ratings
          .where((r) => r.exerciseId == e.id && r.workoutId == workout)
          .firstOrNull
          ?.feedback
          .rating;
      final history = e.exposures.sublist(0, i);
      final model = FatigueModel.learn(history, config);
      final sets = validSets(x.sets);
      _Ask asked = (kg: s.weightKg, repsMin: s.repsMin, repsMax: s.repsMax);
      _Ask v1Asked = asked;
      for (var k = 0; k + 1 < sets.length; k++) {
        final advice = engine.nextSet(
          report,
          today: sets.sublist(0, k + 1),
          history: history,
          equipment: e.equipment,
          rating: rating,
        )!;
        final next = (
          kg: advice.weightKg,
          repsMin: advice.repsMin,
          repsMax: advice.repsMax,
        );
        final second = s.secondSetReps;
        final _Ask v1 = k == 0 && second != null
            ? (kg: s.weightKg, repsMin: second, repsMax: second)
            : (kg: s.weightKg, repsMin: s.repsMin, repsMax: s.repsMax);
        final rpe = sets[k].rpe;
        final usual = model.usualRpeAt(k);
        rows.add(
          _Row(
            exercise: e.name,
            date: x.date,
            k: k,
            report: report,
            advice: advice,
            score: _Score(asked, next, sets[k], sets[k + 1], report.step),
            v1: _Score(v1Asked, v1, sets[k], sets[k + 1], report.step),
            rpeClass: rpe == null
                ? null
                : rpe <= usual - config.easyRpeGap
                ? 'easy'
                : rpe >= usual + config.hardRpeGap
                ? 'hard'
                : 'normal',
          ),
        );
        rows.last.habitLighter = _habit(history, k, config.fatigueWindow);
        asked = next;
        v1Asked = v1;
      }
    }
  }
  rows.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.k.compareTo(b.k);
  });
  return rows;
}

/// Two session-level signals docs/COACH_V2.md proposes for the next
/// workout's suggestion. Not applied (the session rules stay as they are);
/// listed so the owner can judge them against what happened next.
void _signals(
  StringBuffer out,
  BacktestData data,
  DateTime from,
  DateTime to,
  String Function(DateTime) day,
  String Function(CoachSet) set,
  String Function(_Ask) ask,
) {
  const engine = ProgressionEngine();
  final drops = <String>[];
  final easy = <String>[];
  for (final e in data.exercises.values) {
    for (var i = 1; i + 1 < e.exposures.length; i++) {
      final x = e.exposures[i];
      if (!_inWindow(x.date, from, to)) continue;
      final plan = _plan(engine, data, e, i).suggestion;
      if (plan == null || plan.action == CoachAction.deload) continue;
      final sets = validSets(x.sets);
      final model = FatigueModel.learn(
        e.exposures.sublist(0, i),
        engine.config.nextSet,
      );
      bool atPlan(CoachSet s) => (s.weightKg - plan.weightKg).abs() < 0.01;
      final dropSet = [
        for (var k = 0; k + 1 < sets.length; k++)
          if (atPlan(sets[k]) &&
              sets[k].reps <= plan.repsMin - 2 &&
              sets.skip(k + 1).any((n) => n.weightKg < sets[k].weightKg - 0.01))
            k,
      ].isNotEmpty;
      final easyHit = [
        for (var k = 0; k < sets.length; k++)
          if (atPlan(sets[k]) &&
              sets[k].reps >= plan.repsMin &&
              sets[k].rpe != null &&
              sets[k].rpe! <=
                  model.usualRpeAt(k) - engine.config.nextSet.easyRpeGap)
            k,
      ].isNotEmpty;
      if (!dropSet && !easyHit) continue;
      final nextPlan = _plan(engine, data, e, i + 1).suggestion;
      final next = e.exposures[i + 1];
      final line =
          '| ${day(x.date)} | ${e.name} | ${ask((kg: plan.weightKg, repsMin: plan.repsMin, repsMax: plan.repsMax))} '
          '| ${sets.map(set).join(' ')} '
          '| ${nextPlan == null ? '-' : '${nextPlan.action.name} ${ask((kg: nextPlan.weightKg, repsMin: nextPlan.repsMin, repsMax: nextPlan.repsMax))}'} '
          '| ${day(next.date)}: ${validSets(next.sets).map(set).join(' ')} |';
      if (dropSet) drops.add(line);
      if (easyHit) easy.add(line);
    }
  }
  const header =
      '| Date | Exercise | Plan | Sets | Next session\'s plan (unchanged) | What came next |\n'
      '|---|---|---|---|---|---|';
  out
    ..writeln()
    ..writeln('## Next-session signals (measured, not applied)')
    ..writeln()
    ..writeln(
      'COACH_V2 A3/A5 propose two inputs for the next session: a set at the '
      'plan weight 2+ reps short followed by a lighter set counts as an '
      'implicit "too hard" (half weight), and a set that hit the plan at an '
      'easy RPE counts as a +0.25 push. They would change the session '
      'suggestions (the byte-identical guard), so they are only listed here.',
    )
    ..writeln()
    ..writeln('### Had to go lighter (${drops.length})')
    ..writeln()
    ..writeln(header);
  drops.forEach(out.writeln);
  out
    ..writeln()
    ..writeln('### Hit the plan at an easy RPE (${easy.length})')
    ..writeln()
    ..writeln(header);
  easy.forEach(out.writeln);
}
