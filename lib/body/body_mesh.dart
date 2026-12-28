import 'dart:math' as math;
import 'dart:typed_data';

import 'body_region.dart';
import 'body_shape.dart';

/// The figure as triangles, ready to draw.
///
/// Built from ellipsoids and capsules (bones and muscles) blended into one
/// smooth surface, with each part scaled until a tape around the model reads
/// the lifter's own girths. Lengths are cm: x to the figure's left, y up from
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

  /// How much of its region's heat a vertex shows: 1 inside the muscle,
  /// fading to 0 just before its edge.
  final Float32List heatWeights;

  /// 1 in the thick of the muscle, 0 near its edge.
  final Float32List cores;

  /// 1 in the open, towards 0 in folds such as the armpit.
  final Float32List occlusion;

  /// Brightness of the muscle fibres, 0 in the groove to 1 on the strand;
  /// 1 where there are none.
  final Float32List fibres;

  /// Where the tape goes: line segments (six numbers each) per girth.
  final Map<BodyGirth, Float32List> rings;

  /// What a tape around the finished model reads.
  final Map<BodyGirth, double> fitted;

  /// The body's height over [_baseHeight].
  final double heightScale;

  int get vertexCount => regions.length;
  int get triangleCount => indices.length ~/ 3;

  /// Builds the figure for [shape]. [step] is the grid in cm: smaller is
  /// smoother and slower. It grows by itself if the surface would need more
  /// vertices than the renderer can number.
  factory BodyMesh.build(BodyShape shape, {double step = 1}) {
    final fit = _fit(shape);
    for (var h = step; ; h *= 1.15) {
      final mesh = _surface(fit, h);
      if (mesh != null) return mesh;
    }
  }

  /// The girths alone, without the surface: for checking the fit.
  static Map<BodyGirth, double> fittedGirths(BodyShape shape) =>
      _fit(shape).girths;
}

/// The renderer draws hot muscles as a second skin over the metal, so it
/// numbers every vertex twice within 16 bits.
const int _maxVertices = 0x7fff;

/// The height the parts below are laid out for.
const double _baseHeight = 175;

enum _Part { torso, neck, head, upperArm, forearm, hand, thigh, shin, foot }

/// One building block: an ellipsoid with a rotation, or a tapered capsule.
class _Solid {
  _Solid.ellipsoid(
    this.part,
    this.region,
    List<double> centre,
    List<double> radii,
    List<double> rotation,
    this.blend,
  ) : isCapsule = false,
      a = centre,
      b = radii,
      ra = 0,
      rb = 0,
      m = _matrix(rotation);

  _Solid.capsule(this.part, this.a, this.b, this.ra, this.rb, this.blend)
    : isCapsule = true,
      region = null,
      m = const [];

  _Solid._(
    this.part,
    this.region,
    this.isCapsule,
    this.a,
    this.b,
    this.ra,
    this.rb,
    this.m,
    this.blend,
    this.lo,
    this.hi,
  );

  final _Part part;
  final BodyRegion? region;
  final bool isCapsule;

  /// Ellipsoid: centre and radii. Capsule: its two ends.
  final List<double> a;
  final List<double> b;
  final double ra;
  final double rb;

  /// World to local, row-major by column.
  final List<double> m;

  /// How softly it melts into what is around it, in cm. Null takes the
  /// body's own muscle definition.
  final double? blend;

  /// The box outside which it has no effect.
  List<double> lo = const [];
  List<double> hi = const [];

  int get regionId => region == null ? 0 : region!.index + 1;

  bool near(double x, double y, double z) =>
      x < hi[0] && y > lo[1] && y < hi[1] && z > lo[2] && z < hi[2];

  /// Signed distance to the surface (approximate for an ellipsoid).
  double distance(double x, double y, double z) {
    if (isCapsule) {
      final dx = b[0] - a[0], dy = b[1] - a[1], dz = b[2] - a[2];
      final px = x - a[0], py = y - a[1], pz = z - a[2];
      var t = (px * dx + py * dy + pz * dz) / (dx * dx + dy * dy + dz * dz);
      if (t < 0) t = 0;
      if (t > 1) t = 1;
      final ex = px - dx * t, ey = py - dy * t, ez = pz - dz * t;
      return math.sqrt(ex * ex + ey * ey + ez * ez) - (ra + (rb - ra) * t);
    }
    final px = x - a[0], py = y - a[1], pz = z - a[2];
    final u = (m[0] * px + m[3] * py + m[6] * pz) / b[0];
    final v = (m[1] * px + m[4] * py + m[7] * pz) / b[1];
    final w = (m[2] * px + m[5] * py + m[8] * pz) / b[2];
    final k0 = math.sqrt(u * u + v * v + w * w);
    final u1 = u / b[0], v1 = v / b[1], w1 = w / b[2];
    final k1 = math.sqrt(u1 * u1 + v1 * v1 + w1 * w1);
    if (k1 < 1e-6) return -math.min(b[0], math.min(b[1], b[2]));
    return k0 * (k0 - 1) / k1;
  }

