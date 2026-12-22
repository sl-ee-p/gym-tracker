import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_models.dart';
import '../../coach/confidence.dart';
import '../../coach/today_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../models/exercise.dart';
import '../../providers/coach_provider.dart';
import '../../providers/exercise_provider.dart';
import '../../screens/exercise_details_screen.dart';
import '../../services/coach_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import 'coach_card.dart';
import 'coach_text.dart';

/// Every lift the coach can steer that was trained in the last 8 weeks,
/// what needs attention first ([TodayPlanner.boardRank]), then the most
/// recently trained. Tapping a row opens the exercise and its coach card.
class LiftBoard extends StatelessWidget {
  const LiftBoard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final coach = context.watch<CoachProvider>();
    final library = {
      for (final e in context.watch<ExerciseProvider>().activeExercises)
        if (e.id != null) e.id!: e,
    };
    final sessions = coach.recentSessions();

    final List<Widget> rows;
    if (sessions == null) {
      rows = [for (var i = 0; i < 3; i++) const _PlaceholderRow()];
    } else {
      final lastTrained = <int, DateTime>{};
      for (final s in sessions) {
        for (final id in s.exerciseIds) {
          final known = lastTrained[id];
          if (known == null || s.date.isAfter(known)) lastTrained[id] = s.date;
        }
      }
      final ranked = <(int, DateTime, Exercise, CoachReport)>[];
      var loading = 0;
      for (final entry in lastTrained.entries) {
        final exercise = library[entry.key];
        if (exercise == null || !CoachService.supports(exercise)) continue;
        final report = coach.reportFor(exercise);
        if (report == null) {
          loading++;
          continue;
        }
        final rank = TodayPlanner.boardRank(report);
        if (rank != null) ranked.add((rank, entry.value, exercise, report));
      }
      ranked.sort((a, b) {
        final byRank = a.$1.compareTo(b.$1);
        return byRank != 0 ? byRank : b.$2.compareTo(a.$2);
      });
      rows = [
        for (final (_, _, exercise, report) in ranked)
          _LiftRow(
            exercise: exercise,
            report: report,
            confidence: coach.confidenceFor(exercise)?.level,
          ),
        for (var i = 0; i < loading; i++) const _PlaceholderRow(),
      ];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.coachBoardTitle, style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l10n.coachBoardSubtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (rows.isEmpty)
          Text(
            l10n.coachBoardEmpty,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  rows[i],
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Fixed height, shared with [_PlaceholderRow], so loading rows don't jump.
const double _rowHeight = 72;

class _LiftRow extends StatelessWidget {
  const _LiftRow({
    required this.exercise,
    required this.report,
    this.confidence,
  });

  final Exercise exercise;
  final CoachReport report;
  final ConfidenceLevel? confidence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final text = CoachText.forReport(l10n, report);
    final rank = TodayPlanner.boardRank(report);
    final chipLabel = switch (rank) {
      0 => l10n.coachStatusDeloadDue,
      3 => l10n.coachStatusWelcomeBack,
      _ => null,
    };
    // The session target, as the card above and the workout row show it;
    // a due deload is the chip's news and the row's banner.
    final target = report.suggestion == null
        ? null
        : text.suggestion(report.suggestion!);

    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ExerciseDetailsScreen(exerciseId: exercise.id!),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _rowHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            exercise.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        // Up here, because the target below is short of
                        // room next to a long status.
                        if (target != null && confidence != null) ...[
                          const SizedBox(width: AppSpacing.xs),
                          _ConfidenceMark(
                            level: confidence!,
                            label: text.confidenceLevel(confidence!),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            target ?? '–',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        _Trend(report: report),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              CoachStatusChip(status: report.status, label: chipLabel),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// The 4-week change of the estimated 1RM (or the strength index), as on
/// the coach card but compact. Nothing while there's no trend yet.
class _Trend extends StatelessWidget {
  const _Trend({required this.report});

  final CoachReport report;

  @override
  Widget build(BuildContext context) {
    final change = report.changePercent;
    if (change == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final rounded = (change * 100).round();
    final percent = formatDecimal(rounded.abs().toDouble());
    final (color, icon, label) = rounded == 0
        ? (scheme.onSurfaceVariant, Icons.remove, '0%')
        : rounded > 0
        ? (
            context.semanticColors.success,
            Icons.arrow_upward,
            l10n.coachBoardChangeUp(percent),
          )
        : (
            scheme.error,
            Icons.arrow_downward,
            l10n.coachBoardChangeDown(percent),
          );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
        ),
      ],
    );
  }
}

/// How much history stands behind the target: bars like a signal's, their
/// meaning on a long press and to a screen reader.
class _ConfidenceMark extends StatelessWidget {
  const _ConfidenceMark({required this.level, required this.label});

  final ConfidenceLevel level;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Stack(
        children: [
          // The bars that are missing, or Low would be a dot.
          Icon(
            Icons.signal_cellular_alt,
            size: 16,
            color: color.withValues(alpha: 0.3),
          ),
          Icon(
            confidenceIcon(level),
            size: 16,
            color: color,
            semanticLabel: label,
          ),
        ],
      ),
    );
  }
}

class _PlaceholderRow extends StatelessWidget {
  const _PlaceholderRow();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget block(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
    );
    return SizedBox(
      height: _rowHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  block(140, 14),
                  const SizedBox(height: AppSpacing.sm),
                  block(100, 12),
                ],
              ),
            ),
            block(72, 24),
          ],
        ),
      ),
    );
  }
}
