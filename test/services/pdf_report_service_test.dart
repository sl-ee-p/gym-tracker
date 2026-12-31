// The PDF fonts are Latin-1 only: anything else must become a plain form or
// go, because a character the font lacks fails the whole export.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/models/body_settings.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/pdf_report_service.dart';
import 'package:gym_app/utils/app_date.dart';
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

/// The words of [pages], which are laid out one by one, as a sentence.
String _words(String pages) =>
    RegExp(r'\[\(((?:[^()\\]|\\.)*)\)\]TJ')
        .allMatches(pages)
        .map((m) => m[1]!.replaceAllMapped(RegExp(r'\\(.)'), (e) => e[1]!))
        .join(' ');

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
    expect(pages, isNot(contains('Corpo')));

    // With the body, from the first workout of the report on.
    Future<String> withBody(BodySettings body) async => _words(
      _pages(
        await PdfReportService.buildWorkoutHistoryReport(
          weightUnit: 'kg',
          body: body,
        ),
      ),
    );
    expect(await withBody(const BodySettings()), contains('Niente'));
    for (final (day, kg, waist) in [
      (1, 81.0, 88.0),
      (20, 79.0, 86.0),
      (29, 79.0, 85.5),
    ]) {
      final date = DateTime(2026, 12, day, 19).toIso8601String();
      await db.insert('weight_entries', {'weight': kg, 'date': date});
      await db.insert('body_measurements', {
        'type': 'waist',
        'value': waist,
        'date': date,
      });
    }
    for (final (day, sleep) in [
      ('2026-11-30', 4.0),
      ('2026-12-01', 7.0),
      ('2026-12-02', 8.0),
      ('2026-12-03', 0.0),
    ]) {
      await db.insert('daily_habits', {
        'day': day,
        'sleep': sleep,
        'water': 8.0,
      });
      await db.insert('food_entries', {
        'day': day,
        'name': 'Riso',
        'kcal': 2200,
        'protein': 120,
        'carbs': 250,
        'fat': 70,
        'fiber': 30,
      });
    }
    final full = await withBody(const BodySettings());
    for (final line in [
      'Corpo e abitudini',
      '88 > 85,5 cm (-2,5)',
      '7,5 h al giorno',
      '2 l al giorno',
      '2200 kcal al giorno',
      '120 g al giorno',
    ]) {
      expect(full, contains(line));
    }
    for (final (unit, amount) in [
      (WaterUnit.ml, '2000 ml al giorno'),
      (WaterUnit.ounce, 'fl oz al giorno'),
    ]) {
      expect(await withBody(BodySettings(waterUnit: unit)), contains(amount));
    }
    final quiet = await withBody(const BodySettings(hideCalories: true));
    expect(quiet, isNot(contains('kcal')));
    expect(quiet, contains('120 g al giorno'));
    final young = await withBody(
      BodySettings(birthYear: DateTime.now().year - 16),
    );
    expect(young, isNot(contains('120 g')));
    expect(young, contains('7,5 h al giorno'));
  });

  test('typed quotes, dashes and line breaks keep a plain form', () {
    expect(PdfReportService.printable('l’ultima “serie”'), 'l\'ultima "serie"');
    expect(PdfReportService.printable('a – b — c • d'), 'a - b - c - d');
    expect(PdfReportService.printable('one\r\ntwo…'), 'one two...');
  });

  test('accents stay, emoji and control characters go', () {
    expect(PdfReportService.printable('più 💪forte\u0007\u0085'), 'più forte');
  });

  test('a workout taller than one page spans pages cleanly', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final folder = Directory.systemTemp.createTempSync('gym_app_pdf_long');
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
    final exercises = await db.query('exercises');
    final workout = await db.insert('workout_sessions', {
      'date': DateTime(2026, 12, 5, 18).toIso8601String(),
      'name': 'Long Session',
      'duration': 95,
      'notes': 'All fifty sets completed.',
      'isCompleted': 1,
    });
    for (var i = 1; i <= 50; i++) {
      await db.insert('exercise_sets', {
        'workoutSessionId': workout,
        'exerciseId': exercises[i % 5]['id'],
        'setNumber': i,
        'weight': 50.0 + i,
        'reps': 8,
        'timestamp': DateTime(2026, 12, 5, 18, i).toIso8601String(),
      });
    }

    final pdf = await PdfReportService.buildWorkoutHistoryReport(
      weightUnit: 'kg',
    );
    final words = _words(_pages(pdf));
    expect(words, contains('Page 1 of 2'));
    expect(words, contains('Long Session'));
    expect(words, contains('51 kg'));
    expect(words, contains('100 kg'));
    expect(words, contains('All fifty sets completed.'));
  });

  group('by period', () {
    late Directory folder;
    late Database db;
    final today = startOfDay(DateTime.now());

    setUp(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      folder = Directory.systemTemp.createTempSync('gym_app_pdf_period');
      db = await DatabaseHelper().openDatabaseAt(p.join(folder.path, 'a.db'));
      DatabaseHelper.setDatabaseForTesting(db);
    });

    tearDown(() async {
      AppLocale.reset();
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      folder.deleteSync(recursive: true);
    });

    String say(DateTime day) =>
        '${'${day.day}'.padLeft(2, '0')}/'
        '${'${day.month}'.padLeft(2, '0')}/${day.year}';

    Future<void> workout(int daysAgo, {int hour = 18, bool done = true}) =>
        db.insert('workout_sessions', {
          'date': addDays(today, -daysAgo)
              .add(Duration(hours: hour))
              .toIso8601String(),
          'name': 'Day-$daysAgo',
          'isCompleted': done ? 1 : 0,
        });

    Future<String> report(ReportPeriod period, {BodySettings? body}) async =>
        _words(
          _pages(
            await PdfReportService.buildWorkoutHistoryReport(
              weightUnit: 'kg',
              period: period,
              body: body,
            ),
          ),
        );

    test('its first day whole, the day before not at all', () async {
      await workout(29, hour: 0);
      await workout(30, hour: 23);
      await workout(0, hour: 0);
      await workout(1, done: false);
      expect(await PdfReportService.countWorkouts(), {
        ReportPeriod.days30: 2,
        ReportPeriod.days90: 3,
        ReportPeriod.year: 3,
        ReportPeriod.all: 3,
      });
      final month = await report(ReportPeriod.days30);
      expect(month, contains('Day-29'));
      expect(month, contains('Day-0'));
      expect(month, isNot(contains('Day-30')));
      expect(month, isNot(contains('Day-1 ')));
      expect(
        month,
        contains('From ${say(addDays(today, -29))} to ${say(today)}'),
      );
      expect(month, contains('2 workouts'));
      final all = await report(ReportPeriod.all);
      expect(all, contains('From ${say(addDays(today, -30))}'));
      expect(all, contains('3 workouts'));
    });

    test('nothing in it, and nothing at all', () async {
      expect(await report(ReportPeriod.all), contains('No completed workouts yet'));
      await workout(60);
      final month = await report(ReportPeriod.days30);
      expect(month, contains('No completed workouts in this period'));
      expect(month, isNot(contains('Day-60')));
    });

    test('more than a hundred workouts are all there', () async {
      for (var i = 0; i < 130; i++) {
        await workout(i);
      }
      final all = await report(ReportPeriod.all);
      expect(all, contains('130 workouts'));
      for (final i in [0, 99, 100, 129]) {
        expect(all, contains('Day-$i '), reason: '$i');
      }
    });

    test('the habits of one’s own, counted as on their page', () async {
      Future<int> habit(
        String name, {
        String? key,
        String kind = 'check',
        double target = 1,
        String? archivedAt,
      }) => db.insert('habit_definitions', {
        'name': name,
        'key': key,
        'kind': kind,
        'target': target,
        'archivedAt': archivedAt,
      });
      Future<void> log(int habit, int daysAgo, [double value = 1]) =>
          db.insert('habit_logs', {
            'day': DailyHabits.keyOf(addDays(today, -daysAgo)),
            'habitId': habit,
            'value': value,
          });
      final read = await habit('Reading');
      final walk = await habit('Walking', kind: 'count', target: 20);
      final old = await habit('Smoking', archivedAt: '2026-01-01');
      final never = await habit('Juggling');
      await habit('', key: 'weighIn');
      expect(never, isPositive);
      // From before the period on: all of it counts, but for today.
      for (final day in [40, 10, 9, 8]) {
        await log(read, day);
      }
      // Its first day is in the period; half of the target isn't done.
      await log(walk, 4, 20);
      await log(walk, 3, 10);
      await log(walk, 0, 25);
      await log(old, 3);
      for (final day in [2, 5]) {
        await db.insert('weight_entries', {
          'weight': 80.0,
          'date': addDays(today, -day).toIso8601String(),
        });
      }
      final words = await report(
        ReportPeriod.days30,
        body: const BodySettings(),
      );
      expect(words, contains('Reading 3 of 29 days'));
      expect(words, contains('Walking 2 of 5 days'));
      expect(words, contains('2 of 5 days'));
      expect(words, isNot(contains('Smoking')));
      expect(words, isNot(contains('Juggling')));
      AppLocale.update(const Locale('it'));
      final l10n = AppLocale.l10n;
      expect(
        await report(ReportPeriod.days30, body: const BodySettings()),
        contains('${l10n.habitWeighIn} 2 di 5 giorni'),
      );
    });
  });
}
