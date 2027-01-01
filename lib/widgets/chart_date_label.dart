import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

/// A date under a line chart. The first and the last point sit on the chart's
/// edges, where a centred date would run over the card.
class ChartDateLabel extends StatelessWidget {
  const ChartDateLabel(this.text, {super.key, required this.meta});

  final String text;
  final TitleMeta meta;

  @override
  Widget build(BuildContext context) => SideTitleWidget(
    meta: meta,
    space: 6,
    fitInside: SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 0),
    child: Text(text, style: Theme.of(context).textTheme.labelSmall),
  );
}