  static List<double> _matrix(List<double> r) {
    final cx = math.cos(r[0]), sx = math.sin(r[0]);
    final cy = math.cos(r[1]), sy = math.sin(r[1]);
    final cz = math.cos(r[2]), sz = math.sin(r[2]);
    return [
      cy * cz, -cy * sz, sy, //
      cx * sz + sx * sy * cz, cx * cz - sx * sy * sz, -sx * cy,
      sx * sz - cx * sy * cz, sx * cz + cx * sy * sz, cx * cy,
    ];
  }
}

/// Smooth minimum: two solids closer than [k] melt together.
double _smin(double a, double b, double k) {
  final d = (a - b).abs();
  if (d >= k) return a < b ? a : b;
  final h = (k - d) / k;
  return (a < b ? a : b) - h * h * k * .25;
}

/// Distance to all of [solids] blended. The figure is symmetric, so only its
/// left half is described: [oneSide] skips the mirroring, for a tape around
/// one limb.
double _field(
  List<_Solid> solids,
  double x,
  double y,
  double z, {
  bool oneSide = false,
}) {
  var d = 30.0;
  final ax = oneSide ? x : x.abs();
  for (final s in solids) {
    if (s.near(ax, y, z)) d = _smin(d, s.distance(ax, y, z), s.blend!);
  }
  return d;
}

