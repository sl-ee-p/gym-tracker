import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../body/body_light.dart';
import 'body_figure.dart';

ui.Color _colour(int rgb, [double alpha = 1]) =>
    ui.Color(0xff000000 | rgb).withValues(alpha: alpha);

/// The studio around the figure: a lit wall, a dark floor and the rubber
/// weight plate it stands on, whose rim fills in copper with the day's score.
class BodyStage {
  BodyStage({required this.camera, required this.palette});

  final BodyCamera camera;
  final StagePalette palette;

  /// The plate, in cm. The figure stands on its top face, at height 0.
  static const double plateRadius = 44;
  static const double _plateDepth = 5.5;

  /// The wall and floor, over the whole [size]; the figure's own frame
  /// starts at [origin]. They end in the app's background at every edge, so
  /// the stage has no border.
  void paintBackdrop(ui.Canvas canvas, ui.Size size, ui.Offset origin) {
    final all = ui.Offset.zero & size;
    final feet = camera.feet + origin;
    canvas.drawRect(all, ui.Paint()..color = _colour(palette.surface));
    canvas.save();
    canvas.clipRect(all);

    // The light on the wall, taller than wide.
    final centre = ui.Offset(feet.dx, origin.dy + camera.size.height * .42);
    final reach = camera.size.height * .62;
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.scale(math.min(1, size.width * .56 / reach), 1);
    canvas.drawCircle(
      ui.Offset.zero,
      reach,
      ui.Paint()
        ..shader = ui.Gradient.radial(
          ui.Offset.zero,
          reach,
          [
            _colour(palette.halo, palette.dark ? .85 : 1),
            _colour(
              mixRgb(palette.halo, palette.backdrop, .6),
              palette.dark ? .62 : .8,
            ),
            _colour(palette.backdrop, .3),
            _colour(palette.backdrop, 0),
          ],
          const [0, .38, .72, 1],
        ),
    );
    canvas.restore();

    // The pool of light on the floor, cut off by nothing: it fades before
    // the bottom edge.
    final pool = plateRadius * camera.scale * 2.1;
    final flat = math.min(.24, (size.height - feet.dy) / pool);
    canvas.translate(feet.dx, feet.dy);
    canvas.scale(1, flat);
    canvas.drawCircle(
      ui.Offset.zero,
      pool,
      ui.Paint()
        ..shader = ui.Gradient.radial(
          ui.Offset.zero,
          pool,
          [
            _colour(palette.dark ? palette.halo : palette.floor, .75),
            _colour(palette.dark ? palette.backdrop : palette.floor, .5),
            _colour(palette.backdrop, 0),
          ],
          const [0, .5, 1],
        ),
    );
    canvas.restore();
  }

