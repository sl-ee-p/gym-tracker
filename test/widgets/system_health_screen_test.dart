// Roadmap P2-M9: Settings → System health, and the diagnostics it copies.
// Real SQLite, a folder standing in for Downloads/PlateLog/auto, the
// notification plugin's own channel answering for Android.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/app_version.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/settings/system_health_screen.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/db_snapshots.dart';
import 'package:gym_app/services/device_storage.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/folder_backup_store.dart';

const _notifications = MethodChannel(
  'dexterous.com/flutter/local_notifications',
);

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late FaultyStore store;
  late DateTime clock;
  late bool notificationsAllowed;
  late bool exactAlarms;
  String? copied;
  final en = lookupAppLocalizations(const Locale('en'));
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_health');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    Directory folder(String name) =>
        Directory(p.join(tempDir.path, name))..createSync();
    BackupService.store = store = FaultyStore(folder('auto'));
    BackupService.writeFixedFiles = false;
    clock = DateTime(2026, 12, 1, 18);
    BackupService.now = () => clock;
    final snapshots = folder('snapshots');
    DbSnapshots.directoryOverride = () async => snapshots;
    DeviceStorage.freeBytesForTesting = (_) async => 12 * 1024 * 1024 * 1024;

    final exercise = await db.insert('exercises', {
      'name': 'Panca segreta',
      'categoryId': 1,
    });
    final workout = await db.insert('workout_sessions', {
      'date': clock.toIso8601String(),
      'name': 'Giornata privata',
      'notes': 'spalla dolorante',
      'isCompleted': 1,
    });
    for (var set = 1; set <= 3; set++) {
      await db.insert('exercise_sets', {
        'workoutSessionId': workout,
        'exerciseId': exercise,
        'setNumber': set,
        'weight': 81.25,
        'reps': 7,
        'timestamp': clock.toIso8601String(),
      });
    }

    notificationsAllowed = true;
    exactAlarms = true;
    copied = null;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      _notifications,
      (call) async => switch (call.method) {
        'areNotificationsEnabled' => notificationsAllowed,
        'canScheduleExactNotifications' => exactAlarms,
        _ => null,
      },
    );
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
  });

  tearDown(() async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_notifications, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    BackupService.store = const DownloadsBackupFileStore();
    BackupService.writeFixedFiles = true;
    BackupService.now = DateTime.now;
    DbSnapshots.directoryOverride = null;
    DeviceStorage.freeBytesForTesting = null;
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  /// Every value read is one more round between SQLite's isolate and the
  /// test's clock.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// 360 dp wide, and tall enough to hold every card at once.
  Future<void> pumpScreen(WidgetTester tester, Locale locale) async {
    tester.view.physicalSize = const Size(1080, 7500);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final user = UserProvider();
    await tester.runAsync(user.initialize);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider(create: (_) => ExerciseProvider()),
          ChangeNotifierProvider(create: (_) => WorkoutProvider()),
          ChangeNotifierProvider(create: (_) => ProgressProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            AppLocale.update(Localizations.localeOf(context));
            return child!;
          },
          home: const SystemHealthScreen(),
        ),
      ),
    );
    await settle(tester);
  }

  /// Two dated copies, of 1 and 2 December.
  Future<void> writeTwoCopies(WidgetTester tester) => tester.runAsync(() async {
    await BackupService.run();
    clock = DateTime(2026, 12, 2, 18);
    await BackupService.run();
  });

  Future<String> copy(WidgetTester tester, AppLocalizations l10n) async {
    await tester.tap(find.text(l10n.healthCopy));
    await tester.pump();
    expect(find.text(l10n.healthCopied), findsOneWidget);
    return copied!;
  }

  for (final (locale, l10n) in [
    (const Locale('en'), en),
    (const Locale('it'), it),
  ]) {
    testWidgets('shows every value (${locale.languageCode})', (tester) async {
      await writeTwoCopies(tester);
      await pumpScreen(tester, locale);

      expect(find.text(versionLabel()), findsOneWidget);
      expect(find.text('${DatabaseHelper.schemaVersion}'), findsOneWidget);
      expect(
        find.text(locale.languageCode == 'it' ? '12,0 GB' : '12.0 GB'),
        findsOneWidget,
      );
      expect(find.text(l10n.settingsBackupSummary(1, 3, 0)), findsOneWidget);
      expect(find.text(l10n.healthCopiesValue(2, 2)), findsOneWidget);
      expect(find.text(l10n.healthTrialNever), findsOneWidget);
      expect(find.text(l10n.healthUndoNone), findsOneWidget);
      expect(find.text(l10n.healthAllowed), findsNWidgets(2));
      expect(find.text(l10n.settingsKilograms), findsOneWidget);
      final shown = locale.languageCode == 'it'
          ? l10n.languageItalian
          : l10n.languageEnglish;
      expect(
        find.text('${l10n.settingsLanguageSystem} ($shown)'),
        findsOneWidget,
      );
      expect(find.text(l10n.healthUnknown), findsNothing);
      expect(find.byIcon(Icons.error_outline), findsNothing);
    });
  }

  testWidgets('the diagnostics are what the screen shows, without training '
      'data', (tester) async {
    await writeTwoCopies(tester);
    await pumpScreen(tester, const Locale('it'));

    final text = await copy(tester, it);
    // The preview is the copied text, to the letter.
    expect(
      tester.widget<SelectableText>(find.byType(SelectableText)).data,
      text,
    );
    expect(text, contains('version: ${versionLabel()}'));
    expect(text, contains('database version: ${DatabaseHelper.schemaVersion}'));
    expect(text, contains('data check: not run'));
    expect(text, contains('last backup: verified, 2026-12-02 18:00'));
    expect(text, contains('daily copies: 2 on record, 2 present'));
    expect(text, contains('notifications: allowed'));
    expect(text, contains('language: system (it)'));

    final names = await tester.runAsync(
      () => db.query('exercises', columns: ['name']),
    );
    expect(names, isNotEmpty);
    for (final row in names!) {
      expect(text, isNot(contains(row['name']! as String)));
    }
    for (final private in [
      'privata',
      'dolorante',
      '81.25',
      'workouts',
      'sets',
    ]) {
      expect(text, isNot(contains(private)));
    }
  });

  testWidgets('counts go in only when ticked', (tester) async {
    await pumpScreen(tester, const Locale('en'));
    await tester.tap(find.text(en.healthCounts));
    await tester.pump();
    final text = await copy(tester, en);
    expect(text, contains('\nworkouts: 1\nsets: 3\n'));
    expect(text, isNot(contains('Panca segreta')));

    await tester.tap(find.text(en.healthCounts));
    await tester.pump();
    expect(await copy(tester, en), isNot(contains('workouts: ')));
  });

  testWidgets('the check names what it finds, and the diagnostics only the '
      'kind and number', (tester) async {
    await pumpScreen(tester, const Locale('en'));
    await tester.tap(find.text(en.healthCheckButton));
    await settle(tester);
    expect(find.text(en.healthCheckClean), findsOneWidget);
    expect(await copy(tester, en), contains('data check: clean'));

    await tester.runAsync(
      () => db.update('exercise_sets', {'workoutSessionId': 987654}),
    );
    await tester.tap(find.text(en.healthCheckButton));
    await settle(tester);
    expect(find.text(en.healthCheckFound), findsOneWidget);
    expect(
      find.textContaining(en.healthFindSetWithoutWorkout(3)),
      findsOneWidget,
    );
    final text = await copy(tester, en);
    expect(text, contains('data check: setWithoutWorkout 3'));
    expect(text, isNot(contains('987654')));
  });

  testWidgets('supersets without a workout and without an exercise are one '
      'line', (tester) async {
    await tester.runAsync(() async {
      for (final (workout, exercise) in [(1, 8888), (9999, 1)]) {
        await db.insert('workout_exercise_groups', {
          'workoutSessionId': workout,
          'exerciseId': exercise,
          'groupId': 1,
          'groupOrder': 0,
        });
      }
    });
    await pumpScreen(tester, const Locale('en'));
    await tester.tap(find.text(en.healthCheckButton));
    await settle(tester);
    expect(find.textContaining(en.healthFindGroup(2)), findsOneWidget);
    expect(find.textContaining(en.healthFindGroup(1)), findsNothing);
  });

  for (final l10n in [en, it]) {
    testWidgets('the clean-up says what goes, does it, and leaves the rest, in '
        '${l10n.localeName}', (tester) async {
      await tester.runAsync(() async {
        await db.insert('habit_logs', {
          'day': '2026-12-01',
          'habitId': 999,
          'value': 1,
        });
        await db.insert('workout_templates', {
          'name': 'Broken',
          'exerciseIds': '1,9999',
          'createdDate': '2026-12-01',
        });
        await db.insert('exercise_sets', {
          'workoutSessionId': 1,
          'exerciseId': 8888,
          'setNumber': 1,
          'weight': 40.0,
          'reps': 8,
          'timestamp': '2099-01-01T10:00:00.000',
        });
      });
      await pumpScreen(tester, Locale(l10n.localeName));
      expect(find.text(l10n.healthCleanButton), findsNothing);
      await tester.tap(find.text(l10n.healthCheckButton));
      await settle(tester);
      expect(tester.takeException(), isNull);
      final date = l10n.localeName == 'it' ? '01/12/2026' : '1/12/2026';
      expect(find.text(l10n.healthWhereFuture(date)), findsOneWidget);

      final clean = find.text(l10n.healthCleanButton);
      await tester.tap(clean);
      await settle(tester);
      expect(tester.takeException(), isNull);
      for (final said in [
        '• ${l10n.healthFindHabitLog(1)}',
        '• ${l10n.healthCleanTemplates(1)}',
        l10n.healthCleanSets(1),
        l10n.healthCleanSafe,
      ]) {
        expect(find.textContaining(said), findsOneWidget, reason: said);
      }
      // Not without a yes.
      await tester.tap(find.widgetWithText(TextButton, l10n.commonCancel));
      await settle(tester);
      expect(await tester.runAsync(() => db.query('habit_logs')), hasLength(1));

      await tester.tap(clean);
      await settle(tester);
      await tester.tap(clean.last);
      await settle(tester);
      await settle(tester);
      expect(find.text(l10n.healthCleanDone), findsOneWidget);
      expect(clean, findsNothing);
      expect(await tester.runAsync(() => db.query('habit_logs')), isEmpty);
      expect(find.text(l10n.healthWhereFuture(date)), findsOneWidget);
      expect(find.textContaining(l10n.backupsUndoRepair), findsOneWidget);
    });
  }

  testWidgets('a dated copy deleted by hand is counted as gone', (
    tester,
  ) async {
    await writeTwoCopies(tester);
    await tester.runAsync(() => store.delete('platelog_2026-12-01.json'));
    await pumpScreen(tester, const Locale('it'));
    expect(find.text(it.healthCopiesValue(2, 1)), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(await copy(tester, it), contains('2 on record, 1 present'));
  });

  testWidgets('storage that refuses or never answers is not "missing"', (
    tester,
  ) async {
    await writeTwoCopies(tester);
    for (final fault in [Fault.readThrows, Fault.readHangs]) {
      store.fault = fault;
      await tester.pumpWidget(const SizedBox());
      await pumpScreen(tester, const Locale('it'));
      if (fault == Fault.readHangs) {
        // The rest is on screen while storage thinks.
        expect(find.text(it.healthCopiesChecking(2)), findsOneWidget);
        await tester.pump(BackupService.storageTimeout);
        await tester.pump();
      }
      expect(find.text(it.healthCopiesUnknown(2)), findsOneWidget);
      expect(await copy(tester, it), contains('2 on record, unknown present'));
    }
  });

  testWidgets('a failed backup says why; the diagnostics leave the details '
      'out', (tester) async {
    await tester.runAsync(BackupService.run);
    clock = DateTime(2026, 12, 2, 18);
    store.fault = Fault.writeThrows;
    await tester.runAsync(BackupService.run);
    store.fault = null;
    await pumpScreen(tester, const Locale('it'));
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    final text = await copy(tester, it);
    expect(text, contains('last backup: failed ('));
    expect(text, isNot(contains('No space left')));
    expect(text, isNot(contains('platelog_')));
  });

  testWidgets('permissions refused are shown, and read again on return', (
    tester,
  ) async {
    notificationsAllowed = false;
    exactAlarms = false;
    await pumpScreen(tester, const Locale('it'));
    expect(find.text(it.healthNotificationsOff), findsOneWidget);
    expect(find.text(it.healthExactAlarmsOff), findsOneWidget);

    notificationsAllowed = true;
    exactAlarms = true;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    expect(find.text(it.healthAllowed), findsNWidgets(2));
  });

  testWidgets('a waiting Undo is named', (tester) async {
    await tester.runAsync(() async {
      final file = await DbSnapshots.ofOpenDatabase(
        db,
        DbSnapshots.clearReason,
      );
      await DbSnapshots.recordUndo(file, DbSnapshots.clearReason);
    });
    await pumpScreen(tester, const Locale('it'));
    expect(find.text(it.healthUndoNone), findsNothing);
    expect(await copy(tester, it), contains('undo: clear, '));
  });

  testWidgets('one value that cannot be read leaves the rest', (tester) async {
    DeviceStorage.freeBytesForTesting = (_) async => throw StateError('no');
    await pumpScreen(tester, const Locale('en'));
    expect(find.text(en.healthUnknown), findsOneWidget);
    expect(find.text('${DatabaseHelper.schemaVersion}'), findsOneWidget);
    expect(await copy(tester, en), contains('free storage: unknown'));
  });
}
