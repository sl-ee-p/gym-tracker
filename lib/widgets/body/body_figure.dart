import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../body/body_mesh.dart';
import '../../body/body_region.dart';
import '../../body/body_shape.dart';
import '../../body/metal_shading.dart';

/// Where the camera stands, for one size of the view: a 20° lens in front
/// of the figure, a little above its middle and looking slightly down.
class BodyCamera {
  BodyCamera({required this.size, required this.heightScale})
    : _tall = 176 * heightScale {
    final aspect = size.width / size.height;
    _distance = math.max(_tall * 1.16, 86 / aspect) / 2 / math.tan(_halfLens);
    final pitch = math.atan2(_tall * (.56 - .49), _distance);
    _cos = math.cos(pitch);
    _sin = math.sin(pitch);
    _focal = size.height / 2 / math.tan(_halfLens);
  }

  static const _halfLens = 10 * math.pi / 180;

  final ui.Size size;

  /// The figure's height over the base figure's.
  final double heightScale;
  final double _tall;
  late final double _distance;
  late final double _cos;
  late final double _sin;
  late final double _focal;

  /// Pixels per cm at the body's axis.
  double get scale => _focal / _distance;

  /// A point of the turned body on the screen.
  ui.Offset project(double x, double y, double z) {
    final dy = y - _tall * .56;
    final depth = (_distance - z) * _cos - dy * _sin;
    final up = dy * _cos + (_distance - z) * _sin;
    final k = _focal / depth;
    return ui.Offset(size.width / 2 + x * k, size.height / 2 - up * k);
  }

  /// The height of the horizon, where a point infinitely far away lands.
  double get horizon => size.height / 2 - _focal * _sin / _cos;

  /// Where the figure stands.
  ui.Offset get feet => project(0, 0, 0);
}

/// Turns a [BodyMesh] into triangles on the screen.
///
/// The canvas has no depth buffer: triangles facing the viewer are sorted
/// from far to near each frame. They are about a centimetre wide, so the
/// order inside one never shows.
class BodyFigure {
  BodyFigure(this.mesh)
    : _screen = Float32List(mesh.vertexCount * 4),
      _sphere = Float32List(mesh.vertexCount * 4),
      _depth = Float32List(mesh.vertexCount),
      _colours = Int32List(mesh.vertexCount * 2),
      _tiles = Uint8List(mesh.vertexCount) {
    paint(List.filled(BodyRegion.values.length, 0));
  }

  final BodyMesh mesh;

  // The metal's vertices, then the glow's: the same points again, drawn over
  // the metal triangle by triangle so that nearer parts still hide both.
  final Float32List _screen;
  final Float32List _sphere;
  final Int32List _colours;

  final Float32List _depth;

  /// The glow's tile per vertex, 0 for none.
  final Uint8List _tiles;
  bool _glows = false;

  /// Lights the muscles: [heat] per [BodyRegion], 0 cold to 1 (a flash goes
  /// a little over). [scan] is the height in cm of the light that sweeps a
  /// new figure, or null.
  void paint(List<double> heat, {double? scan}) {
    final count = mesh.vertexCount;
    _glows = scan != null || heat.any((h) => h > .01);
    for (var v = 0; v < count; v++) {
      final region = mesh.regions[v];
      final weight = mesh.heatWeights[v];
      final open = mesh.occlusion[v];
      final fibre = mesh.fibres[v];
      final metal =
          (.74 + .26 * weight) * (.3 + .7 * open) * (1 - .2 * (1 - fibre));
      final grey = (metal * 255).toInt();
      _colours[v] = 0xff000000 | grey << 16 | grey << 8 | grey;

      var tile = 0, cover = 0.0;
      final h = region == 0 ? 0.0 : heat[region - 1];
      var r = 1.0, g = 1.0, b = 1.0;
      if (h > .01) {
        tile = MetalAtlas.tileFor(h);
        cover = weight * (h < .2 ? h * 5 : 1);
        // Hottest in the thick of the muscle and along its fibres; cooler,
        // so darker and redder, towards the edge and in the grooves.
        final cool = 1 - (.42 + .58 * mesh.cores[v]) * (.7 + .3 * fibre);
        final shade = .6 + .4 * open;
        r = shade * (1 - .42 * cool);
        g = shade * (1 - .95 * cool);
        b = shade * (1 - cool);
      }
      if (scan != null) {
        final below = scan - mesh.positions[v * 3 + 1];
        if (below > -2 && below < 30) {
          final s = below < 0 ? (below + 2) / 2 : math.pow(1 - below / 30, 2);
          if (s * .9 > cover) {
            tile = MetalAtlas.scanTile;
            cover = s * .9;
            r = g = b = 1;
          }
        }
      }
      _tiles[v] = tile;
      _colours[count + v] =
          (cover * 255).toInt() << 24 |
          (r * 255).toInt() << 16 |
          (g * 255).toInt() << 8 |
          (b * 255).toInt();
    }
  }

  late double _cos;
  late double _sin;
  late BodyCamera _camera;

