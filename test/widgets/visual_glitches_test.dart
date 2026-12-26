// The glitches reported on 26 December 2026: a pale strip behind the system
// navigation bar, set rows invisible during the page transition, and the rest
// timer's picker and ring.

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/exercise_sets_card.dart';
import 'package:gym_app/widgets/rest_timer_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  test('the system navigation bar follows the app theme, without a scrim', () {
    final dark = AppTheme.systemBarStyle(AppTheme.dark().colorScheme);
    expect(dark.systemNavigationBarIconBrightness, Brightness.light);
    expect(dark.systemNavigationBarContrastEnforced, isFalse);
    final light = AppTheme.systemBarStyle(AppTheme.light().colorScheme);
    expect(light.systemNavigationBarIconBrightness, Brightness.dark);
    expect(light.systemNavigationBarContrastEnforced, isFalse);
  });

  testWidgets('set rows open solid; only a new one fades in', (tester) async {
    ExerciseSet set(int id) => ExerciseSet(
      id: id,
      workoutSessionId: 1,
      exerciseId: 1,
      setNumber: id,
      weight: 80.0 + id,
      reps: 8,
      timestamp: DateTime(2026, 12, 26, 16, id),
    );
    final user = UserProvider();
    Future<void> pump(List<ExerciseSet> sets) => tester.pumpWidget(
      _app(
        ChangeNotifierProvider.value(
          value: user,
          child: SingleChildScrollView(
            child: ExerciseSetsCard(
              exercise: Exercise(id: 1, name: 'Chest Press', categoryId: 1),
              sets: sets,
            ),
          ),
        ),
      ),
    );
    double opacity(int id) => tester
        .widget<Opacity>(
          find.descendant(
            of: find.byKey(ValueKey<int?>(id)),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;

    await pump([set(1), set(2)]);
    expect(opacity(1), 1);
    expect(opacity(2), 1);

    await pump([set(1), set(2), set(3)]);
    expect(opacity(2), 1);
    expect(opacity(3), 0);
    await tester.pumpAndSettle();
    expect(opacity(3), 1);

    // The first set of an exercise settles in as well.
    await tester.pumpWidget(const SizedBox());
    await pump([]);
    await pump([set(1)]);
    expect(opacity(1), 0);
    await tester.pumpAndSettle();
    expect(opacity(1), 1);
  });

  group('rest timer', () {
    Future<RestTimerController> open(
      WidgetTester tester, {
      RestTimerScheduler? scheduler,
      Locale? locale,
    }) async {
      // 360 dp, as wide as the workout screen's overlay leaves it.
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final timer = RestTimerController(
        alerts: _SilentAlerts(),
        scheduler: scheduler,
      );
      addTearDown(timer.dispose);
      await tester.pumpWidget(
        _app(
          ChangeNotifierProvider.value(
            value: timer,
            child: const Padding(
              padding: EdgeInsets.all(24),
              child: SingleChildScrollView(
                child: RepaintBoundary(child: RestTimerWidget()),
              ),
            ),
          ),
          locale: locale,
        ),
      );
      return timer;
    }

    testWidgets('the picker fits a 360 dp phone', (tester) async {
      await open(tester);
      expect(tester.takeException(), isNull);
      final card = tester.getRect(find.byType(RestTimerWidget));
      expect(
        tester.getRect(find.byIcon(Icons.add)).right,
        lessThan(card.right - 20),
      );
    });

    testWidgets('a late alert is said, in Italian, with the way to fix it', (
      tester,
    ) async {
      final scheduler = _LateAlerts();
      await open(tester, scheduler: scheduler, locale: const Locale('it'));
      await tester.pump();
      final it = lookupAppLocalizations(const Locale('it'));
      expect(find.text(it.restAlertLate), findsOneWidget);
      await tester.tap(find.text(it.restAlertAllow));
      expect(scheduler.solved, RestAlertProblem.late);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the ring starts in its first colour, cap included', (
      tester,
    ) async {
      final timer = await open(tester);
      timer.start(const Duration(seconds: 60));
      timer.pause();
      timer.adjust(const Duration(seconds: -30));
      await tester.pump();
      expect(timer.progress, greaterThan(0.1));

      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find
            .ancestor(
              of: find.byType(RestTimerWidget),
              matching: find.byType(RepaintBoundary),
            )
            .first,
      );
      final ring = tester.getRect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.size == const Size(220, 220),
        ),
      );
      final origin = tester.getTopLeft(find.byType(RestTimerWidget));
      // In the cap: 3 left of the top, on the middle of the 12 wide stroke.
      final at = ring.topCenter - origin + const Offset(-3, 6);
      final pixels = await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        );
        final i = (at.dy.floor() * image.width + at.dx.floor()) * 4;
        image.dispose();
        return [for (var c = 0; c < 3; c++) data!.getUint8(i + c)];
      });
      final start = AppTheme.dark().colorScheme.primary;
      final want = [start.r, start.g, start.b];
      for (var c = 0; c < 3; c++) {
        expect(pixels![c], closeTo(want[c] * 255, 8));
      }
    });
  });

  testWidgets('every Italian tab label keeps to one line at 360 dp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final it = lookupAppLocalizations(const Locale('it'));
    final labels = [
      it.navHome,
      it.navWorkout,
      it.navExercises,
      it.navProgress,
      it.coachTitle,
    ];
    await tester.pumpWidget(
      _app(
        const SizedBox(),
        bottom: NavigationBar(
          destinations: [
            for (final label in labels)
              NavigationDestination(icon: const Icon(Icons.home), label: label),
          ],
        ),
      ),
    );
    final heights = {
      for (final label in labels) tester.getSize(find.text(label)).height,
    };
    expect(heights, hasLength(1));
  });
}

Widget _app(Widget body, {Widget? bottom, Locale? locale}) => MaterialApp(
  locale: locale,
  theme: AppTheme.dark(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body, bottomNavigationBar: bottom),
);

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}

  @override
  Future<void> chime() async {}

  @override
  void dispose() {}
}

class _LateAlerts implements RestTimerScheduler {
  RestAlertProblem? solved;

  @override
  Future<RestAlertProblem?> alertProblem() async => RestAlertProblem.late;

  @override
  Future<void> solveAlertProblem(RestAlertProblem problem) async =>
      solved = problem;

  @override
  Future<void> schedule(DateTime at) async {}

  @override
  Future<void> cancel() async {}

  @override
  Future<void> ensurePermissions() async {}

  @override
  Future<void> showOngoing({
    required bool running,
    required DateTime? endTime,
    required Duration remaining,
  }) async {}

  @override
  Future<void> hideOngoing() async {}
}
