// Plan 7 Q4 split Settings into one widget per section. These pin what the
// screen does end to end, on real providers and a real SQLite database, in
// Italian on a 360 dp phone: every section renders, the name edits, and
// Clear all data reloads every provider (lib/services/data_reload.dart).

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/file_share.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/body/photo_measure.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/settings_screen.dart';
import 'package:gym_app/services/body_photo_store.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/folder_backup_store.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late UserProvider user;
  late WorkoutProvider workouts;
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_settings');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    BodyPhotoStore.directoryOverride = () async =>
        Directory(p.join(tempDir.path, 'photos'));
    final exercise = (await db.query('exercises', limit: 1)).single;
    final workoutId = await db.insert('workout_sessions', {
      'date': DateTime(2026, 12, 1, 18).toIso8601String(),
      'isCompleted': 1,
    });
    await db.insert('exercise_sets', {
      'workoutSessionId': workoutId,
      'exerciseId': exercise['id'],
      'setNumber': 1,
      'weight': 60.0,
      'reps': 8,
      'timestamp': DateTime(2026, 12, 1, 18, 5).toIso8601String(),
    });
  });

  tearDown(() async {
    BodyPhotoStore.directoryOverride = null;
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    user = UserProvider();
    workouts = WorkoutProvider();
    final exercises = ExerciseProvider();
    final progress = ProgressProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await user.updateUserName('Sam');
      await Future.wait([
        exercises.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProvider.value(
            value: CoachProvider()
              ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: true),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('it'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('every section renders, in order', (tester) async {
    await pumpScreen(tester);
    final titles = [
      it.settingsProfile,
      it.settingsUnits,
      it.settingsGoals,
      it.settingsWorkoutSection,
      it.settingsReminders,
      it.settingsExerciseLibrary,
      it.settingsAppearance,
      it.settingsAbout,
      it.settingsDataManagement,
    ];
    double? lastTop;
    for (final title in titles) {
      final finder = find.text(title);
      await scrollTo(tester, finder);
      expect(finder, findsOneWidget, reason: title);
      // Each title sits below the previous one in the scrolled list.
      final top =
          tester.getTopLeft(finder).dy +
          tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .pixels;
      if (lastTop != null) expect(top, greaterThan(lastTop), reason: title);
      lastTop = top;
    }
  });

  testWidgets('the name edits and saves', (tester) async {
    await pumpScreen(tester);
    expect(find.text('Sam'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Sam'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Alex');
    await tester.tap(find.byIcon(Icons.check));
    // The name is saved with real database I/O: let real time pass and pump
    // in turns.
    for (var i = 0; i < 100 && user.userName != 'Alex'; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(user.userName, 'Alex');
    expect(find.text('Alex'), findsOneWidget);
  });

  testWidgets('a name can be taken off again', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  ');
    await tester.tap(find.byIcon(Icons.check));
    for (var i = 0; i < 100 && user.userName == 'Sam'; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(user.hasName, isFalse);
    expect(find.text('Sam'), findsNothing);
  });

  /// Opens the dialog, which looks for body photos on disk first.
  Future<void> askToClear(WidgetTester tester) async {
    await scrollTo(tester, find.text(it.commonClear));
    await tester.tap(find.text(it.commonClear));
    final confirm = find.widgetWithText(FilledButton, it.settingsClearAll);
    for (var i = 0; i < 100 && confirm.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('Clear all data says that it keeps the body photos', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final picture = File(p.join(tempDir.path, 'in.jpg'))
        ..writeAsBytesSync(img.encodeJpg(img.Image(width: 30, height: 40)));
      await BodyPhotoStore().add(picture.path, PhotoView.front);
    });
    await pumpScreen(tester);
    await askToClear(tester);
    expect(find.textContaining(it.bodyClearKeepsPhotos), findsOneWidget);
    await tester.tap(find.text(it.commonCancel));
    await tester.pumpAndSettle();
    expect(workouts.workoutHistory, isNotEmpty);
  });

  testWidgets('Clear all data reloads every provider', (tester) async {
    await pumpScreen(tester);
    expect(workouts.workoutHistory, isNotEmpty);

    await askToClear(tester);
    expect(find.textContaining(it.bodyClearKeepsPhotos), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, it.settingsClearAll));
    // The snapshot, the clear and the reload are real database I/O, resumed
    // from this test's fake-async zone: let real time pass and pump in turns.
    // Wait for the end of the flow (the "cleared" SnackBar), not the first
    // reloaded provider: under a loaded full-suite run the SnackBar came after
    // the test and its timer outlived it.
    final cleared = find.text(it.settingsCleared);
    for (var i = 0; i < 500 && cleared.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(cleared, findsOneWidget);
    // Let the SnackBar time out.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(workouts.workoutHistory, isEmpty);
    expect(user.userName, isNot('Sam'));
  });

  testWidgets('an export can be shared at once, and says when it cannot', (
    tester,
  ) async {
    final folder = Directory(p.join(tempDir.path, 'root'))..createSync();
    BackupService.rootStore = FolderStore(folder);
    FileShare.isAvailableForTesting = true;
    var address = Uri.tryParse('content://media/7');
    final asked = <String>[];
    FileShare.addressOf = (name) async {
      asked.add(name);
      return address;
    };
    const channel = MethodChannel('com.slp.platelog/share');
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return true;
    });
    addTearDown(() {
      BackupService.rootStore = const DownloadsBackupFileStore.root();
      FileShare.isAvailableForTesting = null;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      );
    });
    await pumpScreen(tester);

    Future<void> export() async {
      await scrollTo(tester, find.text(it.settingsExport));
      await tester.tap(find.text(it.settingsExport));
      await tester.pumpAndSettle();
      await tester.tap(find.text(it.exportZip));
      final done = find.text(it.settingsExportDone);
      for (var i = 0; i < 200 && done.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining(it.exportZipBody), findsOneWidget);
      await tester.tap(find.text(it.exportShare));
      await tester.pumpAndSettle();
    }

    await export();
    final name = p.basename(folder.listSync().single.path);
    expect(name, endsWith('.zip'));
    expect(asked, [name]);
    expect((calls.single.arguments as Map)['mimeType'], 'application/zip');
    expect(find.text(it.exportShareFailed), findsNothing);

    address = null;
    await export();
    expect(calls, hasLength(1));
    expect(find.text(it.exportShareFailed), findsOneWidget);
  });
}
