import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/data_labels.dart';
import '../../l10n/l10n_format.dart';
import '../../l10n/load_format.dart';
import '../../metrics/key_lifts.dart';
import '../../models/exercise.dart';
import '../../providers/exercise_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/numeric_text_styles.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../utils/exercise_search.dart';
import '../../utils/weight_format.dart';
import '../../widgets/app_sheet.dart';
import 'analytics_common.dart';

/// Top card on Progress → Analytics (Plan 13 A6, roadmap P4-M6): compares up
/// to 6 key lifts across two 21-day windows over 3, 6, or 12 months.
///
/// Each lift is shown strictly in its own terms — never averaged across lifts
/// and never ranked. Switching between unlocked periods is pure in-memory Dart.
class KeyLiftsCard extends StatefulWidget {
  const KeyLiftsCard({
    super.key,
    required this.report,
    required this.weightUnit,
    required this.pinnedIds,
    required this.onOpenExercise,
    required this.onSavePins,
  });

  final KeyLiftsReport report;
  final String weightUnit;
  final List<int> pinnedIds;
  final void Function(int exerciseId) onOpenExercise;
  final Future<void> Function(List<int> ids) onSavePins;

  @override
  State<KeyLiftsCard> createState() => _KeyLiftsCardState();
}

class _KeyLiftsCardState extends State<KeyLiftsCard> {
  KeyLiftPeriod? _selectedPeriod;

  KeyLiftPeriod? _resolvedPeriod() {
    final chosen = _selectedPeriod;
    if (chosen != null && widget.report.availabilityOf(chosen).available) {
      return chosen;
    }
    return widget.report.defaultPeriod;
  }

