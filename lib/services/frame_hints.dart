import 'dart:ffi';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Tells Android how long the frames of a heavy animation take and how long
/// they may (its performance hints, Android 13 and later).
///
/// A phone sets its clocks by how busy it was. After a quiet page the
/// threads sit on the slow cores, where a turning figure misses every other
/// frame until the phone catches on. With this it knows at once, and can
/// lower the clocks again as far as the frames allow. Nothing happens on a
/// phone without it, or between animations.
class FrameHints {
  FrameHints._(this._session, this._report);

  static FrameHints? _instance;
  static bool _asked = false;

  /// Null where Android doesn't have them.
  static FrameHints? get instance {
    if (!_asked) {
      _asked = true;
      try {
        _instance = _open();
      } catch (e) {
        debugPrint('No performance hints: $e');
      }
    }
    return _instance;
  }

  final Pointer<Void> _session;
  final int Function(Pointer<Void>, int) _report;
  int _raster = 0;
  bool _listening = false;

  static FrameHints? _open() {
    if (!Platform.isAndroid) return null;
    final android = DynamicLibrary.open('libandroid.so');
    if (!android.providesSymbol('APerformanceHint_getManager')) return null;
    final manager = android
        .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
          'APerformanceHint_getManager',
        )();
    if (manager == nullptr) return null;

    final c = DynamicLibrary.process();
    final threads = _threads(
      c.lookupFunction<Int32 Function(), int Function()>('gettid')(),
    );
    final malloc = c
        .lookupFunction<
          Pointer<Void> Function(Size),
          Pointer<Void> Function(int)
        >('malloc');
    final free = c
        .lookupFunction<
          Void Function(Pointer<Void>),
          void Function(Pointer<Void>)
        >('free');
    final ids = malloc(threads.length * sizeOf<Int32>());
    if (ids == nullptr) return null;
    ids.cast<Int32>().asTypedList(threads.length).setAll(0, threads);
    final session = android
        .lookupFunction<
          Pointer<Void> Function(Pointer<Void>, Pointer<Int32>, Size, Int64),
          Pointer<Void> Function(Pointer<Void>, Pointer<Int32>, int, int)
        >(
          'APerformanceHint_createSession',
        )(manager, ids.cast(), threads.length, _target.inMicroseconds * 1000);
    free(ids);
    if (session == nullptr) return null;
    return FrameHints._(
      session,
      android.lookupFunction<
        Int32 Function(Pointer<Void>, Int64),
        int Function(Pointer<Void>, int)
      >('APerformanceHint_reportActualWorkDuration'),
    );
  }

  /// The one this runs on, and Flutter's raster thread.
  static List<int> _threads(int own) => [
    own,
    for (final task in Directory('/proc/self/task').listSync())
      if (_nameOf(task.path).contains('.raster'))
        int.parse(task.path.split('/').last),
  ];

  static String _nameOf(String task) {
    try {
      return File('$task/comm').readAsStringSync();
    } on FileSystemException {
      return ''; // It ended meanwhile.
    }
  }

  /// Two thirds of a frame: the rest is for what neither thread sees.
  static Duration get _target {
    final rate =
        PlatformDispatcher.instance.views.firstOrNull?.display.refreshRate ??
        60;
    return Duration(microseconds: (1e6 / math.max(30, rate) * .66).round());
  }

  final Set<Object> _active = {};
  static const _defaultOwner = Object();

  /// Call at the start of each frame of the animation: reports it once it is
  /// built.
  void frame([Object? owner]) {
    _active.add(owner ?? _defaultOwner);
    if (!_listening) {
      _listening = true;
      SchedulerBinding.instance.addTimingsCallback(_onTimings);
    }
    final clock = Stopwatch()..start();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      // The two threads work at the same time: the slower one counts.
      final longest = math.max(clock.elapsedMicroseconds, _raster);
      _report(_session, math.max(1, longest) * 1000);
    });
  }

  /// The animation has stopped.
  void rest([Object? owner]) {
    _active.remove(owner ?? _defaultOwner);
    if (!_listening || _active.isNotEmpty) return;
    _listening = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  // They come in batches; the last one is close enough.
  void _onTimings(List<FrameTiming> timings) =>
      _raster = timings.last.rasterDuration.inMicroseconds;
}