/// The body's parts for a sex and a softness ([fat] 0 lean to 1 soft).
List<_Solid> _parts(bool female, double fat) {
  final solids = <_Solid>[];
  void e(
    _Part part,
    BodyRegion? region,
    List<double> centre,
    List<double> radii, [
    List<double> rotation = const [0, 0, 0],
    double? blend,
  ]) {
    solids.add(_Solid.ellipsoid(part, region, centre, radii, rotation, blend));
  }

  void c(
    _Part part,
    List<double> a,
    List<double> b,
    double ra,
    double rb,
    double blend,
  ) {
    solids.add(_Solid.capsule(part, a, b, ra, rb, blend));
  }

  const none = [0.0, 0.0, 0.0];
  const torso = _Part.torso, arm = _Part.upperArm, fore = _Part.forearm;
  const hand = _Part.hand, thigh = _Part.thigh, shin = _Part.shin;

  e(torso, null, [0, 93, -1], [14.6, 12, 9.6], none, 5);
  e(torso, null, [0, 106, 0], [12.4, 17, 8.8], none, 6);
  e(torso, null, [0, 125, -1], [14.6, 19, 10.2], none, 6);
  e(torso, null, [0, 138.5, -2.6], [18, 7, 6], none, 5);
  c(_Part.neck, [0, 141, -3], [0, 156, -.4], 6, 5.3, 4);
  e(_Part.head, null, [0, 165.2, .6], [7.4, 9.9, 9], none, 2);
  e(_Part.head, null, [0, 157.8, 4], [5, 5.4, 5.2], none, 4);
  e(_Part.head, null, [7.4, 163.4, -.2], [.8, 2.7, 1.7], none, .9);
  // A mannequin's face: the line of a nose, and a chin.
  c(_Part.head, [0, 167.5, 8], [0, 162, 8.9], .7, 1.1, 4);
  e(_Part.head, null, [0, 155.4, 6.4], [3, 1.9, 2.2], none, 3);

  e(torso, BodyRegion.chest, [8.6, 130.8, 5.5], [9.2, 5.3, 3.6], [
    0,
    .32,
    .1,
  ], 2.4);
  e(torso, BodyRegion.chest, [8.8, 136, 4.7], [9.2, 6.2, 3.7], [
    .12,
    .3,
    .1,
  ], 3);
  e(torso, BodyRegion.lats, [11.2, 121, -5], [5, 15.5, 5.6], [.05, 0, -.22]);
  e(torso, BodyRegion.lats, [7.2, 116, -7.3], [6.6, 13, 3.3], [0, 0, -.34], 2);
  // Teres major and infraspinatus: they pull with the lats, and no exercise
  // in the library names them.
  e(torso, BodyRegion.lats, [11.4, 133, -8], [5.4, 4.6, 2.9], [
    0,
    -.3,
    .3,
  ], 2.6);
  e(torso, BodyRegion.traps, [9, 145, -3.6], [10.5, 3.6, 4], [0, 0, -.38], 2.5);
  e(torso, BodyRegion.traps, [3.9, 134, -9], [4, 12, 2.9], [.1, 0, -.12]);
  e(torso, BodyRegion.lowerBack, [3, 104, -7.6], [2.7, 12, 2.7]);
  e(torso, BodyRegion.obliques, [9.9, 106, 2.4], [3.5, 11.5, 6.4], [
    0,
    0,
    .08,
  ], 3.2);
  for (var i = 0; i < 3; i++) {
    e(
      torso,
      BodyRegion.abs,
      [3, 118.2 - i * 6.3, 8 - i * .12],
      [2.95, 3.05, 1.9],
    );
  }
  e(torso, BodyRegion.abs, [2.9, 95.5, 7.3], [3, 7.6, 1.9], [.1, 0, -.1]);
  e(torso, BodyRegion.glutes, [7, 89.5, -6.4], [7.3, 8.2, 6], [0, 0, .15]);
  e(torso, BodyRegion.glutes, [10.6, 92.5, -2.6], [4.4, 10.5, 6.6], none, 6);

  e(arm, BodyRegion.shoulders, [18.6, 138.6, 2.2], [4.5, 8, 4], [0, 0, .24], 3);
  e(arm, BodyRegion.shoulders, [20.6, 137.8, -1.2], [4.2, 9, 4.3], [
    0,
    0,
    .28,
  ], 3);
  e(arm, BodyRegion.rearDelts, [18.2, 138.4, -4.8], [4.4, 7.4, 3.6], [
    0,
    0,
    .24,
  ], 3);
  c(arm, _shoulderJoint, _elbow, 4.4, 3.4, 2);
  e(arm, BodyRegion.biceps, [22.6, 126, 1.7], [3.1, 8.8, 3.2], [0, 0, .28]);
  e(arm, BodyRegion.triceps, [23.7, 128, -4], [3, 9.8, 3.2], [0, 0, .28]);
  e(arm, BodyRegion.triceps, [21, 126.5, -4], [2.5, 8.8, 2.8], [0, 0, .28]);
  c(fore, _elbow, _wrist, 3.4, 2.3, 2);
  e(fore, BodyRegion.forearms, [28.3, 109, -.2], [2.7, 8.8, 2.9], [
    -.14,
    0,
    .23,
  ]);
  e(fore, BodyRegion.forearms, [25.6, 108, .8], [2.4, 7.8, 2.7], [
    -.14,
    0,
    .23,
  ]);
  e(hand, null, [32.4, 85.5, 2.8], [1.9, 5.2, 3.7], [-.12, 0, .16], 1.6);
  for (var i = 0; i < 4; i++) {
    c(
      hand,
      [33, 82.5 - (i == 0 || i == 3 ? 0 : .4), 5.4 - i * 1.9],
      [33.2, 74.8 + (i - 1.4).abs() * 1.1, 6 - i * 1.75],
      1.05,
      .85,
      .5,
    );
  }
  c(hand, [31.6, 88, 5], [31.2, 80.5, 8], 1.25, .95, 1);

  c(thigh, _hip, _knee, 7.4, 4.7, 3);
  c(shin, _knee, _ankle, 4.5, 2.9, 2);
  e(thigh, BodyRegion.quads, [9, 69.5, 4.6], [4, 17, 3.9], [.05, 0, -.02]);
  e(thigh, BodyRegion.quads, [13, 66.5, 1.8], [3.9, 16.5, 5], [.03, 0, -.1]);
  e(thigh, BodyRegion.quads, [6.4, 57.5, 3], [3.2, 7.6, 3.6], [0, 0, .16]);
  e(thigh, BodyRegion.adductors, [4.7, 75.5, -.4], [3.8, 11, 5.4], [0, 0, .13]);
  e(thigh, BodyRegion.hamstrings, [11.6, 66, -4.4], [3.6, 16, 3.8], [
    -.05,
    0,
    -.04,
  ]);
  e(thigh, BodyRegion.hamstrings, [7, 65.5, -4.5], [3.4, 16, 3.7], [
    -.05,
    0,
    .06,
  ]);
  e(thigh, null, [9.6, 48.6, 4], [2.7, 3.3, 1.9], none, 1.4);
  e(shin, BodyRegion.calves, [7.9, 36, -3.4], [3.2, 9.8, 3.8], [0, 0, .05]);
  e(shin, BodyRegion.calves, [11.9, 37, -3.1], [3, 9, 3.6], [0, 0, -.05]);
  e(shin, BodyRegion.shins, [11.2, 31, 1.8], [2.2, 13, 2.2], [.06, 0, -.02]);
  c(_Part.foot, _ankle, [11, 3.6, 3], 3, 3, 3);
  e(_Part.foot, null, [12, 2.4, 9], [4.3, 2.7, 9.2], [0, .16, 0], 3);
  e(_Part.foot, null, [10.2, 3, -4.4], [2.9, 3.4, 3], none, 2);

  if (female) {
    e(torso, BodyRegion.chest, [7.4, 126.4, 7.4], [6, 6, 5], [0, .2, 0], 4.5);
  }
  if (fat > .55) {
    e(torso, null, [0, 103, 3], [11.5, 11, 5.5 + 4.5 * fat], none, 7);
  }
  return solids;
}

