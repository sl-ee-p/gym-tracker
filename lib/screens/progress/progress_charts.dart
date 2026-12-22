import '../../l10n/app_localizations.dart';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../utils/app_spacing.dart';

/// Shown when a progress query throws, instead of the friendly "no data yet"
/// empty state — those look identical to the user but mean opposite things,
/// and only one of them is worth retrying.
class ChartLoadError extends StatelessWidget {
  const ChartLoadError({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: colorScheme.error),
            const SizedBox(height: AppSpacing.lg),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(AppLocalizations.of(context).commonRetry),
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal bounds for an index-based chart with [pointCount] points.
///
/// A single point would otherwise give `minX == maxX == 0`, a zero-width axis:
/// fl_chart doesn't crash on it, but the lone dot is pinned to the very left
/// edge with no line and no fill, so a chart with exactly one session looked
/// empty. Padding to ±0.5 centres it instead.
({double minX, double maxX}) computeXBounds(int pointCount) {
  if (pointCount <= 1) return (minX: -0.5, maxX: 0.5);
  return (minX: 0, maxX: (pointCount - 1).toDouble());
}

/// The text rendered inside a chart point's tooltip.
class TooltipContent {
  final String header;
  final String value;
  final String? note;

  const TooltipContent({
    required this.header,
    required this.value,
    this.note,
  });
}

/// Builds touch behaviour shared by the progress charts: a generous tap
/// threshold so points are easy to hit, a highlighted indicator on the touched
/// point, and a tooltip (date, value and any note) for the touched spot.
///
/// A series without dots is only a line drawn under another one's points
/// (the exercise chart's trend, which skips deload weeks): it answers no
/// touch, or the tooltip would show a point twice.
LineTouchData buildLineTouchData(
  BuildContext context, {
  required TooltipContent Function(int index) tooltipBuilder,
}) {
  final primary = Theme.of(context).colorScheme.primary;
  return LineTouchData(
    enabled: true,
    handleBuiltInTouches: true,
    // Larger threshold => the tooltip appears when tapping anywhere near a
    // point, not only directly on the thin line.
    touchSpotThreshold: 28,
    getTouchedSpotIndicator: (barData, spotIndexes) {
      return spotIndexes.map((index) {
        if (!barData.dotData.show) return null;
        return TouchedSpotIndicatorData(
          FlLine(color: primary.withValues(alpha: 0.4), strokeWidth: 2),
          FlDotData(
            show: true,
            getDotPainter: (spot, percent, bar, i) => FlDotCirclePainter(
              radius: 6,
              color: primary,
              strokeWidth: 2,
              strokeColor: Theme.of(context).colorScheme.surface,
            ),
          ),
        );
      }).toList();
    },
    touchTooltipData: LineTouchTooltipData(
      getTooltipColor: (_) => Theme.of(context).colorScheme.inverseSurface,
      tooltipBorderRadius: BorderRadius.circular(8),
      maxContentWidth: 220,
      fitInsideHorizontally: true,
      fitInsideVertically: true,
      getTooltipItems: (touchedSpots) {
        return touchedSpots.map((spot) {
          if (!spot.bar.dotData.show) return null;
          final content = tooltipBuilder(spot.x.round());
          final onInverse = Theme.of(context).colorScheme.onInverseSurface;
          final buffer = StringBuffer()
            ..writeln(content.header)
            ..write(content.value);
          if (content.note != null && content.note!.trim().isNotEmpty) {
            buffer.write('\n📝 ${content.note!.trim()}');
          }
          return LineTooltipItem(
            buffer.toString(),
            TextStyle(
              color: onInverse,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          );
        }).toList();
      },
    ),
  );
}

/// Shows the most recent [initialCount] entries from an ascending
/// (oldest-first) data list — the sort order required by the progress
/// charts — reversed for newest-first display, with a "Show more" control
/// that reveals [batchSize] additional (older) entries at a time from the
/// same already-loaded list. Purely a client-side reveal: no re-fetching,
/// no re-sorting of the caller's list.
///
/// Give this widget a `key` derived from [ascendingData]'s identity (e.g.
/// `ObjectKey(ascendingData)`) so the visible count resets whenever the
/// caller loads a new list (switching exercises, changing the date-range
/// filter, etc) — the provider always reassigns a fresh List instance on
/// reload, so ObjectKey changes exactly when the data actually changes,
/// and Flutter remounts fresh state automatically. No manual bookkeeping.
class RecentEntriesList extends StatefulWidget {
  final List<Map<String, dynamic>> ascendingData;
  final Widget Function(BuildContext context, Map<String, dynamic> entry) itemBuilder;

  /// Both call sites want the same pagination, so these are constants rather
  /// than constructor parameters no one ever passes.
  static const int initialCount = 5;
  static const int batchSize = 10;

  const RecentEntriesList({
    super.key,
    required this.ascendingData,
    required this.itemBuilder,
  });

  @override
  State<RecentEntriesList> createState() => _RecentEntriesListState();
}

class _RecentEntriesListState extends State<RecentEntriesList> {
  late int _visibleCount = RecentEntriesList.initialCount;

  @override
  Widget build(BuildContext context) {
    // Newest-first for display only; the caller's ascending list (required
    // for the charts) is never mutated or reassigned.
    final descending = widget.ascendingData.reversed.toList();
    final visibleCount = _visibleCount.clamp(0, descending.length);
    final visible = descending.take(visibleCount).toList();
    final remaining = descending.length - visibleCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in visible) widget.itemBuilder(context, entry),
        if (remaining > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Center(
              child: TextButton(
                onPressed: () {
                  setState(() {
                    _visibleCount = visibleCount + RecentEntriesList.batchSize;
                  });
                },
                child: Text(AppLocalizations.of(context).progressShowMore(math.min(RecentEntriesList.batchSize, remaining))),
              ),
            ),
          ),
      ],
    );
  }
}
