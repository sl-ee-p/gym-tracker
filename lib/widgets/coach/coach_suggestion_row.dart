import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_models.dart';
import '../../coach/rest.dart';
import '../../l10n/app_localizations.dart';
import '../../models/exercise.dart';
import '../../models/exercise_set.dart';
import '../../providers/coach_provider.dart';
import '../../providers/rest_timer_controller.dart';
import '../../providers/user_provider.dart';
import '../../services/coach_service.dart';
import '../../theme/numeric_text_styles.dart';
import '../../utils/app_spacing.dart';
import '../../utils/plate_calculator.dart';
import '../../utils/warmup_generator.dart';
import '../../utils/weight_format.dart';
import '../rpe_picker_sheet.dart';
import 'coach_reset.dart';
import 'coach_text.dart';
import 'coach_why_sheet.dart';

/// The coach's suggestion inside the workout screen's set form.
///
/// Shows the target for the next working set; "Use" fills the form (the
/// only way the form is ever filled), "Not now" hides it for this workout,
/// and a stall shows a deload banner with "Start deload" / "Not now".
///
/// From the second working set on the target is live: the coach re-plans
/// it from the sets logged so far (docs/COACH.md § 10), with a one-line
/// reason, a suggested rest that starts the timer, and an RPE chip for the
/// set just logged. Before the first set a chip offers a warm-up for the
/// target, and a plate-loaded lift shows the plates per side.
class CoachSuggestionRow extends StatelessWidget {
  const CoachSuggestionRow({
    super.key,
    required this.exercise,
    required this.workoutId,
    required this.workingSets,
    required this.apply,
    this.onSetRpe,
    this.onWarmup,
    this.plannedSets,
    this.showRest = true,
  });

  final Exercise exercise;
  final int? workoutId;

  /// Non-warm-up sets already logged for this exercise in this workout, in
  /// logged order.
  final List<ExerciseSet> workingSets;

  /// Fills the set form with a weight in kilograms and a rep count.
  final void Function(double weightKg, int reps) apply;

  /// Saves a new RPE (null clears it) on a logged set. Without it, or with
  /// RPE logging off in Settings, there is no RPE chip.
  final Future<void> Function(ExerciseSet set, double? rpe)? onSetRpe;

  /// Opens the warm-up sheet for the target weight in kilograms. Without it
  /// there is no warm-up chip.
  final void Function(double weightKg)? onWarmup;

  /// The workout template's set count for this exercise (plan 4 T3).
  final int? plannedSets;

  /// Off for a workout logged after the fact: no rest to time.
  final bool showRest;

  int get workingSetsLogged => workingSets.length;

