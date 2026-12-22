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
/// set just logged.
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
    this.sameMuscleSets = 0,
    this.nextSupersetPartnerMuscles,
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

  /// Opens the warm-up generator pre-targeted to the suggested weight (kg).
  final Future<void> Function(double targetWeightKg)? onWarmup;

  /// The workout template's set count for this exercise (plan 4 T3).
  final int? plannedSets;

  /// Working sets logged earlier today for exercises sharing a muscle group.
  final int sameMuscleSets;

  /// Muscle groups of the next exercise in the superset round, when this
  /// exercise is NOT the last member of its superset.
  final List<String>? nextSupersetPartnerMuscles;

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
    // Today's readiness check-in or earlier same-muscle pre-fatigue may start
    // the session a step lighter.
    final report = coach.sessionReportFor(
      exercise,
      workoutId,
      sameMuscleSets: sameMuscleSets,
    );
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
            sameMuscleSets: sameMuscleSets,
          );
    final compound = isCompoundLift(
      name: exercise.name,
      muscleGroups: exercise.muscleGroups,
      plateLoaded: exercise.usesPlateCalculator,
    );
    final restSeconds = live == null
        ? null
        : nextSupersetPartnerMuscles != null
        ? supersetRestSeconds(
            live.rest,
            compound: compound,
            exerciseMuscles: exercise.muscleGroups,
            nextPartnerMuscles: nextSupersetPartnerMuscles!,
          )
        : suggestedRestSeconds(live.rest, compound: compound);
    final rpeEnabled = context.select<UserProvider, bool>((u) => u.rpeEnabled);
    final defaultBarKg = context.select<UserProvider, double>(
      (u) => u.defaultBarWeightKg,
    );
    final lastSet = workingSets.isEmpty ? null : workingSets.last;
    final plateLoaded =
        exercise.usesPlateCalculator && report.loadType == LoadType.external;
    final shownWeight = live?.weight ?? target.weight;
    final shownWeightKg = live != null
        ? live.weightKg
        : (report.unit == 'lbs'
              ? target.weight / coachLbsPerKg
              : target.weight);
    final plateHint = plateLoaded
        ? _plateHint(
            l10n: l10n,
            targetWeight: shownWeight,
            barWeightKg: exercise.barWeightKg ?? defaultBarKg,
            unit: report.unit,
          )
        : null;
    final showWarmup =
        onWarmup != null &&
        workingSetsLogged == 0 &&
        !target.deload &&
        report.loadType == LoadType.external &&
        shownWeightKg > 0;
    // Once a set is in, ask how the top-set suggestion felt. Deloads are
    // meant to feel easy, so they are never rated.
    final rateable =
        workoutId != null &&
        workingSetsLogged >= 1 &&
        !target.deload &&
        s.action != CoachAction.deload;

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
            reason: live != null
                ? text.setHeadline(live)
                : workingSetsLogged == 0 && !target.deload
                ? _readinessLine(text, s)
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
                : apply(
                    report.unit == 'lbs'
                        ? target.weight / coachLbsPerKg
                        : target.weight,
                    target.repsMin,
                  ),
            onWhy: () => showCoachWhySheet(
              context,
              report: report,
              exercise: exercise,
              plateLoaded: plateLoaded,
              live: live,
              restSeconds: restSeconds,
              onReset: () => confirmCoachReset(
                context,
                exerciseId: id,
                exerciseName: exercise.name,
              ),
            ),
            onDismiss: () => coach.dismiss(workoutId, id),
            plateHint: plateHint,
            extras: [
              if (showWarmup)
                ActionChip(
                  avatar: const Icon(Icons.whatshot_outlined, size: 18),
                  label: Text(l10n.coachWarmupChip),
                  onPressed: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    onWarmup!(shownWeightKg);
                  },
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
          if (rateable) ...[
            const SizedBox(height: AppSpacing.sm),
            _RatingPrompt(
              target: text.suggestion(s),
              rating: coach.ratingFor(workoutId!, id),
              changing: coach.isChangingRating(workoutId!, id),
              onRate: (rating) => coach.rate(workoutId!, id, s, rating),
              onChange: () => coach.changeRating(workoutId!, id),
            ),
          ],
        ],
      ),
    );
  }

  static String? _readinessLine(CoachText text, CoachSuggestion s) {
    final r = CoachText.readinessReason(s);
    return r == null ? null : text.reason(r);
  }

  static String? _plateHint({
    required AppLocalizations l10n,
    required double targetWeight,
    required double barWeightKg,
    required String unit,
  }) {
    if (targetWeight <= 0) return null;
    final bar = unit == 'lbs'
        ? ((barWeightKg - PlateDefaults.barWeightKg).abs() < 0.01
              ? PlateDefaults.barWeightLbs
              : (barWeightKg * coachLbsPerKg * 100).roundToDouble() / 100)
        : barWeightKg;
    final breakdown = PlateCalculator.calculate(
      targetWeight: targetWeight,
      barWeight: bar,
      availablePlates: PlateDefaults.platesFor(unit),
    );
    if (breakdown.platesPerSide.isEmpty) return l10n.coachPlatesEmptyBar;
    final parts = [
      for (final entry in breakdown.platesPerSide)
        entry.value == 1
            ? formatDecimal(entry.key)
            : '${entry.value}×${formatDecimal(entry.key)}',
    ].join(' + ');
    return l10n.coachPlatesPerSide(parts);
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
    this.reason,
    this.plateHint,
    this.extras = const [],
    required this.deload,
    required this.useSemantics,
    required this.onUse,
    required this.onWhy,
    required this.onDismiss,
  });

  final String label;
  final String value;

  /// The live set's one-line reason.
  final String? reason;

  /// Compact plate breakdown per side for barbell exercises.
  final String? plateHint;

  /// Chips under the target (suggested rest, RPE).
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
                      if (plateHint != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          plateHint!,
                          style: theme.textTheme.labelSmall?.copyWith(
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
                  spacing: AppSpacing.sm,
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
                        child: ChoiceChip(
                          label: Text(label(l10n, r)),
                          selected: r == rating,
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