const _shoulderJoint = [18.6, 140.0, -1.2];
const _elbow = [25.6, 115.5, -1.6];
const _wrist = [31.2, 92.0, 1.8];
const _hip = [8.6, 87.0, -.4];
const _knee = [9.6, 48.0, .3];
const _ankle = [10.2, 8.0, -1.8];

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// The scales the fit works on: one per girth, relative to [_parts].
typedef _Scales = Map<BodyGirth, double>;

/// How much the torso is widened at height [y]: hips, waist and chest,
/// eased into each other.
double _torsoScale(double y, _Scales s) {
  final points = [
    (90.0, s[BodyGirth.hips]!),
    (105.0, s[BodyGirth.waist]!),
    (128.0, s[BodyGirth.chest]!),
    (146.0, _lerp(1, s[BodyGirth.chest]!, .8)),
  ];
  if (y <= points.first.$1) return points.first.$2;
  for (var i = 1; i < points.length; i++) {
    if (y < points[i].$1) {
      var t = (y - points[i - 1].$1) / (points[i].$1 - points[i - 1].$1);
      t = t * t * (3 - 2 * t);
      return _lerp(points[i - 1].$2, points[i].$2, t);
    }
  }
  return points.last.$2;
}

/// Puts [parts] in place for the scales [s]. [ends] scales the head, hands
/// and feet with the body's height, which nothing measures.
List<_Solid> _pose(
  List<_Solid> parts,
  _Scales s, {
  required double shoulders,
  required double muscleBlend,
  required double muscleGrowth,
  required double ends,
}) {
  final armShift = 18.6 * (_torsoScale(141, s) * shoulders - 1);
  final legShift = 8.6 * (s[BodyGirth.hips]! - 1) * .75;

  /// Where a limb's axis runs at height y.
  (double, double) axis(double y, List<double> a, List<double> b) {
    final t = (y - a[1]) / (b[1] - a[1]);
    return (_lerp(a[0], b[0], t), _lerp(a[2], b[2], t));
  }

  /// A point of [part] moved, and the scale of the radii there.
  (List<double>, double) place(_Part part, List<double> p) {
    final y = p[1];
    (List<double>, double) around((double, double) at, double k, double dx) =>
        ([at.$1 + (p[0] - at.$1) * k + dx, y, at.$2 + (p[2] - at.$2) * k], k);
    switch (part) {
      case _Part.torso:
        final k = _torsoScale(y, s);
        return ([p[0] * k * (y > 134 ? shoulders : 1), y, p[2] * k], k);
      case _Part.neck:
        return around((0, -2), s[BodyGirth.neck]!, 0);
      case _Part.head:
        return around((0, 0), ends, 0);
      case _Part.upperArm:
        return around(
          axis(y, _shoulderJoint, _elbow),
          s[BodyGirth.arm]!,
          armShift,
        );
      case _Part.forearm:
        return around(
          axis(y, _elbow, _wrist),
          _lerp(1, s[BodyGirth.arm]!, .6),
          armShift,
        );
      case _Part.hand:
        return around((_wrist[0], _wrist[2]), ends, armShift);
      case _Part.thigh:
        final k = s[BodyGirth.thigh]!;
        return around(
          axis(y, _hip, _knee),
          _lerp(k, _lerp(1, k, .5), ((62 - y) / 14).clamp(0, 1)),
          legShift,
        );
      case _Part.shin:
        return around(axis(y, _knee, _ankle), s[BodyGirth.calf]!, legShift);
      case _Part.foot:
        return around((_ankle[0], _ankle[2]), ends, legShift);
    }
  }

  return [
    for (final solid in parts)
      () {
        final blend = solid.blend ?? muscleBlend;
        if (solid.isCapsule) {
          final (a, ka) = place(solid.part, solid.a);
          final (b, kb) = place(solid.part, solid.b);
          final ra = solid.ra * ka, rb = solid.rb * kb;
          final margin = math.max(ra, rb) + blend + 2;
          return _Solid._(
            solid.part,
            null,
            true,
            a,
            b,
            ra,
            rb,
            const [],
            blend,
            [for (var i = 0; i < 3; i++) math.min(a[i], b[i]) - margin],
            [for (var i = 0; i < 3; i++) math.max(a[i], b[i]) + margin],
          );
        }
        final (c, k) = place(solid.part, solid.a);
        final grow = solid.region == null ? 0.0 : muscleGrowth;
        final r = [
          math.max(.6, solid.b[0] * k + grow),
          math.max(.6, solid.b[1] + grow),
          math.max(.6, solid.b[2] * k + grow),
        ];
        final m = solid.m;
        final reach = [
          for (var i = 0; i < 3; i++)
            math.sqrt(
                  math.pow(m[i * 3] * r[0], 2) +
                      math.pow(m[i * 3 + 1] * r[1], 2) +
                      math.pow(m[i * 3 + 2] * r[2], 2),
                ) +
                blend +
                2,
        ];
        return _Solid._(
          solid.part,
          solid.region,
          false,
          c,
          r,
          0,
          0,
          m,
          blend,
          [for (var i = 0; i < 3; i++) c[i] - reach[i]],
          [for (var i = 0; i < 3; i++) c[i] + reach[i]],
        );
      }(),
  ];
}