  Future<void> _openPinSheet() async {
    final picked = await showAppSheet<List<int>>(
      context: context,
      builder: (_) => _KeyLiftsPinSheet(initialPinnedIds: widget.pinnedIds),
    );
    if (picked == null || !mounted) return;
    await widget.onSavePins(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final report = widget.report;
    final hasLibrary = context.select<ExerciseProvider?, bool>(
      (p) => p?.activeExercises.isNotEmpty ?? false,
    );
    final activePeriod = _resolvedPeriod();
    final lockedPeriods = [
      for (final p in KeyLiftPeriod.values)
        if (!report.availabilityOf(p).available &&
            report.availabilityOf(p).opensOn != null)
          report.availabilityOf(p),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.analyticsKeyLifts,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        report.isPinned
                            ? l10n.analyticsKeyLiftsSubtitlePinned
                            : l10n.analyticsKeyLiftsSubtitleAuto,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasLibrary)
                  IconButton(
                    icon: Icon(
                      report.isPinned
                          ? Icons.push_pin
                          : Icons.push_pin_outlined,
                      size: 20,
                    ),
                    tooltip: l10n.analyticsKeyLiftsChoose,
                    onPressed: _openPinSheet,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (report.firstWorkoutDate == null && report.isEmpty)
              EmptySection(message: l10n.analyticsKeyLiftsEmpty)
            else ...[
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final period in KeyLiftPeriod.values)
                    _buildPeriodChip(
                      l10n: l10n,
                      availability: report.availabilityOf(period),
                      selected: activePeriod == period,
                    ),
                ],
              ),
              if (lockedPeriods.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  [
                    for (final avail in lockedPeriods)
                      l10n.analyticsKeyLiftsOpensOn(
                        avail.period.months,
                        L10nFormat.dayMonthYear(avail.opensOn!),
                      ),
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              if (activePeriod == null)
                EmptySection(
                  message: report
                              .availabilityOf(KeyLiftPeriod.threeMonths)
                              .opensOn !=
                          null
                      ? l10n.analyticsKeyLiftsNoPeriodYet(
                          L10nFormat.dayMonthYear(
                            report
                                .availabilityOf(KeyLiftPeriod.threeMonths)
                                .opensOn!,
                          ),
                        )
                      : l10n.analyticsKeyLiftsEmpty,
                )
              else if (report.comparisonsFor(activePeriod).isEmpty)
                EmptySection(message: l10n.analyticsKeyLiftsEmpty)
              else ...[
                for (final (i, comparison) in report
                    .comparisonsFor(activePeriod)
                    .indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _KeyLiftRow(
                    comparison: comparison,
                    availability: report.availabilityOf(activePeriod),
                    weightUnit: widget.weightUnit,
                    onTap: () => widget.onOpenExercise(comparison.exercise.id),
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodChip({
    required AppLocalizations l10n,
    required KeyLiftPeriodAvailability availability,
    required bool selected,
  }) {
    final label = l10n.analyticsKeyLiftsPeriodMonths(availability.period.months);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: availability.available
          ? (_) => setState(() => _selectedPeriod = availability.period)
          : null,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _KeyLiftRow extends StatelessWidget {
  const _KeyLiftRow({
    required this.comparison,
    required this.availability,
    required this.weightUnit,
    required this.onTap,
  });

  final KeyLiftComparison comparison;
  final KeyLiftPeriodAvailability availability;
  final String weightUnit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final success = context.semanticColors.success;

    // Better or worse, unless the numbers may not mean the same.
    final Color directionColor = switch (comparison.delta?.direction) {
      KeyLiftDirection.up when !comparison.jumped => success,
      KeyLiftDirection.down when !comparison.jumped => scheme.error,
      _ => scheme.onSurfaceVariant,
    };

    final primaryText = _primaryLine(l10n);
    final secondaryText = _secondaryLine(l10n);
    final deltaBadge = _deltaWidget(
      context,
      l10n: l10n,
      directionColor: directionColor,
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    comparison.exercise.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (comparison.sparkline.isNotEmpty) ...[
                  const SizedBox(width: AppSpacing.sm),
                  _KeyLiftSparkline(
                    points: comparison.sparkline,
                    availability: availability,
                    color: directionColor,
                  ),
                ],
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (primaryText != null)
                  Text(
                    primaryText,
                    style: NumericTextStyles.body(color: scheme.onSurface),
                  ),
                deltaBadge,
              ],
            ),
            if (secondaryText != null) ...[
              const SizedBox(height: 2),
              Text(
                secondaryText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (comparison.jumped) ...[
              const SizedBox(height: 2),
              Text(
                l10n.analyticsKeyLiftsJumped,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static const String _dash = '—';

  /// Each value stays on one line: a long pair breaks at the arrow.
  String _thenToNow(AppLocalizations l10n, String then, String now) =>
      l10n.analyticsKeyLiftsThenToNow(
        then.replaceAll(' ', '\u00a0'),
        now.replaceAll(' ', '\u00a0'),
      );

  bool get _hasEnoughThen => comparison.thenSessions >= keyLiftMinSessions;
  bool get _hasEnoughNow => comparison.nowSessions >= keyLiftMinSessions;

  String _formatReps(AppLocalizations l10n, int reps) =>
      comparison.exercise.repsBothSides
          ? l10n.analyticsKeyLiftsRepsPerSide(reps)
          : '$reps';

  String _formatSet(
    AppLocalizations l10n,
    KeyLiftWindowBest best,
    LoadType type,
  ) {
    final load = formatLoad(
      best.weightKg ?? 0,
      unit: weightUnit,
      type: type,
      l10n: l10n,
    );
    return l10n.analyticsKeyLiftsSetValue(load, _formatReps(l10n, best.reps));
  }

  String _formatRepsOnly(AppLocalizations l10n, int reps) =>
      comparison.exercise.repsBothSides
          ? l10n.analyticsKeyLiftsRepsPerSide(reps)
          : l10n.analyticsKeyLiftsRepsOnlyValue(reps);

  String? _primaryLine(AppLocalizations l10n) {
    if (comparison.status == KeyLiftStatus.notEnoughBoth ||
        comparison.status == KeyLiftStatus.loggingChanged) {
      return null;
    }
    final thenBest = _hasEnoughThen ? comparison.thenBest : null;
    final nowBest = _hasEnoughNow ? comparison.nowBest : null;
    if (thenBest == null && nowBest == null) return null;

    switch (comparison.measure) {
      case KeyLiftMeasure.e1rmAndWeight:
        final thenStr = thenBest?.e1rmKg == null
            ? _dash
            : formatWeight(thenBest!.e1rmKg!, unit: weightUnit);
        final nowStr = nowBest?.e1rmKg == null
            ? _dash
            : formatWeight(nowBest!.e1rmKg!, unit: weightUnit);
        return l10n.analyticsKeyLiftsE1rmLabel(
          _thenToNow(l10n, thenStr, nowStr),
        );

      case KeyLiftMeasure.bestSetOnly:
        final thenStr = thenBest == null
            ? _dash
            : _formatSet(l10n, thenBest, LoadType.external);
        final nowStr = nowBest == null
            ? _dash
            : _formatSet(l10n, nowBest, LoadType.external);
        return _thenToNow(l10n, thenStr, nowStr);

      case KeyLiftMeasure.bodyweight:
        final thenStr = thenBest == null
            ? _dash
            : _formatSet(l10n, thenBest, LoadType.bodyweight);
        final nowStr = nowBest == null
            ? _dash
            : _formatSet(l10n, nowBest, LoadType.bodyweight);
        return _thenToNow(l10n, thenStr, nowStr);

      case KeyLiftMeasure.assisted:
        final thenStr = thenBest == null
            ? _dash
            : _formatSet(l10n, thenBest, LoadType.assisted);
        final nowStr = nowBest == null
            ? _dash
            : _formatSet(l10n, nowBest, LoadType.assisted);
        return _thenToNow(l10n, thenStr, nowStr);

      case KeyLiftMeasure.repsOnly:
        final thenStr = thenBest == null
            ? _dash
            : _formatRepsOnly(l10n, thenBest.mostReps);
        final nowStr = nowBest == null
            ? _dash
            : _formatRepsOnly(l10n, nowBest.mostReps);
        return _thenToNow(l10n, thenStr, nowStr);
    }
  }

  String? _secondaryLine(AppLocalizations l10n) {
    if (comparison.status == KeyLiftStatus.notEnoughBoth ||
        comparison.status == KeyLiftStatus.loggingChanged) {
      return null;
    }
    final thenBest = _hasEnoughThen ? comparison.thenBest : null;
    final nowBest = _hasEnoughNow ? comparison.nowBest : null;
    if (thenBest == null && nowBest == null) return null;

    if (comparison.measure == KeyLiftMeasure.e1rmAndWeight) {
      final thenStr = thenBest?.weightKg == null
          ? _dash
          : _formatSet(l10n, thenBest!, LoadType.external);
      final nowStr = nowBest?.weightKg == null
          ? _dash
          : _formatSet(l10n, nowBest!, LoadType.external);
      return l10n.analyticsKeyLiftsBestLabel(
        _thenToNow(l10n, thenStr, nowStr),
      );
    }

    if (comparison.measure == KeyLiftMeasure.bodyweight) {
      final showMostReps =
          (thenBest != null && thenBest.mostReps > thenBest.reps) ||
          (nowBest != null && nowBest.mostReps > nowBest.reps);
      if (showMostReps) {
        final thenStr = thenBest == null
            ? _dash
            : _formatRepsOnly(l10n, thenBest.mostReps);
        final nowStr = nowBest == null
            ? _dash
            : _formatRepsOnly(l10n, nowBest.mostReps);
        return l10n.analyticsKeyLiftsMostRepsLabel(
          _thenToNow(l10n, thenStr, nowStr),
        );
      }
    }
    return null;
  }

  Widget _deltaWidget(
    BuildContext context, {
    required AppLocalizations l10n,
    required Color directionColor,
  }) {
    final theme = Theme.of(context);
    final mutedStyle = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    switch (comparison.status) {
      case KeyLiftStatus.notEnoughThen:
        return Text(l10n.analyticsKeyLiftsNotEnoughThen, style: mutedStyle);
      case KeyLiftStatus.notEnoughNow:
        return Text(l10n.analyticsKeyLiftsNotEnoughNow, style: mutedStyle);
      case KeyLiftStatus.notEnoughBoth:
        return Text(l10n.analyticsKeyLiftsNotEnoughBoth, style: mutedStyle);
      case KeyLiftStatus.loggingChanged:
        return Text(l10n.analyticsKeyLiftsLoggingChanged, style: mutedStyle);
      case KeyLiftStatus.compared:
        final delta = comparison.delta!;
        final icon = switch (delta.direction) {
          KeyLiftDirection.up => Icons.arrow_upward,
          KeyLiftDirection.down => Icons.arrow_downward,
          KeyLiftDirection.flat => Icons.remove,
        };
        final label = _deltaLabel(l10n, delta);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: directionColor),
            const SizedBox(width: 2),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: directionColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        );
    }
  }

  String _deltaLabel(AppLocalizations l10n, KeyLiftDelta delta) {
    if (delta.direction == KeyLiftDirection.flat) {
      return l10n.analyticsKeyLiftsSteady;
    }
    final bothSides = comparison.exercise.repsBothSides;
    String repsLabel(int diff) {
      final count = diff.abs();
      if (bothSides) {
        return diff > 0
            ? l10n.analyticsKeyLiftsRepsPerSideUp(count)
            : l10n.analyticsKeyLiftsRepsPerSideDown(count);
      }
      return diff > 0
          ? l10n.analyticsKeyLiftsRepsUp(count)
          : l10n.analyticsKeyLiftsRepsDown(count);
    }

    switch (comparison.measure) {
      case KeyLiftMeasure.e1rmAndWeight:
        final kg = delta.e1rmDeltaKg!;
        final weightText = formatWeight(kg.abs(), unit: weightUnit);
        final pct = delta.e1rmPercent;
        if (pct == null) {
          return kg > 0
              ? l10n.analyticsKeyLiftsWeightDeltaUp(weightText)
              : l10n.analyticsKeyLiftsWeightDeltaDown(weightText);
        }
        final pctText = formatDecimal((pct.abs() * 100).roundToDouble());
        return kg > 0
            ? l10n.analyticsKeyLiftsE1rmDeltaUp(weightText, pctText)
            : l10n.analyticsKeyLiftsE1rmDeltaDown(weightText, pctText);

      case KeyLiftMeasure.bestSetOnly:
      case KeyLiftMeasure.bodyweight:
        final w = delta.weightDeltaKg ?? 0;
        if (w.abs() >= 0.005) {
          final weightText = formatWeight(w.abs(), unit: weightUnit);
          return w > 0
              ? l10n.analyticsKeyLiftsWeightDeltaUp(weightText)
              : l10n.analyticsKeyLiftsWeightDeltaDown(weightText);
        }
        return repsLabel(delta.repsDelta ?? 0);

      case KeyLiftMeasure.assisted:
        final w = delta.weightDeltaKg ?? 0;
        if (w.abs() >= 0.005) {
          final weightText = formatWeight(w.abs(), unit: weightUnit);
          // Less assistance (w < 0) is improvement.
          return w < 0
              ? l10n.analyticsKeyLiftsLessAssist(weightText)
              : l10n.analyticsKeyLiftsMoreAssist(weightText);
        }
        return repsLabel(delta.repsDelta ?? 0);

      case KeyLiftMeasure.repsOnly:
        return repsLabel(delta.repsDelta ?? 0);
    }
  }
}

class _KeyLiftSparkline extends StatelessWidget {
  const _KeyLiftSparkline({
    required this.points,
    required this.availability,
    required this.color,
  });

  final List<KeyLiftSparkPoint> points;
  final KeyLiftPeriodAvailability availability;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 56,
        height: 24,
        child: CustomPaint(
          painter: _SparklinePainter(
            points: points,
            minDay: epochDay(availability.thenStart),
            maxDay: epochDay(availability.nowEnd),
            color: color,
          ),
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter({
    required this.points,
    required this.minDay,
    required this.maxDay,
    required this.color,
  });

  final List<KeyLiftSparkPoint> points;
  final int minDay;
  final int maxDay;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const pad = 3.0;
    final drawW = math.max(1.0, size.width - pad * 2);
    final drawH = math.max(1.0, size.height - pad * 2);

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final startDay = math.min(minDay, points.first.day);
    final endDay = math.max(maxDay, points.last.day);
    final daySpan = math.max(1, endDay - startDay);

    if (points.length == 1) {
      final x = pad + ((points.first.day - startDay) / daySpan) * drawW;
      canvas.drawCircle(Offset(x, size.height / 2), 2.5, dotPaint);
      return;
    }

    var minVal = points.first.value;
    var maxVal = points.first.value;
    for (final p in points) {
      if (p.value < minVal) minVal = p.value;
      if (p.value > maxVal) maxVal = p.value;
    }
    final valSpan = maxVal - minVal;

    Offset toOffset(KeyLiftSparkPoint p) {
      final x = pad + ((p.day - startDay) / daySpan) * drawW;
      final yNorm = valSpan < 1e-6 ? 0.5 : (p.value - minVal) / valSpan;
      final y = pad + (1.0 - yNorm) * drawH;
      return Offset(x, y);
    }

    final path = Path();
    final first = toOffset(points.first);
    path.moveTo(first.dx, first.dy);
    Offset last = first;
    for (final p in points.skip(1)) {
      last = toOffset(p);
      path.lineTo(last.dx, last.dy);
    }
    canvas.drawPath(path, linePaint);
    canvas.drawCircle(first, 2.0, dotPaint);
    canvas.drawCircle(last, 2.5, dotPaint);
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.minDay != minDay ||
      oldDelegate.maxDay != maxDay ||
      oldDelegate.color != color;
}

class _KeyLiftsPinSheet extends StatefulWidget {
  const _KeyLiftsPinSheet({required this.initialPinnedIds});

  final List<int> initialPinnedIds;

  @override
  State<_KeyLiftsPinSheet> createState() => _KeyLiftsPinSheetState();
}

class _KeyLiftsPinSheetState extends State<_KeyLiftsPinSheet> {
  String _query = '';
  late final List<int> _selected = [...widget.initialPinnedIds];

  void _toggle(int id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else if (_selected.length < maxKeyLifts) {
        _selected.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final exerciseProvider = context.watch<ExerciseProvider>();

    final available = <Exercise>[
      for (final e in exerciseProvider.exercises)
        if (e.id != null &&
            (!e.isArchived || _selected.contains(e.id)) &&
            (e.isRepsBased || !e.isTimeBased))
          e,
    ];
    final searched = ExerciseProvider.sortFavoritesFirst(
      ExerciseSearch.search(
        _query,
        available,
        storedNames: storedNamesMatching(l10n, _query),
      ),
    );
    // Keep already-pinned lifts at the top when not searching so the user
    // sees and can unpin them right away.
    final results = _query.trim().isNotEmpty
        ? searched
        : [
            for (final id in _selected)
              ...searched.where((e) => e.id == id),
            for (final e in searched)
              if (!_selected.contains(e.id)) e,
          ];
    final atLimit = _selected.length >= maxKeyLifts;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.sm,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: SizedBox(
          height: math.max(
            260,
            math.min(
              MediaQuery.sizeOf(context).height * 0.72,
              MediaQuery.sizeOf(context).height -
                  MediaQuery.viewInsetsOf(context).bottom -
                  96,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.analyticsKeyLiftsChoose,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  Chip(
                    label: Text(
                      l10n.analyticsKeyLiftsSelectedCount(
                        _selected.length,
                        maxKeyLifts,
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.analyticsKeyLiftsChooseSubtitle(maxKeyLifts),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                decoration: InputDecoration(
                  labelText: l10n.pickerSearch,
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: Text(
                          l10n.pickerNoMatch,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final exercise = results[index];
                          final id = exercise.id!;
                          final checked = _selected.contains(id);
                          final enabled = checked || !atLimit;
                          return CheckboxListTile(
                            value: checked,
                            onChanged: enabled ? (_) => _toggle(id) : null,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(exercise.name),
                            subtitle: exercise.muscleGroups.isNotEmpty
                                ? Text(
                                    muscleGroupsLabel(
                                      l10n,
                                      exercise.muscleGroups.take(2),
                                      separator: ' • ',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  )
                                : null,
                          );
                        },
                      ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(const <int>[]),
                    child: Text(l10n.analyticsKeyLiftsUseAuto),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(_selected),
                    child: Text(l10n.commonSave),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
