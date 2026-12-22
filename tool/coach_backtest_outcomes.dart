// `dart run tool/coach_backtest.dart --outcomes <backup.json> <report.md>
// [from] [to]`: what came of the target each lift started a workout with
// (tool/coach_replay.dart: earlier history, ratings, deload weeks and the
// day's check-in), by month, workout context, break and check-in; how often
// it looks too hard or too easy; and whether it flip-flops. from/to are ISO
// dates (default: the first to the last workout). The report holds personal
// training data: write it outside the repository.
import 'dart:io';

import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/confidence.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/today_plan.dart' show calendarDaysBetween;

import 'backtest_data.dart';
import 'coach_replay.dart';

/// Lighter, the same or heavier. On an assisted lift less help is heavier.
enum Move { up, hold, down }

/// One lift in one workout: the target it started with and the top set
/// lifted. Weights are as logged.
class Outcome {
  const Outcome({
    required this.exercise,
    required this.date,
    required this.session,
    required this.target,
    required this.previous,
    required this.actual,
    required this.place,
    required this.daysSince,
    required this.confidence,
    this.loadType = LoadType.external,
    this.rating,
    this.checkIn,
  });

  final String exercise;
  final DateTime date;

  /// The lift's n-th session, from 0: tells whether two are consecutive.
  final int session;
  final CoachSuggestion target;

  /// The lift's top set the session before, and the one lifted this time.
  final CoachSet previous;
  final CoachSet actual;
  final WorkoutPlace place;

  /// Calendar days since this lift's previous session.
  final int daysSince;

  /// What the app showed next to the target.
  final Confidence confidence;
  final LoadType loadType;

  /// The rating given in this workout, with the target it was about.
  final CoachFeedback? rating;
  final ReadinessCheckIn? checkIn;

  Move _move(double fromKg, double toKg) {
    final change = loadType == LoadType.assisted
        ? fromKg - toKg
        : toKg - fromKg;
    return change > 0.01
        ? Move.up
        : change < -0.01
        ? Move.down
        : Move.hold;
  }

  Move get suggested => _move(previous.weightKg, target.weightKg);
  Move get lifted => _move(previous.weightKg, actual.weightKg);
  bool get agrees => suggested == lifted;

  /// The weight lifted against the target's.
  Move get _against => _move(target.weightKg, actual.weightKg);
  bool get exact => _against == Move.hold;
  bool get repsNear =>
      actual.reps >= target.repsMin - 1 && actual.reps <= target.repsMax + 1;

  /// Two or more reps under the target, at its weight or a lighter one. With
  /// more weight than asked, the miss isn't the target's.
  bool get missed => _against != Move.up && actual.reps <= target.repsMin - 2;

  /// The rating is about the target the app showed, which another engine
  /// version may have made. "Too hard" still counts when this one is at
  /// least as hard, "too easy" when it is at most as hard; at the same
  /// weight, targets within a rep are the same target.
  bool _ratingHolds(CoachRating kind) {
    final r = rating;
    if (r == null || r.action == CoachAction.deload || r.rating != kind) {
      return false;
    }
    return switch (_move(r.weightKg, target.weightKg)) {
      Move.up => kind == CoachRating.tooHard,
      Move.down => kind == CoachRating.tooEasy,
      Move.hold =>
        kind == CoachRating.tooHard
            ? target.repsMin >= r.repsMin - 1
            : target.repsMin <= r.repsMin + 1,
    };
  }

  bool get ratedTooHard => _ratingHolds(CoachRating.tooHard);
  bool get ratedTooEasy => _ratingHolds(CoachRating.tooEasy);

  /// The target was reached, at its weight or a heavier one, and the top set
  /// was logged at RPE 7 or less.
  bool get hitEasily =>
      _against != Move.down &&
      actual.reps >= target.repsMin &&
      (actual.rpe ?? 10) <= 7;

  bool get tooHard => missed || ratedTooHard;
  bool get tooEasy => hitEasily || ratedTooEasy;
}

/// The scored sessions, by date, and why the others weren't.
class Outcomes {
  const Outcomes(
    this.scored, {
    required this.baseline,
    required this.deload,
    required this.noTarget,
  });

  final List<Outcome> scored;

  /// Still collecting the first sessions: only the confidence section reads
  /// them, since a baseline is what Low mostly means.
  final List<Outcome> baseline;
  final int deload;
  final int noTarget;
}

