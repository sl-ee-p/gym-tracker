// The glitches reported on 26 December 2026: a pale strip behind the system
// navigation bar, set rows invisible during the page transition, and the rest
// timer's picker and ring.

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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

  testWidgets('a set row has all its corners, warm-up accent included', (
    tester,
  ) async {
    ExerciseSet set(int id, {bool warmup = false}) => ExerciseSet(
      id: id,
      workoutSessionId: 1,
      exerciseId: 1,
      setNumber: id,
      weight: 80,
      reps: 8,
      isWarmup: warmup,
      timestamp: DateTime(2026, 12, 27, 3, id),
    );
    await tester.pumpWidget(
      _app(
        ChangeNotifierProvider(
          create: (_) => UserProvider(),
          child: RepaintBoundary(
            child: ExerciseSetsCard(
              exercise: Exercise(id: 1, name: 'Chest Press', categoryId: 1),
              sets: [set(1, warmup: true), set(2)],
            ),
          ),
        ),
      ),
    );
    final colors = AppTheme.dark().colorScheme;
    Rect row(int id) => tester.getRect(
      find.descendant(
        of: find.byKey(ValueKey<int?>(id)),
        matching: find.byType(ClipRRect),
      ),
    );
    final finder = find
        .ancestor(
          of: find.byType(ExerciseSetsCard),
          matching: find.byType(RepaintBoundary),
        )
        .first;
    final origin = tester.getTopLeft(finder);
    const scale = 4.0;
    late ui.Image image;
    late ByteData data;
    await tester.runAsync(() async {
      image = await tester
          .renderObject<RenderRepaintBoundary>(finder)
          .toImage(pixelRatio: scale);
      data = (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!;
    });
    addTearDown(image.dispose);
    void expectColor(Offset at, Color want) {
      final px = (at - origin) * scale;
      final i = (px.dy.floor() * image.width + px.dx.floor()) * 4;
      final got = [for (var c = 0; c < 3; c++) data.getUint8(i + c)];
      final channels = [want.r, want.g, want.b];
      for (var c = 0; c < 3; c++) {
        expect(got[c], closeTo(channels[c] * 255, 10), reason: '$at: $got');
      }
    }

    // The middle of the 1 wide line where the arc of radius 6 is at 45°.
    const arc = 6 - 5.5 * 0.70710678;
    final work = row(2);
    for (final at in [
      work.topLeft + const Offset(arc, arc),
      work.topRight + const Offset(-arc, arc),
      work.bottomLeft + const Offset(arc, -arc),
      work.bottomRight + const Offset(-arc, -arc),
    ]) {
      expectColor(at, colors.outlineVariant);
    }
    final warm = row(1);
    expectColor(warm.topRight + const Offset(-arc, arc), colors.outlineVariant);
    expectColor(warm.centerLeft + const Offset(0.5, 0), colors.tertiary);
    expectColor(warm.centerLeft + const Offset(2.5, 0), colors.tertiary);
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
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: timer),
              ChangeNotifierProvider(create: (_) => UserProvider()),
            ],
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

    testWidgets('what is picked stays when the alert check comes in', (
      tester,
    ) async {
      final timer = await open(tester);
      final before = timer.lastUsedDuration;
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      timer.notifyListeners();
      await tester.pump();
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump();
      expect(timer.totalDuration, greaterThan(before));
      timer.stop();
      await tester.pumpAndSettle();
    });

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

    testWidgets('the ring moves in the same frame as the digits', (
      tester,
    ) async {
      double drawn() {
        final paint = tester.widget<CustomPaint>(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.size == const Size(220, 220),
          ),
        );
        return (paint.painter! as dynamic).progress as double;
      }

      final timer = await open(tester);
      timer.start(const Duration(minutes: 4));
      await tester.pump();
      final before = drawn();

      timer.adjust(const Duration(seconds: -30));
      // One frame and no time for the ring's own steps.
      await tester.pump();
      expect(find.text('03:30'), findsOneWidget);
      expect(drawn(), closeTo(timer.progress, 0.005));
      expect(drawn(), greaterThan(before + 0.1));
      timer.stop();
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
