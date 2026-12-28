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
    : assert(mesh.vertexCount * 2 + mesh.patches.length <= 0x10000),
      _screen = Float32List((mesh.vertexCount * 2 + mesh.patches.length) * 2),
      _sphere = Float32List((mesh.vertexCount * 2 + mesh.patches.length) * 2),
      _depth = Float32List(mesh.vertexCount),
      _colours = Int32List(mesh.vertexCount * 2 + mesh.patches.length) {
    paint(List.filled(BodyRegion.values.length, 0));
  }

  final BodyMesh mesh;

  // The metal's vertices, then the muscles' patches, then the whole body once
  // more for the light that sweeps it: the same points again, drawn over the
  // metal triangle by triangle so that nearer parts still hide them all.
  final Float32List _screen;
  final Float32List _sphere;
  final Int32List _colours;

  final Float32List _depth;

  /// The glow's tile per muscle, 0 for none.
  final Uint8List _tiles = Uint8List(BodyRegion.values.length);
  bool _glows = false;
  bool _scans = false;

  int get _patchesAt => mesh.vertexCount;
  int get _sweepAt => mesh.vertexCount + mesh.patches.length;

  /// How many vertices are in use.
  int get _used => _scans ? _colours.length : (_glows ? _sweepAt : _patchesAt);

  /// Lights the muscles: [heat] per [BodyRegion], 0 cold to 1 (a flash goes
  /// a little over). [scan] is the height in cm of the light that sweeps a
  /// new figure, or null.
  void paint(List<double> heat, {double? scan}) {
    final count = mesh.vertexCount;
    _scans = scan != null;
    _glows = false;
    for (var r = 0; r < _tiles.length; r++) {
      _tiles[r] = heat[r] > .01 ? MetalAtlas.tileFor(heat[r]) : 0;
      if (_tiles[r] != 0) _glows = true;
    }
    for (var v = 0; v < count; v++) {
      final open = mesh.occlusion[v];
      final metal =
          (.74 + .26 * mesh.heatWeights[v]) *
          (.3 + .7 * open) *
          (1 - .2 * (1 - mesh.fibres[v]));
      final grey = (metal * 255).toInt();
      _colours[v] = 0xff000000 | grey << 16 | grey << 8 | grey;
    }

    final patches = mesh.patches;
    for (var i = 0; i < patches.length; i++) {
      final h = heat[patches.regions[i]];
      if (h <= .01) continue;
      final v = patches.vertices[i];
      final cover = patches.weights[i] * (h < .2 ? h * 5 : 1);
      // Hottest in the thick of the muscle; cooler, so darker and redder,
      // towards the edge and in the grooves.
      final cool = 1 - (.42 + .58 * mesh.cores[v]) * (.7 + .3 * mesh.fibres[v]);
      final shade = .6 + .4 * mesh.occlusion[v];
      _colours[_patchesAt + i] =
          (cover * 255).toInt() << 24 |
          (shade * (1 - .42 * cool) * 255).toInt() << 16 |
          (shade * (1 - .95 * cool) * 255).toInt() << 8 |
          (shade * (1 - cool) * 255).toInt();
    }

    if (scan == null) return;
    for (var v = 0; v < count; v++) {
      final below = scan - mesh.positions[v * 3 + 1];
      final s = below < -2 || below > 30
          ? 0.0
          : below < 0
          ? (below + 2) / 2
          : math.pow(1 - below / 30, 2);
      _colours[_sweepAt + v] = (s * .9 * 255).toInt() << 24 | 0xffffff;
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
    }
    if (_glows) {
      final patches = mesh.patches;
      for (var i = 0; i < patches.length; i++) {
        final tile = _tiles[patches.regions[i]];
        if (tile != 0) _copy(patches.vertices[i], _patchesAt + i, tile);
      }
    }
    if (_scans) {
      for (var v = 0; v < count; v++) {
        _copy(v, _sweepAt + v, MetalAtlas.scanTile);
      }
    }
    _sort();
  }

  /// Puts the posed vertex [v] again at [to], in another of the pictures.
  void _copy(int v, int to, int tile) {
    _screen[to * 2] = _screen[v * 2];
    _screen[to * 2 + 1] = _screen[v * 2 + 1];
    _sphere[to * 2] =
        _sphere[v * 2] + tile % MetalAtlas.columns * MetalAtlas.tile;
    _sphere[to * 2 + 1] =
        _sphere[v * 2 + 1] + tile ~/ MetalAtlas.columns * MetalAtlas.tile;
  }

  static const _buckets = 1024;

  /// The triangles facing the viewer, farthest first.
  late final Uint16List _order = Uint16List(mesh.triangleCount);
  late final Uint16List _corners = Uint16List(
    mesh.indices.length * 2 + mesh.patches.corners.length,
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

  /// The corners to draw: for each triangle its metal, the muscles that glow
  /// on it and the sweeping light, as asked for.
  Uint16List _list({required bool metal, required bool glow}) {
    final indices = mesh.indices, patches = mesh.patches;
    final starts = patches.starts, corners = patches.corners;
    final patchesAt = _patchesAt, sweepAt = _sweepAt;
    var out = 0;
    for (var n = 0; n < _drawn; n++) {
      final t = _order[n], i = t * 3;
      if (metal) {
        _corners[out++] = indices[i];
        _corners[out++] = indices[i + 1];
        _corners[out++] = indices[i + 2];
      }
      if (!glow) continue;
      if (_glows) {
        for (var c = starts[t]; c < starts[t + 1]; c += 3) {
          if (_tiles[patches.regions[corners[c]]] == 0) continue;
          _corners[out++] = patchesAt + corners[c];
          _corners[out++] = patchesAt + corners[c + 1];
          _corners[out++] = patchesAt + corners[c + 2];
        }
      }
      if (_scans) {
        _corners[out++] = sweepAt + indices[i];
        _corners[out++] = sweepAt + indices[i + 1];
        _corners[out++] = sweepAt + indices[i + 2];
      }
    }
    return Uint16List.sublistView(_corners, 0, out);
  }

  ui.Vertices _vertices(Uint16List corners) => ui.Vertices.raw(
    ui.VertexMode.triangles,
    Float32List.sublistView(_screen, 0, _used * 2),
    textureCoordinates: Float32List.sublistView(_sphere, 0, _used * 2),
    colors: Int32List.sublistView(_colours, 0, _used),
    indices: corners,
  );

  /// The posed triangles, for a paint holding the [MetalAtlas] picture and
  /// [blend]. The caller disposes them.
  ui.Vertices triangles() => _vertices(_list(metal: true, glow: true));

  /// The glowing triangles alone, for the halo around them. Null when
  /// nothing glows.
  ui.Vertices? glow() {
    if (!_glows && !_scans) return null;
    final corners = _list(metal: false, glow: true);
    return corners.isEmpty ? null : _vertices(corners);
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
