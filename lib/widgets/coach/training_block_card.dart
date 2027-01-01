import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_goal.dart';
import '../../coach/coach_models.dart';
import '../../coach/deload_week.dart';
import '../../coach/training_block.dart';
import '../../l10n/app_localizations.dart';
import '../../models/exercise.dart';
import '../../providers/coach_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_spacing.dart';
import 'coach_goal_picker.dart';
import 'coach_today.dart';
import '../app_sheet.dart';

/// The Coach tab's training block (docs/COACH.md § 15). While a block is
/// building: its week, a strip of its weeks with the deload week last, for a
/// linear one what this week and the next are, and End block. With none: a short card with "Plan a block". Nothing while a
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
    final child = block != null && block.buildingAt(now)
        ? _Running(
            block: block,
            now: now,
            lifts: block.linear ? _followers(context, today) : const [],
          )
        : _Idle(today: today);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: child,
    );
  }
}

/// The lifts a running linear block changes.
List<Exercise> _followers(BuildContext context, CoachToday today) {
  final coach = context.read<CoachProvider>();
  return [
    for (final e in today.trainedLifts.keys)
      if (coach.reportFor(e)?.range.blockWeek ?? false) e,
  ]..sort((a, b) => a.name.compareTo(b.name));
}

/// The main lifts a linear block started today would change, as
/// `CoachService` and the engine will have it (docs/COACH.md § 20): done for
/// 12 reps or fewer a side, and not with the body alone.
List<Exercise> _candidates(BuildContext context, CoachToday today) {
  final coach = context.read<CoachProvider>();
  final lifts = {for (final e in today.trainedLifts.keys) e.id!: e};
  bool follows(Exercise e) {
    final report = coach.reportFor(e);
    if (report == null ||
        report.suggestion == null ||
        report.status == CoachStatus.unsupported ||
        report.status == CoachStatus.baseline) {
      return false;
    }
    final bodyOnly =
        e.loadType == LoadType.bodyweight &&
        (report.lastTopSet?.weightKg ?? 0) < 1;
    return !bodyOnly && report.range.hi <= (report.range.bothSides ? 24 : 12);
  }

  return [
    for (final id in const DeloadWeekPlanner().mainLifts(
      today.sessions ?? const [],
      lifts.containsKey,
    ))
      if (follows(lifts[id]!)) lifts[id]!,
  ];
}

/// What a week of a linear block is, in words.
String linearWeekText(AppLocalizations l10n, LinearWeek week) => switch (week) {
  (easier: < 0, reps: _) => l10n.coachBlockWeekPeak,
  (easier: > 0, reps: _) => l10n.coachBlockWeekLight,
  (easier: _, reps: < 0) => l10n.coachBlockWeekHeavy,
  _ => l10n.coachBlockWeekUsual,
};

class _Idle extends StatelessWidget {
  const _Idle({required this.today});

  final CoachToday today;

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
                onPressed: () => showTrainingBlockSheet(
                  context,
                  linearLifts: _candidates(context, today),
                ),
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
  const _Running({required this.block, required this.now, required this.lifts});

  final TrainingBlock block;
  final DateTime now;

  /// What a linear block changes; empty for a steady one.
  final List<Exercise> lifts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final goal = context.select<CoachProvider, CoachGoal>((c) => c.goal);
    final week = block.weekAt(now)!;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final plan = block.linear ? LinearBlock.plan[block.weeks] : null;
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
            if (plan != null) ...[
              Text(
                l10n.coachBlockThisWeek(linearWeekText(l10n, plan[week - 1])),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              if (week < plan.length) ...[
                Text(
                  l10n.coachBlockNextWeek(linearWeekText(l10n, plan[week])),
                  style: muted,
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              if (lifts.isNotEmpty) ...[
                Text(
                  l10n.coachBlockLinearLifts(
                    lifts.map((e) => e.name).join(', '),
                  ),
                  style: muted,
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
            ],
            Text(
              l10n.coachBlockDeloadFrom(
                DateFormat.MMMEd(locale).format(block.deloadWeek.start),
              ),
              style: muted,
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
/// goal if it changed, then starts the block today. [linearLifts] are those
/// that linear weeks would change; without any they can't be chosen.
Future<void> showTrainingBlockSheet(
  BuildContext context, {
  List<Exercise> linearLifts = const [],
}) {
  return showAppSheet<void>(
    context: context,
    builder: (_) => _PlanSheet(linearLifts: linearLifts),
  );
}

class _PlanSheet extends StatefulWidget {
  const _PlanSheet({required this.linearLifts});

  final List<Exercise> linearLifts;

  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  late CoachGoal _goal = context.read<UserProvider>().coachGoal;
  int _weeks = TrainingBlock.defaultWeeks;
  bool _linear = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final preview = TrainingBlock.startingOn(CoachToday.now(), _weeks);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final deloadFrom = DateFormat.MMMEd(locale)
        .format(preview.deloadWeek.start);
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
          Text(l10n.coachBlockStyleLabel, style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(l10n.coachBlockStyleSteady),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(l10n.coachBlockStyleLinear),
                  enabled: widget.linearLifts.isNotEmpty,
                ),
              ],
              selected: {_linear},
              onSelectionChanged: (s) => setState(() => _linear = s.single),
            ),
          ),
          if (widget.linearLifts.isEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(l10n.coachBlockLinearNone, style: muted),
          ],
          const SizedBox(height: AppSpacing.md),
          BlockWeekStrip(weeks: _weeks),
          const SizedBox(height: AppSpacing.sm),
          if (_linear) ...[
            for (final (i, week) in LinearBlock.plan[_weeks]!.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text(
                  l10n.coachBlockWeekLine(i + 1, linearWeekText(l10n, week)),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            Text(
              l10n.coachBlockWeekLine(
                _weeks,
                l10n.coachBlockWeekDeload(deloadFrom),
              ),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              l10n.coachBlockLinearLifts(
                widget.linearLifts.map((e) => e.name).join(', '),
              ),
              style: muted,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(l10n.coachBlockLinearBody, style: muted),
            if (!context.read<CoachProvider>().didLinearBlock(
              CoachToday.now(),
            )) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.coachBlockLinearNew, style: muted),
            ],
          ] else
            Text(
              l10n.coachBlockSummary(_weeks - 1, _weeks, deloadFrom),
              style: muted,
            ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _isStarting ? null : _start,
              child: Text(l10n.coachBlockStart),
            ),
          ),
        ],
      ),
    );
  }

  bool _isStarting = false;

  Future<void> _start() async {
    setState(() => _isStarting = true);
    final user = context.read<UserProvider>();
    final coach = context.read<CoachProvider>();
    if (_goal != user.coachGoal) await user.updateCoachGoal(_goal);
    await coach.startTrainingBlock(
      _weeks,
      now: CoachToday.now(),
      linear: _linear,
    );
    // Dismissed meanwhile, there is only the page under it left to close.
    if (mounted) Navigator.of(context).pop();
  }
}
