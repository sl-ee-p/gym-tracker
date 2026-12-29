// Frame times of the Body screen: turning the figure, and logging food.
//
// REPLACES THE APP'S DATA on the device, like perf_test.dart: build it under
// another application id. Run in profile mode on a real phone:
//
//   flutter drive --profile --no-dds -d <device> \
//     --driver=test_driver/perf_driver.dart \
//     --target=integration_test/body_perf_test.dart
//
// It prints a line per step, and the same lines land in build/.

import 'dart:developer' as developer;
import 'dart:ui' show FramePhase;

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_math.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/food/food_catalog.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/main.dart' as app;
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/body/body_labels.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/frame_hints.dart';
import 'package:gym_app/widgets/body/body_home_card.dart';
import 'package:gym_app/widgets/body/body_scene.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../tool/synthetic_history.dart';

/// Only the turns after a set: `--dart-define=SETS_ONLY=true`.
const _setsOnly = bool.fromEnvironment('SETS_ONLY');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 300 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsWidgets);
  }

  Future<void> idle(WidgetTester tester, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> cost(String key, Future<void> Function() action) async {
    final frames = <FrameTiming>[];
    void collect(List<FrameTiming> timings) => frames.addAll(timings);
    SchedulerBinding.instance.addTimingsCallback(collect);
    final from = developer.Timeline.now;
    await action();
    final to = developer.Timeline.now;
    // Timings arrive in batches, up to a second late.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    SchedulerBinding.instance.removeTimingsCallback(collect);
    frames.removeWhere((f) {
      final at = f.timestampInMicroseconds(FramePhase.vsyncStart);
      return at < from || at > to;
    });
    // From one picture on the screen to the next.
    final shown = [
      for (final f in frames)
        f.timestampInMicroseconds(FramePhase.rasterFinish),
    ];
    var gaps = 0;
    final when = List.filled((to - from) ~/ 1000000 + 1, 0);
    for (var i = 1; i < shown.length; i++) {
      if (shown[i] - shown[i - 1] <= 12500) continue;
      gaps++;
      when[((shown[i] - from) ~/ 1000000).clamp(0, when.length - 1)]++;
    }
    String spread(Duration Function(FrameTiming) of) {
      final all = [for (final f in frames) of(f).inMicroseconds / 1000]..sort();
      String at(double p) =>
          all[((all.length - 1) * p).round()].toStringAsFixed(1);
      return '${at(.5)} / ${at(.9)} / ${at(1)}';
    }

    final line = frames.isEmpty
        ? 'no frames'
        : '${frames.length} frames, build ${spread((f) => f.buildDuration)}, '
              'raster ${spread((f) => f.rasterDuration)}, '
              '${(frames.length * 1e6 / (to - from)).round()} a second, '
              '$gaps gaps, by second ${when.join('/')} '
              '(ms: median / 90% / worst)';
    debugPrint('PERF $key: $line');
    (binding.reportData ??= {})['cost_$key'] = line;
  }

  testWidgets('turning the figure and logging food', (tester) async {
    final backup = syntheticBackup(
      workouts: 100,
      end: DateTime.now().subtract(const Duration(days: 2)),
    );
    await DatabaseHelper().importAllTables(backup.cast<String, dynamic>());
    app.main();
    debugPrint('PERF micro hints: ${FrameHints.instance != null}');
    await waitFor(tester, find.byType(NavigationDestination));
    await idle(tester, 1500);
    final context = tester.element(find.byType(NavigationDestination).first);
    final l10n = AppLocalizations.of(context);
    await context.read<UserProvider>().updateBody(
      (b) => b.copyWith(
        sex: BodySex.male,
        birthYear: () => 1990,
        heightCm: () => 180,
      ),
    );
    final card = find.byType(BodyHomeCard);
    await tester.scrollUntilVisible(
      card,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await idle(tester, 2500);
    await cost('open_body', () async {
      await tester.tap(card);
      await idle(tester, 2500);
    });

    Future<void> turn(String key) => cost('turn_$key', () async {
      final at = tester.getRect(find.byType(BodyScene).last).center;
      for (var i = 0; i < 3; i++) {
        final finger = await tester.startGesture(at);
        for (var step = 0; step < 60; step++) {
          await finger.moveBy(Offset(i.isEven ? 3 : -3, 0));
          await tester.pump(const Duration(milliseconds: 8));
        }
        await finger.up();
      }
    });

    /// A set logged on the Workout tab, the rest timer started, then back to
    /// the figure: worked muscles are drawn over the body, and cost more.
    Future<void> turnAfterSet() async {
      await tester.tap(find.text(GlowPeriod.month.label(l10n)));
      await idle(tester, 2500);
      await turn('history');
      await tester.pageBack();
      await idle(tester, 800);
      await tester.tap(find.byType(NavigationDestination).at(1));
      await idle(tester, 1500);
      final home = tester.element(find.byType(NavigationDestination).first);
      final workouts = home.read<WorkoutProvider>();
      final chest = home.read<ExerciseProvider>().exercises.firstWhere(
        (e) => e.name == 'Bench Press',
      );
      await workouts.startWorkout();
      await workouts.addExerciseToWorkout(chest.id!);
      // Typing a weight: long enough for the phone to slow down.
      await idle(tester, 6000);
      await workouts.addSet(exerciseId: chest.id!, weight: 60, reps: 8);
      if (!home.mounted) return;
      if (!const bool.fromEnvironment('NO_TIMER')) {
        home.read<RestTimerController>().start(const Duration(minutes: 3));
      }
      await idle(tester, 1500);
      await tester.tap(find.byType(NavigationDestination).first);
      await idle(tester, 800);
      await tester.scrollUntilVisible(
        card,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await idle(tester, 500);
      await tester.tap(card);
      // As soon as the page is there, while the muscles still turn red.
      await idle(tester, 400);
      await turn('set');
      await turn('set_again');
      await idle(tester, 8000);
      await turn('set_rested');
      await tester.tap(find.text(GlowPeriod.month.label(l10n)));
      await idle(tester, 2500);
      await turn('all');
    }

    await turn('before');
    if (_setsOnly) return turnAfterSet();
    Future<void> openFoods(String key) => cost('food_open_$key', () async {
      await tester.tap(find.byTooltip(l10n.macroAdd));
      await idle(tester, 900);
    });
    Future<void> done() async {
      await tester.tap(find.text(l10n.commonDone));
      await idle(tester, 500);
    }

    for (final time in ['first', 'second', 'third']) {
      await openFoods(time);
      if (time != 'third') await done();
    }
    final chicken = foodCatalog.first.label(l10n);
    await cost('food_plus', () async {
      await tester.tap(find.bySemanticsLabel(l10n.foodAddThis(chicken)).first);
      await idle(tester, 1000);
    });
    await cost('food_search', () async {
      await tester.tap(find.byType(TextField));
      await idle(tester, 900);
      for (final text in ['p', 'pa', 'pas', 'past', 'pasta']) {
        // Not enterText: the phone's own keyboard is attached, and undoes it.
        tester
            .state<EditableTextState>(find.byType(EditableText))
            .userUpdateTextEditingValue(
              TextEditingValue(
                text: text,
                selection: TextSelection.collapsed(offset: text.length),
              ),
              SelectionChangedCause.keyboard,
            );
        await idle(tester, 150);
      }
    });
    final pasta = foodCatalog.firstWhere((food) => food.key == 'pastaRaw');
    await cost('sheet_open', () async {
      await tester.tap(find.text(pasta.label(l10n)));
      await idle(tester, 1200);
    });
    await cost('sheet_add', () async {
      await tester.tap(find.text(l10n.commonAdd));
      await idle(tester, 1200);
    });
    await done();
    // At once: the phone may still be running slowly after the list.
    await turn('after');
    await turn('again');
    await idle(tester, 8000);
    await turn('rested');
    await turnAfterSet();
  });
}
