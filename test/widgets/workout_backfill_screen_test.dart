// Plan 3 H3: the workout screen for a past workout: the header names the
// day instead of a clock, there is no rest timer button and no check-in,
// and Finish asks how long it took. Real SQLite, Italian, 360 dp.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/l10n_format.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/workout_screen.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/folder_backup_store.dart';

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}

  @override
  Future<void> chime() async {}

  @override
  void dispose() {}
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final it = lookupAppLocalizations(const Locale('it'));
  final start = DateTime(2026, 12, 5, 18);

  setUp(() async {
    // Readiness prompt on, so the check-in card would show in a live one.
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_backfill_screen');
    db = await DatabaseHelper()
        .openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db'));
    DatabaseHelper.setDatabaseForTesting(db);
    BackupService.store =
        FolderStore(Directory(p.join(tempDir.path, 'auto'))..createSync());
    BackupService.writeFixedFiles = false;
  });

  tearDown(() async {
    BackupService.store = const DownloadsBackupFileStore();
    BackupService.writeFixedFiles = true;
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('no clock, timer or check-in; Finish asks the duration',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final workouts = WorkoutProvider();
    final progress = ProgressProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await user.updateReadinessPrompt(true);
      await Future.wait([
        exercises.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
      await workouts.startBackfill(start);
      // An empty workout offers to discard instead of finishing.
      await workouts.addSet(
          exerciseId: exercises.exercises.first.id!, weight: 40, reps: 8);
    });
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: user),
        ChangeNotifierProvider.value(value: exercises),
        ChangeNotifierProvider.value(value: workouts),
        ChangeNotifierProvider.value(value: progress),
        ChangeNotifierProvider.value(
          value: CoachProvider()
            ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: true),
        ),
        ChangeNotifierProvider(
          create: (_) => RestTimerController(alerts: _SilentAlerts()),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('it'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          AppLocale.update(Localizations.localeOf(context));
          return child!;
        },
        home: const WorkoutScreen(),
      ),
    ));
    await settle(tester, () => true);

    expect(
      find.text(it.workoutBackfillHeader(
          L10nFormat.date(start), L10nFormat.clock(start))),
      findsOneWidget,
    );
    expect(find.text(it.restTimerTitle), findsNothing);
    expect(find.text(it.readinessTitle), findsNothing);

    await tester.tap(find.byTooltip(it.workoutOptions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(it.workoutComplete));
    await tester.pumpAndSettle();
    expect(find.text(it.workoutBackfillDuration), findsOneWidget);
    // Nothing to save as a duration: it used to be stored as an hour.
    for (final text in ['', '0', 'abc']) {
      await tester.enterText(find.byType(TextField).last, text);
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(
                FilledButton, it.workoutCompleteConfirmButton))
            .enabled,
        isFalse,
        reason: text,
      );
    }
    await tester.enterText(find.byType(TextField).last, '42');
    await tester.pump();
    await tester.tap(find.text(it.workoutCompleteConfirmButton));
    // Until the whole finish flow is over: the history reload and the
    // automatic backup, with its check, run after the workout stops being
    // active.
    final prefs = await SharedPreferences.getInstance();
    await settle(tester, () => prefs.containsKey(BackupService.verifiedKey));

    final row = await tester.runAsync(() => db.query('workout_sessions'));
    expect(row!.single['duration'], 42);
    expect(row.single['date'], start.toIso8601String());
    expect(row.single['isCompleted'], 1);
  });
}
