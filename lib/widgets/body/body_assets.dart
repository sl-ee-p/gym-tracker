import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../body/body_light.dart';
import '../../body/body_mesh.dart';
import '../../body/body_shape.dart';
import '../../body/body_template.dart';
import '../../body/metal_shading.dart';

BodyMesh _build((BodyShape, Uint8List) of) =>
    BodyMesh.build(of.$1, BodyTemplate.parse(of.$2));

Uint8List _render(StagePalette palette) => MetalAtlas.render(palette).pixels;

/// The figures and metal pictures made so far. Each takes a noticeable part
/// of a second on another isolate, so the Home card and the Body screen
/// share them, and going back to one is immediate.
class BodyAssets {
  const BodyAssets._();

  static const _kept = 4;
  static final _meshes = <BodyShape, Future<BodyMesh>>{};
  static final _meshesReady = <BodyShape, BodyMesh>{};
  static final _metals = <StagePalette, Future<ui.Image>>{};
  static final _metalsReady = <StagePalette, ui.Image>{};

  /// The figure for [shape] if it is there already.
  static BodyMesh? meshIfReady(BodyShape shape) => _meshesReady[shape];
  static ui.Image? metalIfReady(StagePalette palette) => _metalsReady[palette];

  static Future<BodyMesh> mesh(BodyShape shape) =>
      _get(_meshes, _meshesReady, shape, () async {
        final file = await rootBundle.load('assets/body/${shape.sex.name}.bin');
        return compute(_build, (shape, Uint8List.sublistView(file)));
      });

  static Future<ui.Image> metal(StagePalette palette) =>
      _get(_metals, _metalsReady, palette, () async {
        final pixels = await compute(_render, palette);
        final done = Completer<ui.Image>();
        ui.decodeImageFromPixels(
          pixels,
          MetalAtlas.width,
          MetalAtlas.height,
          ui.PixelFormat.rgba8888,
          done.complete,
        );
        return done.future;
      });

  static Future<V> _get<K, V>(
    Map<K, Future<V>> loading,
    Map<K, V> ready,
    K key,
    Future<V> Function() make,
  ) {
    final known = loading.remove(key);
    // Put back last: the first one out is the one used longest ago.
    final future = known ?? make();
    loading[key] = future;
    if (known == null) {
      unawaited(
        future.then<void>(
          (value) {
            if (loading[key] == future) ready[key] = value;
          },
          // A failed one is tried again the next time it is asked for.
          onError: (Object _) {
            loading.remove(key);
          },
        ),
      );
      while (loading.length > _kept) {
        final oldest = loading.keys.first;
        loading.remove(oldest);
        // Not disposed: a scene may still be drawing it.
        ready.remove(oldest);
      }
    }
    return future;
  }
}
