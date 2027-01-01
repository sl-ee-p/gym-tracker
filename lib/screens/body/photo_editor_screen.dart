import 'package:material_ui/material_ui.dart';

import '../../body/photo_align.dart';
import '../../body/photo_measure.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../services/body_photo_store.dart';
import '../../utils/app_spacing.dart';
import '../../utils/length_format.dart';
import '../../utils/weight_format.dart';
import '../../widgets/system_nav_bar_spacer.dart';
import 'panel_parts.dart';
import 'photos_panel.dart';

/// A photo with its points to drag onto the edges of the body. A loupe shows
/// what is under the finger.
class PhotoEditorScreen extends StatefulWidget {
  const PhotoEditorScreen({
    super.key,
    required this.photo,
    required this.store,
    required this.heightCm,
    required this.lengthUnit,
    this.previous,
  });

  final BodyPhoto photo;

  /// The one before it of the same view, shown small or see-through to put
  /// the points in the same places.
  final BodyPhoto? previous;
  final BodyPhotoStore store;

  /// Null when it isn't known: then there are no centimetres to show.
  final double? heightCm;
  final String lengthUnit;

  @override
  State<PhotoEditorScreen> createState() => _PhotoEditorScreenState();
}

/// Where the photo before is.
enum _Before { corner, over, off }

/// A point that can be dragged.
typedef _Handle = ({PhotoLevel? level, bool first});

class _PhotoEditorScreenState extends State<PhotoEditorScreen> {
  late PhotoPoints _points = widget.photo.points;
  _Handle? _held;
  _Before _before = _Before.corner;

  static const _head = (level: null, first: true);
  static const _feet = (level: null, first: false);

  List<_Handle> get _handles => [
    _head,
    _feet,
    for (final level in _points.levels.keys) ...[
      (level: level, first: true),
      (level: level, first: false),
    ],
  ];

  PhotoPoint _at(_Handle handle) {
    final level = handle.level;
    if (level == null) return handle.first ? _points.head : _points.feet;
    final (a, b) = _points.levels[level]!;
    return handle.first ? a : b;
  }

  void _move(_Handle handle, PhotoPoint to) {
    final at = (x: to.x.clamp(0.0, 1.0), y: to.y.clamp(0.0, 1.0));
    final level = handle.level;
    setState(() {
      _points = switch (handle) {
        _head => _points.withHead(at),
        _feet => _points.withFeet(at),
        _ => _points.withLevel(
          level!,
          left: handle.first ? at : null,
          right: handle.first ? null : at,
        ),
      };
    });
  }

  /// The point nearest to a touch, within reach of a finger.
  _Handle? _nearest(Offset touch, Size size) {
    _Handle? best;
    var reach = 44.0;
    for (final handle in _handles) {
      final at = _at(handle);
      final d =
          (touch - Offset(at.x * size.width, at.y * size.height)).distance;
      if (d < reach) {
        reach = d;
        best = handle;
      }
    }
    return best;
  }

  Future<void> _save() async {
    try {
      await widget.store.save(widget.photo.withPoints(_points));
    } catch (e) {
      debugPrint('Could not save the points: $e');
      _say('$e');
    }
  }

