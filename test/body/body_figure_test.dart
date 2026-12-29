import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_light.dart';
import 'package:gym_app/body/body_lighting.dart';
import 'package:gym_app/body/body_mesh.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/body/body_template.dart';
import 'package:gym_app/widgets/body/body_figure.dart';

/// The light on a surface facing right by [x] and up by [y], 0xRRGGBB.
int lampAt(BodyLighting lamps, double x, double y) {
  const side = BodyLighting.side;
  int cell(double v) => (v * side / 2).toInt().clamp(0, side - 1);
  return lamps.table[cell(1 - y) * side + cell(x + 1)];
}

void main() {
  const size = Size(300, 540);
  final cold = List<double>.filled(BodyRegion.values.length, 0);

  StagePalette palette({required bool dark}) => StagePalette(
    surface: dark ? 0x0e1415 : 0xf5fafb,
    accent: dark ? 0x82d3de : 0x006972,
    highlight: dark ? 0xe3b579 : 0x8a5a22,
    dark: dark,
    light: BodyLight.day,
  );
  final lighting = BodyLighting(palette(dark: true));

  test('the lamps never leave a side black, and the key is brightest', () {
    for (final dark in [true, false]) {
      for (final light in BodyLight.values) {
        final lamps = BodyLighting(
          StagePalette(
            surface: 0x0e1415,
            accent: 0x82d3de,
            highlight: 0xe3b579,
            dark: dark,
            light: light,
          ),
        );
        double bright(double x, double y) {
          final rgb = lampAt(lamps, x, y);
          return ((rgb >> 16) + (rgb >> 8 & 0xff) + (rgb & 0xff)) / 765;
        }

        for (var i = -10; i <= 10; i++) {
          for (var j = -10; j <= 10; j++) {
            if (i * i + j * j > 100) continue;
            expect(bright(i / 10, j / 10), greaterThan(.2));
          }
        }
        expect(bright(-.45, .5), greaterThan(bright(.45, -.5)));
      }
    }
  });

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

      test('draws at rest, worked, swept by the light and breathing', () {
        for (final (heat, scan) in [
          (cold, null),
          ([...cold]..[BodyRegion.chest.index] = 1, null),
          (List<double>.filled(cold.length, 1.7), 90.0),
        ]) {
          figure
            ..paint(heat, scan: scan)
            ..pose(camera, lighting, .4, breath: .5)
            ..triangles().dispose();
        }
        figure.paint(cold);
      });

      // The raster thread pays for every point: with all the muscles' copies
      // sent along, turning fell from 120 to 75 frames a second after a set.
      test('sends only what the viewer sees, and only worked muscles', () {
        int sent(List<double> heat) {
          figure
            ..paint(heat)
            ..pose(camera, lighting, .4)
            ..triangles().dispose();
          return figure.sent;
        }

        final whole = figure.mesh.vertexCount;
        final rest = sent(cold);
        expect(rest, lessThan(whole * .65));
        final chest = sent([...cold]..[BodyRegion.chest.index] = 1);
        expect(chest, greaterThan(rest));
        expect(chest, lessThan(rest * 1.15));
        final all = sent(List.filled(cold.length, 1));
        expect(all, lessThan(whole));
        figure.paint(cold);
      });

      test('a tap finds the muscle that is drawn there', () {
        for (final region in BodyRegion.values) {
          var found = false;
          for (final angle in [0.0, math.pi / 2, math.pi, -math.pi / 2]) {
            figure.pose(camera, lighting, angle);
            for (final side in [-1, 1]) {
              final at = figure.anchor(region, side);
              if (at != null && figure.regionAt(at) == region) found = true;
            }
          }
          expect(found, isTrue, reason: region.name);
        }
        figure.pose(camera, lighting, 0);
        expect(figure.regionAt(Offset.zero), isNull);
      });

      // The fade is as wide as the triangles: red under it would show them.
      testWidgets('a worked muscle ends in the picture, not where it fades', (
        tester,
      ) async {
        final mesh = figure.mesh, patches = mesh.patches;
        for (final softness in ['lean', 'soft']) {
          final file = File('assets/body/${sex.name}_$softness.webp');
          final picture = (await tester.runAsync(() async {
            final codec = await instantiateImageCodec(file.readAsBytesSync());
            final image = (await codec.getNextFrame()).image;
            return (await image.toByteData())!;
          }))!;
          const side = BodyFigure.textureSide;
          int red(double x, double y) {
            final at = (y.toInt() * side.toInt() * 2 + x.toInt()) * 4;
            return picture.getUint8(at) - picture.getUint8(at + 1);
          }

          var fading = 0, ragged = 0;
          for (var i = 0; i < patches.corners.length; i += 3) {
            final copies = patches.corners.sublist(i, i + 3);
            final weights = [for (final c in copies) patches.weights[c]];
            final least = weights.reduce(math.min);
            if (weights.reduce(math.max) - least < .5) continue;
            var x = 0.0, y = 0.0;
            for (final c in copies) {
              x += mesh.texture[patches.vertices[c] * 2] * side / 3;
              y += mesh.texture[patches.vertices[c] * 2 + 1] * side / 3;
            }
            fading++;
            if (red(x + side, y) - red(x, y) > 40) ragged++;
          }
          expect(fading, greaterThan(500));
          expect(ragged / fading, lessThan(.2), reason: softness);
        }
      });

      test('stands inside its view, on the plate', () {
        figure.pose(camera, lighting, .35);
        final feet = camera.feet.dy;
        expect(feet, lessThan(size.height));
        expect(camera.project(0, 176 * camera.heightScale, 0).dy, isPositive);
      });
    });
  }
}
