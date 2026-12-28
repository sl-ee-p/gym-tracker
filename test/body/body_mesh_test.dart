import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_mesh.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/body/body_template.dart';

BodyTemplate _template(BodySex sex) =>
    BodyTemplate.parse(File('assets/body/${sex.name}.bin').readAsBytesSync());

void main() {
  final templates = {for (final sex in BodySex.values) sex: _template(sex)};
  BodyMesh build(BodyShape shape) =>
      BodyMesh.build(shape, templates[shape.sex]!);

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
              final fitted = BodyMesh.fittedGirths(shape, templates[sex]!);
              for (final girth in BodyGirth.values) {
                expect(
                  fitted[girth]! / shape[girth],
                  closeTo(1, .003),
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
    final mesh = build(shape);

    test('is closed: every edge has exactly two triangles, one each way', () {
      // Points where the texture is cut are there twice.
      final first = <(double, double, double), int>{};
      final point = [
        for (var v = 0; v < mesh.vertexCount; v++)
          first.putIfAbsent((
            mesh.positions[v * 3],
            mesh.positions[v * 3 + 1],
            mesh.positions[v * 3 + 2],
          ), () => v),
      ];
      expect(first.length, lessThan(mesh.vertexCount));
      final edges = <int, int>{};
      for (var t = 0; t < mesh.indices.length; t += 3) {
        for (var e = 0; e < 3; e++) {
          final a = point[mesh.indices[t + e]];
          final b = point[mesh.indices[t + (e + 1) % 3]];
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

    test('shows every muscle, somewhere in full colour', () {
      for (final region in BodyRegion.values) {
        var best = 0.0;
        final patches = mesh.patches;
        for (var i = 0; i < patches.length; i++) {
          if (patches.regions[i] == region.index &&
              mesh.regions[patches.vertices[i]] == region.index + 1) {
            best = math.max(best, patches.weights[i]);
          }
        }
        expect(best, greaterThan(.95), reason: region.name);
      }
    });

    test('muscles share the triangles between them, each fading out', () {
      final patches = mesh.patches;
      expect(patches.starts.length, mesh.triangleCount + 1);
      expect(patches.starts.last, patches.corners.length);
      var shared = 0;
      for (var t = 0; t < mesh.triangleCount; t++) {
        final corners = {for (var c = 0; c < 3; c++) mesh.indices[t * 3 + c]};
        final seen = <int>{};
        for (var i = patches.starts[t]; i < patches.starts[t + 1]; i += 3) {
          final copies = patches.corners.sublist(i, i + 3);
          expect({for (final c in copies) patches.vertices[c]}, corners);
          final regions = {for (final c in copies) patches.regions[c]};
          expect(regions, hasLength(1));
          expect(seen.add(regions.single), isTrue, reason: 'drawn twice');
        }
        if (seen.length > 1) shared++;
      }
      expect(shared, greaterThan(100));

      // A muscle's skin ends where its colour has faded: no edge of it shows,
      // except where the texture is cut and the next piece takes over.
      final first = <(double, double, double, int), int>{};
      int point(int copy) {
        final v = patches.vertices[copy] * 3;
        return first.putIfAbsent((
          mesh.positions[v],
          mesh.positions[v + 1],
          mesh.positions[v + 2],
          patches.regions[copy],
        ), () => copy);
      }

      final edges = <(int, int), int>{};
      for (var i = 0; i < patches.corners.length; i += 3) {
        for (var e = 0; e < 3; e++) {
          final a = point(patches.corners[i + e]);
          final b = point(patches.corners[i + (e + 1) % 3]);
          final key = (math.min(a, b), math.max(a, b));
          edges[key] = (edges[key] ?? 0) + 1;
        }
      }
      for (final MapEntry(key: (a, b), value: count) in edges.entries) {
        if (count > 1) continue;
        expect(patches.weights[a], 0);
        expect(patches.weights[b], 0);
      }
    });

    test('is numbered within 16 bits with its muscles', () {
      expect(
        mesh.vertexCount + mesh.patches.length,
        lessThanOrEqualTo(0x10000),
      );
    });

    test('lies inside its texture', () {
      expect(mesh.texture.length, mesh.vertexCount * 2);
      expect(mesh.texture.every((t) => t > 0 && t < 1), isTrue);
    });

    test('a lean body shows its muscles, a soft one hides them', () {
      BodyMesh of(double fat) => build(
        BodyShape.resolve(heightCm: 178, weightKg: 80, bodyFatPercent: fat),
      );
      expect(of(9).leanness, 1);
      expect(of(16).leanness, inExclusiveRange(.6, 1));
      expect(of(35).leanness, 0);
    });

    test('keeps the arms clear of the body, whatever its size', () {
      for (final sex in BodySex.values) {
        for (final weight in [48.0, 75.0, 130.0]) {
          final body = build(
            BodyShape.resolve(sex: sex, heightCm: 172, weightKg: weight),
          );
          final template = templates[sex]!;
          final scale = body.heightScale;
          // At the height of the hips the hands hang beside them.
          var hips = 0.0, hand = double.infinity;
          for (var v = 0; v < template.count; v++) {
            final x = body.positions[v * 3], y = body.positions[v * 3 + 1];
            if ((y / scale - 87).abs() > 3) continue;
            if (template.arm[v] > .95) {
              hand = math.min(hand, x);
            } else if (template.arm[v] < .05) {
              hips = math.max(hips, x);
            }
          }
          expect(hand, greaterThan(hips), reason: '${sex.name} $weight kg');
        }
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
      final large = build(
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

  test('a file that is not a figure is refused', () {
    final bytes = File('assets/body/male.bin').readAsBytesSync();
    expect(
      () => BodyTemplate.parse(Uint8List.fromList(List.filled(64, 7))),
      throwsFormatException,
    );
    expect(
      () => BodyTemplate.parse(
        Uint8List.fromList([...bytes, ...List.filled(8, 0)]),
      ),
      throwsFormatException,
    );
  });
}
