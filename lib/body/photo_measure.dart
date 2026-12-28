/// Girths from photos: the lifter puts points on the edges of their body,
/// and the distance from the top of the head to the soles gives the scale.
library;

import 'dart:math' as math;

import 'body_math.dart';
import 'body_shape.dart';

enum PhotoView { front, side, back }

/// The levels marked with a point on each edge of the body.
enum PhotoLevel { shoulders, chest, waist, hips }

/// A point in a photo, as fractions of its width and height.
typedef PhotoPoint = ({double x, double y});

/// The points on one photo.
class PhotoPoints {
  const PhotoPoints({
    required this.head,
    required this.feet,
    required this.levels,
  });

  /// The top of the head and the soles: the scale.
  final PhotoPoint head;
  final PhotoPoint feet;

  /// Each level's points at the left and right of the photo.
  final Map<PhotoLevel, (PhotoPoint, PhotoPoint)> levels;

  /// Where the points start, to be dragged into place.
  factory PhotoPoints.initial(PhotoView view) {
    (PhotoPoint, PhotoPoint) level(double y, double half) =>
        ((x: .5 - half, y: y), (x: .5 + half, y: y));
    return PhotoPoints(
      head: (x: .5, y: .07),
      feet: (x: .5, y: .95),
      levels: switch (view) {
        PhotoView.front => {
          PhotoLevel.shoulders: level(.22, .14),
          PhotoLevel.chest: level(.3, .11),
          PhotoLevel.waist: level(.43, .09),
          PhotoLevel.hips: level(.52, .11),
        },
        PhotoView.side => {
          PhotoLevel.chest: level(.3, .075),
          PhotoLevel.waist: level(.43, .06),
          PhotoLevel.hips: level(.52, .08),
        },
        PhotoView.back => {
          PhotoLevel.shoulders: level(.22, .14),
          PhotoLevel.hips: level(.52, .11),
        },
      },
    );
  }

  static const _least = .1;

  /// This with the head or feet moved, never closer than a tenth of the
  /// photo: they are the ruler.
  PhotoPoints withHead(PhotoPoint to) => PhotoPoints(
    head: (x: to.x, y: math.min(to.y, 1 - _least)),
    feet: (x: feet.x, y: math.max(feet.y, math.min(to.y, 1 - _least) + _least)),
    levels: levels,
  );

  PhotoPoints withFeet(PhotoPoint to) => PhotoPoints(
    head: (x: head.x, y: math.min(head.y, math.max(to.y, _least) - _least)),
    feet: (x: to.x, y: math.max(to.y, _least)),
    levels: levels,
  );

  PhotoPoints withLevel(
    PhotoLevel level, {
    PhotoPoint? left,
    PhotoPoint? right,
  }) => PhotoPoints(
    head: head,
    feet: feet,
    levels: {
      ...levels,
      level: (left ?? levels[level]!.$1, right ?? levels[level]!.$2),
    },
  );

  /// How wide the body is at each level, in cm. [aspect] is the photo's
  /// width over its height.
  Map<PhotoLevel, double> widths({
    required double heightCm,
    required double aspect,
  }) {
    final cmPerHeight = heightCm / (feet.y - head.y).abs();
    return levels.map((level, points) {
      final dx = (points.$2.x - points.$1.x) * aspect;
      final dy = points.$2.y - points.$1.y;
      return MapEntry(level, math.sqrt(dx * dx + dy * dy) * cmPerHeight);
    });
  }

  /// How far a level leans in the photo, in degrees: positive when its left
  /// end is the higher one. Points that crossed over give the same answer.
  double? tilt(PhotoLevel level, {required double aspect}) {
    final points = levels[level];
    if (points == null) return null;
    var (a, b) = points;
    if (b.x < a.x) (a, b) = (b, a);
    return math.atan2(b.y - a.y, (b.x - a.x) * aspect) * 180 / math.pi;
  }

  Map<String, Object?> toJson() => {
    'head': [head.x, head.y],
    'feet': [feet.x, feet.y],
    for (final MapEntry(key: level, value: (a, b)) in levels.entries)
      level.name: [a.x, a.y, b.x, b.y],
  };

  /// The stored points, with [PhotoPoints.initial] for any that are missing.
  factory PhotoPoints.fromJson(PhotoView view, Map<String, dynamic> json) {
    final start = PhotoPoints.initial(view);
    List<double>? numbers(String key, int count) {
      final value = json[key];
      if (value is! List || value.length != count) return null;
      if (value.any((v) => v is! num)) return null;
      return [for (final v in value) (v as num).toDouble().clamp(0.0, 1.0)];
    }

    final head = numbers('head', 2), feet = numbers('feet', 2);
    if (head == null || feet == null || (feet[1] - head[1]) < _least / 2) {
      return start;
    }
    return PhotoPoints(
      head: (x: head[0], y: head[1]),
      feet: (x: feet[0], y: feet[1]),
      levels: {
        for (final MapEntry(key: level, :value) in start.levels.entries)
          level: switch (numbers(level.name, 4)) {
            [final ax, final ay, final bx, final by] => (
              (x: ax, y: ay),
              (x: bx, y: by),
            ),
            _ => value,
          },
      },
    );
  }
}

/// Chest, waist and hips from a front photo and, better, a side one.
class PhotoGirths {
  const PhotoGirths(this.girths, {required this.hasDepth});

  final Map<BodyGirth, double> girths;

  /// False when the depth is assumed, for want of a side photo.
  final bool hasDepth;

  static const _girthOf = {
    PhotoLevel.chest: BodyGirth.chest,
    PhotoLevel.waist: BodyGirth.waist,
    PhotoLevel.hips: BodyGirth.hips,
  };

  /// Depth over width of an average body.
  static const _usualDepth = {
    PhotoLevel.chest: .72,
    PhotoLevel.waist: .78,
    PhotoLevel.hips: .76,
  };

  factory PhotoGirths.from({
    required Map<PhotoLevel, double> front,
    Map<PhotoLevel, double>? side,
  }) {
    final girths = <BodyGirth, double>{};
    var hasDepth = side != null && front.isNotEmpty;
    for (final MapEntry(key: level, value: girth) in _girthOf.entries) {
      final width = front[level];
      if (width == null) continue;
      final depth = side?[level];
      if (depth == null) hasDepth = false;
      girths[girth] =
          (ellipsePerimeter(width, depth ?? width * _usualDepth[level]!) * 2)
              .roundToDouble() /
          2;
    }
    return PhotoGirths(girths, hasDepth: hasDepth && girths.isNotEmpty);
  }

  /// Whether they could be a person's: points left in the wrong place give
  /// numbers that can't.
  bool get isPlausible {
    for (final MapEntry(key: girth, value: cm) in girths.entries) {
      if (!girth.accepts(cm)) return false;
    }
    final chest = girths[BodyGirth.chest], waist = girths[BodyGirth.waist];
    if (chest == null || waist == null) return false;
    final ratio = waist / chest;
    return ratio >= .55 && ratio <= 1.35;
  }
}
