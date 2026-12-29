// The figure's frames: as many as it takes while it moves, few while it only
// breathes, none at rest.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_light.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/widgets/body/body_assets.dart';
import 'package:gym_app/widgets/body/body_scene.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(BodyAssets.reset);

  testWidgets('breathes at thirty frames a second, turns at full speed, '
      'then rests', (tester) async {
    final shape = BodyShape.resolve(sex: BodySex.male);
    final controller = BodySceneController();
    addTearDown(controller.dispose);
    await tester.runAsync(() => BodyAssets.load(shape));
    await tester.pumpWidget(
      MaterialApp(
        home: BodyScene(
          shape: shape,
          controller: controller,
          heat: List.filled(BodyRegion.values.length, 0),
          light: BodyLight.day,
          lively: true,
        ),
      ),
    );

    const step = Duration(microseconds: 8333);
    var drawn = 0;
    tester.binding.addPersistentFrameCallback((_) => drawn++);
    Future<int> framesIn(double seconds) async {
      drawn = 0;
      for (var i = 0; i < seconds * 120; i++) {
        await tester.pump(step);
      }
      return drawn;
    }

    await framesIn(1);
    expect(await framesIn(1), inInclusiveRange(20, 35));
    controller.turnTo(BodySceneController.back);
    expect(await framesIn(.5), greaterThan(55));
    await framesIn(45);
    expect(await framesIn(1), 0);
  });

  testWidgets('a picture is there at once, and stays through rebuilds', (
    tester,
  ) async {
    final shape = BodyShape.resolve(sex: BodySex.male);
    await tester.runAsync(() => BodyAssets.load(shape));
    var width = 300.0, chest = 1.0;
    late StateSetter setState;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, set) {
            setState = set;
            return Center(
              child: SizedBox(
                width: width,
                height: 300,
                child: BodyScene(
                  shape: shape,
                  heat: [
                    for (final region in BodyRegion.values)
                      region == BodyRegion.chest ? chest : 0,
                  ],
                  light: BodyLight.day,
                  padding: const EdgeInsets.all(20),
                ),
              ),
            );
          },
        ),
      ),
    );
    var drawn = 0;
    tester.binding.addPersistentFrameCallback((_) => drawn++);
    Future<int> framesInASecond() async {
      drawn = 0;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      return drawn;
    }

    // It coloured its muscles again each time Home was opened: 90 frames.
    expect(await framesInASecond(), lessThan(3));
    setState(() {});
    expect(await framesInASecond(), lessThan(3));
    // A set done while it is there does show.
    setState(() => chest = .3);
    expect(await framesInASecond(), greaterThan(20));

    // Squeezed to less than its margins, there is nothing to draw.
    setState(() => width = 30);
    await tester.pump();
    expect(tester.takeException(), isNull);
    setState(() => width = 300);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('tells which way it faces only when that changes', (
    tester,
  ) async {
    final controller = BodySceneController();
    addTearDown(controller.dispose);
    final seen = <double>[];
    controller.facing.addListener(() => seen.add(controller.facing.value));
    controller.turnTo(BodySceneController.front);
    expect(seen, isEmpty);
    controller.turnTo(BodySceneController.back);
    controller.flash(BodyRegion.lats);
    expect(seen, [BodySceneController.back]);
  });
}
