import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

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
      _screen = Float32List(_fours(mesh.vertexCount) * 8),
      _texture = Float32List((mesh.vertexCount + mesh.patches.length) * 2),
      _depth = Float32List(_fours(mesh.vertexCount) * 4),
      _colours = Int32List(mesh.vertexCount),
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

  /// Where each vertex is on the screen and its light.
  final Float32List _screen;
  final Int32List _colours;

  /// Where each lies on the texture, then the muscles' patches: the same
  /// points again, drawn over the body triangle by triangle so that nearer
  /// parts still hide both.
  final Float32List _texture;

  final Float32List _depth;

  /// How much of its muscle's colour each patch vertex shows, 0 to 255.
  final Uint8List _cover;
  final List<bool> _works = List.filled(BodyRegion.values.length, false);
  bool _anyWorks = false;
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
    _anyWorks = _works.contains(true);
    final patches = mesh.patches;
    for (var i = 0; i < patches.length; i++) {
      _cover[i] = (patches.weights[i] * share[patches.regions[i]] * 255)
          .toInt();
    }
  }

  late double _cos;
  late double _sin;
  late BodyCamera _camera;

  // The mesh again, a list per coordinate, so four vertices at a time can be
  // worked on. Rounded up to whole fours; so are [_screen] and [_depth].
  late final Float32x4List _px = _column(mesh.positions, 0);
  late final Float32x4List _py = _column(mesh.positions, 1);
  late final Float32x4List _pz = _column(mesh.positions, 2);
  late final Float32x4List _nx = _column(mesh.normals, 0);
  late final Float32x4List _ny = _column(mesh.normals, 1);
  late final Float32x4List _nz = _column(mesh.normals, 2);

  static Float32x4List _column(Float32List of, int at) {
    final count = of.length ~/ 3;
    final out = Float32List(_fours(count) * 4);
    for (var v = 0; v < count; v++) {
      out[v] = of[v * 3 + at];
    }
    return out.buffer.asFloat32x4List();
  }

  static int _fours(int count) => (count + 3) ~/ 4;

  late final Float32x4List _screens = _screen.buffer.asFloat32x4List();
  late final Float32x4List _depths = _depth.buffer.asFloat32x4List();

  /// Where each vertex's light is in the table, as the lowest bits of floats.
  late final Float32x4List _column4 = Float32x4List(_depths.length);
  late final Float32x4List _row4 = Float32x4List(_depths.length);
  late final Int32List _columnBits = _column4.buffer.asInt32List();
  late final Int32List _rowBits = _row4.buffer.asInt32List();

  /// What the vertices' light was made for: it doesn't change with the breath.
  (double, BodyLighting, double?)? _litFor;

  /// Turns the figure by [angle] radians, projects it and lights it.
  /// [breath] (0 to 1) fills the chest a little.
  ///
  /// This, [_sort] and [triangles] are most of a frame: some 24,000 vertices
  /// and 44,000 triangles, 120 times a second, at times on a phone's slow
  /// cores. Hence four at a time, and locals for every field.
  void pose(
    BodyCamera camera,
    BodyLighting lighting,
    double angle, {
    double breath = 0,
  }) {
    _camera = camera;
    _cos = math.cos(angle);
    _sin = math.sin(angle);
    _project(camera, breath);
    final litFor = (angle, lighting, _scan);
    if (litFor != _litFor) {
      _litFor = litFor;
      _light(lighting);
    }

    _sort();
  }

  void _project(BodyCamera camera, double breath) {
    final px = _px, py = _py, pz = _pz, nx = _nx, ny = _ny, nz = _nz;
    final screens = _screens, depths = _depths;
    final cos = Float32x4.splat(_cos), sin = Float32x4.splat(_sin);
    final centreX = Float32x4.splat(camera.size.width / 2);
    final centreY = Float32x4.splat(camera.size.height / 2);
    final eyeY = Float32x4.splat(camera._tall * .56);
    final distance = Float32x4.splat(camera._distance);
    final tilt = Float32x4.splat(camera._sin);
    final level = Float32x4.splat(camera._cos);
    final focal = Float32x4.splat(camera._focal);
    final low = Float32x4.splat(100 * mesh.heightScale);
    final perHeight = Float32x4.splat(1 / (50 * mesh.heightScale));
    final swells = Float32x4.splat(6.75 * breath * .42);
    final none = Float32x4.zero(), one = Float32x4.splat(1);
    final breathes = breath > 0;
    for (var i = 0; i < depths.length; i++) {
      var x = px[i], y = py[i], z = pz[i];
      if (breathes) {
        // 0 at 100 cm and below, and at 150 cm and above.
        final t = ((y - low) * perHeight).clamp(none, one);
        final swell = t * t * (one - t) * swells;
        x += nx[i] * swell;
        y += ny[i] * swell;
        z += nz[i] * swell;
      }
      final dy = y - eyeY, dz = distance - (z * cos - x * sin);
      final depth = dz * level - dy * tilt;
      final k = focal / depth;
      final right = centreX + (x * cos + z * sin) * k;
      final down = centreY - (dy * level + dz * tilt) * k;
      // x, y, x, y: as the canvas wants them.
      final low2 = right.shuffleMix(down, Float32x4.xyxy);
      final high2 = right.shuffleMix(down, Float32x4.zwzw);
      screens[i * 2] = low2.shuffle(Float32x4.xzyw);
      screens[i * 2 + 1] = high2.shuffle(Float32x4.xzyw);
      depths[i] = depth;
    }
  }

  /// The light on every vertex of the body as it is turned now.
  void _light(BodyLighting lighting) {
    final nx = _nx, ny = _ny, nz = _nz, columns = _column4, rows = _row4;
    final cos = Float32x4.splat(_cos), sin = Float32x4.splat(_sin);
    const side = BodyLighting.side;
    final none = Float32x4.zero(), one = Float32x4.splat(1);
    final half = Float32x4.splat(side / 2);
    final most = Float32x4.splat(side - 1);
    final least = Float32x4.splat(1e-12);
    // At 2^23 a float's last bit is worth one: added to a number, its lowest
    // bits are that number rounded. Less a half, that is rounded down.
    final round = Float32x4.splat(8388608);
    final down = Float32x4.splat(.5);
    for (var i = 0; i < nx.length; i++) {
      final x = nx[i], z = nz[i];
      var u = x * cos + z * sin;
      var w = ny[i];
      // Just past the edge: lit like the edge.
      final past = (z * cos - x * sin).lessThan(none);
      final length = (u * u + w * w).max(least).sqrt();
      u = past.select(u / length, u);
      w = past.select(w / length, w);
      columns[i] = ((u + one) * half - down).clamp(none, most) + round;
      rows[i] = ((one - w) * half - down).clamp(none, most) + round;
    }

    final table = lighting.table, colours = _colours, scan = _scan;
    final columnBits = _columnBits, rowBits = _rowBits;
    final count = mesh.vertexCount;
    for (var v = 0; v < count; v++) {
      colours[v] =
          0xff000000 |
          table[(rowBits[v] & (side - 1)) << BodyLighting.sideBits |
              columnBits[v] & (side - 1)];
    }
    if (scan == null) return;
    final p = mesh.positions;
    for (var v = 0; v < count; v++) {
      final below = scan - p[v * 3 + 1];
      if (below <= -2 || below >= 30) continue;
      final s = below < 0 ? (below + 2) / 2 : math.pow(1 - below / 30, 2);
      colours[v] = 0xff000000 | mixRgb(colours[v], 0xffffff, s.toDouble());
    }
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
    final screen = _screen, depths = _depth;
    final bucketOf = _bucketOf, starts = _starts, order = _order;
    var near = double.infinity, far = 0.0;
    for (var v = 0; v < mesh.vertexCount; v++) {
      final d = depths[v];
      if (d < near) near = d;
      if (d > far) far = d;
    }
    final k = (_buckets - 1) / math.max(.001, far - near) / 3;
    starts.fillRange(0, starts.length, 0);
    const hidden = 0xffff;
    for (var t = 0, i = 0; t < bucketOf.length; t++, i += 3) {
      final a = indices[i], b = indices[i + 1], c = indices[i + 2];
      final ax = screen[a * 2], ay = screen[a * 2 + 1];
      final turn =
          (screen[b * 2] - ax) * (screen[c * 2 + 1] - ay) -
          (screen[b * 2 + 1] - ay) * (screen[c * 2] - ax);
      // Counter-clockwise from outside, and the screen's y runs down.
      if (turn >= 0) {
        bucketOf[t] = hidden;
        continue;
      }
      final sum = depths[a] + depths[b] + depths[c];
      final bucket = ((far * 3 - sum) * k).toInt();
      bucketOf[t] = bucket;
      starts[bucket + 1]++;
    }
    for (var b = 0; b < _buckets; b++) {
      starts[b + 1] += starts[b];
    }
    _drawn = starts[_buckets];
    for (var t = 0; t < bucketOf.length; t++) {
      final bucket = bucketOf[t];
      if (bucket != hidden) order[starts[bucket]++] = t;
    }
  }

  // What one frame sends to be drawn: only the points of triangles facing the
  // viewer, and of muscles that worked. Every point sent costs the raster
  // thread as much as a visible one, and that thread has the least room.
  late final int _most = mesh.vertexCount + mesh.patches.length;
  late final Uint16List _place = Uint16List(_most);
  late final Float32List _outScreen = Float32List(_most * 2);
  late final Float32List _outTexture = Float32List(_most * 2);
  late final Int32List _outColours = Int32List(_most);
  // A point's x and y in one step.
  late final Int64List _screenPairs = _screen.buffer.asInt64List();
  late final Int64List _texturePairs = _texture.buffer.asInt64List();
  late final Int64List _outScreenPairs = _outScreen.buffer.asInt64List();
  late final Int64List _outTexturePairs = _outTexture.buffer.asInt64List();
  int _sent = 0;

  /// How many points the last [triangles] held.
  @visibleForTesting
  int get sent => _sent;

  /// The posed triangles, for a paint holding the figure's texture and
  /// [blend]. The caller disposes them.
  ui.Vertices triangles() {
    final indices = mesh.indices, patches = mesh.patches;
    final starts = patches.starts, corners = patches.corners;
    final regions = patches.regions, under = patches.vertices;
    final count = mesh.vertexCount, drawn = _drawn;
    final order = _order, to = _corners, works = _works, any = _anyWorks;
    final cover = _cover, colours = _colours, place = _place;
    final screen = _screenPairs, texture = _texturePairs;
    final outScreen = _outScreenPairs, outTexture = _outTexturePairs;
    final outColours = _outColours;
    const nowhere = 0xffff;
    place.fillRange(0, any ? _most : count, nowhere);
    var out = 0, sent = 0;
    for (var n = 0; n < drawn; n++) {
      final t = order[n];
      for (var i = t * 3; i < t * 3 + 3; i++) {
        final v = indices[i];
        var at = place[v];
        if (at == nowhere) {
          at = place[v] = sent++;
          outScreen[at] = screen[v];
          outTexture[at] = texture[v];
          outColours[at] = colours[v];
        }
        to[out++] = at;
      }
      if (!any) continue;
      for (var c = starts[t]; c < starts[t + 1]; c += 3) {
        if (!works[regions[corners[c]]]) continue;
        for (var i = c; i < c + 3; i++) {
          final copy = corners[i];
          var at = place[count + copy];
          if (at == nowhere) {
            at = place[count + copy] = sent++;
            final v = under[copy];
            outScreen[at] = screen[v];
            outTexture[at] = texture[count + copy];
            outColours[at] = cover[copy] << 24 | colours[v] & 0xffffff;
          }
          to[out++] = at;
        }
      }
    }
    _sent = sent;
    return ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(_outScreen, 0, sent * 2),
      textureCoordinates: Float32List.sublistView(_outTexture, 0, sent * 2),
      colors: Int32List.sublistView(_outColours, 0, sent),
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
