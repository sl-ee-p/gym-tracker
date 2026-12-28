import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_mesh.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/body_shape.dart';

void main() {
  group('the fit', () {
    test('a tape round the model reads the girths it was given', () {
      final random = math.Random(7);
      for (final sex in BodySex.values) {
        for (final height in [150.0, 175.0, 200.0]) {
          for (final bmi in [17.0, 23.0, 30.0, 44.0]) {
            final weight = bmi * height * height / 1e4;
            final guess = BodyShape.estimate(
              sex: sex,
              heightCm: height,
              weightKg: weight,
            );
            for (final spread in [0.0, .12]) {
              final shape = BodyShape.resolve(
                sex: sex,
                heightCm: height,
                weightKg: weight,
                girths: {
                  for (final girth in BodyGirth.values)
                    girth:
                        guess[girth]! *
                        (1 + spread * (random.nextDouble() * 2 - 1)),
                },
              );
              final fitted = BodyMesh.fittedGirths(shape);
              for (final girth in BodyGirth.values) {
                expect(
                  fitted[girth]! / shape[girth],
                  closeTo(1, .015),
                  reason:
                      '${sex.name} $height cm BMI $bmi ${girth.name}: '
                      'wanted ${shape[girth]}, got ${fitted[girth]}',
                );
              }
            }
          }
        }
      }
    });

    test('the perimeter bridges hollows, like a tape', () {
      expect(
        convexPerimeter([(0, 0), (2, 0), (2, 2), (1, .5), (0, 2)]),
        closeTo(8, 1e-9),
      );
    });
  });

  group('the surface', () {
    final shape = BodyShape.resolve(heightCm: 182, weightKg: 80);
    final mesh = BodyMesh.build(shape);

    test('is closed: every edge has exactly two triangles, one each way', () {
      final edges = <int, int>{};
      for (var t = 0; t < mesh.indices.length; t += 3) {
        for (var e = 0; e < 3; e++) {
          final a = mesh.indices[t + e], b = mesh.indices[t + (e + 1) % 3];
          final key = math.min(a, b) << 16 | math.max(a, b);
          edges[key] = (edges[key] ?? 0) + (a < b ? 1 : -1);
        }
      }
      expect(edges.values.where((balance) => balance != 0), isEmpty);
    });

    test('faces outwards: triangles agree with the normals', () {
      var wrong = 0;
      List<double> at(List<double> of, int v) => of.sublist(v * 3, v * 3 + 3);
      for (var t = 0; t < mesh.indices.length; t += 3) {
        final a = at(mesh.positions, mesh.indices[t]);
        final b = at(mesh.positions, mesh.indices[t + 1]);
        final c = at(mesh.positions, mesh.indices[t + 2]);
        final n = at(mesh.normals, mesh.indices[t]);
        final u = [for (var i = 0; i < 3; i++) b[i] - a[i]];
        final v = [for (var i = 0; i < 3; i++) c[i] - a[i]];
        final dot =
            (u[1] * v[2] - u[2] * v[1]) * n[0] +
            (u[2] * v[0] - u[0] * v[2]) * n[1] +
            (u[0] * v[1] - u[1] * v[0]) * n[2];
        if (dot < 0) wrong++;
      }
      expect(wrong / mesh.triangleCount, lessThan(.005));
    });

    test('is as tall as the lifter and the same on both sides', () {
      var top = 0.0, left = 0.0, right = 0.0;
      for (var i = 0; i < mesh.positions.length; i += 3) {
        top = math.max(top, mesh.positions[i + 1]);
        left = math.max(left, mesh.positions[i]);
        right = math.min(right, mesh.positions[i]);
      }
      expect(top, closeTo(182, 2));
      expect(left, closeTo(-right, .01));
    });

    test('shows every muscle, with a full glow somewhere on it', () {
      for (final region in BodyRegion.values) {
        var best = 0.0;
        for (var v = 0; v < mesh.vertexCount; v++) {
          if (mesh.regions[v] == region.index + 1) {
            best = math.max(best, mesh.heatWeights[v]);
          }
        }
        expect(best, greaterThan(.95), reason: region.name);
      }
    });

    test('has a tape line for every girth, at the right height', () {
      for (final girth in BodyGirth.values) {
        final line = mesh.rings[girth]!;
        expect(line.length, greaterThan(60), reason: girth.name);
        expect(line.length % 6, 0);
      }
      final waist = mesh.rings[BodyGirth.waist]!;
      for (var i = 1; i < waist.length; i += 3) {
        expect(waist[i], closeTo(105 * 182 / 175, .01));
      }
    });

    test('stays small enough to draw, for the largest body too', () {
      final large = BodyMesh.build(
        BodyShape.resolve(
          heightCm: 230,
          weightKg: 260,
          girths: const {
            BodyGirth.chest: 170,
            BodyGirth.waist: 190,
            BodyGirth.hips: 190,
            BodyGirth.arm: 65,
            BodyGirth.thigh: 100,
            BodyGirth.calf: 65,
          },
        ),
      );
      expect(large.vertexCount, lessThanOrEqualTo(0x7fff));
      expect(large.triangleCount, greaterThan(10000));
    });
  });
}
