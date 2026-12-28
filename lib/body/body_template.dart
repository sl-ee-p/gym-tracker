import 'dart:typed_data';

/// One sculpted figure as it comes out of `assets/body/`, before it takes a
/// lifter's shape: standing 175 cm tall, arms at its sides.
///
/// Only the figure's left half is stored; [BodyMesh] mirrors it. The first
/// [seam] vertices lie on the middle and belong to both halves. Written by
/// the scripts described in `docs/BODY.md`.
class BodyTemplate {
  BodyTemplate._({
    required this.count,
    required this.seam,
    required this.joints,
    required this.tapes,
    required this.indices,
    required this.copies,
    required this.positions,
    required this.texture,
    required this.normals,
    required this.definition,
    required this.arm,
    required this.leg,
    required this.regions,
    required this.patchVertices,
    required this.patchRegions,
    required this.patchWeights,
  });

  /// The height the figure is stored at, in cm.
  static const double height = 175;

  /// Points of the left half, the seam's included.
  final int count;
  final int seam;

  final BodyJoints joints;
  final BodyTapes tapes;

  /// Triangles of the left half, counter-clockwise seen from outside.
  /// Numbers from [count] on are [copies].
  final Uint16List indices;

  /// Points that are drawn a second time, because two pieces of the texture
  /// meet there.
  final Uint16List copies;

  /// x, y, z per vertex in cm: x to the figure's left, y up from the floor,
  /// z towards the viewer.
  final Float32List positions;

  /// Where each point, then each copy, lies on the texture: 0 to 1, right
  /// and down.
  final Float32List texture;

  /// The sculpt's own normals, finer than the triangles.
  final Float32List normals;

  /// How far a vertex moves along its normal, in cm, on a lean and trained
  /// body: muscles stand out, the grooves between them deepen.
  final Float32List definition;

  /// How much a vertex follows the arm and the leg, 0 to 1; the torso, neck
  /// and head take the rest.
  final Float32List arm;
  final Float32List leg;

  /// `BodyRegion.index + 1` of the nearest muscle, 0 for none.
  final Uint8List regions;

  /// Which points and copies show which muscle at work, and how much of it.
  /// One between two muscles is in both.
  final Uint16List patchVertices;
  final Uint8List patchRegions;
  final Float32List patchWeights;

  factory BodyTemplate.parse(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    if (bytes.length < 16 || data.getUint32(0) != 0x504c4232) {
      throw const FormatException('Not a body figure');
    }
    int u16(int at) => data.getUint16(at, Endian.little);
    final count = u16(4), seam = u16(6), extra = u16(8);
    final triangles = u16(10), patches = u16(12), numbers = u16(14);
    var at = 16;

    final header = [
      for (var i = 0; i < numbers; i++)
        data.getFloat32(at + i * 4, Endian.little),
    ];
    at += numbers * 4;
    Uint16List whole(int length) {
      final out = Uint16List(length);
      for (var i = 0; i < length; i++, at += 2) {
        out[i] = u16(at);
      }
      return out;
    }

    final indices = whole(triangles * 3);
    final copies = whole(extra);
    final positions = Float32List(count * 3);
    for (var i = 0; i < positions.length; i++, at += 2) {
      positions[i] = data.getInt16(at, Endian.little) / 100;
    }
    final texture = Float32List((count + extra) * 2);
    for (final (i, value) in whole(texture.length).indexed) {
      texture[i] = value / 0xffff;
    }
    final patchVertices = whole(patches);
    Float32List signed(int length, double scale) {
      final out = Float32List(length);
      for (var i = 0; i < length; i++, at++) {
        out[i] = data.getInt8(at) / scale;
      }
      return out;
    }

    Float32List share(int length) {
      final out = Float32List(length);
      for (var i = 0; i < length; i++, at++) {
        out[i] = bytes[at] / 255;
      }
      return out;
    }

    Uint8List small(int length) =>
        Uint8List.fromList(Uint8List.sublistView(bytes, at, at += length));

    final normals = signed(count * 3, 127);
    final definition = signed(count, 80);
    final arm = share(count), leg = share(count);
    final regions = small(count);
    final patchRegions = small(patches);
    final patchWeights = share(patches);
    if (at != bytes.length) {
      throw const FormatException('A body figure of the wrong length');
    }
    return BodyTemplate._(
      count: count,
      seam: seam,
      joints: BodyJoints._(header),
      tapes: BodyTapes._(header.sublist(18)),
      indices: indices,
      copies: copies,
      positions: positions,
      texture: texture,
      normals: normals,
      definition: definition,
      arm: arm,
      leg: leg,
      regions: regions,
      patchVertices: patchVertices,
      patchRegions: patchRegions,
      patchWeights: patchWeights,
    );
  }
}

/// Where the left arm and leg bend, as x, y, z.
class BodyJoints {
  BodyJoints._(List<double> n)
    : shoulder = n.sublist(0, 3),
      elbow = n.sublist(3, 6),
      wrist = n.sublist(6, 9),
      hip = n.sublist(9, 12),
      knee = n.sublist(12, 15),
      ankle = n.sublist(15, 18);

  final List<double> shoulder;
  final List<double> elbow;
  final List<double> wrist;
  final List<double> hip;
  final List<double> knee;
  final List<double> ankle;
}

/// Where the tape goes round, as heights on the stored figure.
class BodyTapes {
  BodyTapes._(List<double> n)
    : neck = n[0],
      neckTilt = n[1],
      chest = n[2],
      waist = n[3],
      hips = n[4],
      thigh = n[5],
      calf = n[6],
      arm = n[7];

  /// The neck leans forward, so its tape hangs lower in front: by this much
  /// per cm.
  final double neckTilt;
  final double neck;
  final double chest;

  /// The navel on a man, the narrowest point on a woman: the body fat
  /// formula needs them so.
  final double waist;
  final double hips;
  final double thigh;
  final double calf;

  /// Down the arm from the shoulder joint, not a height.
  final double arm;
}
