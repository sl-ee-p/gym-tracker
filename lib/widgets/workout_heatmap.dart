import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../coach/coach_models.dart' show DeloadWindow;
import '../l10n/app_localizations.dart';
import '../screens/analytics/analytics_common.dart' show LegendChip;
import '../theme/app_theme.dart';
import '../utils/app_date.dart';
import '../utils/app_spacing.dart';

/// The dashboard's grid metrics. The home-screen widget renders the same
/// painter at a smaller [WorkoutHeatmap.cellSize] to fit a 4x2 launcher cell.
const double _defaultCellSize = 12, _defaultCellGap = 3;

/// A GitHub-style contribution heatmap: [weeksToShow] columns (Monday→Sunday
/// weeks) x 7 weekday rows, drawn in one [CustomPaint] pass rather than as
/// individual widgets — this is a purely informational surface with no
/// per-cell interaction (the only requested tap target is the card that
/// hosts this, not individual cells).
///
/// Deliberately binary (worked out / didn't) rather than intensity-shaded:
/// the data only reports which days had a workout, and for realistic
/// single-person cadence (usually 0 or 1 session/day) a multi-level
/// gradient would be visual complexity with no added signal.
///
/// A workout in a deload week is drawn as a ring: still a day trained, but a
/// planned light one. [HeatmapDeloadLegend] says so next to the grid.
class WorkoutHeatmap extends StatelessWidget {
  final Set<DateTime> workoutDays; // each: DateTime(y, m, d), local
  final int weeksToShow;
  final DateTime? endDate;

  /// Deload weeks to mark. The home-screen widget leaves them out: it has no
  /// room for the legend.
  final List<DeloadWindow> deloadWeeks;

  /// Cell edge and the gap between cells, in logical pixels. Overridden only
  /// by the home-screen widget, whose bitmap is a fixed size — see
  /// [HomeWidgetHeatmapCanvas].
  final double cellSize;
  final double cellGap;

  const WorkoutHeatmap({
    super.key,
    required this.workoutDays,
    this.weeksToShow = 12,
    this.endDate,
    this.deloadWeeks = const [],
    this.cellSize = _defaultCellSize,
    this.cellGap = _defaultCellGap,
  });

  /// The exact painted size for [weeksToShow] columns at these metrics.
  /// Callers laying this out inside a fixed-size bitmap need it up front,
  /// rather than discovering an overflow at paint time.
  static Size sizeFor({
    required int weeksToShow,
    double cellSize = _defaultCellSize,
    double cellGap = _defaultCellGap,
  }) =>
      Size(
        weeksToShow * (cellSize + cellGap) - cellGap,
        7 * (cellSize + cellGap) - cellGap,
      );

  @override
  Widget build(BuildContext context) {
    // The whole grid is addressed by integer day numbers rather than
    // DateTimes. `gridStart.add(Duration(days: n))` adds 24 real hours, which
    // across a DST boundary lands at 23:00 or 01:00 instead of midnight — and
    // those never compared equal to the exact-midnight keys in [workoutDays],
    // so cells silently stopped colouring in for part of the year.
    final today = endDate ?? DateTime.now();
    final todayNumber = epochDay(today);
    final endOfCurrentWeek = addDays(today, 7 - today.weekday);
    final gridStartNumber = epochDay(endOfCurrentWeek) - (weeksToShow * 7 - 1);

    // A picture of its own: hundreds of cells that Home would otherwise draw
    // again on every frame it scrolls.
    return RepaintBoundary(
      child: CustomPaint(
        size: sizeFor(
          weeksToShow: weeksToShow,
          cellSize: cellSize,
          cellGap: cellGap,
        ),
        painter: _HeatmapPainter(
          gridStartNumber: gridStartNumber,
          weeksToShow: weeksToShow,
          todayNumber: todayNumber,
          workoutDayNumbers: workoutDays.map(epochDay).toSet(),
          deloadDayNumbers: _deloadDays(workoutDays, deloadWeeks)
              .map(epochDay)
              .toSet(),
          workoutColor: context.semanticColors.success,
          emptyColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          cellSize: cellSize,
          cellGap: cellGap,
        ),
      ),
    );
  }
}

Iterable<DateTime> _deloadDays(
  Set<DateTime> workoutDays,
  List<DeloadWindow> deloadWeeks,
) =>
    workoutDays.where((day) => deloadWeeks.any((d) => d.contains(day)));

/// Says what the rings on a [WorkoutHeatmap] are; nothing while the last
/// [weeksToShow] weeks have none.
class HeatmapDeloadLegend extends StatelessWidget {
  const HeatmapDeloadLegend({
    super.key,
    required this.workoutDays,
    required this.deloadWeeks,
    this.weeksToShow = 12,
  });

  final Set<DateTime> workoutDays;
  final List<DeloadWindow> deloadWeeks;
  final int weeksToShow;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final from = addDays(startOfWeek(today), -7 * (weeksToShow - 1));
    final shown = _deloadDays(workoutDays, deloadWeeks)
        .any((day) => !day.isBefore(from) && !day.isAfter(today));
    if (!shown) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: LegendChip(
        label: AppLocalizations.of(context).coachDeloadWeekTitle,
        color: context.semanticColors.success,
        hollow: true,
      ),
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  /// All day numbers are epoch day numbers — see [epochDay]. Integers, so stepping
  /// through the grid is plain addition with no calendar arithmetic to get
  /// wrong.
  final int gridStartNumber;
  final int weeksToShow;
  final int todayNumber;
  final Set<int> workoutDayNumbers;
  final Set<int> deloadDayNumbers;
  final Color workoutColor;
  final Color emptyColor;
  final double cellSize;
  final double cellGap;

  _HeatmapPainter({
    required this.gridStartNumber,
    required this.weeksToShow,
    required this.todayNumber,
    required this.workoutDayNumbers,
    required this.deloadDayNumbers,
    required this.workoutColor,
    required this.emptyColor,
    required this.cellSize,
    required this.cellGap,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    // Scaled with the cell so the widget's smaller grid keeps the same
    // corner-to-edge proportion as the dashboard's.
    final radius = Radius.circular(cellSize / 4);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = cellSize / 6
      ..color = workoutColor;
    for (var week = 0; week < weeksToShow; week++) {
      for (var weekday = 0; weekday < 7; weekday++) {
        final dayNumber = gridStartNumber + week * 7 + weekday;
        if (dayNumber > todayNumber) continue; // future days stay blank

        final deload = deloadDayNumbers.contains(dayNumber);
        paint.color = workoutDayNumbers.contains(dayNumber) && !deload
            ? workoutColor
            : emptyColor;
        final rect = Rect.fromLTWH(
          week * (cellSize + cellGap),
          weekday * (cellSize + cellGap),
          cellSize,
          cellSize,
        );
        canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), paint);
        if (deload) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, radius).deflate(cellSize / 12),
            ring,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeatmapPainter oldDelegate) {
    return oldDelegate.gridStartNumber != gridStartNumber ||
        oldDelegate.weeksToShow != weeksToShow ||
        oldDelegate.todayNumber != todayNumber ||
        oldDelegate.workoutColor != workoutColor ||
        oldDelegate.emptyColor != emptyColor ||
        oldDelegate.cellSize != cellSize ||
        oldDelegate.cellGap != cellGap ||
        !setEquals(oldDelegate.workoutDayNumbers, workoutDayNumbers) ||
        !setEquals(oldDelegate.deloadDayNumbers, deloadDayNumbers);
  }
}
