// Host side of integration_test/perf_test.dart: writes each frame-timing
// summary to build/<key>.timeline_summary.json and the other numbers to
// build/perf_numbers.json.
import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
  responseDataCallback: (data) async {
    if (data == null) return;
    final numbers = <String, Object?>{};
    for (final MapEntry(:key, :value) in data.entries) {
      if (value is Map<String, dynamic>) {
        await writeResponseData(value, testOutputFilename: key);
      } else {
        numbers[key] = value;
      }
    }
    File('build/perf_numbers.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(numbers));
  },
);