  ui.Path _ring(
    double radius,
    double height, {
    double from = 0,
    double sweep = 2 * math.pi,
    double? inner,
  }) {
    const steps = 96;
    final path = ui.Path();
    final count = math.max(2, (steps * sweep.abs() / (2 * math.pi)).ceil());
    ui.Offset at(double r, double a) =>
        camera.project(r * math.sin(a), height, r * math.cos(a));
    for (var i = 0; i <= count; i++) {
      final p = at(radius, from + sweep * i / count);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    if (inner != null) {
      final full = sweep.abs() >= 2 * math.pi - 1e-6;
      if (full) path.close();
      for (var i = count; i >= 0; i--) {
        final p = at(inner, from + sweep * i / count);
        i == count && full ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    return path;
  }

  /// The plate, its rim unlit.
  void paintPlate(ui.Canvas canvas) {
    final dark = palette.dark;
    final feet = camera.feet;
    final r = plateRadius * camera.scale;
    final left = ui.Offset(feet.dx - r, 0), right = ui.Offset(feet.dx + r, 0);
    final rubber = palette.steel;
    final shade = dark ? 0x000000 : mixRgb(0x000000, palette.steel, .35);

    // Its shadow on the floor.
    canvas.drawPath(
      _ring(plateRadius + 3, -_plateDepth - 1.5),
      ui.Paint()
        ..color = _colour(0x000000, dark ? .6 : .28)
        ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, r * .07),
    );

    // The edge: the lower rim, then the top face over it.
    final edge = ui.Path.combine(
      ui.PathOperation.union,
      _ring(plateRadius, -_plateDepth),
      ui.Path()..addRect(
        ui.Rect.fromLTRB(
          camera.project(-plateRadius, 0, 0).dx,
          camera.project(0, 0, 0).dy,
          camera.project(plateRadius, 0, 0).dx,
          camera.project(0, -_plateDepth, 0).dy,
        ),
      ),
    );
    canvas.drawPath(
      edge,
      ui.Paint()
        ..shader = ui.Gradient.linear(
          left,
          right,
          [
            _colour(mixRgb(rubber, shade, .8)),
            _colour(mixRgb(rubber, palette.key, .06)),
            _colour(mixRgb(rubber, shade, .35)),
            _colour(mixRgb(rubber, shade, .62)),
            _colour(mixRgb(rubber, shade, .45)),
            _colour(mixRgb(rubber, shade, .8)),
          ],
          const [0, .24, .45, .74, .93, 1],
        ),
    );

    ui.Paint face(double light) => ui.Paint()
      ..shader = ui.Gradient.linear(
        left,
        right,
        [
          _colour(mixRgb(mixRgb(rubber, shade, .5), palette.key, light * .5)),
          _colour(mixRgb(mixRgb(rubber, shade, .3), palette.key, light)),
          _colour(mixRgb(mixRgb(rubber, shade, .55), palette.key, light * .3)),
          _colour(mixRgb(mixRgb(rubber, shade, .45), palette.rim, light * .7)),
        ],
        const [0, .3, .68, 1],
      );

    // The top: a raised rim, a groove for the score, a dished face, a hub.
    canvas.drawPath(_ring(plateRadius, 0), face(.12));
    canvas.drawPath(
      _ring(40.6, 0),
      ui.Paint()..color = _colour(mixRgb(rubber, shade, dark ? .86 : .6)),
    );
    canvas.drawPath(_ring(36.4, 0), face(.07));
    canvas.drawPath(_ring(35.4, 0), face(.04));
    canvas.drawPath(_ring(15, 0), face(.1));
    canvas.drawPath(_ring(14, 0), face(.03));
  }

  /// Where [paintScore] and [paintFeet] paint, glow included.
  ui.Rect get plateArea {
    final feet = camera.feet;
    final r = plateRadius * camera.scale * 1.25;
    final top = math.min(
      camera.project(0, 0, -plateRadius).dy,
      camera.project(0, 0, 4).dy - 15 * camera.scale * .32,
    );
    final glow = plateRadius * camera.scale * .2;
    return ui.Rect.fromLTRB(
      feet.dx - r,
      top - glow,
      feet.dx + r,
      camera.project(0, 0, plateRadius).dy + glow,
    );
  }

  /// The lit part of the rim, [score] from 0 to 1, starting at the back and
  /// running clockwise.
  void paintScore(ui.Canvas canvas, double score) {
    if (score <= 0) return;
    final feet = camera.feet;
    final r = plateRadius * camera.scale;
    final left = ui.Offset(feet.dx - r, 0), right = ui.Offset(feet.dx + r, 0);
    final sweep = -2 * math.pi * score.clamp(0, 1);
    final lit = _ring(40, 0, inner: 37, from: math.pi, sweep: sweep);
    canvas.drawPath(
      lit,
      ui.Paint()
        ..color = _colour(palette.embers[1], .7)
        ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, r * .05),
    );
    canvas.drawPath(
      lit,
      ui.Paint()
        ..shader = ui.Gradient.linear(left, right, [
          _colour(palette.embers[2]),
          _colour(palette.embers[1]),
        ]),
    );
  }

  /// The shadow of the feet on the plate, over the lit rim.
  void paintFeet(ui.Canvas canvas) {
    final dark = palette.dark;
    // Where the feet press on it.
    for (final x in [-12.0, 12.0]) {
      final at = camera.project(x, 0, 4);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(1, .32);
      final reach = 15 * camera.scale;
      canvas.drawCircle(
        ui.Offset.zero,
        reach,
        ui.Paint()
          ..shader = ui.Gradient.radial(ui.Offset.zero, reach, [
            _colour(0x000000, dark ? .75 : .45),
            _colour(0x000000, 0),
          ]),
      );
      canvas.restore();
    }
  }
}
