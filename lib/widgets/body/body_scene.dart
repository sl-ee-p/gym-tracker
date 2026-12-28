import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../body/body_light.dart';
import '../../body/body_mesh.dart';
import '../../body/body_region.dart';
import '../../body/body_shape.dart';
import 'body_assets.dart';
import 'body_figure.dart';
import 'body_stage.dart';

/// The stage's colours for the app's theme.
StagePalette stagePaletteOf(
  BuildContext context,
  BodyLight light, {
  Color? background,
}) {
  final scheme = Theme.of(context).colorScheme;
  int rgb(Color c) => c.toARGB32() & 0xffffff;
  return StagePalette(
    surface: rgb(background ?? scheme.surface),
    accent: rgb(scheme.primary),
    highlight: rgb(scheme.secondary),
    dark: scheme.brightness == Brightness.dark,
    light: light,
  );
}

/// Turns the figure and lights muscles from outside the scene, and tells
/// which way it faces.
class BodySceneController extends ChangeNotifier {
  /// A little to its left, so the light shapes it.
  static const front = .35;
  static const side = math.pi / 2;
  static const back = math.pi - .35;

  double _angle = front;
  double? _target;
  double _speed = 0;
  final _flashes = List<double>.filled(BodyRegion.values.length, 0);

  double get angle => _angle;

  /// Which of [front], [side] and [back] it is turned to, or is turning to.
  double get facing {
    final angle = _target ?? _angle;
    double away(double view) {
      final d = (angle - view) % (2 * math.pi);
      return math.min(d, 2 * math.pi - d);
    }

    return [front, side, back].reduce((a, b) => away(a) <= away(b) ? a : b);
  }

  /// Turns to [view] the short way round.
  void turnTo(double view) {
    final turns = ((_angle - view) / (2 * math.pi)).round();
    _target = view + turns * 2 * math.pi;
    _speed = 0;
    notifyListeners();
  }

  /// Turns to where [region] shows.
  void show(BodyRegion region) => turnTo(region.isBack ? back : front);

  /// A flare on [region], as when a set is done.
  void flash(BodyRegion region, [double strength = .7]) {
    _flashes[region.index] = math.max(_flashes[region.index], strength);
    notifyListeners();
  }

  void _drag(double by) {
    _target = null;
    _speed = 0;
    _angle += by;
    notifyListeners();
  }

  void _fling(double speed) {
    _speed = speed.clamp(-9, 9);
    notifyListeners();
  }

  /// Moves on by [dt] seconds; false when nothing moves any more.
  bool _advance(double dt, {required bool still}) {
    var moving = false;
    final target = _target;
    if (target != null) {
      _angle = still ? target : _towards(_angle, target, dt, 5);
      if ((_angle - target).abs() < .003) {
        _angle = target;
        _target = null;
      } else {
        moving = true;
      }
    } else if (_speed.abs() > .02) {
      _angle += _speed * dt;
      _speed *= math.exp(-dt * 2.6);
      moving = true;
    }
    for (var i = 0; i < _flashes.length; i++) {
      if (_flashes[i] <= .01) continue;
      _flashes[i] = still ? 0 : _flashes[i] * math.exp(-dt * 2.2);
      moving = true;
    }
    return moving;
  }
}

double _towards(double from, double to, double dt, double rate) =>
    from + (to - from) * (1 - math.exp(-dt * rate));

/// Where a girth's tape shows on the screen, for a callout.
typedef TapeEnds = Map<BodyGirth, (Offset left, Offset right)>;

/// The figure on its plate.
///
/// Draws a still picture until something moves: a turn, muscles heating up,
/// a new figure. With [lively] it also breathes and gives off sparks for a
/// while after the last touch, then rests to spare the battery.
class BodyScene extends StatefulWidget {
  const BodyScene({
    super.key,
    required this.shape,
    required this.heat,
    required this.light,
    this.controller,
    this.score,
    this.showTapes = false,
    this.lively = false,
    this.onTapRegion,
    this.onTapes,
    this.semanticLabel,
    this.background,
    this.padding = EdgeInsets.zero,
  });

  final BodyShape shape;

  /// The glow per [BodyRegion], 0 to 1.
  final List<double> heat;
  final BodyLight light;
  final BodySceneController? controller;

  /// The lit part of the plate's rim, 0 to 1. Null leaves it dark.
  final double? score;

  /// Draws the tape lines of the girths.
  final bool showTapes;
  final bool lively;

  /// Null makes the scene a picture: no turning, no taps.
  final void Function(BodyRegion region)? onTapRegion;

  /// Called after a layout or a turn with where the tapes end.
  final ValueChanged<TapeEnds>? onTapes;
  final String? semanticLabel;

  /// What the stage fades into; the app's own background when null.
  final Color? background;

  /// Kept clear around the figure; the stage fills it.
  final EdgeInsets padding;

