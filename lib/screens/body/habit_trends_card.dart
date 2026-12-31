import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/habit_trends.dart';
import '../../l10n/app_localizations.dart';
import '../../models/daily_habits.dart';
import '../../models/habit_definition.dart';
import '../../providers/body_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../widgets/body/body_state.dart';
import 'body_labels.dart';
import 'habit_sheet.dart';
import 'panel_parts.dart';
import 'weight_note.dart';

/// Weeks back.
enum _Span {
  weeks5(5),
  weeks12(12),
  months6(26);

  const _Span(this.weeks);

  final int weeks;
}

/// Each habit's last week, and a line of the weeks before it; how the nights
/// went, and a word when two in a row were short.
class HabitTrendsCard extends StatefulWidget {
  const HabitTrendsCard({super.key, required this.state});

  final BodyState state;

  @override
  State<HabitTrendsCard> createState() => _HabitTrendsCardState();
}

class _HabitTrendsCardState extends State<HabitTrendsCard> {
  _Span _span = _Span.weeks5;

  @override
  void initState() {
    super.initState();
    // The training days against the rest days look back further than the
    // first span and its extra week.
    final needed = addDays(widget.state.now, -7 * TrainingSplit.weeks);
    final body = context.read<BodyProvider>();
    if (!body.hasDiaryOf(needed)) {
      body.reachBack(needed);
    }
  }

  Future<void> _show(_Span span) async {
    final body = context.read<BodyProvider>();
    // A week more: the first day's average looks back on it.
    await body.reachBack(addDays(widget.state.now, -7 * (span.weeks + 1)));
    if (mounted) setState(() => _span = span);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    final body = context.watch<BodyProvider>();
    final format = HabitFormat(context, state.settings);
    final today = epochDay(state.now);
    final from = today - 7 * _span.weeks + 1;
    DateTime date(int day) => addDays(state.now, day - today);

    double? hoursOn(int day) {
      final hours = body.habitsOn(date(day))[Habit.sleep];
      return hours > 0 ? hours : null;
    }

    final nights = SleepWeek.of(hoursOn, today: today);

    Widget habitRow(HabitDefinition habit) {
      final first = switch (body.firstDayOf(habit)) {
        final date? => epochDay(date),
        null => null,
      };
      // A tick is there or not: its week is a count of days, not an average
      // of the ones done.
      double? valueOn(int day) {
        final value = state.habitValue(habit, date(day));
        if (!habit.isCheck) return value > 0 ? value : null;
        // Before its first day it wasn't missed: it wasn't there.
        return first == null || day < first ? null : (value > 0 ? 7 : 0);
      }

      final averages = weeklyAverages(
        valueOn,
        from: from,
        to: today,
        atLeast: habit.isCheck ? 7 : 3,
      );
      final last = averages.lastOrNull;
      final isFresh = last != null && last.day >= today - 1;
      return _TrendRow(
        label: habit.label(l10n),
        value: !isFresh
            ? '–'
            : habit.isCheck
            ? l10n.habitDaysOf7(last.value.round())
            : format.full(habit, _short(last.value)),
        points: averages,
        from: from,
        to: today,
        target: habit.isCheck ? habit.weeklyTarget.toDouble() : habit.target,
        onTap: () => showHabitSheet(context, habit),
      );
    }

    final energy = weeklyAverages(
      (day) => body.habitsOn(date(day)).energy?.toDouble(),
      from: from,
      to: today,
    );

    final splits = [
      for (final habit in state.habitList)
        // Water asks for more on training days by itself.
        if (habit.core == Habit.sleep || habit.core == Habit.steps)
          if (TrainingSplit.of(
                (day) => switch (state.habitValue(habit, date(day))) {
                  final value when value > 0 => value,
                  _ => null,
                },
                trainedOn: (day) => state.trainedOn(date(day)),
                today: today,
              )
              case final split?)
            l10n.habitTrainingSplit(
              habit.label(l10n),
              format.full(habit, _short(split.training)),
              format.full(habit, _short(split.rest)),
            ),
    ];

    return PanelCard(
      title: l10n.habitTrends,
      children: [
        ChoiceChips<_Span>(
          choices: {
            _Span.weeks5: l10n.bodyRange5Weeks,
            _Span.weeks12: l10n.bodyRange12Weeks,
            _Span.months6: l10n.bodyRange6Months,
          },
          isSelected: (span) => span == _span,
          onTap: _show,
        ),
        PanelNote(l10n.habitTrendsHint),
        const SizedBox(height: AppSpacing.sm),
        for (final habit in state.habitList) habitRow(habit),
        if (energy.isNotEmpty)
          _TrendRow(
            label: l10n.readinessEnergy,
            value: energy.last.day >= today - 1
                ? l10n.bodyHabitProgress(formatTenth(energy.last.value), '5')
                : '–',
            points: energy,
            from: from,
            to: today,
            target: null,
            onTap: null,
          ),
        if (nights != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            l10n.sleepShortNights(nights.short, nights.nights),
            style: theme.textTheme.bodyMedium,
          ),
          if (nights.isWearing) ...[
            const SizedBox(height: AppSpacing.sm),
            _SleepBanner(text: l10n.sleepWearing(nights.inARow)),
          ],
        ],
        if (splits.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(l10n.habitTrainingTitle, style: theme.textTheme.titleSmall),
          for (final split in splits) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(split, style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: AppSpacing.xs),
          PanelNote(l10n.habitTrainingNote),
        ],
      ],
    );
  }

  /// Tens of steps, tenths of an hour.
  static double _short(double value) => value >= 1000
      ? (value / 10).roundToDouble() * 10
      : (value * 10).roundToDouble() / 10;
}

