// Text shook against its card in most frames of any scroll (reported on
// 26 December 2026): the engine rounds text to whole pixels, not boxes. Scroll
// views are drawn on whole pixels now, and pulsing text as one picture.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/main.dart';
import 'package:gym_app/widgets/pixel_snapped_scrolling.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const ratio = 2.75; // A 1080 px phone at 440 dpi, the reported one.

  Future<ScrollController> pump(
    WidgetTester tester, {
    Axis axis = Axis.vertical,
    bool reverse = false,
  }) async {
    tester.view.devicePixelRatio = ratio;
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const PixelSnappedScrollBehavior(),
        home: ListView.builder(
          controller: controller,
          scrollDirection: axis,
          reverse: reverse,
          itemCount: 200,
          itemExtent: 40,
          itemBuilder: (_, i) => Text('$i'),
        ),
      ),
    );
    return controller;
  }

  RenderPixelSnap snap(WidgetTester tester) =>
      tester.allRenderObjects.whereType<RenderPixelSnap>().single;

  for (final (axis, reverse) in [
    (Axis.vertical, false),
    (Axis.vertical, true),
    (Axis.horizontal, false),
    (Axis.horizontal, true),
  ]) {
    testWidgets('$axis, reverse $reverse: content moves by whole pixels', (
      tester,
    ) async {
      final controller = await pump(tester, axis: axis, reverse: reverse);
      for (final offset in [0.0, 0.1, 13.37, 100.2, 777.777]) {
        controller.jumpTo(offset);
        await tester.pump();
        final shift = snap(tester).shift;
        final along = axis == Axis.vertical ? shift.dy : shift.dx;
        final across = axis == Axis.vertical ? shift.dx : shift.dy;
        // The same fraction of a pixel at every offset, clear of the edge.
        final drawn = (reverse ? offset : -offset) + along;
        expect((drawn * ratio) % 1, closeTo(RenderPixelSnap.nudge, 1e-6));
        expect(
          along.abs() * ratio,
          lessThanOrEqualTo(0.5 + RenderPixelSnap.nudge + 1e-6),
        );
        expect(across, 0);
        // Only the drawing moves; the position keeps its fraction, so a slow
        // drag still adds up.
        expect(controller.offset, offset);
      }
    });
  }

  testWidgets('each scroll step is drawn with its own shift', (tester) async {
    final controller = await pump(tester);
    controller.jumpTo(0.1);
    // The viewport repaints without its parent, which must still follow.
    expect(snap(tester).debugNeedsPaint, isTrue);
    await tester.pump();
    expect(snap(tester).debugNeedsPaint, isFalse);
  });

  testWidgets('a controller on two scroll views is left alone', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Widget list() => Expanded(
      child: ListView(
        controller: controller,
        children: const [SizedBox(height: 5000)],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        scrollBehavior: const PixelSnappedScrollBehavior(),
        home: Column(children: [list(), list()]),
      ),
    );
    for (final position in controller.positions) {
      position.jumpTo(10.1);
    }
    await tester.pump();
    expect(tester.takeException(), isNull);
    for (final render in tester.allRenderObjects.whereType<RenderPixelSnap>()) {
      expect(render.shift, Offset.zero);
    }
  });

  testWidgets('the app uses it for every screen', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).scrollBehavior,
      isA<PixelSnappedScrollBehavior>(),
    );
  });
}