  /// Turns the figure by [angle] radians and projects it. [breath] (0 to 1)
  /// fills the chest a little.
  void pose(BodyCamera camera, double angle, {double breath = 0}) {
    _camera = camera;
    _cos = math.cos(angle);
    _sin = math.sin(angle);
    final p = mesh.positions, n = mesh.normals;
    final centreX = camera.size.width / 2, centreY = camera.size.height / 2;
    final eyeY = camera._tall * .56, distance = camera._distance;
    final tilt = camera._sin, level = camera._cos, focal = camera._focal;
    const half = MetalAtlas.tile / 2, radius = half * MetalAtlas.rim;
    final count = mesh.vertexCount;
    final low = 100 * mesh.heightScale, high = 150 * mesh.heightScale;
    for (var v = 0, i = 0, o = 0; v < _depth.length; v++, i += 3, o += 2) {
      final nx = n[i], ny = n[i + 1], nz = n[i + 2];
      var x = p[i], y = p[i + 1], z = p[i + 2];
      if (breath > 0 && y > low && y < high) {
        final t = (y - low) / (high - low);
        final swell = t * t * (1 - t) * 6.75 * breath * .42;
        x += nx * swell;
        y += ny * swell;
        z += nz * swell;
      }
      final turnedX = x * _cos + z * _sin;
      final turnedZ = z * _cos - x * _sin;
      final dy = y - eyeY, dz = distance - turnedZ;
      final depth = dz * level - dy * tilt;
      final k = focal / depth;
      final sx = centreX + turnedX * k;
      final sy = centreY - (dy * level + dz * tilt) * k;
      _screen[o] = sx;
      _screen[o + 1] = sy;
      _depth[v] = depth;

      var u = nx * _cos + nz * _sin;
      var w = ny;
      final facing = nz * _cos - nx * _sin;
      if (facing < 0) {
        // Just past the edge: the rim's colour.
        final l = math.sqrt(u * u + w * w);
        if (l > 0) {
          u /= l;
          w /= l;
        }
      }
      final tx = half + u * radius, ty = half - w * radius;
      _sphere[o] = tx;
      _sphere[o + 1] = ty;
      final tile = _tiles[v];
      if (tile != 0) {
        final twin = count * 2 + o;
        _screen[twin] = sx;
        _screen[twin + 1] = sy;
        _sphere[twin] = tx + tile % MetalAtlas.columns * MetalAtlas.tile;
        _sphere[twin + 1] = ty + tile ~/ MetalAtlas.columns * MetalAtlas.tile;
      }
    }
    _sort();
  }

  static const _buckets = 1024;
  late final Uint16List _order = Uint16List(mesh.indices.length);
  late final Uint16List _withGlow = Uint16List(mesh.indices.length * 2);
  late final Uint16List _bucketOf = Uint16List(mesh.triangleCount);
  final Int32List _starts = Int32List(_buckets + 1);
  int _drawn = 0;

  /// Triangles facing the viewer, farthest first (a counting sort).
  void _sort() {
    final indices = mesh.indices;
    var near = double.infinity, far = 0.0;
    for (final d in _depth) {
      if (d < near) near = d;
      if (d > far) far = d;
    }
    final k = (_buckets - 1) / math.max(.001, far - near) / 3;
    _starts.fillRange(0, _starts.length, 0);
    const hidden = 0xffff;
    for (var t = 0, i = 0; t < _bucketOf.length; t++, i += 3) {
      final a = indices[i], b = indices[i + 1], c = indices[i + 2];
      final ax = _screen[a * 2], ay = _screen[a * 2 + 1];
      final turn =
          (_screen[b * 2] - ax) * (_screen[c * 2 + 1] - ay) -
          (_screen[b * 2 + 1] - ay) * (_screen[c * 2] - ax);
      // Counter-clockwise from outside, and the screen's y runs down.
      if (turn >= 0) {
        _bucketOf[t] = hidden;
        continue;
      }
      final sum = _depth[a] + _depth[b] + _depth[c];
      final bucket = ((far * 3 - sum) * k).toInt();
      _bucketOf[t] = bucket;
      _starts[bucket + 1]++;
    }
    for (var b = 0; b < _buckets; b++) {
      _starts[b + 1] += _starts[b];
    }
    _drawn = _starts[_buckets] * 3;
    for (var t = 0, i = 0; t < _bucketOf.length; t++, i += 3) {
      final bucket = _bucketOf[t];
      if (bucket == hidden) continue;
      final at = _starts[bucket]++ * 3;
      _order[at] = indices[i];
      _order[at + 1] = indices[i + 1];
      _order[at + 2] = indices[i + 2];
    }
  }

  /// [_order] with each glowing triangle right after its metal one.
  Uint16List _ordered() {
    if (!_glows) return Uint16List.sublistView(_order, 0, _drawn);
    final count = mesh.vertexCount;
    var out = 0;
    for (var i = 0; i < _drawn; i += 3) {
      final a = _order[i], b = _order[i + 1], c = _order[i + 2];
      _withGlow[out++] = a;
      _withGlow[out++] = b;
      _withGlow[out++] = c;
      // One picture per triangle: where two muscles meet, both have faded.
      final tile = _tiles[a];
      if (tile == 0 || tile != _tiles[b] || tile != _tiles[c]) continue;
      _withGlow[out++] = a + count;
      _withGlow[out++] = b + count;
      _withGlow[out++] = c + count;
    }
    return Uint16List.sublistView(_withGlow, 0, out);
  }

