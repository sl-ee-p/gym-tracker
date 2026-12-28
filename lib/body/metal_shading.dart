import 'dart:math' as math;
import 'dart:typed_data';

import 'body_light.dart';

/// The look of the figure's surface as pictures of a lit sphere, all in one
/// image. The camera and the lights stand still while the body turns, so a
/// vertex looks like the sphere does at the same normal: no lighting is left
/// to do per frame.
///
/// Tile 0 is the bare metal, 1 to [heatLevels] the same metal heated, and
/// [scanTile] the light that sweeps a new figure.
class MetalAtlas {
  MetalAtlas._(this.pixels);

  /// Side of one tile, in pixels.
  static const tile = 80;
  static const columns = 6;
  static const rows = 5;
  static const width = columns * tile;
  static const height = rows * tile;

  /// How finely heat is drawn, from 0 to [maxHeat].
  static const heatLevels = 28;
  static const maxHeat = 1.5;
  static const scanTile = heatLevels + 1;

  /// The part of a tile's half-width the sphere fills. The rest repeats its
  /// edge, so neighbours never bleed in.
  static const rim = .94;

  /// RGBA, [width] × [height].
  final Uint8List pixels;

  static int tileFor(double heat) =>
      1 + (heat / maxHeat * (heatLevels - 1)).round().clamp(0, heatLevels - 1);

  /// Renders every tile. A few hundred milliseconds on a phone: run it on
  /// another isolate.
  factory MetalAtlas.render(StagePalette palette) {
    final pixels = Uint8List(width * height * 4);
    final metal = _MetalSurface(palette);
    final keyAt = _unit(-80, 120, 130);
    final embers = [
      for (var level = 0; level < heatLevels; level++)
        _linear(emberColor(palette.embers, level / (heatLevels - 1) * maxHeat)),
    ];
    final scan = _linear(mixRgb(palette.fill, 0xffffff, .55));

    for (var row = 0; row < tile; row++) {
      for (var col = 0; col < tile; col++) {
        var nx = ((col + .5) / tile * 2 - 1) / rim;
        var ny = (1 - (row + .5) / tile * 2) / rim;
        final r2 = nx * nx + ny * ny;
        if (r2 > .998) {
          final k = math.sqrt(.998 / r2);
          nx *= k;
          ny *= k;
        }
        final nz = math.sqrt(math.max(0.0, 1 - nx * nx - ny * ny));
        final steel = _linear(metal.at(nx, ny, nz));

        void put(int index, double r, double g, double b) {
          final x = index % columns * tile + col;
          final y = index ~/ columns * tile + row;
          final at = (y * width + x) * 4;
          pixels[at] = _encode(r);
          pixels[at + 1] = _encode(g);
          pixels[at + 2] = _encode(b);
          pixels[at + 3] = 255;
        }

        put(0, steel[0], steel[1], steel[2]);

        // Glowing metal is brightest head on and dies down at the edge; the
        // key light still shapes it, and it still shines a little.
        final lit = math.max(
          0.0,
          nx * keyAt.$1 + ny * keyAt.$2 + nz * keyAt.$3,
        );
        for (var level = 0; level < heatLevels; level++) {
          final heat = level / (heatLevels - 1) * maxHeat;
          final glow = embers[level];
          final form = .2 + .52 * math.pow(nz, 1.6) + .6 * lit * lit;
          final shine = .7 - .45 * math.min(1.0, heat);
          double mix(int c) {
            final v = glow[c] * form * 1.5 + steel[c] * shine;
            // Rolls off instead of clipping, so highlights keep their shape.
            return v <= .7 ? v : .7 + .3 * (1 - math.exp(-(v - .7) / .3));
          }

          put(1 + level, mix(0), mix(1), mix(2));
        }

        final edge = math.pow(1 - nz, 1.5) * .8 + .35;
        put(scanTile, scan[0] * edge, scan[1] * edge, scan[2] * edge);
      }
    }
    return MetalAtlas._(pixels);
  }
}

/// A physically based metal (GGX, roughness .37) in the studio: the walls,
/// soft panels of light and three lamps, tone-mapped for the screen.
class _MetalSurface {
  _MetalSurface(this.palette) : _env = _Environment(palette) {
    final base = _linear(palette.steel);
    _f0 = [for (final c in base) .04 * (1 - _metalness) + c * _metalness];
    _diffuse = [for (final c in base) c * (1 - _metalness)];
    final power = palette.keyStrength;
    _lamps = [
      (_unit(-80, 120, 130), _linear(palette.key), power),
      (_unit(110, 70, -120), _linear(palette.rim), power * 1.7),
      (_unit(-120, 60, -110), _linear(palette.fill), power * .9),
    ];
  }

