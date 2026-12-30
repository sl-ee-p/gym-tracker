// The coach row's warm-up chip on the real workout screen: it opens the
// warm-up sheet on the coach's target and goes once warm-ups are logged.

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
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
    tempDir = Directory.systemTemp.createTempSync('gym_app_warmup_chip');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('the coach row opens the warm-up sheet on its target, and the '
      'chip goes once warm-ups are logged', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final workouts = WorkoutProvider();
    final progress = ProgressProvider();
    late int id;
    await tester.runAsync(() async {
      final bench = (await db.query(
        'exercises',
        where: 'name = ?',
        whereArgs: ['Bench Press'],
      )).single;
      id = bench['id']! as int;
      await db.update(
        'exercises',
        {'usesPlateCalculator': 1},
        where: 'id = ?',
        whereArgs: [id],
      );
      final today = DateTime.now();
      for (var week = 4; week > 0; week--) {
        final day = today.subtract(Duration(days: 7 * week));
        final session = await db.insert('workout_sessions', {
          'date': day.toIso8601String(),
          'isCompleted': 1,
        });
        for (var n = 1; n <= 3; n++) {
          await db.insert('exercise_sets', {
            'workoutSessionId': session,
            'exerciseId': id,
            'setNumber': n,
            'weight': 80.0,
            'reps': 6,
            'timestamp': day.add(Duration(minutes: 5 * n)).toIso8601String(),
          });
        }
      }
      await user.initialize();
      await Future.wait([
        exercises.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
      await workouts.startWorkout();
      await workouts.addExerciseToWorkout(id);
    });
    final coach = CoachProvider()
      ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: true);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProvider.value(value: coach),
          ChangeNotifierProvider(
            create: (_) => RestTimerController(alerts: _SilentAlerts()),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const WorkoutScreen(),
        ),
      ),
    );
    final chip = find.widgetWithText(ActionChip, en.coachWarmupChip);
    await settle(tester, () => chip.evaluate().isNotEmpty);
    expect(find.text('25 + 5 + 1.25 per side'), findsOneWidget);

    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    // Six reps last time: a step up. The target, not an empty field: the ramp is ready to log.
    expect(find.widgetWithText(TextField, '82.5'), findsOneWidget);
    await tester.tap(find.text(en.warmupLogCount(4)));
    await settle(tester, () => workouts.currentSets.length == 4);

    expect(workouts.currentSets.every((set) => set.isWarmup), isTrue);
    expect(workouts.currentSets.map((set) => set.weight), [20, 32.5, 47.5, 65]);
    expect(chip, findsNothing);
    expect(find.text('25 + 5 + 1.25 per side'), findsOneWidget);
    // A warm-up is not a weight to go on from.
    expect(find.byTooltip('Weight: 2.5 kg more'), findsOneWidget);
    expect(find.textContaining('Same as last'), findsNothing);
  });
}
