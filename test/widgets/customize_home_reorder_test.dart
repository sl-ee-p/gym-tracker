// Plan 7 Q1: Customise home moved from ReorderableListView.onReorder to
// onReorderItem, whose newIndex is counted after the dragged row is removed.
// A real drag on the real screen pins down that a row lands where it is
// dropped, in both directions, and that the stored layout matches.

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/home_block.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/screens/customize_home_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late UserProvider user;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_customize_home');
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

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    user = UserProvider();
    await tester.runAsync(user.initialize);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: user,
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CustomizeHomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Drags the handle of row [from] by [rows] row heights (negative = up).
  Future<void> dragRow(WidgetTester tester, int from, double rows) async {
    final handles = find.byIcon(Icons.drag_handle);
    final rowHeight =
        tester.getCenter(handles.at(1)).dy - tester.getCenter(handles.at(0)).dy;
    final gesture = await tester.startGesture(
      tester.getCenter(handles.at(from)),
    );
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(0, rowHeight * rows / 10));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  /// The layout is written to SQLite (real I/O) from the drag's callback,
  /// which runs in the test's fake-async zone: let real time pass and pump in
  /// turns until the provider holds a saved layout.
  Future<void> saved(WidgetTester tester) async {
    for (var i = 0; i < 100 && user.homeLayout == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  List<HomeBlock> stored() => HomeLayoutCodec.parse(user.homeLayout).order;

  testWidgets('dragging a row down two places drops it there', (tester) async {
    await pumpScreen(tester);
    await dragRow(tester, 0, 2);
    await saved(tester);

    expect(stored(), [
      HomeBlock.body,
      HomeBlock.welcome,
      HomeBlock.workout,
      HomeBlock.quickActions,
      HomeBlock.heatmap,
      HomeBlock.recent,
      HomeBlock.weightGoal,
    ]);
  });

  testWidgets('dragging a row up two places drops it there', (tester) async {
    await pumpScreen(tester);
    await dragRow(tester, 4, -2);
    await saved(tester);

    expect(stored(), [
      HomeBlock.workout,
      HomeBlock.body,
      HomeBlock.heatmap,
      HomeBlock.welcome,
      HomeBlock.quickActions,
      HomeBlock.recent,
      HomeBlock.weightGoal,
    ]);
  });

  testWidgets('Material strings stay Italian under material_ui', (
    tester,
  ) async {
    late MaterialLocalizations material;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('it'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            material = MaterialLocalizations.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(material.cancelButtonLabel, 'Annulla');
    expect(material.formatMonthYear(DateTime(2026, 12)), 'dicembre 2026');
  });
}
