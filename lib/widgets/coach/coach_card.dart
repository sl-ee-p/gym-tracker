import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_models.dart';
import '../../coach/confidence.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/load_format.dart';
import '../../models/exercise.dart';
import '../../providers/coach_provider.dart';
import '../../screens/weight_tracking_screen.dart';
import '../../services/coach_service.dart';
import '../../providers/user_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/numeric_text_styles.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import 'coach_goal_picker.dart';
import 'coach_sparkline.dart';
import 'coach_reset.dart';
import 'coach_text.dart';
import 'coach_why_sheet.dart';

/// The coach's summary for one exercise on the Exercise details screen:
/// status, 1RM (or best set) with its 4-week change, a sparkline, and the
/// next-session suggestion with a short reason. See docs/COACH.md.
class CoachCard extends StatelessWidget {
  const CoachCard({super.key, required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final coach = context.watch<CoachProvider>();
    if (!coach.enabled) return const SizedBox.shrink();
    final report = coach.reportFor(exercise);
    final confidence = report == null ? null : coach.confidenceFor(exercise);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: report == null
              ? const _LoadingBody()
              : _CoachBody(
                  report: report,
                  exercise: exercise,
                  confidence: confidence,
                ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({this.status, this.confidence});

  final CoachStatus? status;
  final ConfidenceLevel? confidence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final hasStatus =
        status != null &&
        status != CoachStatus.noData &&
        status != CoachStatus.unsupported;
    return Row(
      children: [
        Icon(Icons.auto_graph, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(l10n.coachTitle, style: theme.textTheme.titleMedium),
        ),
        if (hasStatus && confidence != null) ...[
          ConfidenceMark(
            level: confidence!,
            label: CoachText.of(context, 'kg').confidenceLevel(confidence!),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
        if (hasStatus) CoachStatusChip(status: status!),
      ],
    );
  }
}

/// How much history stands behind a suggestion: bars like a signal's, their
/// meaning on a long press and to a screen reader. Shared by [CoachCard] and
/// [LiftBoard].
class ConfidenceMark extends StatelessWidget {
  const ConfidenceMark({super.key, required this.level, required this.label});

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

/// Small pill with the coach's status, coloured by how good the news is.
/// [label] replaces the status name (the lift board's "Deload due").
class CoachStatusChip extends StatelessWidget {
  const CoachStatusChip({super.key, required this.status, this.label});

  final CoachStatus status;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final success = context.semanticColors.success;
    final (bg, fg) = switch (status) {
      CoachStatus.progressing => (success.withValues(alpha: 0.16), success),
      CoachStatus.stalled || CoachStatus.deloading => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      _ => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Text(
        label ?? CoachText.of(context, 'kg').status(status),
        style: theme.textTheme.labelMedium?.copyWith(color: fg),
      ),
    );
  }
}

class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Header(),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                block(90, 12),
                const SizedBox(height: AppSpacing.sm),
                block(120, 28),
              ],
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(child: block(double.infinity, 56)),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        block(double.infinity, 76),
      ],
    );
  }
}

class _CoachBody extends StatelessWidget {
  const _CoachBody({
    required this.report,
    required this.exercise,
    this.confidence,
  });

  final CoachReport report;
  final Exercise exercise;
  final Confidence? confidence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final text = CoachText.forReport(l10n, report);

