import 'dart:math' as math;
import 'dart:typed_data';

import 'body_shape.dart';
import 'body_template.dart';

/// The figure as triangles, ready to draw.
///
/// A sculpted body ([BodyTemplate]) whose torso, neck, arms and legs are
/// widened or narrowed until a tape around the finished surface reads the
/// lifter's own girths. Lengths are cm: x to the figure's left, y up from
/// the floor, z towards the viewer.
class BodyMesh {
  BodyMesh._({
    required this.positions,
    required this.normals,
    required this.indices,
    required this.regions,
    required this.heatWeights,
    required this.cores,
    required this.occlusion,
    required this.fibres,
    required this.patches,
    required this.rings,
    required this.fitted,
    required this.heightScale,
  });

  /// x, y, z per vertex.
  final Float32List positions;

  /// Unit normals, x, y, z per vertex.
  final Float32List normals;

  /// Three vertices per triangle, counter-clockwise seen from outside.
  final Uint16List indices;

  /// The muscle a vertex is on or next to, `BodyRegion.index + 1`; 0 where
  /// there is none.
  final Uint8List regions;

  /// How much of a muscle's heat a vertex shows at most: 1 inside it, 0
  /// where there is none.
  final Float32List heatWeights;

  /// 1 in the thick of the muscle, 0 near its edge.
  final Float32List cores;

  /// 1 in the open, towards 0 in folds such as the armpit.
  final Float32List occlusion;

  /// 1 on the muscles, darker in the grooves around them.
  final Float32List fibres;

  /// The skin each muscle glows in.
  final BodyPatches patches;

  /// Where the tape goes: line segments (six numbers each) per girth.
  final Map<BodyGirth, Float32List> rings;

  /// What a tape around the finished model reads.
  final Map<BodyGirth, double> fitted;

  /// The body's height over the stored figure's.
  final double heightScale;

  int get vertexCount => regions.length;
  int get triangleCount => indices.length ~/ 3;

  /// Gives [template], the figure of the shape's sex, the body of [shape].
  factory BodyMesh.build(BodyShape shape, BodyTemplate template) =>
      (_Sculptor(shape, template)..fit()).finish();

  /// The girths alone, without the surface: for checking the fit.
  static Map<BodyGirth, double> fittedGirths(
    BodyShape shape,
    BodyTemplate template,
  ) => (_Sculptor(shape, template)..fit()).girths;
}

/// Each muscle's own copy of the vertices it covers.
///
/// Where two muscles meet, both cover the triangles between them and fade
/// out across them, so neither ends in a row of teeth.
class BodyPatches {
  BodyPatches._(
    this.vertices,
    this.regions,
    this.weights,
    this.starts,
    this.corners,
  );

  /// The mesh's vertex each copy lies on.
  final Uint16List vertices;

  /// The copy's muscle, `BodyRegion.index`.
  final Uint8List regions;

  /// How much of the muscle's heat the copy shows, 0 to 1.
  final Float32List weights;

  /// Where each of the mesh's triangles starts in [corners], and the end.
  final Uint32List starts;

  /// Three copies per glowing triangle.
  final Uint16List corners;

  int get length => vertices.length;

