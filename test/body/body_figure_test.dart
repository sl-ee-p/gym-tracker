import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_mesh.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/body/body_template.dart';
import 'package:gym_app/widgets/body/body_figure.dart';

void main() {
  const size = Size(300, 540);
  final cold = List<double>.filled(BodyRegion.values.length, 0);

  for (final sex in BodySex.values) {
    group(sex.name, () {
      final figure = BodyFigure(
        BodyMesh.build(
          BodyShape.resolve(sex: sex),
          BodyTemplate.parse(
            File('assets/body/${sex.name}.bin').readAsBytesSync(),
          ),
        ),
      );
      final camera = BodyCamera(
        size: size,
        heightScale: figure.mesh.heightScale,
      );

      test('only what is worked, or swept by the light, glows', () {
        figure
          ..paint(cold)
          ..pose(camera, 0);
        figure.triangles().dispose();
        expect(figure.glow(), isNull);

        figure
          ..paint([...cold]..[BodyRegion.chest.index] = 1)
          ..pose(camera, 0);
        figure.triangles().dispose();
        final glow = figure.glow();
        expect(glow, isNotNull);
        glow!.dispose();

        figure
          ..paint(cold, scan: 90)
          ..pose(camera, 0);
        figure.triangles().dispose();
        final sweep = figure.glow();
        expect(sweep, isNotNull);
        sweep!.dispose();
        figure.paint(cold);
      });

      test('a tap finds the muscle that is drawn there', () {
        for (final region in BodyRegion.values) {
          var found = false;
          for (final angle in [0.0, math.pi / 2, math.pi, -math.pi / 2]) {
            figure.pose(camera, angle);
            for (final side in [-1, 1]) {
              final at = figure.anchor(region, side);
              if (at != null && figure.regionAt(at) == region) found = true;
            }
          }
          expect(found, isTrue, reason: region.name);
        }
        figure.pose(camera, 0);
        expect(figure.regionAt(Offset.zero), isNull);
      });

      test('stands inside its view, on the plate', () {
        figure.pose(camera, .35);
        final feet = camera.feet.dy;
        expect(feet, lessThan(size.height));
        expect(camera.project(0, 176 * camera.heightScale, 0).dy, isPositive);
      });
    });
  }
}