    if (report.status == CoachStatus.unsupported ||
        report.status == CoachStatus.noData) {
      final unsupported = report.status == CoachStatus.unsupported;
      final needsBodyWeight =
          unsupported &&
          report.loadType != LoadType.external &&
          CoachService.supports(exercise);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Header(),
          const SizedBox(height: AppSpacing.md),
          if (!unsupported)
            Text(l10n.coachEmptyTitle, style: theme.textTheme.titleSmall),
          if (!unsupported) const SizedBox(height: AppSpacing.xs),
          Text(
            !unsupported
                ? l10n.coachEmptyBody
                : needsBodyWeight
                ? l10n.coachUnsupportedBodyWeight
                : l10n.coachUnsupported,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (needsBodyWeight) ...[
            const SizedBox(height: AppSpacing.md),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const WeightTrackingScreen(),
                ),
              ),
              icon: const Icon(Icons.monitor_weight),
              label: Text(l10n.progressLogWeight),
            ),
          ],
        ],
      );
    }

    final s = report.suggestion!;
    final baseline = report.status == CoachStatus.baseline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(status: report.status, confidence: confidence?.level),
        const SizedBox(height: AppSpacing.lg),
        if (baseline)
          _BaselineProgress(count: report.exposures)
        else
          _Headline(report: report, text: text),
        if (report.deload != null ||
            report.status == CoachStatus.deloading) ...[
          const SizedBox(height: AppSpacing.md),
          _DeloadBanner(report: report, text: text),
        ],
        const SizedBox(height: AppSpacing.md),
        _NextSession(suggestion: s, text: text, exercise: exercise),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: Text(
                coachRangeText(context, report.range),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: () => showCoachWhySheet(
                context,
                report: report,
                plateLoaded: isPlateLoaded(exercise, report),
                confidence: confidence,
                onReset: () => confirmCoachReset(
                  context,
                  exerciseId: exercise.id,
                  exerciseName: exercise.name,
                ),
              ),
              child: Text(l10n.coachWhy),
            ),
          ],
        ),
      ],
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline({required this.report, required this.text});

  final CoachReport report;
  final CoachText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = text.l10n;
    final unit = report.unit;
    final top = report.lastTopSet;
    final String label;
    final String value;
    if (report.showsOneRepMax && report.latestValueKg != null) {
      label = l10n.coachEstimatedOneRepMax;
      // An estimate: whole units only, so it doesn't read as measured.
      final whole = kgToUnit(report.latestValueKg!, unit).roundToDouble();
      value = '${formatDecimal(whole)} $unit';
    } else {
      label = l10n.coachLastTopSet;
      value = top == null
          ? '–'
          : l10n.coachWeightTimesReps(
              formatLoad(
                top.weightKg,
                unit: unit,
                type: report.loadType,
                l10n: l10n,
              ),
              '${top.reps}',
            );
    }

    final change = report.changePercent;
    final rounded = change == null ? 0 : (change * 100).round();
    final span = _span(l10n, report.changeDays);
    final success = context.semanticColors.success;
    final (color, icon, changeText) = change == null || rounded == 0
        ? (scheme.onSurfaceVariant, Icons.remove, l10n.coachChangeFlat(span))
        : rounded > 0
        ? (success, Icons.arrow_upward, l10n.coachChangeUp('$rounded', span))
        : (
            scheme.error,
            Icons.arrow_downward,
            l10n.coachChangeDown('${rounded.abs()}', span),
          );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: NumericTextStyles.title()),
              ),
              const SizedBox(height: 2),
              // Inline icon so it stays with the first word when large
              // font sizes wrap the line.
              Text.rich(
                TextSpan(
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 2),
                        child: Icon(icon, size: 14, color: color),
                      ),
                    ),
                    TextSpan(text: changeText),
                  ],
                ),
                style: theme.textTheme.labelSmall?.copyWith(color: color),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          flex: 4,
          child: SizedBox(
            height: 64,
            child: CoachSparkline(points: report.trend, unit: unit),
          ),
        ),
      ],
    );
  }
}

/// What the change really covers: four weeks when the lift is trained
/// weekly, less with a short history, more when it's trained rarely.
String _span(AppLocalizations l10n, int? days) => switch (days) {
  null => l10n.coachSpanWeeks(4),
  < 1 => l10n.coachSpanDays(1),
  < 21 => l10n.coachSpanDays(days),
  _ => l10n.coachSpanWeeks((days / 7).round()),
};

class _BaselineProgress extends StatelessWidget {
  const _BaselineProgress({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    const target = 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.coachBaselineTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            for (var i = 0; i < target; i++) ...[
              Container(
                width: 28,
                height: 6,
                decoration: BoxDecoration(
                  color: i < count
                      ? scheme.primary
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          l10n.coachBaselineBody(count, target),
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _DeloadBanner extends StatelessWidget {
  const _DeloadBanner({required this.report, required this.text});

  final CoachReport report;
  final CoachText text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final d = report.deload;
    final title = d != null
        ? text.banner(report)!
        : text.l10n.coachStatusDeloading;
    final body = d != null
        ? text.deload(d)
        : text.headlineReason(report.suggestion!) ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.battery_charging_full,
            size: 20,
            color: scheme.onTertiaryContainer,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onTertiaryContainer,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onTertiaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NextSession extends StatelessWidget {
  const _NextSession({
    required this.suggestion,
    required this.text,
    required this.exercise,
  });

  final CoachSuggestion suggestion;
  final CoachText text;
  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = text.l10n;
    final target = text.suggestion(suggestion);
    final reason = text.headlineReason(suggestion);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.coachNextSession,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            suggestion.action == CoachAction.deload
                ? target
                : text.atRpe(
                    target,
                    exercise,
                    rpeEnabled: context.select<UserProvider, bool>(
                      (u) => u.rpeEnabled,
                    ),
                  ),
            style: NumericTextStyles.title(color: scheme.primary),
          ),
          if (suggestion.secondSetReps != null)
            Text(
              l10n.coachSecondSet(suggestion.secondSetReps!),
              style: theme.textTheme.bodyMedium,
            ),
          if (reason != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(reason, style: theme.textTheme.bodySmall),
          ],
          if (suggestion.reasons.any(CoachText.isFeedback)) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Icon(Icons.tune, size: 14, color: scheme.primary),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    l10n.coachTunedToRatings,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
