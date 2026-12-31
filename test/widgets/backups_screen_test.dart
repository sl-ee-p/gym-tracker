// Plan 2 S1: Settings → Backups lists the dated copies with their counts,
// and "Back up now" writes today's copy. Real SQLite, a folder standing in
// for Downloads/PlateLog/auto, Italian on a 360 dp phone.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/screens/backups_screen.dart';
import 'package:gym_app/screens/settings/restore_flow.dart';
import 'package:gym_app/crypto/sealed_file.dart';
import 'package:gym_app/services/backup_encryption.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/db_snapshots.dart';
import 'package:gym_app/services/device_storage.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_key_vault.dart';
import '../helpers/folder_backup_store.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late FaultyStore store;
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_backups_screen');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    for (var i = 0; i < 3; i++) {
      await db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 1 + i, 18).toIso8601String(),
        'isCompleted': 1,
      });
    }
    store = FaultyStore(Directory(p.join(tempDir.path, 'auto'))..createSync());
    BackupService.store = store;
    BackupService.writeFixedFiles = false;
  });

  tearDown(() async {
    BackupService.store = const DownloadsBackupFileStore();
    BackupService.writeFixedFiles = true;
    await (await DatabaseHelper().database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    RestTimerController? restTimer,
  }) async {
    // Tall enough for the whole list: what is out of sight isn't built.
    tester.view.physicalSize = const Size(1080, 3300);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final workouts = WorkoutProvider();
    final progress = ProgressProvider();
    await tester.runAsync(() async {
      await user.initialize();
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
          if (restTimer != null) ChangeNotifierProvider.value(value: restTimer),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('it'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const BackupsScreen(),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('empty, then Back up now lists today\'s copy', (tester) async {
    await pumpScreen(tester);
    expect(find.text(it.backupsNever), findsOneWidget);
    expect(find.text(it.backupsDatedEmpty), findsOneWidget);

    await tester.tap(find.text(it.backupsNow));
    await settle(tester, () => store.names.isNotEmpty);
    await settle(
      tester,
      () => find.text(it.backupsSaved).evaluate().isNotEmpty,
    );

    expect(store.names, hasLength(1));
    expect(find.text(it.backupsDatedEmpty), findsNothing);
    // The check, and today's copy in the list.
    expect(find.text(it.settingsBackupSummary(3, 0, 0)), findsNWidgets(2));
    expect(find.text(it.backupsSaved), findsOneWidget);
    expect(
      find.textContaining(it.settingsLastBackup('').trim()),
      findsOneWidget,
    );
  });

  testWidgets('a verified backup says when, and what it holds',
      (tester) async {
    await tester.runAsync(BackupService.run);
    await pumpScreen(tester);
    final context = tester.element(find.byType(BackupsScreen));
    final at = (await BackupService.lastVerification())!.at;
    expect(find.text(it.backupsVerified(formatBackupTime(context, at))),
        findsOneWidget);
    expect(find.byIcon(Icons.verified_outlined), findsOneWidget);
    // The check, and today's copy in the list.
    expect(find.text(it.settingsBackupSummary(3, 0, 0)), findsNWidgets(2));
  });

  testWidgets('a backup cut short says so, and does not count as the last one',
      (tester) async {
    store.fault = Fault.cut;
    await pumpScreen(tester);
    await tester.tap(find.text(it.backupsNow));
    await settle(
        tester, () => find.byType(SnackBar).evaluate().isNotEmpty);

    final name = store.names.single;
    final reason = '$name: ${it.backupFailureDamaged}';
    expect(find.text(it.backupsFailed(reason)), findsOneWidget);
    expect(find.text(reason), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.byIcon(Icons.verified_outlined), findsNothing);
    expect(find.text(it.backupsNever), findsOneWidget);
    expect(find.text(it.backupsDatedEmpty), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a copy that is gone says so, and comes off the list', (
    tester,
  ) async {
    await tester.runAsync(BackupService.run);
    store.dir.listSync().single.deleteSync();
    await pumpScreen(tester);
    final gone = find.text(it.backupsGone);
    await settle(tester, () => gone.evaluate().isNotEmpty);
    expect(gone, findsOneWidget);
    expect(find.text(it.settingsRestoreButton), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(it.backupsForget));
    final empty = find.text(it.backupsDatedEmpty);
    await settle(tester, () => empty.evaluate().isNotEmpty);
    expect(empty, findsOneWidget);
    expect(await tester.runAsync(BackupService.datedBackups), isEmpty);
  });

  testWidgets('a copy deleted in the Files app meanwhile says so', (
    tester,
  ) async {
    await tester.runAsync(BackupService.run);
    await pumpScreen(tester);
    store.dir.listSync().single.deleteSync();

    await tester.tap(find.text(it.settingsRestoreButton));
    await settle(
      tester,
      () => find.text(it.backupsMissing).evaluate().isNotEmpty,
    );
    expect(find.text(it.backupsMissing), findsOneWidget);
  });

  /// Writes today's copy, changes it with [edit], and taps Restore on it.
  Future<void> restoreEdited(
    WidgetTester tester,
    void Function(Map<String, dynamic> tables) edit,
    Finder shown,
  ) async {
    await tester.runAsync(BackupService.run);
    final file = store.dir.listSync().single as File;
    final backup = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    edit(backup['tables'] as Map<String, dynamic>);
    file.writeAsStringSync(jsonEncode(backup));
    await pumpScreen(tester);
    await tester.tap(find.text(it.settingsRestoreButton));
    await settle(tester, () => shown.evaluate().isNotEmpty);
    expect(shown, findsOneWidget);
  }

  testWidgets('an incomplete copy is refused, naming what is missing',
      (tester) async {
    await restoreEdited(
      tester,
      (tables) => tables
        ..remove('exercise_sets')
        ..['workout_sessions'] = (tables['workout_sessions'] as List).sublist(1),
      find.text('Il backup è incompleto. Mancano: serie.\n'
          'Il backup non contiene quello che vi era stato salvato: '
          'allenamenti (2 su 3).'),
    );
    expect(find.text(it.settingsRestoreWarning), findsNothing);
  });

  testWidgets('a copy changed since shows a warning, and can be restored',
      (tester) async {
    await restoreEdited(
      tester,
      (tables) => (tables['workout_sessions'] as List).first['name'] = 'Spinta',
      find.text(it.backupWarningChanged),
    );
    expect(find.text(it.settingsRestoreWarning), findsOneWidget);
  });

  testWidgets('a test restore says it passed, and when', (tester) async {
    await tester.runAsync(BackupService.run);
    await pumpScreen(tester);
    expect(find.text(it.backupsTestBody), findsOneWidget);
    await tester.tap(find.text(it.backupsTestButton));
    await settle(
        tester, () => find.text(it.backupsTestPassed).evaluate().isNotEmpty);

    expect(find.text(it.backupsTestPassed), findsOneWidget);
    final last = (await tester.runAsync(BackupService.lastTrial))!;
    expect(last.fileName, store.names.single);
    final context = tester.element(find.byType(BackupsScreen));
    expect(
      find.textContaining(
          it.backupsTestLast(formatBackupTime(context, last.at))),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a test restore that fails says why', (tester) async {
    BackupService.trialFaultForTesting =
        (trial) => trial.delete('workout_sessions', where: 'id = 1');
    addTearDown(() => BackupService.trialFaultForTesting = null);
    await tester.runAsync(BackupService.run);
    await pumpScreen(tester);
    await tester.tap(find.text(it.backupsTestButton));
    await settle(
        tester, () => find.text(it.backupsTestFailed).evaluate().isNotEmpty);

    expect(
      find.text('Non è stato possibile caricare tutto il backup: '
          'allenamenti (2 su 3).'),
      findsOneWidget,
    );
    expect(await tester.runAsync(BackupService.lastTrial), isNull);
  });

  /// Restores a copy whose first workout was renamed to Spinta, and waits
  /// for [shown].
  Future<List<Object?>> restoreRenamed(
    WidgetTester tester,
    Finder shown,
  ) async {
    BackupService.rootStore = FolderStore(
        Directory(p.join(tempDir.path, 'root'))..createSync());
    addTearDown(() =>
        BackupService.rootStore = const DownloadsBackupFileStore.root());
    await restoreEdited(
      tester,
      (tables) => (tables['workout_sessions'] as List).first['name'] = 'Spinta',
      find.text(it.settingsRestoreWarning),
    );
    await tester.tap(find.widgetWithText(FilledButton, it.settingsRestoreButton));
    await settle(tester, () => shown.evaluate().isNotEmpty);
    expect(shown, findsOneWidget);
    final rows = await tester.runAsync(() =>
        DatabaseHelper().rawQuery('SELECT name FROM workout_sessions ORDER BY id'));
    return [for (final row in rows!) row['name']];
  }

  List<String> safetyCopies() => [
        for (final file in Directory(p.join(tempDir.path, 'root')).listSync())
          p.basename(file.path),
      ];

  testWidgets('a restore tries the copy out, then replaces the data',
      (tester) async {
    var trials = 0;
    BackupService.trialFaultForTesting = (trial) async {
      trials++;
      // Neither the safety copy nor the restore has started.
      expect(safetyCopies(), isEmpty);
    };
    addTearDown(() => BackupService.trialFaultForTesting = null);
    final names = await restoreRenamed(tester, find.byType(SnackBar));
    expect(trials, 1);
    expect(names, ['Spinta', null, null]);
    expect(safetyCopies(), hasLength(1));
  });

  testWidgets('a copy that fails its trial is never restored',
      (tester) async {
    BackupService.trialFaultForTesting =
        (trial) async => throw const FileSystemException('No space left');
    addTearDown(() => BackupService.trialFaultForTesting = null);
    final names = await restoreRenamed(
      tester,
      find.textContaining('Il backup non ha superato una prova di ripristino'),
    );
    expect(names, [null, null, null]);
    expect(safetyCopies(), isEmpty);
    expect(await tester.runAsync(DbSnapshots.pendingUndo), isNull);
  });

  testWidgets('a restore without the room for it says so, and changes nothing',
      (tester) async {
    DeviceStorage.freeBytesForTesting = (_) async => 0;
    addTearDown(() => DeviceStorage.freeBytesForTesting = null);
    final names = await restoreRenamed(
      tester,
      find.textContaining('Spazio insufficiente sul telefono'),
    );
    expect(names, [null, null, null]);
    expect(safetyCopies(), isEmpty);
    // The backup isn't blamed for it.
    expect(find.textContaining('prova di ripristino'), findsNothing);
  });

  testWidgets('a merge and a coach reset are named on the Undo card',
      (tester) async {
    await tester.runAsync(() async {
      final ids = [
        for (final row in await db.query('exercises', limit: 2)) row['id'] as int,
      ];
      await BackupService.mergeUndoable(ids.first, ids.last);
    });
    await pumpScreen(tester);
    expect(find.text(it.backupsUndoMerge), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(BackupService.resetCoachUndoable);
    await pumpScreen(tester);
    expect(find.text(it.backupsUndoCoachReset), findsOneWidget);
    expect(find.text(it.backupsUndoMerge), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Undo after Clear all data puts the workouts back',
      (tester) async {
    await tester.runAsync(BackupService.clearUndoable);
    // A rest left running belongs to the data Undo replaces (roadmap N4).
    final restTimer = RestTimerController(alerts: _SilentAlerts());
    addTearDown(restTimer.dispose);
    restTimer.start(const Duration(seconds: 90));
    await pumpScreen(tester, restTimer: restTimer);
    expect(find.text(it.backupsUndoClear), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, it.backupsUndo));
    // The dialog opens once it has counted the workouts Undo would drop.
    await settle(tester,
        () => find.widgetWithText(FilledButton, it.backupsUndoConfirmButton).evaluate().isNotEmpty);
    expect(find.text(it.backupsUndoConfirm), findsOneWidget);
    // Cancel and Undo are the same word in Italian.
    expect(it.backupsUndoConfirmButton, isNot(it.commonCancel));
    await tester.tap(find.widgetWithText(FilledButton, it.backupsUndoConfirmButton));
    await settle(
        tester, () => find.text(it.backupsUndone).evaluate().isNotEmpty);

    expect(find.text(it.backupsUndone), findsOneWidget);
    expect(find.text(it.backupsUndoClear), findsNothing);
    final rows = await tester.runAsync(() => DatabaseHelper()
        .rawQuery('SELECT COUNT(*) AS n FROM workout_sessions'));
    expect(rows!.single['n'], 3);
    expect(await tester.runAsync(DbSnapshots.pendingUndo), isNull);
    expect(restTimer.phase, RestTimerPhase.idle);
  });

  group('encrypted backups', () {
    late FakeKeyVault vault;

    setUp(() {
      BackupEncryption.vault = vault = FakeKeyVault();
      BackupEncryption.rounds = 10;
      BackupService.rootStore = FolderStore(
        Directory(p.join(tempDir.path, 'root'))..createSync(),
      );
    });

    tearDown(() {
      BackupEncryption.vault = const AndroidKeyVault();
      BackupEncryption.rounds = SealKey.defaultRounds;
      BackupService.rootStore = const DownloadsBackupFileStore.root();
    });

    Future<void> tap(WidgetTester tester, Finder button) async {
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<void> type(WidgetTester tester, List<String> texts) async {
      for (final (i, text) in texts.indexed) {
        await tester.enterText(find.byType(TextField).at(i), text);
      }
    }

    testWidgets('turned on: asks twice, writes the first one, and clears away '
        'the readable copy', (tester) async {
      await tester.runAsync(BackupService.run);
      expect(store.names.single, endsWith('.json'));
      await pumpScreen(tester);
      await tap(tester, find.text(it.backupLockTurnOn));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Nessuno può recuperarla'), findsOneWidget);

      await type(tester, ['corta', 'corta']);
      await tap(tester, find.text(it.passphraseEncrypt));
      expect(
        find.text(it.passphraseShort(BackupEncryption.minPassphrase)),
        findsOneWidget,
      );
      await type(tester, ['panca piana 2026', 'panca piana 2025']);
      await tap(tester, find.text(it.passphraseEncrypt));
      expect(find.text(it.passphraseDiffers), findsOneWidget);
      expect(await tester.runAsync(BackupEncryption.state), BackupLock.off);

      await type(tester, ['panca piana 2026', 'panca piana 2026']);
      await tester.tap(find.text(it.passphraseEncrypt));
      await tester.pump();
      // While it works there is no way out half-way.
      expect(find.text(it.passphraseWorking), findsOneWidget);
      final shown = find.text(it.backupPlainTitle);
      for (var i = 0; i < 200 && shown.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      expect(find.text(it.backupPlainBody(1)), findsOneWidget);
      await tester.tap(find.text(it.commonDelete));
      await settle(tester, () => store.names.length == 1);
      await settle(
        tester,
        () => find.byIcon(Icons.lock_outline).evaluate().length == 2,
      );
      expect(store.names.single, endsWith('.platelog'));
      expect(find.text(it.backupLockOn), findsOneWidget);
    });

    testWidgets('from another phone: a wrong passphrase, then the right one', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await BackupEncryption.turnOn('panca piana 2026');
        await BackupService.run();
      });
      vault.isAnotherPhone = true;
      await pumpScreen(tester);
      expect(find.text(it.backupLockMissing), findsOneWidget);

      await tester.tap(find.text(it.settingsRestoreButton).last);
      await settle(
        tester,
        () => find.text(it.passphraseAskTitle).evaluate().isNotEmpty,
      );
      await type(tester, ['panca']);
      await tester.tap(find.text(it.passphraseOpen));
      Future<void> until(Finder finder) async {
        for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpAndSettle();
      }

      await until(find.text(it.passphraseWrong));
      expect(find.text(it.passphraseWrong), findsOneWidget);
      // The next one is typed over it.
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.focusNode.hasFocus, isTrue);
      expect(field.controller.selection.end, 'panca'.length);
      expect(field.controller.selection.isCollapsed, isFalse);
      await type(tester, ['panca piana 2026']);
      await tester.tap(find.text(it.passphraseOpen));
      // What the file holds, as with any other.
      await until(find.text(it.settingsRestoreWarning));
      expect(find.text(it.settingsRestoreWarning), findsOneWidget);
      expect(find.text(it.passphraseAskTitle), findsNothing);
      await tap(tester, find.text(it.commonCancel));

      // Giving up says nothing more.
      await tester.tap(find.text(it.settingsRestoreButton).last);
      await until(find.text(it.passphraseAskTitle));
      await tap(tester, find.text(it.commonCancel));
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('turned off again', (tester) async {
      await tester.runAsync(() => BackupEncryption.turnOn('panca piana 2026'));
      await pumpScreen(tester);
      await tap(tester, find.byIcon(Icons.more_vert));
      await tap(tester, find.text(it.backupLockTurnOff));
      expect(find.text(it.backupLockOffConfirm), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, it.backupLockTurnOff));
      await settle(
        tester,
        () => find.text(it.backupLockOff).evaluate().isNotEmpty,
      );
      expect(find.text(it.backupLockOff), findsOneWidget);
    });
  });
}

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}
  @override
  Future<void> chime() async {}
  @override
  void dispose() {}
}
