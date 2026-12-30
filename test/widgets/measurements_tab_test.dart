// Logging measurements: a value that can't be right is pointed out instead of
// being dropped, and the Body screen hears of what was logged. Real SQLite.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/body_measurement.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/screens/measurements_tab.dart';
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
    tempDir = Directory.systemTemp.createTempSync('gym_app_measurements');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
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

  testWidgets('a wrong value is marked, not dropped', (tester) async {
    final user = UserProvider();
    final body = BodyProvider();
    await tester.runAsync(user.initialize);
    await tester.runAsync(body.ensureLoaded);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: body),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('it'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: MeasurementsTab()),
        ),
      ),
    );
    final log = find.text(it.measureLog);
    await settle(tester, () => log.evaluate().isNotEmpty);
    await tester.tap(log);
    await tester.pumpAndSettle();

    Finder field(String label) => find.ancestor(
      of: find.text(label),
      matching: find.byType(TextField),
    );
    await tester.enterText(field(it.measureWaist), '84,5');
    await tester.scrollUntilVisible(
      field(it.measureBodyFat),
      100,
      scrollable: find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.enterText(field(it.measureBodyFat), '180');
    await tester.tap(find.text(it.commonSave));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(it.measureInvalid), findsOneWidget);

    await tester.enterText(field(it.measureBodyFat), '18');
    await tester.tap(find.text(it.commonSave));
    await settle(
      tester,
      () => body.latest(MeasurementType.bodyFat) != null,
    );
    expect(body.latest(MeasurementType.waist)!.value, 84.5);
    expect(body.latest(MeasurementType.bodyFat)!.value, 18);
  });

  testWidgets('under-18 users do not see body fat in list or log dialog',
      (tester) async {
    final user = UserProvider();
    final body = BodyProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await user.updateBody(
        (b) => b.copyWith(birthYear: () => DateTime.now().year - 16),
      );
      await body.ensureLoaded();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: body),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('it'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: MeasurementsTab()),
        ),
      ),
    );
    final log = find.text(it.measureLog);
    await settle(tester, () => log.evaluate().isNotEmpty);
    expect(find.text(it.measureWaist), findsOneWidget);
    expect(find.text(it.measureBodyFat), findsNothing);

    await tester.tap(log);
    await tester.pumpAndSettle();
    expect(find.text(it.measureWaist), findsWidgets);
    expect(find.text(it.measureBodyFat), findsNothing);
  });
}