  /// The posed triangles, for a paint holding the [MetalAtlas] picture and
  /// [blend]. The caller disposes them.
  ui.Vertices triangles() => ui.Vertices.raw(
    ui.VertexMode.triangles,
    _screen,
    textureCoordinates: _sphere,
    colors: _colours,
    indices: _ordered(),
  );

  /// The glowing triangles alone, for the halo around them. Null when
  /// nothing glows.
  ui.Vertices? glow() {
    if (!_glows) return null;
    final count = mesh.vertexCount;
    var out = 0;
    for (var i = 0; i < _drawn; i += 3) {
      final a = _order[i], b = _order[i + 1], c = _order[i + 2];
      final tile = _tiles[a];
      if (tile == 0 || tile != _tiles[b] || tile != _tiles[c]) continue;
      _withGlow[out++] = a + count;
      _withGlow[out++] = b + count;
      _withGlow[out++] = c + count;
    }
    if (out == 0) return null;
    return ui.Vertices.raw(
      ui.VertexMode.triangles,
      _screen,
      textureCoordinates: _sphere,
      colors: _colours,
      indices: Uint16List.sublistView(_withGlow, 0, out),
    );
  }

  /// How the vertex colours combine with the picture.
  static const blend = ui.BlendMode.modulate;

  /// The posed point at the middle of the front of a region, or null when it
  /// is turned away. [side] 1 is the figure's left.
  ui.Offset? anchor(BodyRegion region, int side) {
    final id = region.index + 1;
    var x = 0.0, y = 0.0, total = 0.0;
    for (var v = 0; v < mesh.regions.length; v++) {
      if (mesh.regions[v] != id) continue;
      if (mesh.positions[v * 3] * side < 0) continue;
      final facing =
          mesh.normals[v * 3 + 2] * _cos - mesh.normals[v * 3] * _sin;
      if (facing <= .1) continue;
      x += _screen[v * 2] * facing;
      y += _screen[v * 2 + 1] * facing;
      total += facing;
    }
    return total < 1 ? null : ui.Offset(x / total, y / total);
  }

  /// The muscle under a point of the screen, or null.
  BodyRegion? regionAt(ui.Offset at) {
    // Nearest triangle first.
    for (var i = _drawn - 3; i >= 0; i -= 3) {
      final a = _order[i] * 2, b = _order[i + 1] * 2, c = _order[i + 2] * 2;
      double side(int p, int q) =>
          (_screen[q] - _screen[p]) * (at.dy - _screen[p + 1]) -
          (_screen[q + 1] - _screen[p + 1]) * (at.dx - _screen[p]);
      if (side(a, b) > 0 || side(b, c) > 0 || side(c, a) > 0) continue;
      for (final v in [a >> 1, b >> 1, c >> 1]) {
        if (mesh.regions[v] > 0) {
          return BodyRegion.values[mesh.regions[v] - 1];
        }
      }
      return null;
    }
    return null;
  }

  /// The visible part of a girth's tape line, as pairs of points.
  Float32List tape(BodyGirth girth) {
    final line = mesh.rings[girth]!;
    final out = Float32List(line.length ~/ 3 * 2);
    var length = 0;
    // The line's own middle, to tell its near side from its far one.
    var middle = 0.0, middleX = 0.0;
    for (var i = 0; i < line.length; i += 3) {
      middleX += line[i].abs();
      middle += line[i + 2];
    }
    final points = line.length / 3;
    if (points == 0) return out;
    final paired = _isPaired(girth);
    middleX = paired ? middleX / points : 0;
    middle /= points;
    for (var i = 0; i < line.length; i += 6) {
      final mx = (line[i] + line[i + 3]) / 2,
          mz = (line[i + 2] + line[i + 5]) / 2;
      final centreX = paired ? middleX * mx.sign : 0;
      final facing = (mz - middle) * _cos - (mx - centreX) * _sin;
      if (facing < 0) continue;
      for (final p in [i, i + 3]) {
        final at = _camera.project(
          line[p] * _cos + line[p + 2] * _sin,
          line[p + 1],
          line[p + 2] * _cos - line[p] * _sin,
        );
        out[length++] = at.dx;
        out[length++] = at.dy;
      }
    }
    return Float32List.sublistView(out, 0, length);
  }

  static bool _isPaired(BodyGirth girth) => switch (girth) {
    BodyGirth.arm || BodyGirth.thigh || BodyGirth.calf => true,
    _ => false,
  };

  /// Random points on hot muscles, for the embers.
  ui.Offset? hotPoint(List<double> heat, math.Random random) {
    for (var attempt = 0; attempt < 14; attempt++) {
      final v = random.nextInt(mesh.regions.length);
      final region = mesh.regions[v];
      if (region > 0 && heat[region - 1] > .3) {
        return ui.Offset(_screen[v * 2], _screen[v * 2 + 1]);
      }
    }
    return null;
  }
}