  @override
  State<BodyScene> createState() => _BodySceneState();
}

class _BodySceneState extends State<BodyScene>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  BodySceneController? _own;
  BodySceneController get _controller =>
      widget.controller ?? (_own ??= BodySceneController());

  final _frame = _Frame();
  Duration _last = Duration.zero;
  double _idle = 0;
  StagePalette? _palette;
  bool _still = false;

  static const _livelyFor = 40.0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_wake);
    _frame.tapes = widget.showTapes ? 1 : 0;
    _frame.score = widget.score ?? 0;
    _loadFigure(first: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _loadMetal();
  }

  @override
  void didUpdateWidget(BodyScene old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      (old.controller ?? _own)?.removeListener(_wake);
      _controller.addListener(_wake);
    }
    if (old.shape != widget.shape) _loadFigure();
    if (old.light != widget.light || old.background != widget.background) {
      _loadMetal();
    }
    _wake();
  }

  @override
  void dispose() {
    _controller.removeListener(_wake);
    _own?.dispose();
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _loadFigure({bool first = false}) {
    final shape = widget.shape;
    final ready = BodyAssets.meshIfReady(shape);
    if (ready != null) {
      _setFigure(ready, sweep: !first);
      return;
    }
    unawaited(
      BodyAssets.mesh(shape)
          .then((mesh) {
            if (mounted && shape == widget.shape) _setFigure(mesh, sweep: true);
          })
          .catchError((Object e) => debugPrint('Body figure failed: $e')),
    );
  }

  void _setFigure(BodyMesh mesh, {required bool sweep}) {
    _frame.figure = BodyFigure(mesh);
    _frame.painted = null;
    if (sweep && !_still) _frame.scan = -8;
    _wake();
  }

  void _loadMetal() {
    final palette = stagePaletteOf(
      context,
      widget.light,
      background: widget.background,
    );
    if (palette == _palette) return;
    _palette = palette;
    final ready = BodyAssets.metalIfReady(palette);
    if (ready != null) {
      _setMetal(palette, ready);
      return;
    }
    unawaited(
      BodyAssets.metal(palette)
          .then((image) {
            if (mounted && palette == _palette) _setMetal(palette, image);
          })
          .catchError((Object e) => debugPrint('Body metal failed: $e')),
    );
  }

  void _setMetal(StagePalette palette, ui.Image image) {
    _frame.setMetal(palette, image);
    _wake();
  }

  void _wake() {
    _idle = 0;
    if (!_ticker.isActive && _frame.isReady) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    final dt = _last == Duration.zero
        ? 1 / 60
        : math.min(.05, (elapsed - _last).inMicroseconds / 1e6);
    _last = elapsed;
    final frame = _frame;
    var moving = _controller._advance(dt, still: _still);

    for (var i = 0; i < frame.heat.length; i++) {
      final target = widget.heat[i];
      if ((frame.base[i] - target).abs() > .004) {
        frame.base[i] = _still
            ? target
            : _towards(frame.base[i], target, dt, 3.5);
        moving = true;
      } else {
        frame.base[i] = target;
      }
      frame.heat[i] = frame.base[i] + _controller._flashes[i];
    }
    double ease(double from, double to, double rate) {
      if ((from - to).abs() < .003) return to;
      moving = true;
      return _still ? to : _towards(from, to, dt, rate);
    }

    frame.score = ease(frame.score, widget.score ?? 0, 4);
    frame.tapes = ease(frame.tapes, widget.showTapes ? 1 : 0, 6);
    if (frame.scan case final scan?) {
      final next = scan + dt * 150;
      frame.scan = next > 180 * frame.figure!.mesh.heightScale + 30
          ? null
          : next;
      moving = true;
    }

    _idle = moving ? 0 : _idle + dt;
    final lively = widget.lively && !_still && _idle < _livelyFor;
    if (lively) {
      // Breathes out as it comes to rest.
      final settle = math.min(1, (_livelyFor - _idle) / 3);
      frame.time += dt;
      frame.breath = (.5 - .5 * math.cos(frame.time * 1.5)) * settle;
      frame.sparks.advance(dt, frame, rising: settle >= 1);
    }
    frame.angle = _controller.angle;
    frame.changed();
    if (!moving && !lively) _ticker.stop();
  }

  @override
  Widget build(BuildContext context) {
    final scene = LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        _frame.layout(
          size,
          widget.padding,
          MediaQuery.devicePixelRatioOf(context),
        );
        final picture = RepaintBoundary(
          child: CustomPaint(
            size: size,
            painter: _ScenePainter(
              _frame,
              surface:
                  widget.background ?? Theme.of(context).colorScheme.surface,
              onTapes: widget.onTapes,
            ),
          ),
        );
        if (widget.onTapRegion == null) return picture;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final region = _frame.figure?.regionAt(
              details.localPosition - _frame.origin,
            );
            if (region != null) widget.onTapRegion!(region);
          },
          onHorizontalDragUpdate: (details) =>
              _controller._drag(details.delta.dx * .011),
          onHorizontalDragEnd: (details) =>
              _controller._fling((details.primaryVelocity ?? 0) * .008),
          child: picture,
        );
      },
    );
    return Semantics(label: widget.semanticLabel, image: true, child: scene);
  }
}

