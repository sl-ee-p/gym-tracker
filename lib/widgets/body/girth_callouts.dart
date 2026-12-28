import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../body/body_shape.dart';
import '../../l10n/app_localizations.dart';
import '../../screens/body/body_labels.dart';
import '../../utils/app_spacing.dart';
import '../../utils/length_format.dart';
import '../../utils/weight_format.dart';
import 'body_scene.dart';

/// The girths written beside the figure, each with a line to its tape. The
/// text stands still while the figure turns; only the lines follow it.
class GirthCallouts extends StatefulWidget {
  const GirthCallouts({
    super.key,
    required this.tapes,
    required this.shape,
    required this.lengthUnit,
    required this.onEdit,
    this.before,
  });

  final ValueListenable<TapeEnds> tapes;
  final BodyShape shape;
  final String lengthUnit;
  final ValueChanged<BodyGirth> onEdit;

  /// The body the shown one is compared with (the forecast).
  final BodyShape? before;

  @override
  State<GirthCallouts> createState() => _GirthCalloutsState();
}

class _GirthCalloutsState extends State<GirthCallouts> {
  static const _left = [BodyGirth.arm, BodyGirth.waist, BodyGirth.calf];
  static const _height = 46.0;
  static const _gap = 6.0;

  /// The top of each callout; kept until the figure's height changes, so
  /// the text doesn't creep while it turns.
  Map<BodyGirth, double> _tops = const {};
  Map<BodyGirth, double> _wanted = const {};
  double _room = 0;

  @override
  void initState() {
    super.initState();
    widget.tapes.addListener(_place);
  }

  @override
  void didUpdateWidget(GirthCallouts old) {
    super.didUpdateWidget(old);
    if (old.tapes != widget.tapes) {
      old.tapes.removeListener(_place);
      widget.tapes.addListener(_place);
    }
  }

  @override
  void dispose() {
    widget.tapes.removeListener(_place);
    super.dispose();
  }

  void _place() {
    final ends = widget.tapes.value;
    if (ends.length < BodyGirth.values.length || _room == 0) return;
    final wanted = {
      for (final MapEntry(key: girth, value: (a, b)) in ends.entries)
        girth: (a.dy + b.dy) / 2 - _height / 2,
    };
    final moved =
        _tops.isEmpty ||
        wanted.entries.any((e) => (e.value - _wanted[e.key]!).abs() > 7);
    if (!moved) return;
    final tops = <BodyGirth, double>{};
    for (final left in [true, false]) {
      final column = [
        for (final girth in BodyGirth.values)
          if (_left.contains(girth) == left) girth,
      ]..sort((a, b) => wanted[a]!.compareTo(wanted[b]!));
      // Down the column, then back up from the bottom.
      final at = <double>[];
      for (final girth in column) {
        final least = at.isEmpty ? 0.0 : at.last + _height + _gap;
        at.add(wanted[girth]! < least ? least : wanted[girth]!);
      }
      var most = _room - _height;
      for (var i = at.length - 1; i >= 0; i--) {
        if (at[i] > most) at[i] = most;
        most = at[i] - _height - _gap;
      }
      for (final (i, girth) in column.indexed) {
        tops[girth] = at[i].roundToDouble();
      }
    }
    setState(() {
      _wanted = wanted;
      _tops = tops;
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (_room != constraints.maxHeight) {
        _room = constraints.maxHeight;
        _tops = const {};
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _place();
        });
      }
      return AnimatedOpacity(
        opacity: _tops.isEmpty ? 0 : 1,
        duration: const Duration(milliseconds: 200),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _LeaderPainter(
                    tapes: widget.tapes,
                    tops: _tops,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            for (final MapEntry(key: girth, value: top) in _tops.entries)
              Positioned(
                top: top,
                left: _left.contains(girth) ? AppSpacing.md : null,
                right: _left.contains(girth) ? null : AppSpacing.md,
                child: _Callout(
                  girth: girth,
                  shape: widget.shape,
                  before: widget.before,
                  lengthUnit: widget.lengthUnit,
                  onTap: () => widget.onEdit(girth),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _Callout extends StatelessWidget {
  const _Callout({
    required this.girth,
    required this.shape,
    required this.before,
    required this.lengthUnit,
    required this.onTap,
  });

  static const width = 84.0;

  final BodyGirth girth;
  final BodyShape shape;
  final BodyShape? before;
  final String lengthUnit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final measured = shape.measured.contains(girth);
    final value = cmToUnit(shape[girth], lengthUnit);
    final change = before == null
        ? 0.0
        : value - cmToUnit(before![girth], lengthUnit);
    String tenth(double v) => formatDecimal((v * 10).roundToDouble() / 10);

    return Semantics(
      button: true,
      label:
          '${girth.label(l10n)}, ${tenth(value)} $lengthUnit'
          '${measured ? '' : ', ${l10n.bodyEstimated}'}',
      child: ExcludeSemantics(
        child: SizedBox(
          width: width,
          height: _GirthCalloutsState._height,
          child: Material(
            color: scheme.surfaceContainerLow.withValues(
              alpha: measured ? .9 : .62,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: BorderSide(
                color: measured
                    ? scheme.secondary.withValues(alpha: .7)
                    : scheme.outlineVariant.withValues(alpha: .7),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      girth.label(l10n),
                      maxLines: 1,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text.rich(
                        TextSpan(
                          text: '${measured ? '' : '≈ '}${tenth(value)}',
                          style: theme.textTheme.titleMedium,
                          children: [
                            if (change.abs() >= .05)
                              TextSpan(
                                text:
                                    ' ${change > 0 ? '+' : '−'}'
                                    '${tenth(change.abs())}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.secondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LeaderPainter extends CustomPainter {
  _LeaderPainter({required this.tapes, required this.tops, required this.color})
    : super(repaint: tapes);

  final ValueListenable<TapeEnds> tapes;
  final Map<BodyGirth, double> tops;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color.withValues(alpha: .7)
      ..strokeWidth = 1;
    final dot = Paint()..color = color;
    const edge = AppSpacing.md + _Callout.width;
    for (final MapEntry(key: girth, value: top) in tops.entries) {
      final ends = tapes.value[girth];
      if (ends == null) continue;
      final left = _GirthCalloutsState._left.contains(girth);
      final from = Offset(
        left ? edge : size.width - edge,
        top + _GirthCalloutsState._height / 2,
      );
      final to = left ? ends.$1 : ends.$2;
      // Over the figure's own edge: nothing left to point from.
      if (left ? to.dx <= from.dx + 4 : to.dx >= from.dx - 4) continue;
      canvas
        ..drawLine(from, to, line)
        ..drawCircle(to, 2.4, dot);
    }
  }

  @override
  bool shouldRepaint(_LeaderPainter old) =>
      old.tops != tops || old.color != color || old.tapes != tapes;
}
