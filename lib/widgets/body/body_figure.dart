import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../body/body_light.dart';
import '../../body/body_lighting.dart';
import '../../body/body_mesh.dart';
import '../../body/body_region.dart';
import '../../body/body_shape.dart';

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
    : assert(mesh.vertexCount + mesh.patches.length <= 0x10000),
      _screen = Float32List((mesh.vertexCount + mesh.patches.length) * 2),
      _texture = Float32List((mesh.vertexCount + mesh.patches.length) * 2),
      _depth = Float32List(mesh.vertexCount),
      _colours = Int32List(mesh.vertexCount + mesh.patches.length),
      _cover = Uint8List(mesh.patches.length) {
    final count = mesh.vertexCount, patches = mesh.patches;
    for (var i = 0; i < mesh.texture.length; i++) {
      _texture[i] = mesh.texture[i] * textureSide;
    }
    // The same place in the picture next to it, where every muscle works.
    for (var i = 0; i < patches.length; i++) {
      final from = patches.vertices[i] * 2, to = (count + i) * 2;
      _texture[to] = _texture[from] + textureSide;
      _texture[to + 1] = _texture[from + 1];
    }
  }

  /// The side in pixels of each of the two pictures in a figure's texture:
  /// the body at rest, and to its right the same with every muscle worked.
  static const double textureSide = 1024;

  final BodyMesh mesh;

  // The body's vertices, then the muscles' patches: the same points again,
  // drawn over the body triangle by triangle so that nearer parts still hide
  // both.
  final Float32List _screen;
  final Float32List _texture;
  final Int32List _colours;

  final Float32List _depth;

  /// How much of its muscle's colour each patch vertex shows, 0 to 255.
  final Uint8List _cover;
  final List<bool> _works = List.filled(BodyRegion.values.length, false);
  double? _scan;

  /// Colours the muscles by how much they worked: [heat] per [BodyRegion], 0
  /// at rest to 1 (a flash goes a little over). [scan] is the height in cm of
  /// the light that sweeps a new figure, or null.
  void paint(List<double> heat, {double? scan}) {
    _scan = scan;
    final share = Float64List(heat.length);
    for (var r = 0; r < heat.length; r++) {
      final h = heat[r];
      _works[r] = h > .01;
      // The first set already shows; from there it deepens.
      share[r] = math.min(1, h * 6) * (.4 + .6 * math.min(1, h));
    }
    final patches = mesh.patches;
    for (var i = 0; i < patches.length; i++) {
      _cover[i] = (patches.weights[i] * share[patches.regions[i]] * 255)
          .toInt();
    }
  }

  late double _cos;
  late double _sin;
  late BodyCamera _camera;

  /// Turns the figure by [angle] radians, projects it and lights it.
  /// [breath] (0 to 1) fills the chest a little.
  void pose(
    BodyCamera camera,
    BodyLighting lighting,
    double angle, {
    double breath = 0,
  }) {
    _camera = camera;
    _cos = math.cos(angle);
    _sin = math.sin(angle);
    final p = mesh.positions, n = mesh.normals;
    final centreX = camera.size.width / 2, centreY = camera.size.height / 2;
    final eyeY = camera._tall * .56, distance = camera._distance;
    final tilt = camera._sin, level = camera._cos, focal = camera._focal;
    final low = 100 * mesh.heightScale, high = 150 * mesh.heightScale;
    final scan = _scan;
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
      _screen[o] = centreX + turnedX * k;
      _screen[o + 1] = centreY - (dy * level + dz * tilt) * k;
      _depth[v] = depth;

      var u = nx * _cos + nz * _sin;
      var w = ny;
      if (nz * _cos - nx * _sin < 0) {
        // Just past the edge: lit like the edge.
        final l = math.sqrt(u * u + w * w);
        if (l > 0) {
          u /= l;
          w /= l;
        }
      }
      var light = lighting.at(u, w);
      if (scan != null) {
        final below = scan - p[i + 1];
        if (below > -2 && below < 30) {
          final s = below < 0 ? (below + 2) / 2 : math.pow(1 - below / 30, 2);
          light = mixRgb(light, 0xffffff, s.toDouble());
        }
      }
      _colours[v] = 0xff000000 | light;
    }
    final patches = mesh.patches, count = mesh.vertexCount;
    for (var i = 0; i < patches.length; i++) {
      final cover = _cover[i];
      if (!_works[patches.regions[i]]) continue;
      final v = patches.vertices[i], to = count + i;
      _screen[to * 2] = _screen[v * 2];
      _screen[to * 2 + 1] = _screen[v * 2 + 1];
      _colours[to] = cover << 24 | _colours[v] & 0xffffff;
    }
    _sort();
  }

  static const _buckets = 1024;

  /// The triangles facing the viewer, farthest first.
  late final Uint16List _order = Uint16List(mesh.triangleCount);
  late final Uint16List _corners = Uint16List(
    mesh.indices.length + mesh.patches.corners.length,
  );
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
    _drawn = _starts[_buckets];
    for (var t = 0; t < _bucketOf.length; t++) {
      final bucket = _bucketOf[t];
      if (bucket != hidden) _order[_starts[bucket]++] = t;
    }
  }

  /// The posed triangles, for a paint holding the figure's texture and
  /// [blend]. The caller disposes them.
  ui.Vertices triangles() {
    final indices = mesh.indices, patches = mesh.patches;
    final starts = patches.starts, corners = patches.corners;
    final count = mesh.vertexCount;
    var out = 0;
    for (var n = 0; n < _drawn; n++) {
      final t = _order[n], i = t * 3;
      _corners[out++] = indices[i];
      _corners[out++] = indices[i + 1];
      _corners[out++] = indices[i + 2];
      for (var c = starts[t]; c < starts[t + 1]; c += 3) {
        if (!_works[patches.regions[corners[c]]]) continue;
        _corners[out++] = count + corners[c];
        _corners[out++] = count + corners[c + 1];
        _corners[out++] = count + corners[c + 2];
      }
    }
    final used = _works.contains(true) ? _colours.length : count;
    return ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(_screen, 0, used * 2),
      textureCoordinates: Float32List.sublistView(_texture, 0, used * 2),
      colors: Int32List.sublistView(_colours, 0, used),
      indices: Uint16List.sublistView(_corners, 0, out),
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
    final indices = mesh.indices;
    for (var n = _drawn - 1; n >= 0; n--) {
      final i = _order[n] * 3;
      final a = indices[i] * 2, b = indices[i + 1] * 2, c = indices[i + 2] * 2;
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
}