/// What the painter draws, changed by the ticker without a rebuild.
class _Frame extends ChangeNotifier {
  BodyFigure? figure;
  StagePalette? palette;
  Paint? _metal;

  Size size = Size.zero;
  Offset origin = Offset.zero;
  double pixelRatio = 1;
  BodyCamera? camera;

  double angle = BodySceneController.front;
  double breath = 0;
  double time = 0;
  double score = 0;
  double tapes = 0;
  double? scan;

  /// The muscles' heat without the flashes, and with them.
  final base = List<double>.filled(BodyRegion.values.length, 0);
  final heat = List<double>.filled(BodyRegion.values.length, 0);
  final sparks = _Sparks();

  /// The heat and sweep the figure's colours were made for.
  (List<double>, double?)? painted;

  ui.Image? _stage;
  Object? _stageFor;

  bool get isReady => figure != null && _metal != null;
  Paint get metal => _metal!;

  void setMetal(StagePalette palette, ui.Image image) {
    this.palette = palette;
    _metal = Paint()
      ..shader = ui.ImageShader(
        image,
        TileMode.clamp,
        TileMode.clamp,
        Float64List.fromList([
          1, 0, 0, 0, //
          0, 1, 0, 0,
          0, 0, 1, 0,
          0, 0, 0, 1,
        ]),
        filterQuality: FilterQuality.low,
      );
  }

  void layout(Size size, EdgeInsets padding, double pixelRatio) {
    this.size = size;
    this.pixelRatio = pixelRatio;
    origin = Offset(padding.left, padding.top);
    final inner = padding.deflateSize(size);
    final tall = figure?.mesh.heightScale ?? 1;
    if (camera?.size != inner || camera?.heightScale != tall) {
      camera = BodyCamera(size: inner, heightScale: tall);
    }
  }

  /// Brings the camera and the colours up to date.
  void prepare() {
    final figure = this.figure!;
    final tall = figure.mesh.heightScale;
    if (camera!.heightScale != tall) {
      camera = BodyCamera(size: camera!.size, heightScale: tall);
    }
    final last = painted;
    var same = last != null && last.$2 == scan;
    if (same) {
      for (var i = 0; i < heat.length; i++) {
        if ((last.$1[i] - heat[i]).abs() > .004) {
          same = false;
          break;
        }
      }
    }
    if (!same) {
      figure.paint(heat, scan: scan);
      painted = ([...heat], scan);
    }
    figure.pose(camera!, angle, breath: breath);
  }

  /// The wall and the plate, which only change with the size and the light:
  /// drawn once and kept as a picture.
  ui.Image stagePicture(BodyStage stage) {
    final key = (size, origin, camera, palette, pixelRatio);
    if (_stage == null || _stageFor != key) {
      _stage?.dispose();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(pixelRatio);
      stage.paintBackdrop(canvas, size, origin);
      canvas.translate(origin.dx, origin.dy);
      stage.paintPlate(canvas);
      final picture = recorder.endRecording();
      _stage = picture.toImageSync(
        (size.width * pixelRatio).ceil(),
        (size.height * pixelRatio).ceil(),
      );
      picture.dispose();
      _stageFor = key;
    }
    return _stage!;
  }

  void changed() => notifyListeners();

  @override
  void dispose() {
    _stage?.dispose();
    super.dispose();
  }
}

/// Sparks rising from the hottest muscles.
class _Sparks {
  static const _most = 36;
  final _random = math.Random();
  final List<_Spark> _alive = [];

  void advance(double dt, _Frame frame, {required bool rising}) {
    for (final spark in _alive) {
      spark.life -= dt * .5;
      spark.at += Offset(
        math.sin(spark.at.dy * .11 + spark.phase) * dt * 9,
        -spark.speed * dt,
      );
    }
    _alive.removeWhere((spark) => spark.life <= 0);
    final hot = frame.heat.fold(0.0, (sum, h) => sum + (h > .3 ? h : 0));
    if (!rising || hot == 0 || _alive.length >= _most) return;
    if (_random.nextDouble() > dt * math.min(16, 5 * hot)) return;
    final at = frame.figure?.hotPoint(frame.heat, _random);
    if (at == null) return;
    _alive.add(
      _Spark(at)
        ..speed = 16 + _random.nextDouble() * 30
        ..phase = _random.nextDouble() * 6
        ..size = .45 + _random.nextDouble() * .75,
    );
  }

