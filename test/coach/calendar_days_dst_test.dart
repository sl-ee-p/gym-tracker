// Audit A6 (docs/plans/08-audit-2026-12.md): the coach counts calendar days,
// so a week across a clock change is still 7 days. The engine used to take
// the difference of two local midnights, which is 6 days 23 hours across
// the spring change. The test process runs in the machine's zone (UTC on
// CI), so the counts are checked in a child process set to Europe/Rome.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a week across either clock change is 7 days', () async {
    final result = await Process.run(
      'dart',
      ['run', 'test/fixtures/dst_days.dart'],
      environment: {'TZ': 'Europe/Rome'},
    );
    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect((result.stdout as String).trim().split('\n'), ['7', '1', '7']);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
