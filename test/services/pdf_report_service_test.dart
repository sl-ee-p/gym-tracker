// The PDF fonts are Latin-1 only: anything else must become a plain form or
// go, because a character the font lacks fails the whole export.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/pdf_report_service.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// What the pages of [pdf] hold, unpacked.
String _pages(Uint8List pdf) {
  final text = latin1.decode(pdf), out = StringBuffer();
  for (final m in RegExp(r'stream\r?\n').allMatches(text)) {
    if (text.substring(0, m.start).endsWith('end')) continue;
    final end = text.indexOf('endstream', m.end);
    try {
      out.writeln(latin1.decode(zlib.decode(pdf.sublist(m.end, end))));
    } on FormatException {
      // Not a page.
    }
  }
  return '$out';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the report is laid out in the app\'s language', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final folder = Directory.systemTemp.createTempSync('gym_app_pdf_test');
    final db = await DatabaseHelper().openDatabaseAt(
      p.join(folder.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    addTearDown(() async {
      AppLocale.reset();
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      folder.deleteSync(recursive: true);
    });
    final workout = await db.insert('workout_sessions', {
      'date': DateTime(2026, 12, 1, 18).toIso8601String(),
      'name': 'Spinta',
      'isCompleted': 1,
    });
    await db.insert('exercise_sets', {
      'workoutSessionId': workout,
      'exerciseId': (await db.query('exercises')).first['id'],
      'setNumber': 1,
      'weight': 62.5,
      'reps': 8,
      'timestamp': DateTime(2026, 12, 1, 18).toIso8601String(),
    });

    AppLocale.update(const Locale('it'));
    final pages = _pages(
      await PdfReportService.buildWorkoutHistoryReport(weightUnit: 'kg'),
    );
    for (final word in ['Spinta', 'Allenamenti', 'Esercizio', '62,5']) {
      expect(pages, contains(word));
    }
  });

  test('typed quotes, dashes and line breaks keep a plain form', () {
    expect(PdfReportService.printable('l’ultima “serie”'), 'l\'ultima "serie"');
    expect(PdfReportService.printable('a – b — c • d'), 'a - b - c - d');
    expect(PdfReportService.printable('one\r\ntwo…'), 'one two...');
  });

  test('accents stay, emoji and control characters go', () {
    expect(PdfReportService.printable('più 💪forte\u0007\u0085'), 'più forte');
  });
}
