// Writes a made-up PlateLog backup (tool/synthetic_history.dart) to a file.
//
//   dart run tool/make_synthetic_history.dart <out.json> [workouts] [seed] [end]
//   dart run tool/make_synthetic_history.dart --varied <out.json>
//
// With no counts it writes test/fixtures/synthetic_history.json, the input
// of CI's coach guard. 600 workouts make a three-year history; [end] (an ISO
// date) moves the last workout, e.g. to yesterday for screenshots. --varied
// writes the coach guard's second input, test/fixtures/synthetic_varied.json
// (tool/synthetic_varied.dart). The file restores in the app like any backup.
import 'dart:convert';
import 'dart:io';

import 'synthetic_history.dart';
import 'synthetic_varied.dart';

void main(List<String> args) {
  final varied = args.isNotEmpty && args.first == '--varied';
  if (args.isEmpty || (varied && args.length != 2)) {
    stderr.writeln(
      'usage: dart run tool/make_synthetic_history.dart <out.json> [workouts] [seed] [end]\n'
      '       dart run tool/make_synthetic_history.dart --varied <out.json>',
    );
    exit(64);
  }
  final path = varied ? args[1] : args[0];
  final backup = varied
      ? variedSyntheticBackup()
      : syntheticBackup(
          workouts: args.length > 1 ? int.parse(args[1]) : 150,
          seed: args.length > 2 ? int.parse(args[2]) : 7,
          end: args.length > 3 ? DateTime.parse(args[3]) : null,
        );
  File(path).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(backup)}\n',
  );
  final tables = backup['tables'] as Map;
  final sessions = tables['workout_sessions'] as List;
  stdout.writeln(
    'Wrote $path: ${sessions.length} workouts, '
    '${(tables['exercise_sets'] as List).length} sets, '
    '${(tables['coach_feedback'] as List).length} ratings, '
    '${(sessions.first as Map)['date'].toString().substring(0, 10)} to '
    '${(sessions.last as Map)['date'].toString().substring(0, 10)}.',
  );
}
