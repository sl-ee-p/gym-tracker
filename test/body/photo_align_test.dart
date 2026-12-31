import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/photo_align.dart';
import 'package:gym_app/body/photo_measure.dart';

PhotoPoints _points(PhotoPoint head, PhotoPoint feet) =>
    PhotoPoints(head: head, feet: feet, levels: const {});

void main() {
  final before = _points((x: .4, y: .2), (x: .5, y: .7));
  const aspect = .75;

  test('head and feet land on the heights asked for', () {
    final place = placePhoto(
      before,
      aspect: aspect,
      head: 60,
      feet: 560,
      middle: 200,
    );
    expect(place.height, closeTo(1000, 1e-9));
    expect(place.width, closeTo(750, 1e-9));
    expect(place.top + .2 * place.height, closeTo(60, 1e-9));
    expect(place.top + .7 * place.height, closeTo(560, 1e-9));
    expect(place.left + .45 * place.width, closeTo(200, 1e-9));
  });

  test('over another photo: head on head, feet on feet, and it follows', () {
    for (final onto in [
      _points((x: .5, y: .1), (x: .5, y: .9)),
      _points((x: .6, y: .3), (x: .7, y: .8)),
    ]) {
      final place = placeOnto(
        before,
        aspect: aspect,
        onto: onto,
        width: 300,
        height: 400,
      );
      expect(place.top + .2 * place.height, closeTo(onto.head.y * 400, 1e-9));
      expect(place.top + .7 * place.height, closeTo(onto.feet.y * 400, 1e-9));
      expect(
        place.left + .45 * place.width,
        closeTo((onto.head.x + onto.feet.x) / 2 * 300, 1e-9),
      );
      // Not stretched.
      expect(place.width / place.height, closeTo(aspect, 1e-9));
    }
  });

  test('a photo over itself is itself', () {
    final place = placeOnto(
      before,
      aspect: aspect,
      onto: before,
      width: 300,
      height: 400,
    );
    expect(place.left, closeTo(0, 1e-9));
    expect(place.top, closeTo(0, 1e-9));
    expect(place.width, closeTo(300, 1e-9));
  });
}