  void paint(Canvas canvas, StagePalette palette) {
    if (_alive.isEmpty) return;
    final color = Color(
      0xff000000 |
          (palette.dark
              ? mixRgb(palette.embers[1], palette.embers[2], .45)
              : palette.embers[1]),
    );
    final paint = Paint()
      ..blendMode = palette.dark ? BlendMode.plus : BlendMode.srcOver;
    for (final spark in _alive) {
      // In quickly, out slowly.
      final glow = math.min(1.0, math.min(spark.life, (1 - spark.life) * 6));
      canvas
        ..drawCircle(
          spark.at,
          spark.size * 3.4,
          paint..color = color.withValues(alpha: glow * .12),
        )
        ..drawCircle(
          spark.at,
          spark.size,
          paint..color = color.withValues(alpha: glow * .9),
        );
    }
  }
}

class _Spark {
  _Spark(this.at);

  Offset at;
  double life = 1;
  double speed = 0;
  double phase = 0;
  double size = 1;
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.frame, {required this.surface, this.onTapes})
    : super(repaint: frame);

  final _Frame frame;
  final Color surface;
  final ValueChanged<TapeEnds>? onTapes;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawRect(Offset.zero & size, Paint()..color = surface);
    final palette = frame.palette;
    if (palette == null || frame.camera == null) return;

    final figure = frame.figure;
    if (figure != null) frame.prepare();
    final stage = BodyStage(camera: frame.camera!, palette: palette);
    canvas.save();
    canvas.scale(1 / frame.pixelRatio);
    canvas.drawImage(frame.stagePicture(stage), Offset.zero, Paint());
    canvas.restore();

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(frame.origin.dx, frame.origin.dy);
    stage.paintScore(canvas, frame.score);
    stage.paintFeet(canvas);
    if (figure != null) {
      final triangles = figure.triangles();
      canvas.drawVertices(triangles, BodyFigure.blend, frame.metal);
      triangles.dispose();
      _paintGlow(canvas, figure, palette);
      if (frame.tapes > 0) _paintTapes(canvas, figure, palette);
      frame.sparks.paint(canvas, palette);
      _reportTapes(figure);
    }
    canvas.restore();
  }

  /// The halo around hot muscles: their own light, blurred. Added in the
  /// dark; in a light room it only tints.
  void _paintGlow(Canvas canvas, BodyFigure figure, StagePalette palette) {
    final glow = figure.glow();
    if (glow == null) return;
    final bounds = Offset.zero & frame.camera!.size;
    final unit = frame.camera!.scale;
    for (final (reach, strength) in const [(1.0, .14), (4.2, .36)]) {
      canvas.saveLayer(
        bounds,
        Paint()
          ..blendMode = palette.dark ? BlendMode.plus : BlendMode.srcOver
          ..color = Color.fromRGBO(
            0,
            0,
            0,
            palette.dark ? strength : strength * .6,
          )
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: reach * unit,
            sigmaY: reach * unit,
            tileMode: TileMode.decal,
          ),
      );
      canvas.drawVertices(glow, BodyFigure.blend, frame.metal);
      canvas.restore();
    }
    glow.dispose();
  }

  void _paintTapes(Canvas canvas, BodyFigure figure, StagePalette palette) {
    final color = Color(
      0xff000000 |
          (palette.dark
              ? mixRgb(palette.embers[2], 0xffffff, .35)
              : palette.embers[1]),
    );
    for (final girth in BodyGirth.values) {
      final line = figure.tape(girth);
      if (line.isEmpty) continue;
      canvas
        ..drawRawPoints(
          ui.PointMode.lines,
          line,
          Paint()
            ..color = color.withValues(alpha: .22 * frame.tapes)
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round,
        )
        ..drawRawPoints(
          ui.PointMode.lines,
          line,
          Paint()
            ..color = color.withValues(alpha: frame.tapes)
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round,
        );
    }
  }

  void _reportTapes(BodyFigure figure) {
    final report = onTapes;
    if (report == null) return;
    final ends = <BodyGirth, (Offset, Offset)>{};
    for (final girth in BodyGirth.values) {
      final line = figure.tape(girth);
      if (line.isEmpty) continue;
      var left = Offset(line[0], line[1]), right = left;
      for (var i = 2; i < line.length; i += 2) {
        if (line[i] < left.dx) left = Offset(line[i], line[i + 1]);
        if (line[i] > right.dx) right = Offset(line[i], line[i + 1]);
      }
      ends[girth] = (left + frame.origin, right + frame.origin);
    }
    // After this frame: the callouts are widgets of their own.
    SchedulerBinding.instance.addPostFrameCallback((_) => report(ends));
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.frame != frame || old.surface != surface || old.onTapes != onTapes;
}
