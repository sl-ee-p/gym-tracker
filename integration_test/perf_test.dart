// Plan 7, optional performance check: frame times with a three-year history.
//
// REPLACES THE APP'S DATA on the device with the synthetic history of
// tool/synthetic_history.dart (600 workouts ending yesterday). Back the app's
// data up first. Run in profile mode on a real phone:
//
//   flutter drive --profile --no-dds -d <device> \
//     --driver=test_driver/perf_driver.dart \
//     --target=integration_test/perf_test.dart
//
// Frame summaries land in build/<key>.json (see test_driver/perf_driver.dart).
// The target is builds and rasters under 16 ms.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/main.dart' as app;
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/widgets/coach/coach_tab.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

import '../tool/synthetic_history.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Frames as the app draws them, not only when the test pumps.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 300 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsWidgets);
  }

  Future<void> idle(WidgetTester tester, Duration duration) async {
    final end = DateTime.now().add(duration);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('three years of history: Coach tab and a workout', (
    tester,
  ) async {
    final backup = syntheticBackup(
      workouts: 600,
      end: DateTime.now().subtract(const Duration(days: 1)),
    );
    await DatabaseHelper().importAllTables(backup.cast<String, dynamic>());

    app.main();
    final nav = find.byType(NavigationDestination);
    await waitFor(tester, nav);
    await idle(tester, const Duration(seconds: 2));

    // Coach tab: every lift's report is computed on first open.
    final opened = Stopwatch()..start();
    await tester.tap(nav.at(4));
    await waitFor(tester, find.byType(CoachTab));
    await idle(tester, const Duration(seconds: 2));
    binding.reportData ??= {};
    binding.reportData!['coach_tab_open_ms'] = opened.elapsedMilliseconds;

    final coachList = find
        .descendant(
          of: find.byType(CoachTab),
          matching: find.byType(Scrollable),
        )
        .first;
    await binding.watchPerformance(() async {
      for (var i = 0; i < 3; i++) {
        await tester.fling(coachList, const Offset(0, -900), 2500);
        await idle(tester, const Duration(milliseconds: 1200));
        await tester.fling(coachList, const Offset(0, 900), 2500);
        await idle(tester, const Duration(milliseconds: 1200));
      }
    }, reportKey: 'coach_tab_scroll');

    // A workout with two lifts and two sets each, so the live coach row
    // re-plans the next set on every build.
    final context = tester.element(find.byType(NavigationBar));
    final workouts = context.read<WorkoutProvider>();
    final exercises = context.read<ExerciseProvider>();
    final bench = exercises.exercises.firstWhere(
      (e) => e.name == 'Bench Press',
    );
    final squat = exercises.exercises.firstWhere((e) => e.name == 'Squat');
    await workouts.startWorkout();
    for (final (exercise, weight) in [(bench, 95.0), (squat, 120.0)]) {
      await workouts.addExerciseToWorkout(exercise.id!);
      await workouts.addSet(
        exerciseId: exercise.id!,
        weight: weight,
        reps: 8,
        rpe: 9,
      );
      await workouts.addSet(
        exerciseId: exercise.id!,
        weight: weight,
        reps: 7,
        rpe: 9.5,
      );
    }
    await tester.tap(nav.at(1));
    await idle(tester, const Duration(seconds: 2));

    final workoutList = find.byType(Scrollable).first;
    await binding.watchPerformance(() async {
      // The elapsed-time header ticks every second: idle builds.
      await idle(tester, const Duration(seconds: 5));
      for (var i = 0; i < 3; i++) {
        await tester.fling(workoutList, const Offset(0, -600), 2000);
        await idle(tester, const Duration(milliseconds: 1000));
        await tester.fling(workoutList, const Offset(0, 600), 2000);
        await idle(tester, const Duration(milliseconds: 1000));
      }
    }, reportKey: 'workout_screen');

    // The coach's own cost, outside the frame pipeline.
    final service = CoachService();
    final analyse = Stopwatch()..start();
    final analysis = await service.analyse(
      bench,
      unit: 'kg',
      defaultBarWeightKg: 20,
    );
    binding.reportData!['bench_analyse_ms'] = analyse.elapsedMilliseconds;
    binding.reportData!['bench_history_exposures'] = analysis.history.length;
    const today = [
      CoachSet(weightKg: 95, reps: 8, rpe: 9),
      CoachSet(weightKg: 95, reps: 7, rpe: 9.5),
    ];
    final nextSet = Stopwatch()..start();
    for (var i = 0; i < 100; i++) {
      service.engine.nextSet(
        analysis.report,
        today: today,
        history: analysis.history,
        equipment: analysis.equipment,
      );
    }
    binding.reportData!['next_set_us_each'] =
        nextSet.elapsedMicroseconds ~/ 100;

    await workouts.cancelWorkout();
  });
}