  void _say(String error) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.commonErrorDetail(error))));
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final confirmed = await confirmPhotoDelete(
      context,
      title: l10n.bodyPhotoDelete,
      body: l10n.bodyPhotoDeleteBody,
    );
    if (!confirmed) return;
    try {
      await widget.store.delete(widget.photo);
    } catch (e) {
      debugPrint('Could not delete the photo: $e');
      _say('$e');
      return;
    }
    forgetShownPhotos();
    // Left with the back button meanwhile: the page below isn't ours to close.
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final view = widget.photo.view;
    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(
        title: Text(view.label(l10n)),
        actions: [
          if (widget.previous != null)
            IconButton(
              icon: Icon(switch (_before) {
                _Before.corner => Icons.picture_in_picture_alt_outlined,
                _Before.over => Icons.layers_outlined,
                _Before.off => Icons.layers_clear_outlined,
              }),
              tooltip: switch (_before) {
                _Before.corner => l10n.bodyPhotoGhostCorner,
                _Before.over => l10n.bodyPhotoGhostOver,
                _Before.off => l10n.bodyPhotoGhostOff,
              },
              onPressed: () => setState(
                () => _before =
                    _Before.values[(_before.index + 1) % _Before.values.length],
              ),
            ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: l10n.bodyPhotoDelete,
            onPressed: _delete,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Text(
              switch (view) {
                PhotoView.front => l10n.bodyPhotoEditFront,
                PhotoView.side => l10n.bodyPhotoEditSide,
                PhotoView.back => l10n.bodyPhotoEditBack,
              },
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: widget.photo.aspect,
                child: LayoutBuilder(
                  builder: (context, constraints) =>
                      _picture(context, constraints.biggest),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._readings(l10n),
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.commonDone),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _picture(BuildContext context, Size size) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final held = _held;
    Offset place(PhotoPoint at) =>
        Offset(at.x * size.width, at.y * size.height);
    const loupe = 116.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanDown: (details) =>
          setState(() => _held = _nearest(details.localPosition, size)),
      onPanUpdate: (details) {
        if (_held case final handle?) {
          // By how far the finger moved, not to where it is: the point
          // doesn't jump under it, and stays visible.
          final at = _at(handle);
          _move(handle, (
            x: at.x + details.delta.dx / size.width,
            y: at.y + details.delta.dy / size.height,
          ));
        }
      },
      onPanEnd: (_) {
        if (_held != null) _save();
        setState(() => _held = null);
      },
      onPanCancel: () => setState(() => _held = null),
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Image.file(widget.photo.file, fit: BoxFit.fill),
          ),
          // Away while a point is dragged, to see the edge it goes to.
          if (widget.previous case final previous?
              when _before == _Before.over && held == null)
            _ghost(context, previous, size),
          CustomPaint(
            painter: _PointsPainter(points: _points, line: scheme.secondary),
          ),
          for (final handle in _handles)
            Positioned(
              left: place(_at(handle)).dx - 24,
              top: place(_at(handle)).dy - 24,
              child: Semantics(
                label: _spoken(l10n, handle),
                // A step a time for a screen reader, sideways for the edges
                // and up or down for the scale.
                onIncrease: () => _nudge(handle, 1),
                onDecrease: () => _nudge(handle, -1),
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(
                    child: Container(
                      width: handle == held ? 10 : 16,
                      height: handle == held ? 10 : 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: scheme.secondary,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: const [
                          BoxShadow(color: Colors.black54, blurRadius: 4),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // Out of the way of a finger, and never in its reach.
          if (widget.previous case final previous?
              when _before == _Before.corner && held == null)
            Positioned(
              top: AppSpacing.sm,
              right: AppSpacing.sm,
              width: size.width * .24,
              child: IgnorePointer(child: _Previous(photo: previous)),
            ),
          if (held != null)
            () {
              final at = place(_at(held));
              // Above the finger, or below it near the top.
              final above = at.dy > loupe + 30;
              final centre = Offset(
                size.width > loupe
                    ? at.dx.clamp(loupe / 2, size.width - loupe / 2)
                    : size.width / 2,
                at.dy + (above ? -1 : 1) * (loupe / 2 + 44),
              );
              return Positioned(
                left: centre.dx - loupe / 2,
                top: centre.dy - loupe / 2,
                child: IgnorePointer(
                  child: RawMagnifier(
                    size: const Size.square(loupe),
                    magnificationScale: 2.2,
                    focalPointOffset: at - centre,
                    decoration: MagnifierDecoration(
                      shape: CircleBorder(
                        side: BorderSide(color: scheme.secondary, width: 3),
                      ),
                    ),
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }

  /// [photo] see-through over this one, head on head and feet on feet.
  Widget _ghost(BuildContext context, BodyPhoto photo, Size size) {
    final place = placeOnto(
      photo.points,
      aspect: photo.aspect,
      onto: _points,
      width: size.width,
      height: size.height,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Stack(
        children: [
          Positioned(
            left: place.left,
            top: place.top,
            width: place.width,
            height: place.height,
            child: Image.file(
              photo.file,
              fit: BoxFit.fill,
              gaplessPlayback: true,
              // The size of the frame, not of the photo: there are two of them
              // in memory. The same while the points move, or each step would
              // decode it again.
              cacheWidth: (size.width * MediaQuery.devicePixelRatioOf(context))
                  .ceil(),
              opacity: const AlwaysStoppedAnimation(.3),
              semanticLabel: AppLocalizations.of(context).bodyPhotoPrevious,
            ),
          ),
        ],
      ),
    );
  }

  void _nudge(_Handle handle, int by) {
    final at = _at(handle);
    _move(
      handle,
      handle.level == null
          ? (x: at.x, y: at.y - by * .005)
          : (x: at.x + by * .005, y: at.y),
    );
    _save();
  }

  String _name(AppLocalizations l10n, _Handle handle) => switch (handle.level) {
    null => handle.first ? l10n.bodyPointHead : l10n.bodyPointFeet,
    PhotoLevel.shoulders => l10n.bodyPointShoulders,
    PhotoLevel.chest => l10n.measureChest,
    PhotoLevel.waist => l10n.measureWaist,
    PhotoLevel.hips => l10n.measureHips,
  };

  /// Two points have the same name: a screen reader says which side.
  String _spoken(AppLocalizations l10n, _Handle handle) {
    final name = _name(l10n, handle);
    if (handle.level == null) return name;
    return handle.first ? l10n.bodyPointLeft(name) : l10n.bodyPointRight(name);
  }

  /// The widths, and how level the shoulders and hips are.
  List<Widget> _readings(AppLocalizations l10n) {
    final aspect = widget.photo.aspect;
    final view = widget.photo.view;
    final height = widget.heightCm;
    return [
      if (view != PhotoView.back)
        if (height == null)
          PanelNote(l10n.bodyPhotoNeedsHeight)
        else ...[
          PanelNote(
            view == PhotoView.front
                ? l10n.bodyPhotoWidths
                : l10n.bodyPhotoDepths,
          ),
          const SizedBox(height: AppSpacing.xs),
          _widths(l10n, height, aspect),
        ],
      if (view == PhotoView.front) const SizedBox(height: AppSpacing.md),
      if (view != PhotoView.side)
        PanelNote(
          l10n.bodyPhotoTilt(
            _tilt(l10n, PhotoLevel.shoulders),
            _tilt(l10n, PhotoLevel.hips),
          ),
        ),
    ];
  }

  Widget _widths(AppLocalizations l10n, double height, double aspect) {
    final widths = _points.widths(heightCm: height, aspect: aspect);
    return PanelFigures([
      for (final (level, label) in [
        (PhotoLevel.chest, l10n.measureChest),
        (PhotoLevel.waist, l10n.measureWaist),
        (PhotoLevel.hips, l10n.measureHips),
      ])
        PanelFigure(
          value: formatLength(
            (widths[level]! * 2).roundToDouble() / 2,
            lengthUnit: widget.lengthUnit,
          ),
          label: label,
        ),
    ]);
  }

  String _tilt(AppLocalizations l10n, PhotoLevel level) {
    final degrees = _points.tilt(level, aspect: widget.photo.aspect) ?? 0;
    if (degrees.abs() < 1) return l10n.bodyTiltLevel;
    final shown = formatDecimal((degrees.abs() * 10).roundToDouble() / 10);
    return degrees > 0 ? l10n.bodyTiltLeft(shown) : l10n.bodyTiltRight(shown);
  }
}

/// The photo before, with its own points and date.
class _Previous extends StatelessWidget {
  const _Previous({required this.photo});

  final BodyPhoto photo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: AppLocalizations.of(context).bodyPhotoPrevious,
      child: DecoratedBox(
        // Over the picture, which would cover the rounded frame.
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: Colors.white70),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: ColoredBox(
            color: Colors.black,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AspectRatio(
                  aspectRatio: photo.aspect,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(photo.file, fit: BoxFit.fill, cacheWidth: 320),
                      CustomPaint(
                        painter: _PointsPainter(
                          points: photo.points,
                          line: theme.colorScheme.secondary,
                          isSmall: true,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(2),
                  child: FittedBox(
                    child: Text(
                      L10nFormat.monthDay(photo.date),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PointsPainter extends CustomPainter {
  const _PointsPainter({
    required this.points,
    required this.line,
    this.isSmall = false,
  });

  final PhotoPoints points;
  final Color line;

  /// In the corner: thinner, and without the level lines.
  final bool isSmall;

  @override
  void paint(Canvas canvas, Size size) {
    Offset place(PhotoPoint at) =>
        Offset(at.x * size.width, at.y * size.height);
    // Level lines all the way down, to see a tilted phone by.
    final faint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1;
    for (var i = 1; i < 10 && !isSmall; i++) {
      final y = size.height * i / 10;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), faint);
    }
    void stroke(Offset a, Offset b, Color color) => canvas
      ..drawLine(
        a,
        b,
        Paint()
          ..color = Colors.black38
          ..strokeWidth = isSmall ? 2 : 4,
      )
      ..drawLine(
        a,
        b,
        Paint()
          ..color = color
          ..strokeWidth = isSmall ? 1 : 2,
      );
    for (final point in [points.head, points.feet]) {
      final y = point.y * size.height;
      stroke(Offset(0, y), Offset(size.width, y), Colors.white);
    }
    for (final (a, b) in points.levels.values) {
      stroke(place(a), place(b), line);
    }
  }

  @override
  bool shouldRepaint(_PointsPainter old) =>
      old.points != points || old.line != line;
}
