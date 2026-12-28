import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../body/body_mesh.dart';
import '../../body/body_shape.dart';
import '../../body/body_template.dart';

/// A figure ready to draw: its shape, and the texture it wears.
class BodyModel {
  const BodyModel(this.mesh, this.texture);

  final BodyMesh mesh;
  final ui.Image texture;
}

BodyMesh _build((BodyShape, Uint8List) of) =>
    BodyMesh.build(of.$1, BodyTemplate.parse(of.$2));

/// The [share] of [lean] over [soft], pixel by pixel.
Uint8List _mix((Uint8List, Uint8List, double) of) {
  final (soft, lean, share) = of;
  final part = (share * 256).round();
  for (var i = 0; i < lean.length; i++) {
    lean[i] = (soft[i] * (256 - part) + lean[i] * part) >> 8;
  }
  return lean;
}

/// The figures made so far. Each takes a noticeable part of a second, so the
/// Home card and the Body screen share them, and going back to one is
/// immediate.
class BodyAssets {
  const BodyAssets._();

  static const _keptModels = 4;
  static const _keptTextures = 2;
  static final _models = <BodyShape, Future<BodyModel>>{};
  static final _ready = <BodyShape, BodyModel>{};
  static final _textures = <(BodySex, int), Future<ui.Image>>{};

  /// Forgets every figure: one asked for in a widget test never arrives in
  /// the next.
  @visibleForTesting
  static void reset() {
    _models.clear();
    _ready.clear();
    _textures.clear();
  }

  /// The figure for [shape] if it is there already.
  static BodyModel? ifReady(BodyShape shape) => _ready[shape];

  static Future<BodyModel> load(BodyShape shape) {
    final future = _get(_models, _keptModels, shape, () async {
      final mesh = await compute(_build, (
        shape,
        await _file('${shape.sex.name}.bin'),
      ));
      return BodyModel(mesh, await _texture(shape.sex, mesh.leanness));
    });
    unawaited(
      future.then<void>((model) {
        if (_models[shape] == future) _ready[shape] = model;
      }, onError: (Object _) {}),
    );
    _ready.removeWhere((shape, _) => !_models.containsKey(shape));
    return future;
  }

  static Future<Uint8List> _file(String name) async =>
      Uint8List.sublistView(await rootBundle.load('assets/body/$name'));

  /// The lean and the soft picture mixed, in steps too small to notice: a
  /// figure whose waist changes by a centimetre keeps its texture.
  static Future<ui.Image> _texture(BodySex sex, double leanness) {
    const steps = 6;
    final step = (leanness * steps).round();
    return _get(_textures, _keptTextures, (sex, step), () async {
      if (step == steps) return _decode('${sex.name}_lean.webp');
      if (step == 0) return _decode('${sex.name}_soft.webp');
      final soft = await _pixels('${sex.name}_soft.webp');
      final lean = await _pixels('${sex.name}_lean.webp');
      final pixels = await compute(_mix, (soft.$1, lean.$1, step / steps));
      final done = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        pixels,
        soft.$2,
        soft.$3,
        ui.PixelFormat.rgba8888,
        done.complete,
      );
      return done.future;
    });
  }

  static Future<ui.Image> _decode(String name) async {
    final codec = await ui.instantiateImageCodec(await _file(name));
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  static Future<(Uint8List, int, int)> _pixels(String name) async {
    final image = await _decode(name);
    final data = await image.toByteData();
    final size = (image.width, image.height);
    image.dispose();
    return (Uint8List.sublistView(data!), size.$1, size.$2);
  }

  /// What [made] holds for [key], or [make]s it. Keeps the [most] used last.
  static Future<V> _get<K, V>(
    Map<K, Future<V>> made,
    int most,
    K key,
    Future<V> Function() make,
  ) {
    final known = made.remove(key);
    // Put back last: the first one out is the one used longest ago.
    final future = known ?? make();
    made[key] = future;
    if (known == null) {
      // A failed one is tried again the next time it is asked for.
      unawaited(
        future.then<void>(
          (_) {},
          onError: (Object _) {
            if (made[key] == future) made.remove(key);
          },
        ),
      );
      // The oldest is not disposed: a scene may still be drawing it.
      while (made.length > most) {
        made.remove(made.keys.first);
      }
    }
    return future;
  }
}