Outcomes replayOutcomes(CoachReplay replay, DateTime from, DateTime to) {
  final data = replay.data;
  // In hindsight: a week detected at its end was a deload week throughout.
  final deloadWeeks = replay.deloadWeeks(data.last);
  final weeksAt = <DateTime, List<DeloadWindow>>{};
  final scored = <Outcome>[];
  final baseline = <Outcome>[];
  var deload = 0, noTarget = 0;
  for (final e in data.exercises.values) {
    for (var i = 0; i < e.exposures.length; i++) {
      final x = e.exposures[i];
      if (x.date.isBefore(from) || x.date.isAfter(to)) continue;
      final workoutId = data.workoutOf[x]!;
      final weeks = weeksAt[x.date] ??= replay.deloadWeeks(
        x.date,
        starting: true,
      );
      final start = replay.startAnalysis(e, workoutId, x.date, weeks);
      final before = start?.report;
      final after = replay.report(e, x.date, weeks);
      final target = before?.suggestion;
      if (before == null ||
          target == null ||
          before.lastTopSet == null ||
          // No set of the day counts as a working set.
          after!.exposures == before.exposures) {
        noTarget++;
        continue;
      }
      final building = before.status == CoachStatus.baseline;
      if (target.action == CoachAction.deload ||
          deloadWeeks.any((w) => w.contains(x.date))) {
        deload++;
        continue;
      }
      (building ? baseline : scored).add(
        Outcome(
          exercise: e.name,
          date: x.date,
          session: i,
          target: target,
          previous: before.lastTopSet!,
          actual: after.lastTopSet!,
          place: data.places[(workoutId, e.id)]!,
          daysSince: calendarDaysBetween(e.exposures[i - 1].date, x.date),
          confidence: start!.confidence,
          loadType: e.loadType,
          rating: data.ratings
              .where((r) => r.workoutId == workoutId && r.exerciseId == e.id)
              .firstOrNull
              ?.feedback,
          checkIn: data.checkIns[workoutId],
        ),
      );
    }
  }
  scored.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.exercise.compareTo(b.exercise);
  });
  return Outcomes(
    scored,
    baseline: baseline,
    deload: deload,
    noTarget: noTarget,
  );
}

/// Every three sessions in a row of one lift, all scored.
List<List<Outcome>> triples(List<Outcome> scored) {
  final byLift = <String, List<Outcome>>{};
  for (final o in scored) {
    byLift.putIfAbsent(o.exercise, () => []).add(o);
  }
  return [
    for (final list in byLift.values)
      for (var i = 2; i < list.length; i++)
        if (list[i].session - list[i - 2].session == 2)
          list.sublist(i - 2, i + 1),
  ];
}

/// The target asked for more, then less, then more again.
bool flipFlops(List<Outcome> three) =>
    three[0].suggested == Move.up &&
    three[1].suggested == Move.down &&
    three[2].suggested == Move.up;

