// Editing a weigh-in from its menu: the dialog owns its fields, so closing it
// (they still paint during the closing animation) throws nothing. Real SQLite.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/screens/weight_tracking_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_weigh_in');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    await db.insert('weight_entries', {
      'weight': 80.0,
      'date': DateTime(2026, 12, 1, 8).toIso8601String(),
      'notes': 'a digiuno',
    });
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> openEdit(WidgetTester tester) async {
    final user = UserProvider();
    await tester.runAsync(user.initialize);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider(create: (_) => ProgressProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('it'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const WeightTrackingScreen(),
        ),
      ),
    );
    final menu = find.byTooltip(it.measureEntryOptions);
    await settle(tester, () => menu.evaluate().isNotEmpty);
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text(it.commonEdit));
    await tester.pumpAndSettle();
    expect(find.text(it.weightEditTitle), findsOneWidget);
  }

  Finder field(int index) => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(TextField),
  ).at(index);

  testWidgets('saves the new weight and clears the note', (tester) async {
    await openEdit(tester);
    await tester.enterText(field(0), '79,5');
    await tester.enterText(field(1), ' ');
    await tester.tap(find.text(it.commonSave));
    await settle(
      tester,
      () => find.text(it.weightUpdated).evaluate().isNotEmpty,
    );

    expect(tester.takeException(), isNull);
    final row = (await tester.runAsync(() => db.query('weight_entries')))!;
    expect(row.single['weight'], 79.5);
    expect(row.single['notes'], isNull);
  });

  testWidgets('Cancel changes nothing', (tester) async {
    await openEdit(tester);
    await tester.enterText(field(0), '70');
    await tester.tap(find.text(it.commonCancel));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final row = (await tester.runAsync(() => db.query('weight_entries')))!;
    expect(row.single['weight'], 80.0);
  });
}