/// A tape around [solids] in the plane through [o] spanned by [u] and [w]:
/// it bridges hollows as a real one does, so the length is that of the
/// section's convex hull.
double _tape(
  List<_Solid> solids,
  List<double> o,
  List<double> u,
  List<double> w,
  double reach, {
  bool oneSide = false,
}) {
  const rays = 72;
  final points = <(double, double)>[];
  for (var i = 0; i < rays; i++) {
    final angle = i / rays * 2 * math.pi;
    final c = math.cos(angle), s = math.sin(angle);
    final dx = u[0] * c + w[0] * s;
    final dy = u[1] * c + w[1] * s;
    final dz = u[2] * c + w[2] * s;
    double at(double r) => _field(
      solids,
      o[0] + dx * r,
      o[1] + dy * r,
      o[2] + dz * r,
      oneSide: oneSide,
    );
    var r = reach;
    while (r > .5 && at(r) > 0) {
      r -= .8;
    }
    var inside = r, outside = r + .8;
    for (var j = 0; j < 8; j++) {
      final mid = (inside + outside) / 2;
      if (at(mid) > 0) {
        outside = mid;
      } else {
        inside = mid;
      }
    }
    points.add((inside * c, inside * s));
  }
  return convexPerimeter(points);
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

const _x = [1.0, 0.0, 0.0];
const _z = [0.0, 0.0, 1.0];

/// Across the upper arm, which hangs at an angle.
const _acrossArm = [.962, .275, 0.0];

/// Heights the tape goes round at, on the base figure. The arm's is where
/// its axis crosses the plane.
const Map<BodyGirth, double> _tapeHeights = {
  BodyGirth.neck: 150.5,
  BodyGirth.chest: 128,
  BodyGirth.waist: 105,
  BodyGirth.hips: 89,
  BodyGirth.thigh: 75,
  BodyGirth.calf: 36.5,
};

/// Where the arm's tape crosses its axis, given the posed bone.
List<double> _armTapeCentre(_Solid bone) => [
  _lerp(bone.a[0], bone.b[0], .56),
  _lerp(bone.a[1], bone.b[1], .56),
  -1.4,
];

Map<BodyGirth, double> _measure(List<_Solid> solids) {
  List<_Solid> only(Set<_Part> parts) => [
    for (final s in solids)
      if (parts.contains(s.part)) s,
  ];
  final torso = only({_Part.torso, _Part.neck});
  final arm = only({_Part.upperArm});
  final thigh = only({_Part.thigh});
  final shin = only({_Part.shin});
  _Solid bone(List<_Solid> of) => of.firstWhere((s) => s.isCapsule);
  double y(BodyGirth girth) => _tapeHeights[girth]!;
  double axisX(_Solid bone, double y) =>
      _lerp(bone.a[0], bone.b[0], (y - bone.a[1]) / (bone.b[1] - bone.a[1]));

  return {
    BodyGirth.neck: _tape(
      only({_Part.neck}),
      [0, y(BodyGirth.neck), -1.4],
      _x,
      _z,
      22,
    ),
    BodyGirth.chest: _tape(torso, [0, y(BodyGirth.chest), 0], _x, _z, 60),
    BodyGirth.waist: _tape(torso, [0, y(BodyGirth.waist), 0], _x, _z, 70),
    BodyGirth.hips: _tape(
      only({_Part.torso, _Part.thigh}),
      [0, y(BodyGirth.hips), -1],
      _x,
      _z,
      70,
    ),
    BodyGirth.arm: _tape(
      arm,
      _armTapeCentre(bone(arm)),
      _acrossArm,
      _z,
      18,
      oneSide: true,
    ),
    BodyGirth.thigh: _tape(
      thigh,
      [axisX(bone(thigh), y(BodyGirth.thigh)), y(BodyGirth.thigh), 0],
      _x,
      _z,
      30,
      oneSide: true,
    ),
    BodyGirth.calf: _tape(
      shin,
      [axisX(bone(shin), y(BodyGirth.calf)), y(BodyGirth.calf), -.8],
      _x,
      _z,
      20,
      oneSide: true,
    ),
  };
}

class _Fit {
  const _Fit(this.solids, this.girths, this.heightScale);
  final List<_Solid> solids;
  final Map<BodyGirth, double> girths;
  final double heightScale;
}

/// Scales the parts until the tape around the model reads the wanted girths.
_Fit _fit(BodyShape shape) {
  final female = shape.sex == BodySex.female;
  // 0 lean to 1 soft: shallower grooves, flatter muscles.
  final fat = ((shape.bodyFat - (female ? 17 : 9)) / (female ? 20 : 19)).clamp(
    0.0,
    1.0,
  );
  final parts = _parts(female, fat);
  final height = shape.heightCm / _baseHeight;
  final scales = {for (final girth in BodyGirth.values) girth: 1.0};

  List<_Solid> posed() => _pose(
    parts,
    scales,
    shoulders: female ? .93 : 1,
    muscleBlend: 1 + fat * 5,
    muscleGrowth: .25 - fat * .55,
    ends: height,
  );

  var solids = posed();
  var girths = _measure(solids);
  for (var round = 0; round < 12; round++) {
    var worst = 0.0;
    for (final girth in BodyGirth.values) {
      worst = math.max(worst, (girths[girth]! / shape[girth] - 1).abs());
      // The hips also move with the thighs: a full step would overshoot.
      final power = girth == BodyGirth.hips ? .8 : 1.0;
      scales[girth] =
          (scales[girth]! * math.pow(shape[girth] / girths[girth]!, power))
              .clamp(.4, 3.0);
    }
    if (worst < .002) break;
    solids = posed();
    girths = _measure(solids);
  }
  return _Fit(solids, girths, height);
}

/// The surface of the blended solids (naive surface nets on a grid of
/// [h] cm). Null when it needs more than [_maxVertices].
BodyMesh? _surface(_Fit fit, double h) {
  final solids = fit.solids;
  var maxX = 0.0, minZ = 0.0, maxZ = 0.0, maxY = 0.0;
  for (final s in solids) {
    maxX = math.max(maxX, s.hi[0]);
    maxY = math.max(maxY, s.hi[1]);
    minZ = math.min(minZ, s.lo[2]);
    maxZ = math.max(maxZ, s.hi[2]);
  }
  final half = (maxX / h).ceil() + 1;
  final nx = half * 2 + 1;
  final y0 = -2 * h;
  final ny = ((maxY - y0) / h).ceil() + 1;
  final nz = ((maxZ - minZ) / h).ceil() + 1;
  final row = nx, layer = nx * ny;
  final grid = Float32List(layer * nz)..fillRange(0, layer * nz, 30);

  int up(double v) => (v / h).ceil();
  int down(double v) => (v / h).floor();
  for (final s in solids) {
    final i0 = math.max(0, down(s.lo[0])), i1 = math.min(half, up(s.hi[0]));
    final j0 = math.max(0, down(s.lo[1] - y0));
    final j1 = math.min(ny - 1, up(s.hi[1] - y0));
    final k0 = math.max(0, down(s.lo[2] - minZ));
    final k1 = math.min(nz - 1, up(s.hi[2] - minZ));
    for (var k = k0; k <= k1; k++) {
      for (var j = j0; j <= j1; j++) {
        var q = half + i0 + row * j + layer * k;
        for (var i = i0; i <= i1; i++, q++) {
          grid[q] = _smin(
            grid[q],
            s.distance(i * h, y0 + j * h, minZ + k * h),
            s.blend!,
          );
        }
      }
    }
  }
  // Flat soles, then the other half.
  for (var k = 0; k < nz; k++) {
    for (var j = 0; j < ny; j++) {
      final y = y0 + j * h;
      final centre = half + row * j + layer * k;
      for (var i = 0; i <= half; i++) {
        if (y < 3 && grid[centre + i] < -y) grid[centre + i] = -y;
        grid[centre - i] = grid[centre + i];
      }
    }
  }

  final cellVertex = Int32List(grid.length)..fillRange(0, grid.length, -1);
  final points = <double>[];
  final corner = [
    0, 1, row, row + 1, layer, layer + 1, layer + row, layer + row + 1, //
  ];
  const edges = [
    (0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), //
    (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7),
  ];
  final f = Float64List(8);
  for (var k = 0; k < nz - 1; k++) {
    for (var j = 0; j < ny - 1; j++) {
      for (var i = 0; i < nx - 1; i++) {
        final q = i + row * j + layer * k;
        var mask = 0;
        for (var c = 0; c < 8; c++) {
          f[c] = grid[q + corner[c]];
          if (f[c] < 0) mask |= 1 << c;
        }
        if (mask == 0 || mask == 255) continue;
        var x = 0.0, y = 0.0, z = 0.0, n = 0;
        for (final (a, b) in edges) {
          if ((f[a] < 0) == (f[b] < 0)) continue;
          final t = f[a] / (f[a] - f[b]);
          x += _lerp((a & 1).toDouble(), (b & 1).toDouble(), t);
          y += _lerp((a >> 1 & 1).toDouble(), (b >> 1 & 1).toDouble(), t);
          z += _lerp((a >> 2).toDouble(), (b >> 2).toDouble(), t);
          n++;
        }
        cellVertex[q] = points.length ~/ 3;
        points
          ..add((i + x / n - half) * h)
          ..add(y0 + (j + y / n) * h)
          ..add(minZ + (k + z / n) * h);
      }
    }
  }
  final count = points.length ~/ 3;
  if (count > _maxVertices) return null;

  final triangles = <int>[];
  void quad(int a, int b, int c, int d, bool flip) =>
      triangles.addAll(flip ? [a, b, c, a, c, d] : [a, c, b, a, d, c]);
  for (var k = 1; k < nz - 1; k++) {
    for (var j = 1; j < ny - 1; j++) {
      for (var i = 1; i < nx - 1; i++) {
        final q = i + row * j + layer * k;
        final inside = grid[q] < 0;
        if (inside != grid[q + 1] < 0) {
          quad(
            cellVertex[q - row - layer],
            cellVertex[q - layer],
            cellVertex[q],
            cellVertex[q - row],
            inside,
          );
        }
        if (inside != grid[q + row] < 0) {
          quad(
            cellVertex[q - 1 - layer],
            cellVertex[q - 1],
            cellVertex[q],
            cellVertex[q - layer],
            inside,
          );
        }
        if (inside != grid[q + layer] < 0) {
          quad(
            cellVertex[q - 1 - row],
            cellVertex[q - row],
            cellVertex[q],
            cellVertex[q - 1],
            inside,
          );
        }
      }
    }
  }

  return _shade(fit, points, Uint16List.fromList(triangles));
}

/// Normals, the muscle each vertex belongs to, folds and fibres, all from
/// the exact field rather than the grid.
BodyMesh _shade(_Fit fit, List<double> points, Uint16List indices) {
  final solids = fit.solids;
  final height = fit.heightScale;
  final count = points.length ~/ 3;
  final positions = Float32List(count * 3);
  final normals = Float32List(count * 3);
  final regions = Uint8List(count);
  final heat = Float32List(count);
  final cores = Float32List(count);
  final occlusion = Float32List(count);
  final fibres = Float32List(count);
  final parts = Uint8List(count);
  // The nearest solid of each region, reset after every vertex.
  final reach = List<double>.filled(BodyRegion.values.length + 1, 99);

  for (var v = 0; v < count; v++) {
    final x = points[v * 3], y = points[v * 3 + 1], z = points[v * 3 + 2];
    final ax = x.abs();
    // The nearest solid, the next one, and the nearest muscle with the
    // nearest thing that is not part of it.
    var best = 99.0, second = 99.0;
    _Solid? owner, muscle;
    for (final s in solids) {
      if (!s.near(ax, y, z)) continue;
      final d = s.distance(ax, y, z) + (s.region == null ? .5 : 0);
      reach[s.regionId] = math.min(reach[s.regionId], d);
      if (d < best) {
        second = best;
        best = d;
        owner = s;
      } else if (d < second) {
        second = d;
      }
      if (s.region != null &&
          (muscle == null || d < reach[muscle.regionId] || d == best)) {
        muscle = s;
      }
    }
    final region = muscle?.regionId ?? 0;
    var other = 99.0;
    for (var r = 0; r < reach.length; r++) {
      if (r != region) other = math.min(other, reach[r]);
    }
    final depth = other - reach[region];
    reach.fillRange(0, reach.length, 99);
    regions[v] = region;
    parts[v] = (owner?.part ?? _Part.torso).index;
    // Flat muscles are never far from what lies under them.
    final flat =
        muscle?.region == BodyRegion.abs ||
        muscle?.region == BodyRegion.lowerBack ||
        muscle?.region == BodyRegion.shins;
    heat[v] = region == 0
        ? 0
        : _ease((depth - (flat ? .35 : .6)) / (flat ? 1.1 : 1.7));
    cores[v] = region == 0 ? 0 : _ease((depth - .4) / (flat ? 1.2 : 4.2));

    const e = .45;
    var gx = _field(solids, x + e, y, z) - _field(solids, x - e, y, z);
    var gy = _field(solids, x, y + e, z) - _field(solids, x, y - e, z);
    var gz = _field(solids, x, y, z + e) - _field(solids, x, y, z - e);
    if (y < .4) (gx, gy, gz) = (0, -1, 0);
    var length = math.sqrt(gx * gx + gy * gy + gz * gz);
    if (length == 0) length = 1;
    gx /= length;
    gy /= length;
    gz /= length;

    final near = _field(solids, x + gx * 1.6, y + gy * 1.6, z + gz * 1.6) / 1.6;
    final far = _field(solids, x + gx * 5, y + gy * 5, z + gz * 5) / 5;
    occlusion[v] = (near * .5 + far * .5).clamp(0, 1);
    final strands = owner?.region != null && owner!.region != BodyRegion.abs;
    fibres[v] = strands ? _fibre(owner, ax, y, z, second - best) : 1;

    // The figure is stretched to its height, so the normal leans back.
    gy /= height;
    length = math.sqrt(gx * gx + gy * gy + gz * gz);
    normals[v * 3] = gx / length;
    normals[v * 3 + 1] = gy / length;
    normals[v * 3 + 2] = gz / length;
    positions[v * 3] = x;
    positions[v * 3 + 1] = y * height;
    positions[v * 3 + 2] = z;
  }

  return BodyMesh._(
    positions: positions,
    normals: normals,
    indices: indices,
    regions: regions,
    heatWeights: heat,
    cores: cores,
    occlusion: occlusion,
    fibres: fibres,
    rings: _rings(fit, points, indices, parts),
    fitted: fit.girths,
    heightScale: height,
  );
}

double _ease(double t) {
  t = t.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// Stripes that run along the muscle, fading out near its edge ([depth] cm
/// to the next solid).
double _fibre(_Solid muscle, double x, double y, double z, double depth) {
  final m = muscle.m, r = muscle.b;
  final px = x - muscle.a[0], py = y - muscle.a[1], pz = z - muscle.a[2];
  final u = m[0] * px + m[3] * py + m[6] * pz;
  final v = m[1] * px + m[4] * py + m[7] * pz;
  final w = (m[2] * px + m[5] * py + m[8] * pz).abs();
  final across = r[1] >= r[0]
      ? math.atan2(u / r[0], w / r[2]) * (r[0] + r[2]) / 2
      : math.atan2(v / r[1], w / r[2]) * (r[1] + r[2]) / 2;
  final strand =
      .5 + .5 * math.sin(across * _fibreFrequency + math.sin(y * .31) * .5);
  final strength = (depth * .9).clamp(0.0, 1.0);
  return 1 - strength * (1 - strand);
}

/// Radians per cm across the muscle: a strand every 2.4 cm, which a grid of
/// about 1 cm can still draw.
const double _fibreFrequency = 2.6;

/// The tape lines, cut from the triangles of the parts they go round.
Map<BodyGirth, Float32List> _rings(
  _Fit fit,
  List<double> points,
  Uint16List indices,
  Uint8List parts,
) {
  final bone = fit.solids.firstWhere(
    (s) => s.part == _Part.upperArm && s.isCapsule,
  );
  final armAt = _armTapeCentre(bone);
  final slope = _acrossArm[1] / _acrossArm[0];

  /// Height above the girth's plane.
  double above(BodyGirth girth, double x, double y) => girth == BodyGirth.arm
      ? y - (armAt[1] + (x.abs() - armAt[0]) * slope)
      : y - _tapeHeights[girth]!;

  const goesRound = {
    BodyGirth.neck: {_Part.neck},
    BodyGirth.chest: {_Part.torso},
    BodyGirth.waist: {_Part.torso},
    BodyGirth.hips: {_Part.torso, _Part.thigh},
    BodyGirth.arm: {_Part.upperArm},
    BodyGirth.thigh: {_Part.thigh},
    BodyGirth.calf: {_Part.shin},
  };
  final allowed = {
    for (final MapEntry(:key, :value) in goesRound.entries)
      key: {for (final part in value) part.index},
  };

  final lines = {for (final girth in BodyGirth.values) girth: <double>[]};
  for (var t = 0; t < indices.length; t += 3) {
    for (final girth in BodyGirth.values) {
      if (!allowed[girth]!.contains(parts[indices[t]])) continue;
      final cut = <double>[];
      for (var e = 0; e < 3; e++) {
        final a = indices[t + e] * 3, b = indices[t + (e + 1) % 3] * 3;
        final da = above(girth, points[a], points[a + 1]);
        final db = above(girth, points[b], points[b + 1]);
        if ((da < 0) == (db < 0)) continue;
        final s = da / (da - db);
        cut
          ..add(_lerp(points[a], points[b], s))
          ..add(_lerp(points[a + 1], points[b + 1], s) * fit.heightScale)
          ..add(_lerp(points[a + 2], points[b + 2], s));
      }
      if (cut.length == 6) lines[girth]!.addAll(cut);
    }
  }
  return lines.map((girth, l) => MapEntry(girth, Float32List.fromList(l)));
}