void runOutcomesBacktest(List<String> args) {
  if (args.length < 2) {
    stderr.writeln(
      'usage: dart run tool/coach_backtest.dart --outcomes <backup.json> '
      '<report.md> [from] [to]',
    );
    exit(64);
  }
  final data = BacktestData.load(args[0]);
  if (data.sessions.isEmpty) {
    stderr.writeln('No completed workouts in ${args[0]}.');
    exit(65);
  }
  final from = args.length > 2
      ? DateTime.parse(args[2])
      : data.sessions.first.date;
  final to = args.length > 3
      ? DateTime.parse(args[3]).add(const Duration(days: 1))
      : data.sessions.last.date;
  final outcomes = replayOutcomes(CoachReplay(data), from, to);
  final scored = outcomes.scored;

  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  String w(double kg) => kg == kg.roundToDouble()
      ? kg.toStringAsFixed(0)
      : '${(kg * 100).round() / 100}';
  String pct(int n, int of) => of == 0 ? '-' : '${(100 * n / of).round()}%';
  String share(int n, int of) => n == 0 ? '0' : '$n (${pct(n, of)})';
  String set(CoachSet s) =>
      '${w(s.weightKg)}×${s.reps}${s.rpe == null ? '' : ' @${w(s.rpe!)}'}';
  String target(CoachSuggestion s) =>
      '${s.action.name} ${w(s.weightKg)}×'
      '${s.repsMin == s.repsMax ? s.repsMin : '${s.repsMin}–${s.repsMax}'}';
  String why(CoachSuggestion s) => s.reasons.map((r) => r.code.name).join(', ');

  final out = StringBuffer();
  void section(String title, String text) => out
    ..writeln()
    ..writeln('## $title')
    ..writeln()
    ..writeln(
      '$text Agreement is not the same as optimal: it says what the lifter '
      'did, not what would have worked better.',
    );
  void table(String what, Iterable<(String, Iterable<Outcome>)> groups) {
    out
      ..writeln()
      ..writeln(
        '| $what | Sessions | Decision agrees | Weight exact '
        '| Reps in target ±1 | Too hard | Too easy |',
      )
      ..writeln('|---|---|---|---|---|---|---|');
    for (final (name, group) in groups) {
      final all = group.toList();
      final n = all.length;
      final exact = all.where((o) => o.exact).toList();
      out.writeln(
        '| $name | $n '
        '| ${pct(all.where((o) => o.agrees).length, n)} '
        '| ${pct(exact.length, n)} '
        '| ${pct(exact.where((o) => o.repsNear).length, exact.length)} '
        '| ${share(all.where((o) => o.tooHard).length, n)} '
        '| ${share(all.where((o) => o.tooEasy).length, n)} |',
      );
    }
  }

  (String, Iterable<Outcome>) group(String name, bool Function(Outcome) test) =>
      (name, scored.where(test));

  out
    ..writeln('# Coach backtest: outcomes')
    ..writeln()
    ..writeln('Engine version: $engineVersion.')
    ..writeln()
    ..writeln(
      'Backup: `${args[0].split('/').last}`. ${scored.length} scored '
      'sessions (one lift in one workout) from ${day(from)} to '
      '${day(args.length > 3 ? DateTime.parse(args[3]) : to)}. Left out: '
      '${outcomes.baseline.length} still building a baseline, ${outcomes.deload} in '
      'a deload, ${outcomes.noTarget} without a target or a working set.',
    )
    ..writeln()
    ..writeln(
      "Each target is **today's engine**, given only what was logged before "
      'that workout and its check-in. It is not always what the app showed: '
      'the goal of the time (Balanced is assumed), whether "Use" was tapped '
      'and the engine version are not stored.',
    )
    ..writeln()
    ..writeln(
      '- **Decision agrees:** lighter, the same or heavier than the last '
      'top set, like the target.',
    )
    ..writeln('- **Reps in target ±1:** of the sessions at the exact weight.')
    ..writeln(
      '- **Too hard:** 2+ reps under the target, at its weight or a lighter '
      'one, or rated too hard.',
    )
    ..writeln(
      '- **Too easy:** target reached at RPE 7 or less, or rated too easy.',
    );

  section('All sessions', 'Every scored session.');
  table('Group', [('All', scored)]);

  section('By month', 'Whether the targets get better as the history grows.');
  table('Month', [
    for (final m in {for (final o in scored) day(o.date).substring(0, 7)})
      group(m, (o) => day(o.date).startsWith(m)),
  ]);

  section(
    'By workout context',
    'Where the lift came in its workout, and the working sets already done '
        'for a muscle it shares. The target knows neither.',
  );
  table('Position', [
    for (var p = 1; p <= 4; p++) group('$p', (o) => o.place.position == p),
    group('5 or later', (o) => o.place.position >= 5),
  ]);
  table('Earlier same-muscle sets', [
    group('0', (o) => o.place.sameMuscleSets == 0),
    for (final (lo, hi) in [(1, 3), (4, 6), (7, 9)])
      group(
        '$lo–$hi',
        (o) => o.place.sameMuscleSets >= lo && o.place.sameMuscleSets <= hi,
      ),
    group('10 or more', (o) => o.place.sameMuscleSets >= 10),
  ]);

  section(
    'After a break',
    "Days since the lift's own previous session, not since the last workout.",
  );
  table('Break', [
    group('Under 14 days', (o) => o.daysSince < 14),
    group('14–27 days', (o) => o.daysSince >= 14 && o.daysSince < 28),
    group('28+ days', (o) => o.daysSince >= 28),
  ]);

  final model = const ReadinessModel();
  bool low(Outcome o) => o.checkIn != null && model.isLow(o.checkIn!);
  bool lighter(Outcome o) =>
      o.target.reasons.any((r) => r.code == CoachReasonCode.readinessLighter);
  section(
    'By check-in',
    'A low day starts one step lighter while the past low days say it helps.',
  );
  table('Check-in', [
    group('None', (o) => o.checkIn == null),
    group('Not low', (o) => o.checkIn != null && !low(o)),
    group('Low, one step lighter', (o) => low(o) && lighter(o)),
    group('Low, not changed', (o) => low(o) && !lighter(o)),
  ]);

  section('By action', 'What the target asked for.');
  table('Action', [
    for (final a in CoachAction.values)
      if (scored.any((o) => o.target.action == a))
        group(a.name, (o) => o.target.action == a),
  ]);

  final rated = [...scored, ...outcomes.baseline];
  (String, Iterable<Outcome>) because(ConfidenceReasonCode code) => (
    code.name,
    rated.where((o) => o.confidence.reasons.any((r) => r.code == code)),
  );
  section(
    'By confidence level',
    'What the app shows next to the target (docs/COACH.md § 17). The '
        '${outcomes.baseline.length} baseline sessions count here and nowhere '
        'else: they are most of Low. Reps in target should fall from high to '
        'low and too hard should rise; when they stop doing so, the '
        'thresholds move. Weight exact follows the action more than the '
        'level: a baseline only repeats the last weight. A session can have '
        'more than one reason.',
  );
  table('Confidence', [
    for (final level in ConfidenceLevel.values)
      (level.name, rated.where((o) => o.confidence.level == level)),
  ]);
  table('Reason', [
    for (final code in ConfidenceReasonCode.values)
      if (because(code) case final row when row.$2.isNotEmpty) row,
  ]);

  void list(Iterable<Outcome> rows, String Function(Outcome) signs) {
    if (rows.isEmpty) return;
    out
      ..writeln()
      ..writeln(
        '| Date | Exercise | Before | Target | Lifted | Sign | Reasons |',
      )
      ..writeln('|---|---|---|---|---|---|---|');
    for (final o in rows) {
      out.writeln(
        '| ${day(o.date)} | ${o.exercise} | ${set(o.previous)} '
        '| ${target(o.target)} | ${set(o.actual)} | ${signs(o)} '
        '| ${why(o.target)} |',
      );
    }
  }

  int ratings(CoachRating kind) => scored
      .where(
        (o) =>
            o.rating?.rating == kind && o.rating?.action != CoachAction.deload,
      )
      .length;
  final hard = scored.where((o) => o.tooHard);
  final hardRatings = ratings(CoachRating.tooHard);
  section(
    'Too hard',
    '${hard.length} sessions: ${scored.where((o) => o.missed).length} missed '
        'by 2+ reps, ${scored.where((o) => o.ratedTooHard).length} rated too '
        'hard (of $hardRatings rated so). A rating counts only when '
        "today's engine asks for at least what was rated, to within a rep.",
  );
  list(
    hard,
    (o) => [
      if (o.missed) 'missed by ${o.target.repsMin - o.actual.reps}',
      if (o.ratedTooHard) 'rated',
    ].join(', '),
  );

  final easy = scored.where((o) => o.tooEasy);
  final easyRatings = ratings(CoachRating.tooEasy);
  final withRpe = scored.where((o) => o.actual.rpe != null).length;
  section(
    'Too easy',
    '${easy.length} sessions: ${scored.where((o) => o.hitEasily).length} '
        'reached at RPE 7 or less, ${scored.where((o) => o.ratedTooEasy).length} '
        'rated too easy (of $easyRatings rated so). A rating counts only '
        "when today's engine asks for at most what was rated, to within a "
        'rep. The top set has an RPE in $withRpe of ${scored.length} sessions; without one, an easy set '
        'does not show.',
  );
  list(
    easy,
    (o) => [
      if (o.hitEasily) 'RPE ${w(o.actual.rpe!)}',
      if (o.ratedTooEasy) 'rated',
    ].join(', '),
  );

  final threes = triples(scored);
  final flips = threes.where(flipFlops).toList();
  section(
    'Stability',
    'Three sessions in a row of a lift whose targets went up, down and up '
        'again: ${flips.length} of ${threes.length}.',
  );
  if (flips.isNotEmpty) {
    out
      ..writeln()
      ..writeln('| Exercise | Session | Before | Target | Lifted | Reasons |')
      ..writeln('|---|---|---|---|---|---|');
    for (final three in flips) {
      for (final o in three) {
        out.writeln(
          '| ${o.exercise} | ${day(o.date)} | ${set(o.previous)} '
          '| ${target(o.target)} | ${set(o.actual)} | ${why(o.target)} |',
        );
      }
    }
  }

  File(args[1])
    ..createSync(recursive: true)
    ..writeAsStringSync(out.toString());
  stdout.writeln('Wrote ${args[1]} (${scored.length} scored sessions).');
}
