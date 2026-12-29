// Plan 1 V2 item 5: editing a default category in Italian shows its
// translated name, and saving it unchanged keeps the stored English one.
// Real SQLite, Italian.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/screens/categories_screen.dart';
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
    tempDir = Directory.systemTemp.createTempSync('gym_app_categories_edit');
    db = await DatabaseHelper()
        .openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db'));
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  testWidgets('a default category edits translated and saves as stored',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final exercises = ExerciseProvider();
    await tester.runAsync(exercises.initialize);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: exercises,
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('it'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CategoriesScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    final legs = (await tester.runAsync(() => db.query('exercise_categories',
        where: 'name = ?', whereArgs: ['Legs'])))!.single;
    final label = find.text(it.categoryLegs);
    expect(label, findsOneWidget);
    await tester.tap(label);
    await tester.pumpAndSettle();
    expect(find.text(it.categoriesEdit), findsOneWidget);
    expect(
      find.widgetWithText(TextFormField, it.categoryLegs),
      findsOneWidget,
    );

    await tester.tap(find.text(it.commonSave));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    final after = (await tester.runAsync(() => db.query('exercise_categories',
        where: 'id = ?', whereArgs: [legs['id']])))!.single;
    expect(after['name'], 'Legs');
    expect(after['description'], isNotNull);

    // An emptied description used to come back.
    await tester.pumpAndSettle();
    await tester.tap(find.text(it.categoryLegs));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, '');
    await tester.tap(find.text(it.commonSave));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    final emptied = (await tester.runAsync(() => db.query('exercise_categories',
        where: 'id = ?', whereArgs: [legs['id']])))!.single;
    expect(emptied['description'], isNull);
  });

  // Audit A13: the count is what the library shows; archived ones are named.
  testWidgets('a category counts its archived exercises apart',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final exercises = ExerciseProvider();
    late int active;
    await tester.runAsync(() async {
      final legs = (await db.query('exercise_categories',
          where: 'name = ?', whereArgs: ['Legs'])).single['id'];
      final rows = await db.query('exercises',
          where: 'categoryId = ?', whereArgs: [legs]);
      await db.update('exercises', {'archivedAt': '2026-12-01T10:00:00.000'},
          where: 'id = ?', whereArgs: [rows.first['id']]);
      active = rows.length - 1;
      await exercises.initialize();
    });
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: exercises,
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('it'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CategoriesScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(
      find.textContaining(
          '${it.categoriesExerciseCount(active)} · ${it.categoriesArchivedCount(1)}'),
      findsOneWidget,
    );
  });
}