class _SleepBanner extends StatelessWidget {
  const _SleepBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.bedtime_outlined,
              size: 20,
              color: scheme.onSecondaryContainer,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSecondaryContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A habit's name and last week, with its line and the target dashed.
class _TrendRow extends StatelessWidget {
  const _TrendRow({
    required this.label,
    required this.value,
    required this.points,
    required this.from,
    required this.to,
    required this.target,
    required this.onTap,
  });

  final String label;
  final String value;
  final List<({int day, double value})> points;
  final int from;
  final int to;
  final double? target;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: onTap != null,
      label: '$label, $value',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(value, style: theme.textTheme.titleSmall),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              SizedBox(
                width: 150,
                height: 36,
                child: CustomPaint(
                  painter: _SparkPainter(
                    points: points,
                    from: from,
                    to: to,
                    target: target,
                    line: scheme.primary,
                    end: scheme.secondary,
                    dash: scheme.outlineVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  const _SparkPainter({
    required this.points,
    required this.from,
    required this.to,
    required this.target,
    required this.line,
    required this.end,
    required this.dash,
  });

  final List<({int day, double value})> points;
  final int from;
  final int to;
  final double? target;
  final Color line;
  final Color end;
  final Color dash;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    var low = target ?? points.first.value, high = low;
    for (final point in points) {
      if (point.value < low) low = point.value;
      if (point.value > high) high = point.value;
    }
    const inset = 4.0;
    final span = high - low;
    double x(int day) =>
        inset + (day - from) / (to - from) * (size.width - 2 * inset);
    double y(double value) => span == 0
        ? size.height / 2
        : size.height -
              inset -
              (value - low) / span * (size.height - 2 * inset);

    if (target case final target?) {
      final paint = Paint()
        ..color = dash
        ..strokeWidth = 1;
      for (var at = 0.0; at < size.width; at += 6) {
        canvas.drawLine(
          Offset(at, y(target)),
          Offset(at + 3, y(target)),
          paint,
        );
      }
    }
    final path = Path();
    int? before;
    for (final point in points) {
      final to = Offset(x(point.day), y(point.value));
      // Over a gap of weeks there is nothing to draw.
      if (before == null || point.day - before > 7) {
        path.moveTo(to.dx, to.dy);
      } else {
        path.lineTo(to.dx, to.dy);
      }
      before = point.day;
    }
    canvas
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = line,
      )
      ..drawCircle(
        Offset(x(points.last.day), y(points.last.value)),
        3.5,
        Paint()..color = end,
      );
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.points != points ||
      old.from != from ||
      old.target != target ||
      old.line != line ||
      old.end != end;
}
