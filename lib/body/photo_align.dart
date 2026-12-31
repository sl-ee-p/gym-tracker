/// Puts a photo where its head and feet lie on two given heights. Pure Dart.
library;

import 'photo_measure.dart';

/// A photo's place in a frame, in the frame's pixels.
typedef PhotoPlace = ({double left, double top, double width, double height});

/// The photo with these [points] and this [aspect] (width over height), scaled
/// and moved so that its head is at [head] and its feet at [feet] from the
/// top, with the middle of the two at [middle] from the left.
PhotoPlace placePhoto(
  PhotoPoints points, {
  required double aspect,
  required double head,
  required double feet,
  required double middle,
}) {
  final height = (feet - head) / (points.feet.y - points.head.y);
  final width = height * aspect;
  return (
    left: middle - (points.head.x + points.feet.x) / 2 * width,
    top: head - points.head.y * height,
    width: width,
    height: height,
  );
}

/// The photo with [points] laid over another one, shown at [width] by
/// [height], whose own are [onto]: head on head and feet on feet.
PhotoPlace placeOnto(
  PhotoPoints points, {
  required double aspect,
  required PhotoPoints onto,
  required double width,
  required double height,
}) => placePhoto(
  points,
  aspect: aspect,
  head: onto.head.y * height,
  feet: onto.feet.y * height,
  middle: (onto.head.x + onto.feet.x) / 2 * width,
);
