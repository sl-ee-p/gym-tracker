// Progress → Body Weight: the trend is the line, over any range, and the
// weigh-ins are the dots.

import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/progress_date_range.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/screens/body/weight_note.dart';
import 'package:gym_app/screens/progress/body_weight_tab.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  testWidgets('the trend and the weekly pace', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('weight_tab');
    final user = UserProvider(), progress = ProgressProvider();
    late Database db;
    await tester.runAsync(() async {
      db = await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db'));
      DatabaseHelper.setDatabaseForTesting(db);
      final now = DateTime.now();
      for (var days = 60; days >= 0; days--) {
        await db.insert('weight_entries', {
          // Steady for a month, then half a kilo a week less.
          'weight': 80 - (days < 30 ? (30 - days) / 14 : 0),
          'date': now.subtract(Duration(days: days)).toIso8601String(),
        });
      }
      await user.initialize();
      await progress.initialize(savedDateRange: ProgressDateRange.last30.name);
    });
    addTearDown(() async {
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      dir.deleteSync(recursive: true);
    });
    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: progress),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: WeightProgressTab()),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    // The dates at both ends stay within the chart.
    final chart = tester.getRect(find.byType(LineChart));
    final dates = find.descendant(
      of: find.byType(LineChart),
      matching: find.textContaining(RegExp(r'^\d+/\d+$')),
    );
    expect(dates, findsAtLeast(2));
    for (final date in dates.evaluate()) {
      final rect = tester.getRect(find.byWidget(date.widget));
      expect(rect.right, lessThanOrEqualTo(chart.right + .5));
      expect(rect.left, greaterThanOrEqualTo(chart.left - .5));
    }
    expect(tester.takeException(), isNull);
    final rows = progress.weightProgressData;
    expect(rows.length, inInclusiveRange(29, 32));
    // Not started anew at the edge of the range: a month at 80 was before it.
    expect(rows.first['trend'], closeTo(80, .1));
    final weekly = progress.weeklyWeightChange!;
    expect(weekly, closeTo(-.5, .06));
    expect(
      find.text(
        l10n.bodyRate(
          formatChange(weekly, 'kg'),
          formatSigned(weekly / (rows.last['trend'] as double) * 100),
        ),
      ),
      findsOneWidget,
    );
    final [trend, dots] = tester
        .widget<LineChart>(find.byType(LineChart))
        .data
        .lineBarsData;
    expect(trend.dotData.show, isFalse);
    expect(dots.barWidth, 0);
    expect(trend.spots.length, dots.spots.length);
  });
}
