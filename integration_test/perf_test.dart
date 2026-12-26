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

import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/main.dart' as app;
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/backup_service.dart';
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

  // Every frame's build time while [action] runs. A summary's average hides
  // what matters here: how much work a single tap costs, and its worst frame.
  Future<void> cost(String key, Future<void> Function() action) async {
    final builds = <int>[], rasters = <int>[];
    void onTimings(List<FrameTiming> timings) {
      for (final t in timings) {
        builds.add(t.buildDuration.inMicroseconds);
        rasters.add(t.rasterDuration.inMicroseconds);
      }
    }

    // Timings arrive in batches, up to a second late.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    SchedulerBinding.instance.addTimingsCallback(onTimings);
    // Work between frames (a query's answer, a backup) holds the screen up
    // just as much: the longest time this isolate didn't get round to a timer.
    var stall = 0;
    final clock = Stopwatch()..start();
    final beat = Timer.periodic(const Duration(milliseconds: 2), (_) {
      if (clock.elapsedMicroseconds > stall) stall = clock.elapsedMicroseconds;
      clock.reset();
    });
    await action();
    beat.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    SchedulerBinding.instance.removeTimingsCallback(onTimings);
    double ms(int us) => (us / 100).round() / 10;
    builds.sort();
    rasters.sort();
    (binding.reportData ??= {})['cost_$key'] = [
      'frames ${builds.length}',
      'build total ${ms(builds.fold(0, (a, b) => a + b))}',
      'worst ${ms(builds.last)}',
      'median ${ms(builds[builds.length ~/ 2])}',
      'over 8 ms: ${builds.where((b) => b > 8000).length}',
      'longest stall ${ms(stall)}',
      'raster median ${ms(rasters[rasters.length ~/ 2])}',
      'worst ${ms(rasters.last)}',
    ].join(', ');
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

    // Each tab three times: the first visit loads, the others only show.
    for (var round = 0; round < 3; round++) {
      for (final (i, name) in ['exercises', 'progress', 'home'].indexed) {
        await cost('tab_${name}_$round', () async {
          await tester.tap(nav.at(const [2, 3, 0][i]));
          await idle(tester, const Duration(milliseconds: 1500));
        });
      }
    }
    for (final (index, name) in [(2, 'exercises'), (3, 'progress')]) {
      await tester.tap(nav.at(index));
      await idle(tester, const Duration(seconds: 2));
      final list = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first;
      await cost('scroll_$name', () async {
        for (final dy in [-700.0, 700.0, -700.0, 700.0]) {
          await tester.fling(list, Offset(0, dy), 2500);
          await idle(tester, const Duration(milliseconds: 1000));
        }
      });
    }

    // Coach tab: every lift's report is computed on first open.
    await cost('coach_open', () async {
      await tester.tap(nav.at(4));
      await waitFor(tester, find.byType(CoachTab));
      await idle(tester, const Duration(seconds: 2));
    });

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

    // A rest: starting it saves its length to the profile, then the clock
    // ticks once a second while the lifter scrolls.
    final rest = context.read<RestTimerController>();
    await cost('rest_start', () async {
      rest.start(const Duration(seconds: 120));
      await idle(tester, const Duration(milliseconds: 700));
    });
    await cost('rest_scroll', () async {
      for (final dy in [-700.0, 700.0, -700.0, 700.0]) {
        await tester.timedDrag(
          workoutList,
          Offset(0, dy),
          const Duration(milliseconds: 350),
        );
        await idle(tester, const Duration(milliseconds: 900));
      }
    });
    // The same with six lifts, long enough for cards to leave the screen.
    for (final name in ['Overhead Press', 'Leg Press', 'Dips', 'Leg Curl']) {
      final id = exercises.exercises.firstWhere((e) => e.name == name).id!;
      await workouts.addExerciseToWorkout(id);
      for (var i = 0; i < 3; i++) {
        await workouts.addSet(exerciseId: id, weight: 60, reps: 8, rpe: 8);
      }
    }
    await idle(tester, const Duration(seconds: 1));
    Future<void> thereAndBack() async {
      for (final dy in [-1600.0, 1600.0]) {
        await tester.timedDrag(
          workoutList,
          Offset(0, dy),
          const Duration(milliseconds: 500),
        );
        await idle(tester, const Duration(milliseconds: 900));
      }
    }

    await thereAndBack();
    await cost('long_scroll', () async {
      for (var i = 0; i < 3; i++) {
        await thereAndBack();
      }
    });
    rest.stop();
    await idle(tester, const Duration(milliseconds: 500));
    await tester.tap(find.byType(FloatingActionButton).last);
    await idle(tester, const Duration(milliseconds: 500));
    rest.start(const Duration(seconds: 90));
    await idle(tester, const Duration(milliseconds: 700));
    await cost('rest_sheet_running', () async {
      await idle(tester, const Duration(seconds: 3));
    });
    rest.stop();
    await idle(tester, const Duration(milliseconds: 300));
    await tester.tap(find.byIcon(Icons.close).first);
    await idle(tester, const Duration(milliseconds: 500));

    await cost('log_set', () async {
      for (var i = 0; i < 4; i++) {
        await workouts.addSet(
          exerciseId: bench.id!,
          weight: 95,
          reps: 6,
          rpe: 9,
        );
        await idle(tester, const Duration(milliseconds: 600));
      }
    });
    await cost('select_exercise', () async {
      for (var i = 0; i < 4; i++) {
        workouts.selectExercise(i.isEven ? squat.id! : bench.id!);
        await idle(tester, const Duration(milliseconds: 500));
      }
    });
    await cost('tab_workout', () async {
      for (var i = 0; i < 3; i++) {
        await tester.tap(nav.at(0));
        await idle(tester, const Duration(milliseconds: 600));
        await tester.tap(nav.at(1));
        await idle(tester, const Duration(milliseconds: 900));
      }
    });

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

    // The backup after every workout, while the lifter goes on.
    await cost('backup', () async {
      final done = BackupService.run();
      await idle(tester, const Duration(seconds: 3));
      final outcome = await done;
      if (!outcome.succeeded) fail('No backup: ${outcome.failure}');
    });

    await workouts.cancelWorkout();
  }, semanticsEnabled: false);
}
