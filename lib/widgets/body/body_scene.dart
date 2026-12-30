import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../body/body_light.dart';
import '../../body/body_lighting.dart';
import '../../body/body_region.dart';
import '../../body/body_shape.dart';
import '../../services/frame_hints.dart';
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
  /// Tells its listeners only when that changes.
  ValueListenable<double> get facing => _facing;
  final _facing = ValueNotifier<double>(front);

  @override
  void notifyListeners() {
    _facing.value = _nearest;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _facing.dispose();
    super.dispose();
  }

  double get _nearest {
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
    _facing.value = _nearest;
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
/// Draws a still picture until something moves: a turn, muscles colouring,
/// a new figure. With [lively] it also breathes for a while after the last
/// touch, then rests to spare the battery.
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

  /// How much each [BodyRegion] worked, 0 to 1.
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
  double _firstStep = 1 / 60;
  double _idle = 0;
  bool _still = false;

  static const _livelyFor = 40.0;

  /// Breathing moves the chest by a few pixels in four seconds: thirty
  /// frames a second show it, and leave the phone cool for the turning.
  static const _breath = Duration(milliseconds: 33);
  Timer? _nextBreath;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_wake);
    _frame.tapes = widget.showTapes ? 1 : 0;
    _frame.score = widget.score ?? 0;
    // A picture (the Home card) is there at once: colouring its muscles again
    // on every visit would draw it a hundred times over.
    if (widget.onTapRegion == null) {
      _frame.base.setAll(0, widget.heat);
      _frame.heat.setAll(0, widget.heat);
    }
    _loadFigure(first: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (!TickerMode.valuesOf(context).enabled) {
      FrameHints.instance?.rest(this);
    }
    _light();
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
      _light();
    }
    // Not for a rebuild that changes nothing here: it would also start the
    // breathing over.
    if (old.controller != widget.controller ||
        old.score != widget.score ||
        old.showTapes != widget.showTapes ||
        old.lively != widget.lively ||
        !listEquals(old.heat, widget.heat)) {
      _wake();
    }
  }

  @override
  void dispose() {
    FrameHints.instance?.rest(this);
    _nextBreath?.cancel();
    _controller.removeListener(_wake);
    _own?.dispose();
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _loadFigure({bool first = false}) {
    final shape = widget.shape;
    final ready = BodyAssets.ifReady(shape);
    if (ready != null) {
      _setFigure(ready, sweep: !first);
      return;
    }
    unawaited(
      BodyAssets.load(shape)
          .then((body) {
            if (mounted && shape == widget.shape) _setFigure(body, sweep: true);
          })
          .catchError((Object e) => debugPrint('Body figure failed: $e')),
    );
  }

  void _setFigure(BodyModel body, {required bool sweep}) {
    _frame.setFigure(body);
    if (sweep && !_still) _frame.scan = -8;
    _wake();
  }

  void _light() {
    final palette = stagePaletteOf(
      context,
      widget.light,
      background: widget.background,
    );
    if (palette == _frame.palette) return;
    _frame
      ..palette = palette
      ..lighting = BodyLighting(palette);
    _wake();
  }

  void _wake() {
    _idle = 0;
    _start(1 / 60);
  }

  /// Starts the frames, the first [step] seconds after the last one.
  void _start(double step) {
    _nextBreath?.cancel();
    if (_ticker.isActive || !_frame.isReady) return;
    _last = Duration.zero;
    _firstStep = step;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    FrameHints.instance?.frame(this);
    final dt = _last == Duration.zero
        ? _firstStep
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
    }
    frame.angle = _controller.angle;
    frame.changed();
    if (moving) return;
    _ticker.stop();
    FrameHints.instance?.rest(this);
    if (lively) {
      _nextBreath = Timer(_breath, () => _start(_breath.inMilliseconds / 1000));
    }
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
  BodyLighting? lighting;
  Paint? _skin;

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

  /// The heat and sweep the figure's colours were made for.
  (List<double>, double?)? painted;

  ui.Image? _stage;
  Object? _stageFor;

  bool get isReady => figure != null && lighting != null;
  Paint get skin => _skin!;

  void setFigure(BodyModel body) {
    figure = BodyFigure(body.mesh);
    painted = null;
    _skin?.shader?.dispose();
    _skin = Paint()
      ..shader = ui.ImageShader(
        body.texture,
        TileMode.clamp,
        TileMode.clamp,
        Float64List.fromList([
          1, 0, 0, 0, //
          0, 1, 0, 0,
          0, 0, 1, 0,
          0, 0, 0, 1,
        ]),
        // Drawn smaller than it is on the Home card.
        filterQuality: FilterQuality.medium,
      );
  }

  void layout(Size size, EdgeInsets padding, double pixelRatio) {
    this.size = size;
    this.pixelRatio = pixelRatio;
    origin = Offset(padding.left, padding.top);
    final inner = padding.deflateSize(size);
    // Squeezed to nothing for a frame, there is nowhere to look from.
    if (inner.isEmpty) {
      camera = null;
      return;
    }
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
    figure.pose(camera!, lighting!, angle, breath: breath);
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

  ui.Image? _plateLight;
  Object? _plateLightFor;
  double _lastScore = -1;

  /// The lit rim and the feet's shadow, over the plate. Blurred, so costly:
  /// kept as a picture once the score has settled.
  void paintPlateLight(Canvas canvas, BodyStage stage) {
    final settled = score == _lastScore;
    _lastScore = score;
    if (!settled) {
      canvas
        ..save()
        ..translate(origin.dx, origin.dy);
      stage
        ..paintScore(canvas, score)
        ..paintFeet(canvas);
      canvas.restore();
      return;
    }
    // On whole pixels of the screen, or it would soften as it settles.
    final area = stage.plateArea.shift(origin);
    final left = (area.left * pixelRatio).floor();
    final top = (area.top * pixelRatio).floor();
    final key = (origin, camera, palette, pixelRatio, score);
    if (_plateLight == null || _plateLightFor != key) {
      _plateLight?.dispose();
      final recorder = ui.PictureRecorder();
      final into = Canvas(recorder)
        ..translate(-left.toDouble(), -top.toDouble())
        ..scale(pixelRatio)
        ..translate(origin.dx, origin.dy);
      stage
        ..paintScore(into, score)
        ..paintFeet(into);
      final picture = recorder.endRecording();
      _plateLight = picture.toImageSync(
        (area.right * pixelRatio).ceil() - left,
        (area.bottom * pixelRatio).ceil() - top,
      );
      picture.dispose();
      _plateLightFor = key;
    }
    canvas
      ..save()
      ..scale(1 / pixelRatio)
      ..drawImage(
        _plateLight!,
        Offset(left.toDouble(), top.toDouble()),
        Paint(),
      )
      ..restore();
  }

  void changed() => notifyListeners();

  @override
  void dispose() {
    _stage?.dispose();
    _plateLight?.dispose();
    _skin?.shader?.dispose();
    super.dispose();
  }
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
    frame.paintPlateLight(canvas, stage);
    canvas.translate(frame.origin.dx, frame.origin.dy);
    if (figure != null) {
      final triangles = figure.triangles();
      canvas.drawVertices(triangles, BodyFigure.blend, frame.skin);
      triangles.dispose();
      if (frame.tapes > 0 || onTapes != null) {
        final lines = {
          for (final girth in BodyGirth.values) girth: ?_line(figure, girth),
        };
        if (frame.tapes > 0) _paintTapes(canvas, lines.values, palette);
        _reportTapes(lines);
      }
    }
    canvas.restore();
  }

  static Float32List? _line(BodyFigure figure, BodyGirth girth) {
    final line = figure.tape(girth);
    return line.isEmpty ? null : line;
  }

  void _paintTapes(
    Canvas canvas,
    Iterable<Float32List> lines,
    StagePalette palette,
  ) {
    final color = Color(
      0xff000000 |
          (palette.dark
              ? mixRgb(palette.embers[2], 0xffffff, .35)
              : palette.embers[1]),
    );
    final glow = Paint()
      ..color = color.withValues(alpha: .22 * frame.tapes)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final tape = Paint()
      ..color = color.withValues(alpha: frame.tapes)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (final line in lines) {
      canvas
        ..drawRawPoints(ui.PointMode.lines, line, glow)
        ..drawRawPoints(ui.PointMode.lines, line, tape);
    }
  }

  void _reportTapes(Map<BodyGirth, Float32List> lines) {
    final report = onTapes;
    if (report == null) return;
    final ends = <BodyGirth, (Offset, Offset)>{};
    for (final MapEntry(key: girth, value: line) in lines.entries) {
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
