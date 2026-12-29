import 'dart:math' as math;
import 'dart:typed_data';

import 'body_light.dart';

/// The lamps on the figure: how bright, and in what colour, its texture
/// shows by which way the surface faces.
///
/// The soft light of the room, with its shadows in every fold, is already in
/// the texture (`docs/BODY.md`): it comes from above, so it stays right while
/// the figure turns. What is left are the lamps that stand still: a warm key
/// from the upper left, a cooler fill, and a light on each edge.
class BodyLighting {
  /// Those made last: every scene asks for one, and it is a hundred thousand
  /// sines and powers' worth of work.
  static final _made = <StagePalette, BodyLighting>{};

  factory BodyLighting(StagePalette palette) {
    if (_made[palette] case final known?) return known;
    if (_made.length >= 4) _made.remove(_made.keys.first);
    return _made[palette] = BodyLighting._of(palette);
  }

  factory BodyLighting._of(StagePalette palette) {
    final table = Int32List(_side * _side);
    final dark = palette.dark;
    final key = _tint(palette.key, .6);
    final cool = _tint(palette.fill, dark ? .55 : .3);
    final warm = _tint(palette.rim, dark ? .75 : .4);
    final room = dark ? .2 : .4;
    final lamp = (dark ? 1.2 : .86) * palette.keyStrength / 1.8;

    for (var row = 0; row < _side; row++) {
      for (var col = 0; col < _side; col++) {
        var x = (col + .5) / _side * 2 - 1, y = 1 - (row + .5) / _side * 2;
        final r2 = x * x + y * y;
        if (r2 > 1) {
          final r = math.sqrt(r2);
          x /= r;
          y /= r;
        }
        final z = math.sqrt(math.max(0.0, 1 - x * x - y * y));
        // Soft lamps reach round the edge a little.
        double from(double lx, double ly, double lz, double wrap) =>
            math.max(0, (x * lx + y * ly + z * lz + wrap) / (1 + wrap));
        final main = from(-.62, .56, .55, .25);
        final fill = from(.75, .1, .65, .4);
        final edge = math.pow(1 - z, 2.4);
        final left = edge * from(-.9, .35, -.2, .5) * (dark ? .8 : .22);
        final right = edge * from(.9, .3, -.2, .5) * (dark ? 1.15 : .34);
        // Broad and faint, as on stone: a tight one would read as metal.
        final shine = math.pow(from(-.3, .42, .86, 0), 9) * .07;
        int channel(int c) {
          final v =
              room * (.8 + .2 * cool[c]) +
              lamp * main * key[c] +
              (dark ? .12 : .08) * fill * cool[c] +
              left * cool[c] +
              right * warm[c] +
              shine;
          // Bends over near white instead of clipping.
          final soft = v <= .8 ? v : .8 + .2 * (1 - math.exp(-(v - .8) / .2));
          return (soft * 255).round();
        }

        table[row * _side + col] =
            channel(0) << 16 | channel(1) << 8 | channel(2);
      }
    }
    return BodyLighting._(table);
  }

  BodyLighting._(this._table);

  static const _side = 128;
  final Int32List _table;

  /// What to multiply the texture with, 0xRRGGBB, [side] by [side]: columns
  /// for a surface facing left to right (-1 to 1), rows for up to down. Rows
  /// and columns are [sideBits] of an index each.
  Int32List get table => _table;
  static const side = _side;
  static const sideBits = 7;

  /// [rgb] at full brightness, [strength] of the way from white.
  static List<double> _tint(int rgb, double strength) {
    final parts = [
      for (final shift in const [16, 8, 0]) (rgb >> shift & 0xff) / 255,
    ];
    final most = math.max(.001, parts.reduce(math.max));
    return [for (final p in parts) 1 + (p / most - 1) * strength];
  }
}
