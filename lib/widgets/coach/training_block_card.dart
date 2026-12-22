import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_goal.dart';
import '../../coach/training_block.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/coach_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_spacing.dart';
import 'coach_goal_picker.dart';
import 'coach_today.dart';

/// The Coach tab's training block (docs/COACH.md § 15). While a block is
/// building: its week, a strip of its weeks with the deload week last, and
/// End block. With none: a short card with "Plan a block". Nothing while a
/// deload week runs (the deload planner shows it, the block's own included).
class TrainingBlockCard extends StatelessWidget {
  const TrainingBlockCard({super.key});

  @override
  Widget build(BuildContext context) {
    final today = CoachToday.of(context);
    if (today.deloadWeeks == null || today.activeDeloadWeek != null) {
      return const SizedBox.shrink();
    }
    final now = CoachToday.now();
    final block = today.trainingBlock;
    final Widget child;
    if (block != null && block.buildingAt(now)) {
      child = _Running(block: block, now: now);
    } else if (block != null && block.justFinishedAt(now)) {
      final summary = block.summarize(
        sessions: today.sessions ?? const [],
        records: today.records ?? const [],
      );
      child = _Completed(summary: summary);
    } else {
      child = const _Idle();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: child,
    );
  }
}

class _Completed extends StatelessWidget {
  const _Completed({required this.summary});

  final BlockSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.emoji_events_outlined, color: scheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.coachBlockDoneTitle(summary.weeks),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.coachBlockDoneSummary(
                summary.workouts,
                summary.workingSets,
                summary.records,
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => showTrainingBlockSheet(context),
                child: Text(l10n.coachBlockPlanNext),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Idle extends StatelessWidget {
  const _Idle();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.flag_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.coachBlockTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.coachBlockIdleBody,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => showTrainingBlockSheet(context),
                child: Text(l10n.coachBlockPlan),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Running extends StatelessWidget {
  const _Running({required this.block, required this.now});

  final TrainingBlock block;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final goal = context.select<CoachProvider, CoachGoal>((c) => c.goal);
    final week = block.weekAt(now)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.flag, color: scheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.coachBlockRunningTitle(
                      coachBlockName(l10n, goal),
                      week,
                      block.weeks,
                    ),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              _phaseLabel(l10n, block.phaseAt(now), goal),
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.coachBlockDeloadFrom(
                DateFormat.MMMEd(locale).format(block.deloadWeek.start),
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            BlockWeekStrip(weeks: block.weeks, current: week),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _confirmEnd(context),
                child: Text(l10n.coachBlockEnd),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmEnd(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final coach = context.read<CoachProvider>();
    final end = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.coachBlockEndTitle),
        content: Text(l10n.coachBlockEndBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.coachBlockEndConfirm),
          ),
        ],
      ),
    );
    if (end ?? false) await coach.endTrainingBlock(now: CoachToday.now());
  }

  static String _phaseLabel(
    AppLocalizations l10n,
    BlockPhase? phase,
    CoachGoal goal,
  ) => switch (phase) {
    BlockPhase.accumulation => l10n.coachBlockPhaseAccumulation,
    BlockPhase.peaking when goal == CoachGoal.strength =>
      l10n.coachBlockPhasePeakingStrength,
    BlockPhase.peaking when goal == CoachGoal.size =>
      l10n.coachBlockPhasePeakingSize,
    BlockPhase.peaking => l10n.coachBlockPhasePeaking,
    _ => l10n.coachBlockPhaseIntensification,
  };
}

/// The block's weeks as pills: done weeks tinted, the current one filled,
/// the deload week last and labelled.
class BlockWeekStrip extends StatelessWidget {
  const BlockWeekStrip({super.key, required this.weeks, this.current});

  final int weeks;

  /// 1-based; null before the block starts (the sheet's preview).
  final int? current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.coachBlockStripLabel,
      child: Row(
        children: [
          for (var w = 1; w <= weeks; w++)
            Expanded(
              flex: w == weeks ? 2 : 1,
              child: Builder(
                builder: (context) {
                  final deload = w == weeks;
                  final isCurrent = w == current;
                  final done = current != null && w < current!;
                  final bg = isCurrent
                      ? scheme.primary
                      : deload
                      ? scheme.tertiaryContainer
                      : done
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest;
                  final fg = isCurrent
                      ? scheme.onPrimary
                      : deload
                      ? scheme.onTertiaryContainer
                      : done
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant;
                  return Container(
                    height: 32,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      deload ? l10n.coachBlockDeloadPill : '$w',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(color: fg),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// "Plan a training block": goal, length, a preview, Start block. Saves the
/// goal if it changed, then starts the block today.
Future<void> showTrainingBlockSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _PlanSheet(),
  );
}

class _PlanSheet extends StatefulWidget {
  const _PlanSheet();

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  late CoachGoal _goal = context.read<UserProvider>().coachGoal;
  int _weeks = TrainingBlock.defaultWeeks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final preview = TrainingBlock.startingOn(CoachToday.now(), _weeks);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.coachBlockSheetTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.lg),
          Text(l10n.coachBlockGoalLabel, style: theme.textTheme.titleSmall),
          CoachGoalChoices(
            value: _goal,
            onChanged: (g) => setState(() => _goal = g),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(l10n.coachBlockLengthLabel, style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (final w in TrainingBlock.lengths)
                  ButtonSegment(value: w, label: Text(l10n.coachBlockWeeks(w))),
              ],
              selected: {_weeks},
              onSelectionChanged: (s) => setState(() => _weeks = s.single),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          BlockWeekStrip(weeks: _weeks),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.coachBlockSummary(
              _weeks - 1,
              _weeks,
              DateFormat.MMMEd(locale).format(preview.deloadWeek.start),
            ),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _start,
              child: Text(l10n.coachBlockStart),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _start() async {
    final user = context.read<UserProvider>();
    final coach = context.read<CoachProvider>();
    final navigator = Navigator.of(context);
    if (_goal != user.coachGoal) await user.updateCoachGoal(_goal);
    await coach.startTrainingBlock(_weeks, now: CoachToday.now());
    navigator.pop();
  }
}