  static const _metalness = .75;
  static const _roughness = .37;

  final StagePalette palette;
  final _Environment _env;
  late final List<double> _f0;
  late final List<double> _diffuse;
  late final List<((double, double, double), List<double>, double)> _lamps;

  /// The colour facing this way, 0xRRGGBB.
  int at(double nx, double ny, double nz) {
    final nv = math.max(nz, .02);
    final mirror = _env.blurred(2 * nz * nx, 2 * nz * ny, 2 * nz * nz - 1);
    final soft = _env.irradiance(nx, ny, nz);
    final (scale, bias) = _splitSum(_roughness, nv);
    final strength = palette.ambient * 1.25;
    final out = [
      for (var c = 0; c < 3; c++)
        (mirror[c] * (_f0[c] * scale + bias) + soft[c] * _diffuse[c]) *
            strength,
    ];
    for (final (l, colour, power) in _lamps) {
      final nl = nx * l.$1 + ny * l.$2 + nz * l.$3;
      if (nl <= 0) continue;
      final hl = math.sqrt(l.$1 * l.$1 + l.$2 * l.$2 + (l.$3 + 1) * (l.$3 + 1));
      final nh = (nx * l.$1 + ny * l.$2 + nz * (l.$3 + 1)) / hl;
      final vh = (l.$3 + 1) / hl;
      const alpha = _roughness * _roughness, a2 = alpha * alpha;
      final q = nh * nh * (a2 - 1) + 1;
      final d = a2 / (math.pi * q * q);
      final v =
          .5 /
          (nl * math.sqrt(a2 + (1 - a2) * nv * nv) +
              nv * math.sqrt(a2 + (1 - a2) * nl * nl));
      final fresnel = math.pow(1 - vh, 5).toDouble();
      for (var c = 0; c < 3; c++) {
        final f = _f0[c] + (1 - _f0[c]) * fresnel;
        out[c] += (d * v * f * math.pi + _diffuse[c]) * nl * colour[c] * power;
      }
    }
    return toneMap(out[0], out[1], out[2]);
  }
}

/// The glow at a heat, 0xRRGGBB: up through [ramp] (warm, hot, white-hot)
/// as [heat] rises to 1 and a little past it.
int emberColor(List<int> ramp, double heat) => heat < .7
    ? mixRgb(ramp[0], ramp[1], _smooth(.1, .7, heat))
    : mixRgb(ramp[1], ramp[2], _smooth(.7, 1.5, heat));

int _encode(double v) {
  v = v.clamp(0.0, 1.0);
  final s = v <= .0031308 ? v * 12.92 : 1.055 * math.pow(v, 1 / 2.4) - .055;
  return (s * 255).round();
}

/// The ACES film curve, from linear light to 0xRRGGBB in sRGB.
int toneMap(double r, double g, double b) {
  const exposure = 1.05 / .6;
  r *= exposure;
  g *= exposure;
  b *= exposure;
  double curve(double v) =>
      (v * (v + .0245786) - .000090537) /
      (v * (.983729 * v + .4329510) + .238081);
  final x = curve(.59719 * r + .35458 * g + .04823 * b);
  final y = curve(.07600 * r + .90834 * g + .01566 * b);
  final z = curve(.02840 * r + .13383 * g + .83777 * b);
  return _encode(1.60475 * x - .53108 * y - .07367 * z) << 16 |
      _encode(-.10208 * x + 1.10813 * y - .00605 * z) << 8 |
      _encode(-.00327 * x - .07276 * y + 1.07602 * z);
}

List<double> _linear(int rgb) => [
  for (final shift in const [16, 8, 0])
    () {
      final v = (rgb >> shift & 0xff) / 255;
      return v <= .04045
          ? v / 12.92
          : math.pow((v + .055) / 1.055, 2.4).toDouble();
    }(),
];

(double, double, double) _unit(double x, double y, double z) {
  final l = math.sqrt(x * x + y * y + z * z);
  return (x / l, y / l, z / l);
}

