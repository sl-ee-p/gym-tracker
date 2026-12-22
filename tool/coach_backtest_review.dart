// `dart run tool/coach_backtest.dart --review <backup.json> <report.md>
// [from] [to]`: replays every day of a backup through the Coach tab's weekly
// review (tool/coach_replay.dart): the usual, the gaps, the nudges and the
// next workout as they stood at the end of that day. from/to are ISO dates
// (default: the first to the last workout). The report holds personal
// training data: write it outside the repository.
import 'dart:io';

import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/weekly_review.dart';

import 'backtest_data.dart';
import 'coach_replay.dart';

void runReviewBacktest(List<String> args) {
  if (args.length < 2) {
    stderr.writeln(
      'usage: dart run tool/coach_backtest.dart --review <backup.json> '
      '<report.md> [from] [to]',
    );
    exit(64);
  }
  final data = BacktestData.load(args[0]);
  if (data.sessions.isEmpty) {
    stderr.writeln('No completed workouts in ${args[0]}.');
    exit(65);
  }
  final replay = CoachReplay(data);
  final from = args.length > 2
      ? DateTime.parse(args[2])
      : data.sessions.first.date;
  final to = args.length > 3
      ? DateTime.parse(args[3])
      : data.sessions.last.date;

  String day(DateTime d) => d.toIso8601String().substring(0, 10);
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  String num1(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  String lift(int? id) => data.library[id]?.name ?? '#$id';
  String template(int? id) =>
      data.templates.where((t) => t.id == id).firstOrNull?.name ?? '#$id';

  String nudge(ReviewSuggestion s) {
    final what = switch (s.kind) {
      ReviewSuggestionKind.volumeBehind =>
        '${[s.group, ...s.alsoGroups].join(' + ')} '
            '${s.sets}/${num1(s.usual!)} sets',
      ReviewSuggestionKind.sessionsBehind =>
        '${s.sessions}/${num1(s.usual!)} workouts, ${s.daysLeft} days left',
      ReviewSuggestionKind.deloadDue =>
        'deload ${lift(s.exerciseId)} '
            '(${s.stalledSessions} sessions, ${s.count} lifts)',
    };
    final action = switch (s.action) {
      ReviewActionKind.startTemplate => 'start ${template(s.templateId)}',
      ReviewActionKind.repeatWorkout => 'repeat ${day(s.workoutDate!)}',
      ReviewActionKind.openExercise => 'open',
    };
    return '$what → $action';
  }

  final weeks = StringBuffer();
  final days = StringBuffer();
  var replayed = 0, withNudge = 0, advised = 0;
  final byKind = {for (final k in ReviewSuggestionKind.values) k: 0};

  for (
    var d = DateTime(from.year, from.month, from.day);
    !d.isAfter(to);
    d = DateTime(d.year, d.month, d.day + 1)
  ) {
    final now = DateTime(d.year, d.month, d.day, 23, 59);
    final today = replay.today(now);
    final r = today.review;
    replayed++;
    if (r.suggestions.isNotEmpty) withNudge++;
    if (today.deloadAdvice != null) advised++;
    for (final s in r.suggestions) {
      byKind[s.kind] = byKind[s.kind]! + 1;
    }

    final gaps = [
      for (final MapEntry(key: group, value: gap) in r.volumeGaps.entries)
        if (gap > 0) '$group ${gap.toStringAsFixed(2)}',
    ];
    final notes = [
      if (today.activeDeloadWeek case final w?)
        'deload week from ${day(w.start)}',
      if (today.deloadAdvice case final a?)
        'advises a deload week: ${a.stalledLifts.map(lift).join(', ')} '
            '(of ${a.mainLifts})',
      ...r.suggestions.map(nudge),
    ];
    final pick = today.pick;
    days.writeln(
      '| ${day(d)} ${weekdays[d.weekday - 1]} | ${r.sessions} '
      '| ${pick == null ? '-' : '${template(pick.templateId)} '
                '(${pick.daysSinceDone ?? '-'} d, rest ${pick.restDays ?? '-'})'} '
      '| ${gaps.join(', ')} | ${notes.join('; ')} |',
    );

    // The week as it ended (or as far as the replay goes).
    final next = DateTime(d.year, d.month, d.day + 1);
    if (r.daysElapsed < 7 && !next.isAfter(to)) continue;
    final usual = r.usualSessions;
    weeks.writeln(
      '| ${day(r.weekStart)} | ${r.sessions} | ${usual == null ? '-' : num1(usual)} '
      '| ${r.trainedWeeks} '
      '| ${[for (final g in r.groups) '${g.group} ${g.sets}/${g.usual == null ? '-' : num1(g.usual!)}'].join(', ')} '
      '| ${r.records.length} |',
    );
  }

  final out = StringBuffer()
    ..writeln('# Coach backtest: weekly review, day by day')
    ..writeln()
    ..writeln('Engine version: $engineVersion.')
    ..writeln()
    ..writeln(
      'Backup: `${args[0].split('/').last}`. Each day as the Coach tab stood '
      'at 23:59, from what was logged by then. Nothing is dismissed, no '
      'training block runs, and templates and exercises are the '
      "backup's own, whatever they were on the day.",
    )
    ..writeln()
    ..writeln('## Summary')
    ..writeln()
    ..writeln(
      '| Days | With a nudge | Volume | Workouts | Deload | '
      'Deload week advised |',
    )
    ..writeln('|---|---|---|---|---|---|')
    ..writeln(
      '| $replayed | $withNudge | ${byKind.values.join(' | ')} | $advised |',
    )
    ..writeln()
    ..writeln('## Weeks')
    ..writeln()
    ..writeln('Sets and workouts done / the usual at the end of the week.')
    ..writeln()
    ..writeln('| Week | Workouts | Usual | Trained weeks | Sets | New bests |')
    ..writeln('|---|---|---|---|---|---|')
    ..write(weeks)
    ..writeln()
    ..writeln('## Days')
    ..writeln()
    ..writeln('| Day | Workouts | Next | Gaps | Nudges |')
    ..writeln('|---|---|---|---|---|')
    ..write(days);
  File(args[1])
    ..createSync(recursive: true)
    ..writeAsStringSync(out.toString());
  stdout.writeln('Wrote ${args[1]} ($replayed days, $withNudge with a nudge).');
}
