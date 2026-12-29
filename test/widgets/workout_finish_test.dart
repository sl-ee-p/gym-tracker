// Audit F1 (docs/plans/08-audit-2026-12.md): Finish and Cancel stop a
// running rest (A1), and Finish with no set offers to discard the workout
// instead of saving an empty one (A10). Real SQLite.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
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
import 'package:gym_app/widgets/rest_timer_widget.dart';
import 'package:gym_app/widgets/workout_header_clock.dart';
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
  final en = lookupAppLocalizations(const Locale('en'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_finish');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    BackupService.store = FolderStore(
      Directory(p.join(tempDir.path, 'auto'))..createSync(),
    );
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
    // A few rounds more: one per read still under way, or its lock timer
    // outlives the test.
    for (var i = 0, after = 0; i < 200 && after < 6; i++) {
      if (done()) after++;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  /// The workout screen with a live workout (one set when [withSet]) and a
  /// 90 s rest running.
  Future<(WorkoutProvider, RestTimerController)> open(
    WidgetTester tester, {
    required bool withSet,
    bool start = true,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final workouts = WorkoutProvider();
    final progress = ProgressProvider();
    final timer = RestTimerController(alerts: _SilentAlerts());
    await tester.runAsync(() async {
      await user.initialize();
      await Future.wait([
        exercises.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
      if (start) await workouts.startWorkout();
      if (withSet) {
        await workouts.addSet(
          exerciseId: exercises.exercises.first.id!,
          weight: 40,
          reps: 8,
        );
      }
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
          ChangeNotifierProvider.value(value: timer),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            AppLocale.update(Localizations.localeOf(context));
            return child!;
          },
          home: const WorkoutScreen(),
        ),
      ),
    );
    await settle(tester, () => true);
    timer.start(const Duration(seconds: 90));
    await tester.pump();
    expect(timer.isRunning, isTrue);
    return (workouts, timer);
  }

  Future<void> openMenu(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip(en.workoutOptions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  // P1-M7: the Start button stored "My Workout" (in the language of the
  // day), which hid the derived name (plan 3, H2). It stores none now.
  testWidgets('Start Workout stores no name', (tester) async {
    final (workouts, _) = await open(tester, withSet: false, start: false);
    await tester.tap(find.text(en.commonStartWorkout));
    await settle(tester, () => workouts.hasActiveWorkout);
    expect(workouts.activeWorkout!.name, isNull);
    expect(find.text(en.commonWorkoutUnnamed), findsOneWidget);

    await openMenu(tester, en.workoutCancel);
    await tester.tap(find.widgetWithText(FilledButton, en.workoutCancel));
    await settle(tester, () => !workouts.hasActiveWorkout);
  });

  testWidgets('Back or a tap beside it closes the timer, the rest goes on', (
    tester,
  ) async {
    final (workouts, timer) = await open(tester, withSet: true);
    final sheet = find.byType(RestTimerWidget);
    Future<void> show() async {
      await tester.tap(find.byType(WorkoutHeaderClock));
      await tester.pump(const Duration(milliseconds: 300));
      expect(sheet, findsOneWidget);
    }

    await show();
    // A screen reader is kept inside it.
    expect(find.semantics.byLabel(en.workoutExerciseCount(1)), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(sheet, findsNothing);
    expect(find.byType(WorkoutScreen), findsOneWidget);

    await show();
    await tester.tapAt(const Offset(180, 160));
    await tester.pump(const Duration(milliseconds: 300));
    expect(sheet, findsNothing);
    expect(timer.isRunning, isTrue);
    expect(workouts.hasActiveWorkout, isTrue);
    timer.stop();
    await tester.pumpAndSettle();
  });

  testWidgets('Finish stops a running rest', (tester) async {
    final (workouts, timer) = await open(tester, withSet: true);
    final prefs = await SharedPreferences.getInstance();
    await openMenu(tester, en.workoutComplete);
    await tester.tap(find.text(en.workoutCompleteConfirmButton));
    // The check of the backup is the last step.
    await settle(tester, () => prefs.containsKey(BackupService.verifiedKey));

    expect(workouts.hasActiveWorkout, isFalse);
    expect(timer.phase, RestTimerPhase.idle);
  });

  // Roadmap P2-M6: never silent, and said once.
  testWidgets('a backup that is not there after Finish says so', (
    tester,
  ) async {
    BackupService.store = FaultyStore(
      Directory(p.join(tempDir.path, 'auto')),
      fault: Fault.dropped,
    );
    await open(tester, withSet: true);
    await openMenu(tester, en.workoutComplete);
    await tester.tap(find.text(en.workoutCompleteConfirmButton));
    await settle(
      tester,
      () => find.text(en.workoutBackupFailed).evaluate().isNotEmpty,
    );
    expect(find.text(en.workoutBackupFailed), findsOneWidget);

    // It has an action, and those stay up unless told not to.
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).persist,
      isFalse,
    );

    await tester.tap(find.text(en.commonDetails));
    await tester.pumpAndSettle();
    expect(find.textContaining(en.backupFailureMissing), findsOneWidget);
    await tester.tap(find.text(en.commonOk));
    await tester.pumpAndSettle();
    expect(find.text(en.workoutBackupFailed), findsNothing);
  });

  testWidgets('Cancel stops a running rest', (tester) async {
    final (workouts, timer) = await open(tester, withSet: true);
    await openMenu(tester, en.workoutCancel);
    await tester.tap(find.widgetWithText(FilledButton, en.workoutCancel));
    await settle(tester, () => !workouts.hasActiveWorkout);

    expect(timer.phase, RestTimerPhase.idle);
  });

  testWidgets('Finish with no set offers to discard; Keep leaves it alone', (
    tester,
  ) async {
    final (workouts, timer) = await open(tester, withSet: false);
    await openMenu(tester, en.workoutComplete);
    expect(find.text(en.workoutDiscardEmptyTitle), findsOneWidget);
    expect(find.text(en.workoutCompleteConfirmButton), findsNothing);

    await tester.tap(find.text(en.workoutKeep));
    await tester.pumpAndSettle();
    expect(workouts.hasActiveWorkout, isTrue);
    expect(timer.isRunning, isTrue);

    await openMenu(tester, en.workoutComplete);
    await tester.tap(find.text(en.workoutDiscard));
    await settle(tester, () => !workouts.hasActiveWorkout);

    expect(timer.phase, RestTimerPhase.idle);
    final rows = await tester.runAsync(() => db.query('workout_sessions'));
    expect(rows, isEmpty);
  });
}