  @override
  Widget build(BuildContext context) {
    if (!CoachService.supports(exercise) || exercise.id == null) {
      return const SizedBox.shrink();
    }
    final coach = context.watch<CoachProvider>();
    if (!coach.enabled) return const SizedBox.shrink();
    final id = exercise.id!;
    // Today's readiness check-in may start the session a step lighter.
    final report = coach.sessionReportFor(exercise, workoutId);
    final s = report?.suggestion;
    if (report == null ||
        s == null ||
        report.status == CoachStatus.unsupported ||
        coach.isDismissed(workoutId, id)) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final text = CoachText.forReport(l10n, report);
    final deloadStarted = coach.isDeloadStarted(workoutId, id);
    final offerDeload =
        report.deload != null &&
        !deloadStarted &&
        !coach.isDeloadDeclined(workoutId, id) &&
        workingSetsLogged == 0;
    final target = _target(report, deloadStarted);
    final live = target.deload || workoutId == null
        ? null
        : coach.nextSetFor(
            exercise,
            today: [
              for (final set in workingSets)
                CoachSet(
                  weightKg: set.weight ?? 0,
                  reps: set.reps ?? 0,
                  rpe: set.rpe,
                ),
            ],
            rating: workingSetsLogged >= 1
                ? coach.ratingFor(workoutId!, id)
                : null,
            workoutId: workoutId,
            plannedSets: plannedSets,
          );
    final compound = isCompoundLift(
      name: exercise.name,
      muscleGroups: exercise.muscleGroups,
      plateLoaded: exercise.usesPlateCalculator,
    );
    final restSeconds = live == null
        ? null
        : suggestedRestSeconds(live.rest, compound: compound);
    final rpeEnabled = context.select<UserProvider, bool>((u) => u.rpeEnabled);
    final barKg = context.select<UserProvider, double>(
      (u) => u.barWeightFor(exercise),
    );
    final lastSet = workingSets.isEmpty ? null : workingSets.last;
    final plateLoaded = isPlateLoaded(exercise, report);
    final targetKg =
        live?.weightKg ??
        (report.unit == 'lbs' ? target.weight / coachLbsPerKg : target.weight);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (offerDeload) ...[
            _DeloadOffer(
              title: text.banner(report)!,
              body: text.deload(report.deload!),
              onStart: () => coach.startDeload(workoutId, id),
              onDecline: () => coach.declineDeload(workoutId, id),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          _TargetRow(
            label: target.deload
                ? l10n.coachRowDeload
                : live != null
                ? live.setsDone
                      ? l10n.coachRowSetOptional(live.setNumber)
                      : l10n.coachRowSet(live.setNumber)
                : workingSetsLogged == 0
                ? l10n.coachRowTopSet
                : l10n.coachRowSet(workingSetsLogged + 1),
            value: live != null
                ? text.nextSet(live)
                : l10n.coachWeightTimesReps(
                    text.weight(target.weight),
                    target.repsMin == target.repsMax
                        ? '${target.repsMin}'
                        : l10n.coachRepsRange(target.repsMin, target.repsMax),
                  ),
            plates: plateLoaded
                ? _plates(
                    l10n,
                    live?.weight ?? target.weight,
                    report.unit,
                    barKg,
                  )
                : null,
            reason: live != null
                ? text.setHeadline(live)
                : workingSetsLogged == 0 && !target.deload
                ? _todayLine(text, s)
                : null,
            deload: target.deload,
            useSemantics: live != null
                ? l10n.coachUseSemantics(text.weight(live.weight), live.repsMin)
                : l10n.coachUseSemantics(
                    text.weight(target.weight),
                    target.repsMin,
                  ),
            onUse: () => live != null
                ? apply(live.weightKg, live.repsMin)
                : apply(targetKg, target.repsMin),
            onWhy: () => showCoachWhySheet(
              context,
              report: report,
              plateLoaded: plateLoaded,
              confidence: coach.confidenceFor(exercise, workoutId: workoutId),
              live: live,
              restSeconds: restSeconds,
              onReset: () => confirmCoachReset(
                context,
                exerciseId: id,
                exerciseName: exercise.name,
              ),
            ),
            onDismiss: () => coach.dismiss(workoutId, id),
            extras: [
              if (onWarmup != null &&
                  workingSetsLogged == 0 &&
                  !target.deload &&
                  // Nothing to warm up with below an empty bar.
                  generateWarmups(
                    workingWeight: target.weight,
                    barWeight: PlateDefaults.barWeightIn(report.unit, barKg),
                    unit: report.unit,
                    usesPlates: plateLoaded,
                  ).isNotEmpty)
                ActionChip(
                  avatar: const Icon(Icons.whatshot_outlined, size: 18),
                  label: Text(l10n.coachWarmupChip),
                  onPressed: () => onWarmup!(targetKg),
                ),
              if (showRest && restSeconds != null)
                _RestChip(seconds: restSeconds),
              if (rpeEnabled && onSetRpe != null && lastSet != null)
                _RpeChip(
                  setNumber: workingSetsLogged,
                  rpe: lastSet.rpe,
                  onPicked: (rpe) => onSetRpe!(lastSet, rpe),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// What today changed in the plan: the check-in, the sets done before.
  static String? _todayLine(CoachText text, CoachSuggestion s) {
    final reasons = [
      ?CoachText.readinessReason(s),
      ...s.reasons.where(CoachText.isContextShift),
    ];
    return reasons.isEmpty ? null : reasons.map(text.reason).join('\n');
  }

  /// "25 + 10 + 1.25 per side" for [weight] in [unit], or null when the
  /// plates can't make it.
  static String? _plates(
    AppLocalizations l10n,
    double weight,
    String unit,
    double barKg,
  ) {
    final plates = PlateCalculator.calculate(
      targetWeight: weight,
      barWeight: PlateDefaults.barWeightIn(unit, barKg),
      availablePlates: PlateDefaults.platesFor(unit),
    );
    if (!plates.isExact) return null;
    if (plates.platesPerSide.isEmpty) return l10n.coachPlatesEmptyBar;
    return l10n.coachPlatesPerSide(
      [
        for (final MapEntry(key: plate, value: count) in plates.platesPerSide)
          count == 1
              ? formatDecimal(plate)
              : '$count × ${formatDecimal(plate)}',
      ].join(' + '),
    );
  }

  ({double weight, int repsMin, int repsMax, bool deload}) _target(
    CoachReport report,
    bool deloadStarted,
  ) {
    final d = report.deload;
    if (deloadStarted && d != null) {
      return (weight: d.weight, repsMin: d.reps, repsMax: d.reps, deload: true);
    }
    final s = report.suggestion!;
    final deload = s.action == CoachAction.deload;
    if (workingSetsLogged == 1 && s.secondSetReps != null) {
      return (
        weight: s.weight,
        repsMin: s.secondSetReps!,
        repsMax: s.secondSetReps!,
        deload: deload,
      );
    }
    return (
      weight: s.weight,
      repsMin: s.repsMin,
      repsMax: s.repsMax,
      deload: deload,
    );
  }
}

class _TargetRow extends StatelessWidget {
  const _TargetRow({
    required this.label,
    required this.value,
    this.plates,
    this.reason,
    this.extras = const [],
    required this.deload,
    required this.useSemantics,
    required this.onUse,
    required this.onWhy,
    required this.onDismiss,
  });

  final String label;
  final String value;

  /// The plates on each side, for a plate-loaded lift.
  final String? plates;

  /// The live set's one-line reason.
  final String? reason;

  /// Chips under the target (warm-up, suggested rest, RPE).
  final List<Widget> extras;
  final bool deload;
  final String useSemantics;
  final VoidCallback onUse;
  final VoidCallback onWhy;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final bg = deload ? scheme.tertiaryContainer : scheme.surfaceContainerHigh;
    final fg = deload ? scheme.onTertiaryContainer : scheme.primary;
    final muted = deload ? scheme.onTertiaryContainer : scheme.onSurfaceVariant;
    // On the tinted deload row the text buttons take the banner's colour.
    final textStyle = deload
        ? TextButton.styleFrom(foregroundColor: scheme.onTertiaryContainer)
        : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  deload ? Icons.battery_charging_full : Icons.auto_graph,
                  size: 18,
                  color: fg,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                // Animates to each new target as sets are logged.
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: AlignmentDirectional.topStart,
                    children: [...previous, ?current],
                  ),
                  child: Column(
                    key: ValueKey('$label|$value|$reason'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(value, style: NumericTextStyles.body(color: fg)),
                      if (plates != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          plates!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                      ],
                      if (reason != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          reason!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (extras.isNotEmpty)
            Padding(
              // Lined up with the text, past the icon.
              padding: const EdgeInsetsDirectional.only(
                start: 18 + AppSpacing.sm,
                top: AppSpacing.sm,
              ),
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: extras,
              ),
            ),
          // Actions on their own line so they never squeeze the target at
          // large font sizes.
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              children: [
                TextButton(
                  onPressed: onWhy,
                  style: textStyle,
                  child: Text(l10n.coachWhy),
                ),
                TextButton(
                  onPressed: onDismiss,
                  style: textStyle,
                  child: Text(l10n.coachNotNow),
                ),
                FilledButton.tonal(
                  onPressed: onUse,
                  child: Text(
                    l10n.coachUse,
                    // Says what it fills, not just "Use".
                    semanticsLabel: useSemantics,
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

/// The suggested rest; a tap starts the rest timer with it, without
/// changing the duration the timer's own picker remembers.
class _RestChip extends StatelessWidget {
  const _RestChip({required this.seconds});

  final int seconds;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final time = CoachText.restTime(seconds);
    // Null without a timer above (widget tests): the chip is then inert.
    final busy = context.select<RestTimerController?, bool?>(
      (t) => t == null ? null : t.isRunning || t.isPaused,
    );
    // Disabled while resting, but the suggested time still matters: the
    // default 38% label was about 2.3:1, so a filled chip with a muted label
    // (plan 1, V2.4).
    final enabled = busy == false;
    final scheme = Theme.of(context).colorScheme;
    final muted = enabled ? null : scheme.onSurfaceVariant;
    return ActionChip(
      avatar: Icon(Icons.timer_outlined, size: 18, color: muted),
      label: Text(
        l10n.coachRestButton(time),
        semanticsLabel: l10n.coachRestSemantics(time),
        style: muted == null ? null : TextStyle(color: muted),
      ),
      disabledColor: scheme.surfaceContainerHighest,
      onPressed: enabled
          ? () {
              FocusManager.instance.primaryFocus?.unfocus();
              context.read<RestTimerController>().start(
                Duration(seconds: seconds),
                remember: false,
              );
            }
          : null,
    );
  }
}

/// The RPE of the set just logged: one tap opens the RPE picker.
class _RpeChip extends StatelessWidget {
  const _RpeChip({
    required this.setNumber,
    required this.rpe,
    required this.onPicked,
  });

  final int setNumber;
  final double? rpe;
  final ValueChanged<double?> onPicked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ActionChip(
      avatar: const Icon(Icons.speed, size: 18),
      label: Text(
        rpe == null
            ? l10n.coachRpeChip(setNumber)
            : l10n.coachRpeChipValue(setNumber, formatRpe(rpe!)),
      ),
      onPressed: () async {
        // Otherwise closing the sheet re-focuses the last field and the
        // keyboard pops up over the row.
        FocusManager.instance.primaryFocus?.unfocus();
        final choice = await showRpePicker(context, current: rpe);
        if (choice != null) onPicked(choice.rpe);
      },
    );
  }
}

/// "How did 92.5 kg × 6–8 feel?" with Too easy / About right / Too hard,
/// collapsing to a one-line "Noted" with Change once answered.
/// Once a working set is in, asks how the top-set suggestion felt. It sits
/// under the set form's buttons: above the fields it pushed them, and Add
/// Set, off the screen (roadmap P4-M1).
class CoachRatingRow extends StatelessWidget {
  const CoachRatingRow({
    super.key,
    required this.exercise,
    required this.workoutId,
    required this.workingSetsLogged,
  });

  final Exercise exercise;
  final int? workoutId;
  final int workingSetsLogged;

  @override
  Widget build(BuildContext context) {
    final id = exercise.id;
    final workoutId = this.workoutId;
    if (id == null ||
        workoutId == null ||
        workingSetsLogged == 0 ||
        !CoachService.supports(exercise)) {
      return const SizedBox.shrink();
    }
    final coach = context.watch<CoachProvider>();
    final report = coach.enabled
        ? coach.sessionReportFor(exercise, workoutId)
        : null;
    final s = report?.suggestion;
    // Deloads are meant to feel easy, so they are never rated.
    if (report == null ||
        s == null ||
        report.status == CoachStatus.unsupported ||
        coach.isDismissed(workoutId, id) ||
        s.action == CoachAction.deload ||
        (report.deload != null && coach.isDeloadStarted(workoutId, id))) {
      return const SizedBox.shrink();
    }
    final text = CoachText.forReport(AppLocalizations.of(context), report);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: SizedBox(
        width: double.infinity,
        child: _RatingPrompt(
          target: text.suggestion(s),
          rating: coach.ratingFor(workoutId, id),
          changing: coach.isChangingRating(workoutId, id),
          onRate: (rating) => coach.rate(workoutId, id, s, rating),
          onChange: () => coach.changeRating(workoutId, id),
        ),
      ),
    );
  }
}

class _RatingPrompt extends StatelessWidget {
  const _RatingPrompt({
    required this.target,
    required this.rating,
    required this.changing,
    required this.onRate,
    required this.onChange,
  });

  final String target;
  final CoachRating? rating;
  final bool changing;
  final ValueChanged<CoachRating> onRate;
  final VoidCallback onChange;

  static String label(AppLocalizations l10n, CoachRating r) => switch (r) {
    CoachRating.tooEasy => l10n.coachRateTooEasy,
    CoachRating.right => l10n.coachRateRight,
    CoachRating.tooHard => l10n.coachRateTooHard,
  };

  /// [label] inside a sentence: lower case where the language wants it.
  static String inlineLabel(AppLocalizations l10n, CoachRating r) =>
      switch (r) {
        CoachRating.tooEasy => l10n.coachRateTooEasyInline,
        CoachRating.right => l10n.coachRateRightInline,
        CoachRating.tooHard => l10n.coachRateTooHardInline,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final muted = scheme.onSurfaceVariant;
    final answered = rating != null && !changing;

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        answered ? AppSpacing.xs : AppSpacing.md,
        AppSpacing.sm,
        answered ? AppSpacing.xs : AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: answered
          ? Row(
              children: [
                Icon(Icons.check_circle_outline, size: 18, color: muted),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.coachRatedNoted(inlineLabel(l10n, rating!)),
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ),
                TextButton(
                  onPressed: onChange,
                  child: Text(l10n.coachRateChange),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.coachRateQuestion(target),
                  style: theme.textTheme.labelLarge?.copyWith(color: muted),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final r in [
                      CoachRating.tooEasy,
                      CoachRating.right,
                      CoachRating.tooHard,
                    ])
                      Semantics(
                        label: l10n.coachRateSemantics(
                          target,
                          inlineLabel(l10n, r),
                        ),
                        excludeSemantics: true,
                        button: true,
                        selected: r == rating,
                        onTap: () => onRate(r),
                        child: ChoiceChip(
                          label: Text(label(l10n, r)),
                          selected: r == rating,
                          // Narrow enough for all three to share a line.
                          labelPadding: EdgeInsets.zero,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                          ),
                          onSelected: (_) => onRate(r),
                        ),
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _DeloadOffer extends StatelessWidget {
  const _DeloadOffer({
    required this.title,
    required this.body,
    required this.onStart,
    required this.onDecline,
  });

  final String title;
  final String body;
  final VoidCallback onStart;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final fg = scheme.onTertiaryContainer;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.pause_circle_outline, size: 18, color: fg),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(color: fg),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      body,
                      style: theme.textTheme.bodySmall?.copyWith(color: fg),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.xs,
              children: [
                TextButton(
                  onPressed: onDecline,
                  style: TextButton.styleFrom(foregroundColor: fg),
                  child: Text(l10n.coachNotNow),
                ),
                TextButton(
                  onPressed: onStart,
                  style: TextButton.styleFrom(foregroundColor: fg),
                  child: Text(l10n.coachStartDeload),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