  factory BodyPatches._of(BodyTemplate t, Uint16List indices, int total) {
    final half = t.patchVertices.length;
    // The copies of the right half: all but those on the seam.
    final right = [
      for (var i = 0; i < half; i++)
        if (t.patchVertices[i] >= t.seam) i,
    ];
    final length = half + right.length;
    final vertices = Uint16List(length)..setAll(0, t.patchVertices);
    final regions = Uint8List(length)..setAll(0, t.patchRegions);
    final weights = Float32List(length)..setAll(0, t.patchWeights);
    for (final (i, from) in right.indexed) {
      vertices[half + i] = t.patchVertices[from] + t.count - t.seam;
      regions[half + i] = t.patchRegions[from];
      weights[half + i] = t.patchWeights[from];
    }

    // Copies by vertex, to find a triangle's three.
    final of = List<List<int>>.generate(total, (_) => const []);
    for (var i = 0; i < length; i++) {
      final v = vertices[i];
      of[v] = of[v].isEmpty ? [i] : [...of[v], i];
    }
    int copy(int vertex, int region) {
      for (final i in of[vertex]) {
        if (regions[i] == region) return i;
      }
      return -1;
    }

    final starts = Uint32List(indices.length ~/ 3 + 1);
    final corners = <int>[];
    for (var i = 0; i < indices.length; i += 3) {
      for (final a in of[indices[i]]) {
        final b = copy(indices[i + 1], regions[a]);
        final c = copy(indices[i + 2], regions[a]);
        if (b < 0 || c < 0) continue;
        if (weights[a] + weights[b] + weights[c] == 0) continue;
        corners
          ..add(a)
          ..add(b)
          ..add(c);
      }
      starts[i ~/ 3 + 1] = corners.length;
    }
    return BodyPatches._(
      vertices,
      regions,
      weights,
      starts,
      Uint16List.fromList(corners),
    );
  }
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

double _ease(double t) {
  t = t.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// A value that changes smoothly from point to point, level in each of them.
class _Curve {
  _Curve(this.at, this.values);

  /// Rising.
  final List<double> at;
  final List<double> values;

  double operator [](double x) {
    if (x <= at.first) return values.first;
    for (var i = 1; i < at.length; i++) {
      if (x < at[i]) {
        final t = (x - at[i - 1]) / (at[i] - at[i - 1]);
        return _lerp(values[i - 1], values[i], t * t * (3 - 2 * t));
      }
    }
    return values.last;
  }
}

/// Where a plane cuts the left half: points on triangle edges, two in a row
/// for each triangle it goes through.
class _Section {
  final from = <int>[];
  final to = <int>[];
  final share = <double>[];

  int get length => from.length;
}

/// Shapes a [BodyTemplate]. Works on the left half, at the stored height;
/// [finish] mirrors and stretches it.
class _Sculptor {
  _Sculptor(this.shape, this.template)
    : heightScale = shape.heightCm / BodyTemplate.height,
      _base = Float64List(template.count * 3),
      _plain = _normals(template.positions, template) {
    final female = shape.sex == BodySex.female;
    // 0 lean to 1 soft.
    final fat = ((shape.bodyFat - (female ? 17 : 9)) / (female ? 20 : 19))
        .clamp(0.0, 1.0);
    definition = 1.15 - .9 * fat - .85 * fat * fat;
    for (var v = 0, i = 0; v < template.count; v++, i += 3) {
      final out = template.definition[v] * definition;
      for (var c = 0; c < 3; c++) {
        _base[i + c] = template.positions[i + c] + _plain[i + c] * out;
      }
    }
    for (var v = 0; v < template.seam; v++) {
      _base[v * 3] = 0;
    }

    final joints = template.joints;
    final s = joints.shoulder, e = joints.elbow, w = joints.wrist;
    final d = [for (var c = 0; c < 3; c++) w[c] - s[c]];
    _armLength = math.sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
    _down = [for (final c in d) c / _armLength];
    _elbowAt = _along(e[0] - s[0], e[1] - s[1], e[2] - s[2]);
    _setCurves();
    _cutSections();
  }

  final BodyShape shape;
  final BodyTemplate template;
  final double heightScale;

  /// How far the muscles stand out: 1 trained and lean, 0 as sculpted,
  /// less where fat smooths them over.
  late final double definition;

  /// The stored figure with that definition.
  final Float64List _base;
  final Float32List _plain;

  final Map<BodyGirth, double> _scales = {
    for (final girth in BodyGirth.values) girth: 1.0,
  };
  late Map<BodyGirth, double> girths;

  /// The arm's direction, its length, and where the elbow is along it.
  late final List<double> _down;
  late final double _armLength;
  late final double _elbowAt;

  double _along(double x, double y, double z) =>
      x * _down[0] + y * _down[1] + z * _down[2];

  /// How far the arms are turned away from the body, and the legs moved
  /// apart so that they stand side by side.
  double _armTurn = 0;
  double _legGap = 0;

  late _Curve _torso;
  late _Curve _armCurve;
  late _Curve _legCurve;
  late List<double> _shoulder;
  late List<double> _hip;

  /// What stays put in depth while the torso grows: the spine at the waist,
  /// so that a belly grows forward.
  late final _Curve _pivot = _Curve(
    [
      template.tapes.hips,
      template.tapes.waist,
      template.tapes.chest,
      142,
      template.tapes.neck,
    ],
    const [-1, -5, -3, -1, 2],
  );

  void _setCurves() {
    double s(BodyGirth girth) => _scales[girth]!;
    final tapes = template.tapes, joints = template.joints;
    final chest = s(BodyGirth.chest), neck = s(BodyGirth.neck);
    _torso = _Curve(
      [tapes.hips, tapes.waist, tapes.chest, 142, tapes.neck, 160],
      [
        s(BodyGirth.hips),
        s(BodyGirth.waist),
        chest,
        _lerp(1, chest, .75),
        neck,
        1,
      ],
    );
    final arm = s(BodyGirth.arm);
    _armCurve = _Curve(
      [
        0,
        tapes.arm - 3,
        tapes.arm + 3,
        _elbowAt,
        _elbowAt + 6,
        _armLength - 2,
        _armLength + 4,
      ],
      [
        _lerp(_torso[142], arm, .5),
        arm,
        arm,
        _lerp(1, arm, .7),
        _lerp(1, arm, .65),
        _lerp(1, arm, .25),
        1,
      ],
    );
    final thigh = s(BodyGirth.thigh), calf = s(BodyGirth.calf);
    _legCurve = _Curve(
      [8, 16, tapes.calf, joints.knee[1], 60, tapes.thigh],
      [
        1,
        _lerp(1, calf, .45),
        calf,
        _lerp(1, (thigh + calf) / 2, .6),
        _lerp(1, thigh, .75),
        thigh,
      ],
    );
    _shoulder = _placeTorso(
      joints.shoulder[0],
      joints.shoulder[1],
      joints.shoulder[2],
    );
    _hip = _placeTorso(joints.hip[0], joints.hip[1], joints.hip[2]);
  }

  List<double> _placeTorso(double x, double y, double z) {
    final tilt = template.tapes.neckTilt * (z + 1) * _ease((y - 142) / 5);
    final k = _torso[y + tilt], pivot = _pivot[y + tilt];
    return [x * k, y, pivot + (z - pivot) * k];
  }

  /// A point of the axis from [a] over [b] to [c], [t] and [bend] along it.
  static double _bent(
    double a,
    double b,
    double c,
    double t,
    double bend,
    double end,
  ) => t < bend
      ? _lerp(a, b, t / bend)
      : _lerp(b, c, math.min(1, (t - bend) / (end - bend)));

  List<double> _placeArm(double x, double y, double z) {
    final joints = template.joints;
    final s = joints.shoulder, e = joints.elbow, w = joints.wrist;
    final t = _along(x - s[0], y - s[1], z - s[2]);
    final k = _armCurve[t];
    final p = [x, y, z];
    final out = List<double>.filled(3, 0);
    for (var c = 0; c < 3; c++) {
      final axis = t <= 0
          ? s[c] + _down[c] * t
          : t < _armLength
          ? _bent(s[c], e[c], w[c], t, _elbowAt, _armLength)
          : w[c] + _down[c] * (t - _armLength);
      out[c] = axis + (p[c] - axis) * k - s[c];
    }
    final cos = math.cos(_armTurn), sin = math.sin(_armTurn);
    return [
      _shoulder[0] + out[0] * cos - out[1] * sin,
      _shoulder[1] + out[0] * sin + out[1] * cos,
      _shoulder[2] + out[2],
    ];
  }

  List<double> _placeLeg(double x, double y, double z) {
    final joints = template.joints;
    final h = joints.hip, n = joints.knee, a = joints.ankle;
    final t = (h[1] - y).clamp(0.0, h[1] - a[1]);
    final bend = h[1] - n[1], end = h[1] - a[1];
    final axisX = _bent(h[0], n[0], a[0], t, bend, end);
    final axisZ = _bent(h[2], n[2], a[2], t, bend, end);
    final k = _legCurve[y];
    return [
      axisX + (x - axisX) * k + (_hip[0] - h[0]) * .8 + _legGap,
      y,
      axisZ + (z - axisZ) * k + (_hip[2] - h[2]) * .5,
    ];
  }

  /// Where the vertex [v] ends up.
  List<double> _place(int v) {
    final x = _base[v * 3], y = _base[v * 3 + 1], z = _base[v * 3 + 2];
    final arm = template.arm[v], leg = template.leg[v];
    var out = _placeTorso(x, y, z);
    void mix(List<double> to, double share) =>
        out = [for (var c = 0; c < 3; c++) _lerp(out[c], to[c], share)];
    if (arm > 0) {
      mix(_placeArm(x, y, z), arm);
    } else if (leg > 0) {
      mix(_placeLeg(x, y, z), leg);
      // Thighs press flat against each other rather than cross.
      if (out[0] < _touch) out[0] = _touch * math.exp(out[0] / _touch - 1);
    }
    if (v < template.seam) out[0] = 0;
    return out;
  }

  static const _touch = .8;

  final Map<BodyGirth, _Section> _sections = {
    for (final girth in BodyGirth.values) girth: _Section(),
  };

  /// How far a point of the stored figure is above the girth's tape.
  double _above(BodyGirth girth, double x, double y, double z) {
    final tapes = template.tapes, s = template.joints.shoulder;
    return switch (girth) {
      BodyGirth.neck => y + tapes.neckTilt * (z + 1) - tapes.neck,
      BodyGirth.chest => y - tapes.chest,
      BodyGirth.waist => y - tapes.waist,
      BodyGirth.hips => y - tapes.hips,
      BodyGirth.arm => tapes.arm - _along(x - s[0], y - s[1], z - s[2]),
      BodyGirth.thigh => y - tapes.thigh,
      BodyGirth.calf => y - tapes.calf,
    };
  }

  /// Which triangles each tape crosses. The shaping keeps every point at its
  /// height, so this holds for the shaped body as well.
  void _cutSections() {
    final indices = template.indices;
    for (final girth in BodyGirth.values) {
      final above = Float64List(template.count);
      final part = girth == BodyGirth.arm;
      for (var v = 0; v < template.count; v++) {
        final on = part ? template.arm[v] > .3 : template.arm[v] < .5;
        above[v] = on
            ? _above(girth, _base[v * 3], _base[v * 3 + 1], _base[v * 3 + 2])
            : double.nan;
      }
      final section = _sections[girth]!;
      for (var t = 0; t < indices.length; t += 3) {
        final corners = [indices[t], indices[t + 1], indices[t + 2]];
        if (corners.any((v) => above[v].isNaN)) continue;
        for (var e = 0; e < 3; e++) {
          final a = corners[e], b = corners[(e + 1) % 3];
          if ((above[a] < 0) == (above[b] < 0)) continue;
          section.from.add(a);
          section.to.add(b);
          section.share.add(above[a] / (above[a] - above[b]));
        }
      }
    }
  }

  /// The section's points on the shaped body.
  List<List<double>> _cut(BodyGirth girth) {
    final section = _sections[girth]!;
    final placed = <int, List<double>>{};
    List<double> at(int v) => placed[v] ??= _place(v);
    return [
      for (var i = 0; i < section.length; i++)
        () {
          final a = at(section.from[i]), b = at(section.to[i]);
          return [
            for (var c = 0; c < 3; c++) _lerp(a[c], b[c], section.share[i]),
          ];
        }(),
    ];
  }

  /// A tape round the shaped body: it bridges hollows as a real one does, so
  /// the length is that of the section's convex hull.
  double _tape(BodyGirth girth) {
    final points = _cut(girth);
    if (girth == BodyGirth.thigh) {
      // The legs stand apart by what their thighs need.
      final inner = points.fold(99.0, (least, p) => math.min(least, p[0]));
      _legGap = math.max(0, _legGap + (_touch - inner) * .7);
    }
    if (girth == BodyGirth.arm) {
      // Seen along the arm, which hangs at an angle.
      final cos = math.cos(_armTurn), sin = math.sin(_armTurn);
      final dx = _down[0] * cos - _down[1] * sin;
      final dy = _down[0] * sin + _down[1] * cos;
      final flat = math.sqrt(dx * dx + dy * dy);
      final u = [-dy / flat, dx / flat];
      final w = [-u[1] * _down[2], u[0] * _down[2], u[1] * dx - u[0] * dy];
      return convexPerimeter([
        for (final p in points)
          (p[0] * u[0] + p[1] * u[1], p[0] * w[0] + p[1] * w[1] + p[2] * w[2]),
      ]);
    }
    if (girth == BodyGirth.thigh || girth == BodyGirth.calf) {
      return convexPerimeter([for (final p in points) (p[0], p[2])]);
    }
    // Both halves; the neck's tape is tilted, so longer than it looks.
    final tilt = template.tapes.neckTilt / _scales[girth]!;
    final lean = girth == BodyGirth.neck ? math.sqrt(1 + tilt * tilt) : 1.0;
    return convexPerimeter([
      for (final p in points) ...[(p[0], p[2] * lean), (-p[0], p[2] * lean)],
    ]);
  }

  /// Scales the parts until the tape reads the wanted girths.
  void fit() {
    _converge();
    _openArms();
    _converge();
  }

  void _converge() {
    for (var round = 0; ; round++) {
      girths = {
        for (final girth in BodyGirth.values) girth: _tape(girth) * heightScale,
      };
      var worst = 0.0;
      for (final girth in BodyGirth.values) {
        worst = math.max(worst, (girths[girth]! / shape[girth] - 1).abs());
      }
      if (worst < .001 || round == 14) return;
      for (final girth in BodyGirth.values) {
        _scales[girth] = (_scales[girth]! * shape[girth] / girths[girth]!)
            .clamp(.3, 4.0);
      }
      _setCurves();
    }
  }

  /// Turns the arms until they hang just beside the body.
  void _openArms() {
    const bin = 4.0, low = 72.0, high = 112.0, gap = 2.2;
    final bins = ((high - low) / bin).ceil();
    final body = List<double>.filled(bins, 0);
    final arm = List<double>.filled(bins, 999);
    for (var v = 0; v < template.count; v++) {
      final isArm = template.arm[v] > .95;
      if (!isArm && template.arm[v] > .05) continue;
      final p = _place(v);
      if (p[1] < low || p[1] >= high) continue;
      final b = (p[1] - low) ~/ bin;
      if (isArm) {
        arm[b] = math.min(arm[b], p[0]);
      } else {
        body[b] = math.max(body[b], p[0]);
      }
    }
    var turn = -.09;
    for (var b = 0; b < bins; b++) {
      if (arm[b] == 999) continue;
      final drop = _shoulder[1] - (low + (b + .5) * bin);
      turn = math.max(turn, math.atan((body[b] + gap - arm[b]) / drop));
    }
    _armTurn = turn.clamp(-.09, .6);
    _setCurves();
  }

  static Float32List _normals(List<double> p, BodyTemplate template) {
    final out = Float32List(template.count * 3);
    final indices = template.indices;
    for (var t = 0; t < indices.length; t += 3) {
      final a = indices[t] * 3, b = indices[t + 1] * 3, c = indices[t + 2] * 3;
      final ux = p[b] - p[a],
          uy = p[b + 1] - p[a + 1],
          uz = p[b + 2] - p[a + 2];
      final vx = p[c] - p[a],
          vy = p[c + 1] - p[a + 1],
          vz = p[c + 2] - p[a + 2];
      final nx = uy * vz - uz * vy, ny = uz * vx - ux * vz;
      final nz = ux * vy - uy * vx;
      for (final i in [a, b, c]) {
        out[i] += nx;
        out[i + 1] += ny;
        out[i + 2] += nz;
      }
    }
    // The other half cancels the sideways part on the seam.
    for (var v = 0; v < template.seam; v++) {
      out[v * 3] = 0;
    }
    for (var i = 0; i < out.length; i += 3) {
      _normalise(out, i);
    }
    return out;
  }

  static void _normalise(Float32List n, int i) {
    final l = math.sqrt(
      n[i] * n[i] + n[i + 1] * n[i + 1] + n[i + 2] * n[i + 2],
    );
    if (l == 0) return;
    n[i] /= l;
    n[i + 1] /= l;
    n[i + 2] /= l;
  }

  BodyMesh finish() {
    final t = template;
    final half = t.count, mirrored = half - t.seam, total = half + mirrored;

    final placed = Float64List(half * 3);
    for (var v = 0; v < half; v++) {
      placed.setAll(v * 3, _place(v));
    }
    // The shaped triangles, plus what the sculpt's fine surface adds.
    final shaped = _normals(placed, t);
    final fine = .4 + .6 * definition.clamp(0.0, 1.0);
    for (var i = 0; i < shaped.length; i++) {
      shaped[i] += (t.normals[i] - _plain[i]) * fine;
    }

    final positions = Float32List(total * 3);
    final normals = Float32List(total * 3);
    for (var v = 0; v < half; v++) {
      final i = v * 3;
      if (v < t.seam) shaped[i] = 0;
      _normalise(shaped, i);
      for (var c = 0; c < 3; c++) {
        positions[i + c] = placed[i + c] * heightScale;
        normals[i + c] = shaped[i + c];
      }
      if (v < t.seam) continue;
      final j = i + mirrored * 3;
      positions[j] = -positions[i];
      positions[j + 1] = positions[i + 1];
      positions[j + 2] = positions[i + 2];
      normals[j] = -normals[i];
      normals[j + 1] = normals[i + 1];
      normals[j + 2] = normals[i + 2];
    }

    final indices = Uint16List(t.indices.length * 2);
    int twin(int v) => v < t.seam ? v : v + mirrored;
    for (var i = 0; i < t.indices.length; i += 3) {
      final j = i + t.indices.length;
      for (var c = 0; c < 3; c++) {
        indices[i + c] = t.indices[i + c];
        indices[j + c] = twin(t.indices[i + 2 - c]);
      }
    }

    Float32List both(Float32List of, [double Function(double)? change]) {
      final out = Float32List(total);
      for (var v = 0; v < half; v++) {
        final value = change == null ? of[v] : change(of[v]);
        out[v] = value;
        out[twin(v)] = value;
      }
      return out;
    }

    final regions = Uint8List(total);
    for (var v = 0; v < half; v++) {
      regions[v] = regions[twin(v)] = t.regions[v];
    }
    final heat = Float32List(half);
    for (var i = 0; i < t.patchVertices.length; i++) {
      final v = t.patchVertices[i];
      heat[v] = math.max(heat[v], t.patchWeights[i]);
    }
    // Grooves are as dark as they are deep.
    final grooves = .35 + .65 * definition.clamp(0.0, 1.0);

    return BodyMesh._(
      positions: positions,
      normals: normals,
      indices: indices,
      regions: regions,
      heatWeights: both(heat),
      cores: both(t.cores),
      occlusion: both(t.occlusion),
      fibres: both(t.fibres, (f) => 1 - (1 - f) * grooves),
      patches: BodyPatches._of(t, indices, total),
      rings: {for (final girth in BodyGirth.values) girth: _ring(girth)},
      fitted: girths,
      heightScale: heightScale,
    );
  }

  Float32List _ring(BodyGirth girth) {
    final points = _cut(girth);
    final out = Float32List(points.length * 6);
    for (final (i, p) in points.indexed) {
      for (var c = 0; c < 3; c++) {
        out[i * 3 + c] = p[c] * heightScale;
        out[(points.length + i) * 3 + c] =
            p[c] * heightScale * (c == 0 ? -1 : 1);
      }
    }
    return out;
  }
}

/// The perimeter of the convex hull of [points].
double convexPerimeter(List<(double, double)> points) {
  final sorted = [...points]
    ..sort((a, b) {
      final byX = a.$1.compareTo(b.$1);
      return byX != 0 ? byX : a.$2.compareTo(b.$2);
    });
  double cross((double, double) o, (double, double) a, (double, double) b) =>
      (a.$1 - o.$1) * (b.$2 - o.$2) - (a.$2 - o.$2) * (b.$1 - o.$1);
  final hull = <(double, double)>[];
  for (final side in [sorted, sorted.reversed]) {
    final chain = <(double, double)>[];
    for (final p in side) {
      while (chain.length > 1 &&
          cross(chain[chain.length - 2], chain.last, p) <= 0) {
        chain.removeLast();
      }
      chain.add(p);
    }
    hull.addAll(chain.take(chain.length - 1));
  }
  var length = 0.0;
  for (var i = 0; i < hull.length; i++) {
    final a = hull[i], b = hull[(i + 1) % hull.length];
    length += math.sqrt(math.pow(a.$1 - b.$1, 2) + math.pow(a.$2 - b.$2, 2));
  }
  return length;
}