double _smooth(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// How much of the mirrored light a rough surface keeps (Karis' fit).
(double, double) _splitSum(double roughness, double nv) {
  final rx = roughness * -1 + 1;
  final ry = roughness * -.0275 + .0425;
  final rz = roughness * -.572 + 1.04;
  final rw = roughness * .022 - .04;
  final a = math.min(rx * rx, math.pow(2, -9.28 * nv)) * rx + ry;
  return (-1.04 * a + rz, 1.04 * a + rw);
}

/// What the metal mirrors: walls, floor and soft panels of light.
class _Environment {
  _Environment(StagePalette p) {
    final zenith = _linear(p.backdrop), sky = _linear(p.halo);
    final horizon = _linear(mixRgb(p.halo, p.fill, .4));
    final water = _linear(p.floor);
    final key = _linear(p.key), rim = _linear(p.rim), fill = _linear(p.fill);
    const white = [1.0, 1.0, 1.0];
    final panels = [
      _Panel(-26, 16, 22, 9, 30, [for (final c in key) c * 7]),
      _Panel(30, 8, -14, 8, 36, [for (final c in rim) c * 6]),
      _Panel(24, 14, 26, 6, 26, [for (final c in fill) c * 2.2]),
      _Panel(0, 38, 4, 26, 12, [for (final c in white) c * 2.5]),
      // In front, above the viewer: it draws the top of every muscle, which
      // would else mirror a dark room.
      _Panel(-7, 19, 30, 22, 13, [
        for (final c in key) c * (p.dark ? 1.5 : .8),
      ]),
    ];
    for (var row = 0; row < _rows; row++) {
      final polar = (row + .5) / _rows * math.pi;
      final y = math.cos(polar), ring = math.sin(polar);
      for (var col = 0; col < _cols; col++) {
        final a = (col + .5) / _cols * 2 * math.pi;
        final x = ring * math.cos(a), z = ring * math.sin(a);
        final colour = List<double>.filled(3, 0);
        for (var c = 0; c < 3; c++) {
          if (y > 0) {
            final low = horizon[c] * 1.15;
            final mid = low + (sky[c] - low) * _smooth(0, .3, y);
            colour[c] = mid + (zenith[c] - mid) * _smooth(.2, .9, y);
          } else {
            final low = horizon[c] * .5;
            colour[c] = low + (water[c] * .5 - low) * _smooth(0, .35, -y);
          }
        }
        for (final panel in panels) {
          if (panel.isHitBy(x, y, z)) {
            colour.setAll(0, panel.colour);
            break;
          }
        }
        _directions.add((x, y, z, ring));
        _colours.add(colour);
      }
    }
  }

  static const _cols = 96;
  static const _rows = 48;

  final List<(double, double, double, double)> _directions = [];
  final List<List<double>> _colours = [];

  /// The light around a mirror direction, blurred as roughness .37 does.
  List<double> blurred(double x, double y, double z) {
    var r = 0.0, g = 0.0, b = 0.0, total = 0.0;
    for (var i = 0; i < _directions.length; i++) {
      final d = _directions[i];
      final dot = x * d.$1 + y * d.$2 + z * d.$3;
      if (dot < .82) continue;
      final w = math.exp((dot - 1) * 52) * d.$4;
      final c = _colours[i];
      r += c[0] * w;
      g += c[1] * w;
      b += c[2] * w;
      total += w;
    }
    return [r / total, g / total, b / total];
  }

  /// All the light a matt surface facing this way gets.
  List<double> irradiance(double x, double y, double z) {
    var r = 0.0, g = 0.0, b = 0.0, total = 0.0;
    for (var i = 0; i < _directions.length; i += 3) {
      final d = _directions[i];
      final dot = x * d.$1 + y * d.$2 + z * d.$3;
      if (dot <= 0) continue;
      final w = dot * d.$4;
      final c = _colours[i];
      r += c[0] * w;
      g += c[1] * w;
      b += c[2] * w;
      total += w;
    }
    return [r / total, g / total, b / total];
  }
}

/// A rectangle of light facing the body.
class _Panel {
  _Panel(double x, double y, double z, this.width, this.height, this.colour)
    : centre = (x, y, z) {
    final (nx, ny, nz) = _unit(x, y, z);
    // Right and up as seen from the body, with the world's up.
    right = _unit(nz, 0, -nx + 1e-9);
    up = (
      ny * right.$3 - nz * right.$2,
      nz * right.$1 - nx * right.$3,
      nx * right.$2 - ny * right.$1,
    );
    distance = math.sqrt(x * x + y * y + z * z);
    normal = (nx, ny, nz);
  }

  final (double, double, double) centre;
  final double width;
  final double height;
  final List<double> colour;
  late final (double, double, double) normal;
  late final (double, double, double) right;
  late final (double, double, double) up;
  late final double distance;

  bool isHitBy(double x, double y, double z) {
    final facing = x * normal.$1 + y * normal.$2 + z * normal.$3;
    if (facing <= .05) return false;
    final t = distance / facing;
    final px = x * t - centre.$1,
        py = y * t - centre.$2,
        pz = z * t - centre.$3;
    final u = px * right.$1 + py * right.$2 + pz * right.$3;
    final v = px * up.$1 + py * up.$2 + pz * up.$3;
    return u.abs() <= width / 2 && v.abs() <= height / 2;
  }
}
