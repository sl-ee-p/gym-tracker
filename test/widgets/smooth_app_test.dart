// What made the whole app flicker or stutter, found on 26 December 2026 by
// going through everything that moves: pages frozen during their transition,
// spinners for a frame or two, and a new theme on every profile change.

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/main.dart';
import 'package:gym_app/models/user_profile.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/app_sheet.dart';
import 'package:gym_app/widgets/loading_indicator.dart';
import 'package:gym_app/widgets/pixel_aligned.dart';
import 'package:gym_app/widgets/pixel_snapped_scrolling.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  const ratio = 2.75; // A 1080 px phone at 440 dpi, the reported one.

  void phone(WidgetTester tester) {
    tester.view.devicePixelRatio = ratio;
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
  }

  test('a theme built again is equal, so nothing animates to it', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final first = theme();
      expect(theme(), same(first));
      theme(accent: Colors.red);
      final again = theme();
      expect(again, isNot(same(first)));
      expect(again, first);
    }
  });

  testWidgets('a profile change that is not about looks leaves the app alone', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    MaterialApp app() => tester.widget(find.byType(MaterialApp));
    final before = app();
    final user = tester.element(find.byType(MaterialApp)).read<UserProvider>();
    final profile = UserProfile(
      name: 'A',
      createdDate: DateTime(2026),
      restTimerSeconds: 120,
    );

    user.setProfileForTesting(profile);
    await tester.pump();
    expect(app(), same(before));

    user.setProfileForTesting(profile.copyWith(themeMode: 'dark'));
    await tester.pump();
    expect(app().themeMode, ThemeMode.dark);
  });

  testWidgets(
    'a page shows what it loads while it slides in, on whole pixels',
    (tester) async {
      phone(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          theme: AppTheme.dark(),
          home: const Scaffold(),
        ),
      );
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('x')),
        ),
      );
      await tester.pump();
      var moving = 0;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 21));
        // A snapshot is a still picture of the page as it opened.
        for (final page in tester.widgetList<SnapshotWidget>(
          find.byType(SnapshotWidget),
        )) {
          expect(page.controller.allowSnapshotting, isFalse);
        }
        for (final page
            in tester.allRenderObjects.whereType<RenderPixelAligned>()) {
          final at = page.getTransformTo(null).getTranslation().x * ratio;
          if (at % 1 != 0) moving++;
          final drawn = at + page.shift.dx * ratio;
          expect(drawn % 1, closeTo(RenderPixelAligned.nudge, 1e-6));
        }
      }
      expect(moving, greaterThan(5));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('a sheet comes up on whole pixels', (tester) async {
    phone(tester);
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    showAppSheet<void>(
      context: context,
      builder: (_) => const SizedBox(height: 301.3, child: Text('x')),
    );
    await tester.pump();
    final sheet = find.ancestor(
      of: find.text('x'),
      matching: find.byType(PixelAligned),
    );
    var moving = 0;
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 21));
      final render = tester.renderObject<RenderPixelAligned>(sheet.first);
      final at = render.getTransformTo(null).getTranslation().y * ratio;
      if (at % 1 != 0) moving++;
      expect(
        (at + render.shift.dy * ratio) % 1,
        closeTo(RenderPixelAligned.nudge, 1e-6),
      );
    }
    expect(moving, greaterThan(3));
    await tester.pumpAndSettle();
  });

  testWidgets('nothing is shifted under a scale or a rotation', (tester) async {
    for (final turned in [
      (Widget child) => Transform.scale(scale: 0.9, child: child),
      (Widget child) => Transform.rotate(angle: 0.1, child: child),
    ]) {
      await tester.pumpWidget(turned(const PixelAligned(child: SizedBox())));
      final render = tester.renderObject(find.byType(PixelAligned));
      expect((render as RenderPixelAligned).shift, Offset.zero);
    }
  });

  testWidgets('scroll views without the overscroll effect are snapped too', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const PixelSnappedScrollBehavior(),
        home: DefaultTabController(
          length: 9,
          child: Scaffold(
            appBar: AppBar(
              bottom: TabBar(
                isScrollable: true,
                tabs: [for (var i = 0; i < 9; i++) Tab(text: 'Tab number $i')],
              ),
            ),
          ),
        ),
      ),
    );
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    scrollable.position.jumpTo(33.3);
    await tester.pump();
    final snap = tester.allRenderObjects
        .whereType<RenderPixelSnap>()
        .toSet()
        .single;
    expect(
      ((snap.shift.dx - 33.3) * ratio) % 1,
      closeTo(RenderPixelSnap.nudge, 1e-6),
    );
  });

  test('a copied scroll behaviour keeps what it was asked for', () {
    const base = PixelSnappedScrollBehavior();
    final copy = base.copyWith(
      overscroll: false,
      dragDevices: {PointerDeviceKind.mouse},
      pointerAxisModifiers: {LogicalKeyboardKey.keyA},
    );
    expect(copy.dragDevices, {PointerDeviceKind.mouse});
    expect(copy.pointerAxisModifiers, {LogicalKeyboardKey.keyA});
  });

  testWidgets('a spinner waits before it shows, also without animations', (
    tester,
  ) async {
    for (final off in [false, true]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: off);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(
        MaterialApp(key: ValueKey(off), home: const LoadingIndicator()),
      );
      double opacity() => tester
          .widget<FadeTransition>(
            find
                .ancestor(
                  of: find.byType(CircularProgressIndicator),
                  matching: find.byType(FadeTransition),
                )
                .first,
          )
          .opacity
          .value;
      await tester.pump(const Duration(milliseconds: 280));
      expect(opacity(), 0);
      await tester.pump(const Duration(milliseconds: 300));
      expect(opacity(), 1);
    }
  });
}
