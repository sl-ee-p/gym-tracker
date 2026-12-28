import 'dart:math' as math;

/// The light in the studio, by time of day.
enum BodyLight {
  dawn,
  day,
  sunset,
  night;

  static BodyLight at(DateTime time) => switch (time.hour) {
    >= 6 && < 9 => dawn,
    >= 9 && < 16 => day,
    >= 16 && < 20 => sunset,
    _ => night,
  };

  static BodyLight? parse(String? name) {
    for (final light in values) {
      if (light.name == name) return light;
    }
    return null;
  }
}

/// Every colour of the stage and the figure on it, as 0xRRGGBB in sRGB.
///
/// Derived from the app's own colours, so the scene belongs to the theme,
/// a custom one included: the accent lights the backdrop, the highlight is
/// what worked muscles glow in. The time of day only warms or cools it.
class StagePalette {
  StagePalette._({
    required this.dark,
    required this.surface,
    required this.backdrop,
    required this.halo,
    required this.floor,
    required this.steel,
    required this.key,
    required this.keyStrength,
    required this.rim,
    required this.fill,
    required this.ambient,
    required this.embers,
  });

  factory StagePalette({
    required int surface,
    required int accent,
    required int highlight,
    required bool dark,
    required BodyLight light,
  }) {
    final (accentHue, accentS, _) = toHsl(accent);
    final (hotHue, hotS, _) = toHsl(highlight);
    // A grey accent stays grey: its hue means nothing.
    final tint = math.min(1.0, accentS * 1.6);
    final heat = math.max(.35, math.min(1.0, hotS * 1.5));
    final copper = fromHsl(hotHue - 6, heat * .9, .6);

    final (key, strength, warmth) = switch (light) {
      BodyLight.dawn => (0xffd8bc, 1.55, .22),
      BodyLight.day => (0xfff4e6, 1.8, .0),
      BodyLight.sunset => (0xffc596, 1.6, .38),
      BodyLight.night => (0xcfe6ee, 1.2, .0),
    };
    final dim = light == BodyLight.night ? .72 : 1.0;

    return StagePalette._(
      dark: dark,
      surface: surface,
      backdrop: dark
          ? mixRgb(
              fromHsl(accentHue, tint * .5, .15 * dim),
              copper,
              warmth * .22,
            )
          : mixRgb(fromHsl(accentHue, tint * .3, .86), copper, warmth * .3),
      halo: dark
          ? mixRgb(
              fromHsl(accentHue, tint * .62, .34 * dim),
              copper,
              warmth * .7,
            )
          : mixRgb(0xffffff, copper, warmth * .25),
      floor: dark
          ? fromHsl(accentHue, tint * .35, .055)
          : fromHsl(accentHue, tint * .22, .78),
      steel: dark
          ? mixRgb(0x64717a, fromHsl(accentHue, tint * .3, .4), .35)
          : mixRgb(0x4c5960, fromHsl(accentHue, tint * .3, .34), .35),
      key: key,
      keyStrength: strength,
      rim: copper,
      fill: fromHsl(accentHue, tint * .6, dark ? .55 : .7),
      ambient: (dark ? 1.0 : 1.25) * (light == BodyLight.night ? .8 : 1),
      embers: [
        fromHsl(hotHue - 16, heat, .3),
        fromHsl(hotHue - 9, heat, .54),
        fromHsl(hotHue + 4, heat, .8),
      ],
    );
  }

  final bool dark;

  /// The app's background, which the stage fades into.
  final int surface;
  final int backdrop;

  /// The light on the wall behind the figure.
  final int halo;
  final int floor;

  /// The metal's own colour.
  final int steel;
  final int key;
  final double keyStrength;

  /// The light from behind, in the highlight colour.
  final int rim;

  /// The soft light from the other side, in the accent colour.
  final int fill;
  final double ambient;

  /// Warm, hot and white-hot muscle.
  final List<int> embers;

  @override
  bool operator ==(Object other) =>
      other is StagePalette &&
      other.dark == dark &&
      other.surface == surface &&
      other.backdrop == backdrop &&
      other.halo == halo &&
      other.key == key &&
      other.rim == rim &&
      other.fill == fill;

  @override
  int get hashCode =>
      Object.hash(dark, surface, backdrop, halo, key, rim, fill);
}

/// Hue in degrees, saturation and lightness (0 to 1).
(double, double, double) toHsl(int rgb) {
  final r = (rgb >> 16 & 0xff) / 255;
  final g = (rgb >> 8 & 0xff) / 255;
  final b = (rgb & 0xff) / 255;
  final high = math.max(r, math.max(g, b)), low = math.min(r, math.min(g, b));
  final l = (high + low) / 2, d = high - low;
  if (d == 0) return (0, 0, l);
  final s = d / (1 - (2 * l - 1).abs());
  final h = high == r
      ? ((g - b) / d) % 6
      : high == g
      ? (b - r) / d + 2
      : (r - g) / d + 4;
  return (h * 60, s, l);
}

int fromHsl(double hue, double s, double l) {
  hue %= 360;
  s = s.clamp(0.0, 1.0);
  l = l.clamp(0.0, 1.0);
  int channel(double n) {
    final k = (n + hue / 30) % 12;
    final a = s * math.min(l, 1 - l);
    final v = l - a * math.max(-1, math.min(k - 3, math.min(9 - k, 1)));
    return (v * 255).round();
  }

  return channel(0) << 16 | channel(8) << 8 | channel(4);
}

int mixRgb(int a, int b, double t) {
  int channel(int shift) {
    final from = a >> shift & 0xff, to = b >> shift & 0xff;
    return (from + (to - from) * t).round() << shift;
  }

  return channel(16) | channel(8) | channel(0);
}
