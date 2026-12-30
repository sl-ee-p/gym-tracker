import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/body_provider.dart';
import '../../providers/workout_provider.dart';
import '../../utils/app_spacing.dart';
import '../../widgets/body/body_state.dart';
import '../../widgets/start_workout.dart';
import '../workout_screen.dart';
import 'body_labels.dart';
import 'habits_card.dart';
import 'panel_parts.dart';
import 'score_sheet.dart';

/// Over the stage: today's workout on the left, the day's score on the right.
class TodayHeader extends StatelessWidget {
  const TodayHeader({super.key, required this.state});

  final BodyState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final workout = state.workout;
    final score = state.score;

    final (title, detail) = switch (workout) {
      _ when state.isRestDay => (l10n.bodyRestDay, null),
      null => (l10n.bodyNoWorkout, null),
      TodayWorkout(isDone: true) => (
        workout.title,
        l10n.bodySetsDone(workout.done),
      ),
      _ when score.setsLeft == 0 && workout.planned > 0 => (
        l10n.bodyAllDone,
        l10n.bodySetsDone(workout.performed),
      ),
      _ => (workout.title, l10n.bodySetsLeft(score.setsLeft)),
    };
    final under = [
      ?detail,
      if (state.activeWeeks > 0) l10n.bodyActiveWeeks(state.activeWeeks),
    ].join(' · ');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall,
              ),
              if (under.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  under,
                  maxLines: 2,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (!state.settings.hideDayScore) ...[
          const SizedBox(width: AppSpacing.md),
          Semantics(
            button: true,
            label: l10n.bodyScoreLabel(score.points),
            excludeSemantics: true,
            onTap: () => showScoreSheet(context),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: () => showScoreSheet(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: score.points.toDouble()),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => Text(
                      '${value.round()}',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontSize: 30,
                        height: 1,
                        color: scheme.secondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.bodyScoreOf,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Under the figure on Today: the workout's sets, the habits and how the
/// lifter feels, the last two of any day.
class TodayPanel extends StatefulWidget {
  const TodayPanel({super.key, required this.state});

  final BodyState state;

  @override
  State<TodayPanel> createState() => _TodayPanelState();
}

class _TodayPanelState extends State<TodayPanel> {
  /// Null is today, also past midnight.
  DateTime? _day;

  @override
  Widget build(BuildContext context) {
    final body = context.watch<BodyProvider>();
    final day = _day;
    if (day != null && !body.hasDiaryOf(day)) {
      unawaited(body.reachBack(day));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.md),
        _SetsCard(state: widget.state),
        const SizedBox(height: AppSpacing.lg),
        HabitsCard(
          state: widget.state,
          day: day,
          onDay: (to) => setState(() => _day = to),
        ),
        const SizedBox(height: AppSpacing.lg),
        _FeelCard(
          day: day,
          energy: day == null
              ? widget.state.habits.energy
              : body.habitsOn(day).energy,
        ),
      ],
    );
  }
}

class _FeelCard extends StatelessWidget {
  const _FeelCard({required this.energy, required this.day});

  final int? energy;

  /// Null is today.
  final DateTime? day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    return PanelCard(
      title: day == null
          ? l10n.bodyFeelTitle
          : l10n.bodyFeelTitleOn(dayLabel(l10n, day!)),
      trailing: Text(
        feelLabel(l10n, energy),
        style: theme.textTheme.titleSmall?.copyWith(
          color: energy == null ? scheme.onSurfaceVariant : scheme.secondary,
        ),
      ),
      children: [
        Slider(
          value: (energy ?? 3).toDouble(),
          min: 1,
          max: 5,
          divisions: 4,
          label: feelLabel(l10n, energy ?? 3),
          semanticFormatterCallback: (value) => feelLabel(l10n, value.round()),
          activeColor: energy == null ? scheme.outline : scheme.secondary,
          inactiveColor: scheme.surfaceContainerHighest,
          onChanged: (value) =>
              context.read<BodyProvider>().setEnergy(value.round(), day: day),
        ),
        // The plan it lightens is today's.
        if (day == null)
          PanelNote(
            energy != null && energy! <= 2
                ? l10n.bodyFeelLight
                : l10n.bodyFeelHint,
          ),
      ],
    );
  }
}

/// The workout's lifts with a mark per set: running, done, or next.
class _SetsCard extends StatelessWidget {
  const _SetsCard({required this.state});

  final BodyState state;

  Future<void> _go(BuildContext context) async {
    if (context.read<WorkoutProvider>().hasActiveWorkout) {
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const WorkoutScreen()));
      return;
    }
    final template = state.workout?.templateId;
    await startWorkoutWith(
      context,
      (workouts) => template == null
          ? workouts.startWorkout()
          : workouts.startWorkoutFromTemplate(template),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final workout = state.workout;
    final running = workout?.isRunning ?? false;
    final done = workout?.isDone ?? false;

    return PanelCard(
      title: running || done ? l10n.bodySetsTitle : l10n.bodySetsNext,
      trailing: workout == null || workout.planned == 0
          ? null
          : Text(
              workout.count(l10n, l10n.bodySetsOf),
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
      children: [
        if (state.isRestDay) ...[
          PanelNote(l10n.bodyRestDayBody),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (workout == null)
          PanelNote(l10n.bodyNoWorkoutBody)
        else
          for (final lift in workout.lifts) _LiftRow(lift: lift),
        if (!done) ...[
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: () => _go(context),
            icon: Icon(running ? Icons.play_arrow : Icons.add),
            label: Text(running ? l10n.coachNextContinue : l10n.coachNextStart),
          ),
        ],
      ],
    );
  }
}

class _LiftRow extends StatelessWidget {
  const _LiftRow({required this.lift});

  final TodayLift lift;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final marks = lift.done > lift.planned ? lift.done : lift.planned;
    return Semantics(
      label:
          '${lift.exercise.name}, ${l10n.bodySetsOf(lift.done, lift.planned)}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  lift.exercise.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              // Plates on a bar: as many as fit, the rest as a number.
              for (var i = 0; i < marks && i < 8; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.only(left: 4),
                  width: 9,
                  height: 24,
                  decoration: BoxDecoration(
                    color: i < lift.done
                        ? scheme.secondary
                        : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              if (marks > 8)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    '+${marks - 8}',
                    style: theme.textTheme.labelMedium,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
