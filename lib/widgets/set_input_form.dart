import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport, ScrollDirection;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../coach/load_grid.dart' show LoadGrid;
import '../dialogs/odd_set_dialog.dart';
import '../models/exercise.dart';
import '../models/exercise_set.dart';
import '../models/feature_settings.dart';
import '../providers/user_provider.dart';
import '../utils/app_spacing.dart';
import '../utils/weight_format.dart';
import 'plate_calculator_sheet.dart';
import 'rest_chip.dart';
import 'rpe_picker_sheet.dart';
import 'value_stepper.dart';
import '../l10n/app_localizations.dart';
import '../l10n/enum_labels.dart';
import '../l10n/load_format.dart';

/// Writes a set into the form's fields, the weight in kilograms. What is null
/// stays as it is.
typedef FillSet = void Function(
  double? weightKg,
  int? reps, {
  Duration? duration,
});

class SetInputForm extends StatefulWidget {
  final Exercise exercise;

  /// [weight] is kilograms — this form converts out of the display unit
  /// before calling back, so callers never have to think about units.
  /// [partialReps] and [rpe] are null unless their Settings switch is on and
  /// the user filled them in. [continuesSet] is never true of a warm-up, nor
  /// without a [lastSet].
  final FutureOr<void> Function(
    double? weight,
    int? reps,
    Duration? duration,
    String? notes,
    bool isWarmup,
    int? partialReps,
    double? rpe,
    bool continuesSet,
  ) onSetAdded;

  /// Asked once [onSetAdded] is done: what takes that set back, offered as
  /// "Undo" in the SnackBar. Null, or a null answer, offers nothing.
  final VoidCallback? Function()? undoLastSet;

  final VoidCallback? onRestTimerRequested;

  /// Whether this exercise is standalone or the last member (by
  /// groupOrder) of its superset/circuit group — i.e. whether the normal
  /// rest applies after a set. Before the last one, [next] is up instead.
  final bool isLastInGroup;

  /// In a superset, the exercise after this one (round to the first again)
  /// and what opens it. The SnackBar offers it after a set, and so does the
  /// form with [offerNext]. The app never goes on by itself (P4-M4).
  final ({String name, VoidCallback open})? next;

  /// Whether the workout's last set is one of this exercise.
  final bool offerNext;

  /// The short rest between two exercises of a superset, beside [next]. Null
  /// offers none.
  final Duration? quickRest;

  /// True while a rest is already running or paused. The SnackBar then
  /// offers none: starting another would restart the one the user is in.
  final bool Function()? isRestTimerActive;

  /// Optional content shown above the fields (the coach's suggestion row, the
  /// last session). Nothing fills the fields unless the user taps something
  /// that calls [fill]: see the note on [_SetInputFormState].
  final Widget Function(FillSet fill)? suggestionBuilder;

  /// The last working set of today. "Same as last" copies from it, and
  /// the steppers count from it while a field is empty.
  final ExerciseSet? lastSet;

  /// The first working set of last time: before the first of today, a chip
  /// writes its weight.
  final ExerciseSet? lastTime;

  /// One step of this lift's weight, in the display unit. Asked while
  /// building; null, or a null answer, is the usual 2.5 kg or 5 lbs.
  final double? Function(BuildContext context, String unit)? weightStep;

  /// Optional content under the buttons (the coach's rating question).
  final Widget? footer;

  /// What floats over the bottom of the list this form is in; kept clear
  /// when the form scrolls back into view after a set.
  final double bottomClearance;

  /// For a form that opens because the lifter went on to its exercise: it
  /// scrolls into view, with as much as fits of what this returns (the
  /// exercise's card and the form under it).
  final RenderObject? Function()? revealOnOpen;

  const SetInputForm({
    super.key,
    required this.exercise,
    required this.onSetAdded,
    this.undoLastSet,
    this.onRestTimerRequested,
    this.isLastInGroup = true,
    this.next,
    this.offerNext = false,
    this.quickRest,
    this.isRestTimerActive,
    this.suggestionBuilder,
    this.lastSet,
    this.lastTime,
    this.weightStep,
    this.footer,
    this.bottomClearance = 0,
    this.revealOnOpen,
  });

  @override
  State<SetInputForm> createState() => _SetInputFormState();
}

class _SetInputFormState extends State<SetInputForm>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _repsController = TextEditingController();
  final _partialRepsController = TextEditingController();
  final _durationMinutesController = TextEditingController();
  final _durationSecondsController = TextEditingController();
  final _notesController = TextEditingController();
  final _repsFocus = FocusNode();
  final _notesFocus = FocusNode();
  final _suggestionKey = GlobalKey();
  final _fieldsKey = GlobalKey();
  final _buttonsKey = GlobalKey();
  bool _revealPending = false;

  /// Still opening ([SetInputForm.revealOnOpen]): what is read a moment later
  /// pushes the fields down, so the form is revealed again until the lifter
  /// touches or scrolls it.
  late bool _opening = widget.revealOnOpen != null;

  /// Where that left the list: anywhere else, the lifter has moved it.
  double? _openedAt;
  bool _isWarmup = false;

  /// The set being added completes the last one (plan 15).
  bool _continuesSet = false;
  bool _isSubmitting = false;

  /// The notes field takes its place once it is asked for: one set in
  /// fourteen has a note (roadmap P4-M1).
  bool _notesOpen = false;
  double? _rpe;

  // Deliberately no pre-filling of the controllers here.
  //
  // This form used to copy the previous set's weight and reps into the fields
  // in initState. Because WorkoutScreen keys it per exercise, re-selecting an
  // exercise remounts the State and the old numbers reappeared — so the panel
  // was never reliably empty, and it was far too easy to log a set you hadn't
  // actually re-entered. The previous sets stay visible in the exercise's
  // sets card.

  /// The weight, and [reps] for who wants them: they are nearly always others
  /// (roadmap P4-M1).
  void _copyLast(double? weightKg, int? reps, String unit) {
    if (weightKg != null) {
      _weightController.text = formatWeightValue(weightKg, unit: unit);
    }
    if (reps != null) _repsController.text = '$reps';
  }

  /// [text] moved by [by], counting from [fallback] while the field is
  /// empty; null where there is nothing to count from or it would go under
  /// [min].
  static double? _stepped(
    String text,
    double by, {
    required double? fallback,
    required double min,
  }) {
    final typed = text.trim().replaceAll(',', '.');
    final from = typed.isEmpty ? fallback : double.tryParse(typed);
    if (from == null) return null;
    final to = from + by;
    return to < min - 0.001 ? null : to;
  }

  /// Fills the fields on an explicit user action: the coach's "Use", a set of
  /// last time.
  void _fill(double? weightKg, int? reps, {Duration? duration}) {
    final unit = context.read<UserProvider>().weightUnit;
    setState(() {
      if (weightKg != null) {
        _weightController.text = formatWeightValue(weightKg, unit: unit);
      }
      if (reps != null) _repsController.text = '$reps';
      if (duration != null) {
        _durationMinutesController.text = '${duration.inMinutes}';
        _durationSecondsController.text = '${duration.inSeconds % 60}';
      }
      _isWarmup = false;
      _continuesSet = false;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_opening) _reveal();
  }

  void _reveal() {
    _revealPending = true;
    _revealWhenSettled();
  }

  // The keyboard opened or closed.
  @override
  void didChangeMetrics() => _revealWhenSettled();

  /// After a set is logged the new row, and the coach's next target, push
  /// the form down: scrolls just enough to bring it back above
  /// [SetInputForm.bottomClearance]. All of it when there is room; the
  /// buttons before the footer, and the target stays in sight unless the
  /// buttons need its place. Waits for the keyboard to close, which changes
  /// how much room there is.
  void _revealWhenSettled() {
    if (!_revealPending) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_revealPending) return;
      if (View.of(context).viewInsets.bottom > 0) return;
      final position = Scrollable.maybeOf(context)?.position;
      if (_opening && position?.userScrollDirection != ScrollDirection.idle) {
        _opening = _revealPending = false;
        return;
      }
      final scrolling = position?.isScrollingNotifier;
      // On opening no keyboard is up, and the scroll is this form's own: it
      // only gets a new end.
      if (!_opening &&
          scrolling != null &&
          scrolling.value &&
          position!.userScrollDirection == ScrollDirection.idle) {
        // The field that had the keyboard is still being scrolled to: where
        // that ends isn't known yet.
        void ended() {
          scrolling.removeListener(ended);
          if (mounted) _revealWhenSettled();
        }

        scrolling.addListener(ended);
        return;
      }
      _revealPending = false;
      if (_opening &&
          scrolling?.value == false &&
          (_openedAt ?? position!.pixels) != position!.pixels) {
        _opening = false;
        return;
      }
      final form = context.findRenderObject();
      final suggestion = _suggestionKey.currentContext?.findRenderObject();
      final fields = _fieldsKey.currentContext?.findRenderObject();
      final buttons = _buttonsKey.currentContext?.findRenderObject();
      if (position == null ||
          form == null ||
          suggestion == null ||
          fields == null ||
          buttons == null) {
        return;
      }
      final viewport = RenderAbstractViewport.of(form);
      double top(RenderObject o) => viewport.getOffsetToReveal(o, 0).offset;
      double bottom(RenderObject o) =>
          viewport.getOffsetToReveal(o, 1).offset + widget.bottomClearance;
      final from = _opening ? widget.revealOnOpen?.call() : null;
      final target = math.min(
        math.max(
          bottom(buttons),
          from == null
              ? math.min(bottom(form), top(suggestion))
              : top(from),
        ),
        top(fields),
      ).clamp(position.minScrollExtent, position.maxScrollExtent);
      // On opening it can also be above: the first exercise, after the last.
      if (_opening) _openedAt = target;
      if (_opening ? target == position.pixels : target <= position.pixels) {
        return;
      }
      position.animateTo(
        target,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _repsFocus.dispose();
    _notesFocus.dispose();
    _weightController.dispose();
    _repsController.dispose();
    _partialRepsController.dispose();
    _durationMinutesController.dispose();
    _durationSecondsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (unit, partialsEnabled, rpeEnabled) =
        context.select<UserProvider, (String, bool, bool)>(
      (user) => (user.weightUnit, user.partialRepsEnabled, user.rpeEnabled),
    );
    final showPartials = partialsEnabled && widget.exercise.isRepsBased;
    final note = context.setting(WorkoutSettings.note);
    final showPlates = widget.exercise.usesPlateCalculator &&
        context.setting(WorkoutSettings.plateCalculator);
    // Weight gets the wider share when a third field joins the row: it
    // carries the unit suffix and the plate-calculator button.
    final weightFlex = showPartials ? 3 : 2;

    final card = Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    // One line: "Aggiungi serie" is a hair too long beside
                    // both chips.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        AppLocalizations.of(context).setAdd,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  // In the header, not the field row: the row already holds
                  // up to three inputs, and a chip is one tap either way.
                  if (rpeEnabled) ...[
                    ActionChip(
                      label: Text(
                          _rpe == null ? AppLocalizations.of(context).setRpe : AppLocalizations.of(context).setRpeValue(formatRpe(_rpe!))),
                      avatar: const Icon(Icons.speed, size: 18),
                      onPressed: _pickRpe,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  if (context.setting(WorkoutSettings.warmupButton))
                    FilterChip(
                      label: Text(AppLocalizations.of(context).setWarmup),
                      selected: _isWarmup,
                      onSelected: (value) => setState(() {
                        _isWarmup = value;
                        if (value) _continuesSet = false;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              KeyedSubtree(
                key: _suggestionKey,
                child: widget.suggestionBuilder?.call(_fill) ??
                    const SizedBox.shrink(),
              ),

              // crossAxisAlignment.start, plus the reserved error line every
              // field below carries, is what keeps these two inputs aligned.
              // With the Row's default centre alignment, a "Required" under
              // one field grew that column and shoved its neighbour half a
              // line down the moment you submitted an incomplete set.
              Row(
                key: _fieldsKey,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.exercise.isWeightBased)
                    Expanded(
                      flex: weightFlex,
                      child: TextFormField(
                        controller: _weightController,
                        decoration: _denseDecoration(
                          label: widget.exercise.loadType
                              .weightFieldLabel(AppLocalizations.of(context)),
                          suffixText: unit,
                          // Only offered for movements actually loaded with
                          // plates on a bar — see Exercise.usesPlateCalculator.
                          suffixIcon: showPlates
                              ? IconButton(
                                  icon: const Icon(Icons.calculate_outlined,
                                      size: 20),
                                  tooltip: AppLocalizations.of(context).plateCalculatorTitle,
                                  onPressed: () => _openPlateCalculator(unit),
                                )
                              : null,
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        // The keyboard's own key goes on to the reps, and
                        // from there logs the set.
                        textInputAction: widget.exercise.isRepsBased
                            ? TextInputAction.next
                            : TextInputAction.done,
                        onEditingComplete: widget.exercise.isRepsBased
                            ? _repsFocus.requestFocus
                            : null,
                        inputFormatters: const [DecimalWeightInputFormatter()],
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return AppLocalizations.of(context).validationRequired;
                          }
                          final weight = parseWeightToKg(value, unit: unit);
                          if (weight == null ||
                              weight < 0 ||
                              (weight == 0 &&
                                  !widget.exercise.loadType.allowsZeroWeight)) {
                            return AppLocalizations.of(context).validationInvalid;
                          }
                          return null;
                        },
                      ),
                    ),
                  if (widget.exercise.isWeightBased &&
                      widget.exercise.isRepsBased)
                    const SizedBox(width: AppSpacing.sm),
                  if (widget.exercise.isRepsBased)
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _repsController,
                        focusNode: _repsFocus,
                        decoration: _denseDecoration(
                          // Short where the full word doesn't fit ("Rip.").
                          label: AppLocalizations.of(context).setsColumnReps,
                          fullLabel: AppLocalizations.of(context).setReps,
                        ),
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        // A lift that also takes a time isn't complete yet.
                        onFieldSubmitted: widget.exercise.isTimeBased
                            ? null
                            : (_) => _submitSet(unit),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return AppLocalizations.of(context).validationRequired;
                          }
                          final reps = int.tryParse(value);
                          if (reps == null || reps <= 0) return AppLocalizations.of(context).validationInvalid;
                          return null;
                        },
                      ),
                    ),
                  if (showPartials) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _partialRepsController,
                        // Optional, so no validator: empty or 0 is "none".
                        decoration: _denseDecoration(
                          label: AppLocalizations.of(context).setPartialsShort,
                          fullLabel: AppLocalizations.of(context).setPartials,
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                      ),
                    ),
                  ],
                ],
              ),

              if (widget.exercise.isTimeBased) ...[
                const SizedBox(height: AppSpacing.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _durationMinutesController,
                        decoration: _denseDecoration(
                          label: AppLocalizations.of(context).setMinutes,
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        // Reads both fields: a duration is required, but it
                        // can come from either box. Replaces a SnackBar that
                        // fired after submit, well away from the field.
                        validator: (_) => _hasDuration() ? null : AppLocalizations.of(context).validationRequired,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.md),
                      child: Text(':',
                          style: Theme.of(context).textTheme.titleMedium),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: TextFormField(
                        controller: _durationSecondsController,
                        decoration: _denseDecoration(
                          label: AppLocalizations.of(context).setSeconds,
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        validator: (value) {
                          if (value != null && value.isNotEmpty) {
                            final seconds = int.tryParse(value);
                            if (seconds != null && seconds >= 60) {
                              return AppLocalizations.of(context).validationMax59;
                            }
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
              ],

              Builder(builder: (context) => _steppers(context, unit)),
              const SizedBox(height: AppSpacing.xs),
              _shortcuts(unit, note),
              if (note == NoteField.open ||
                  note == NoteField.chip && _notesOpen) ...[
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _notesController,
                  focusNode: _notesFocus,
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(context).setNotesOptional,
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  maxLines: 2,
                  textInputAction: TextInputAction.done,
                ),
              ],

              const SizedBox(height: AppSpacing.md),

              Column(
                key: _buttonsKey,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _clearForm,
                          // One line: "Cancella" broke in two on a phone.
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child:
                                Text(AppLocalizations.of(context).commonClear),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () => _submitSet(unit),
                          icon: const Icon(Icons.add),
                          label: Text(AppLocalizations.of(context).setAdd),
                        ),
                      ),
                    ],
                  ),
                  if (widget.next case final next? when widget.offerNext)
                    FilledButton.tonalIcon(
                      onPressed: next.open,
                      icon: const Icon(Icons.arrow_forward),
                      label: Text(
                        AppLocalizations.of(context).setNextExercise(next.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
              ?widget.footer,
            ],
          ),
        ),
      ),
    );
    return Listener(
      onPointerDown: (_) => _opening = false,
      child: NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          if (_opening) _reveal();
          return true;
        },
        child: SizeChangedLayoutNotifier(child: card),
      ),
    );
  }

  /// − and + for the weight and the reps. A tap on them is as explicit as
  /// typing, so they may count from the last set.
  Widget _steppers(BuildContext context, String unit) {
    final l10n = AppLocalizations.of(context);
    final exercise = widget.exercise;
    final buttons = context.setting(WorkoutSettings.stepButtons);
    final onWeight = exercise.isWeightBased && buttons.hasWeight;
    final onReps = exercise.isRepsBased && buttons.hasReps;
    if (!onWeight && !onReps) return const SizedBox.shrink();
    // The lifter's own, else the one learned for the lift.
    final weightStep = context.setting(WorkoutSettings.weightStep(unit)) ??
        widget.weightStep?.call(context, unit) ??
        LoadGrid.defaultStep(unit);
    final repsStep = context.setting(WorkoutSettings.repsStep);
    final lastKg = widget.lastSet?.weight;
    final lastWeight = lastKg == null ? null : kgToUnit(lastKg, unit);

    Widget stepper({
      required TextEditingController controller,
      required String field,
      required String amount,
      required double by,
      required double? fallback,
      required double min,
    }) =>
        Expanded(
          child: ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) {
              VoidCallback? step(double by) {
                final to = _stepped(value.text, by, fallback: fallback, min: min);
                return to == null
                    ? null
                    : () => controller.text = formatDecimal(to);
              }

              return ValueStepper(
                field: field,
                amount: amount,
                onLess: step(-by),
                onMore: step(by),
              );
            },
          ),
        );

    // One alone stays under its own field.
    const noButtons = Expanded(child: SizedBox.shrink());
    return Row(
      children: [
        if (exercise.isWeightBased && !onWeight) noButtons,
        if (onWeight)
          stepper(
            controller: _weightController,
            field: exercise.loadType.weightFieldLabel(l10n),
            amount: '${formatDecimal(weightStep)} $unit',
            by: weightStep,
            fallback: lastWeight,
            // The lightest the field's validator takes.
            min: exercise.loadType.allowsZeroWeight ? 0 : 0.01,
          ),
        if (exercise.isWeightBased && exercise.isRepsBased)
          const SizedBox(width: AppSpacing.sm),
        if (exercise.isRepsBased && !onReps) noButtons,
        if (onReps)
          stepper(
            controller: _repsController,
            field: l10n.setReps,
            amount: repsStep == 1
                ? l10n.setStepOneRep
                : l10n.commonRepCount(repsStep.round()),
            by: repsStep,
            fallback: widget.lastSet?.reps?.toDouble(),
            min: 1,
          ),
      ],
    );
  }

  /// The weight (and reps) of the last set, or of last time before the first
  /// one; whether this one completes it; the notes; the short rest of a superset. One tap each.
  Widget _shortcuts(String unit, NoteField note) {
    final l10n = AppLocalizations.of(context);
    final copy = context.setting(WorkoutSettings.copyLast);
    final first = widget.lastSet == null;
    final last = copy == CopyLast.off ? null : widget.lastSet ?? widget.lastTime;
    final lastKg = widget.exercise.isWeightBased ? last?.weight : null;
    final lastReps =
        copy == CopyLast.weightAndReps && widget.exercise.isRepsBased
        ? last?.reps
        : null;
    final load = lastKg == null
        ? null
        : formatLoad(
            lastKg,
            unit: unit,
            type: widget.exercise.loadType,
            l10n: l10n,
          );
    final copied = switch ((load, lastReps)) {
      (final load?, final reps?) => l10n.coachWeightTimesReps(load, '$reps'),
      (final load?, null) => load,
      (null, final reps?) => l10n.commonRepCount(reps),
      (null, null) => null,
    };
    final quickRest = widget.quickRest;
    return Wrap(
      spacing: AppSpacing.sm,
      children: [
        if (copied != null)
          ActionChip(
            avatar: Icon(first ? Icons.history : Icons.replay, size: 18),
            label: Text(
              first ? l10n.setLastTime(copied) : l10n.setSameAsLast(copied),
            ),
            onPressed: () => _copyLast(lastKg, lastReps, unit),
          ),
        if (widget.lastSet != null &&
            context.setting(WorkoutSettings.continuesSet))
          FilterChip(
            label: Text(l10n.setContinues),
            selected: _continuesSet,
            onSelected: (value) => setState(() {
              _continuesSet = value;
              if (value) _isWarmup = false;
            }),
          ),
        if (note == NoteField.chip && !_notesOpen)
          ActionChip(
            avatar: const Icon(Icons.edit_note, size: 18),
            label: Text(l10n.setNoteChip),
            onPressed: () {
              setState(() => _notesOpen = true);
              _notesFocus.requestFocus();
            },
          ),
        if (quickRest != null && widget.offerNext && !widget.isLastInGroup)
          RestChip(duration: quickRest, label: l10n.setQuickRest(quickRest.inSeconds)),
      ],
    );
  }

  /// Every numeric field shares this decoration so they stay the same height.
  ///
  /// The blank `helper` is load-bearing: it permanently reserves the line the
  /// error message will occupy, so showing or clearing a validation error
  /// doesn't resize the field or nudge anything beside it. As a `helperText`
  /// TalkBack would stop at it and say "Space".
  InputDecoration _denseDecoration({
    required String label,
    String? fullLabel,
    String? suffixText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      // Screen readers get the word a short label stands for.
      label: Text(label, semanticsLabel: fullLabel),
      suffixText: suffixText,
      suffixIcon: suffixIcon,
      border: const OutlineInputBorder(),
      isDense: true,
      // Three fields share a row: little room to spare.
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      helper: ExcludeSemantics(
        child: Text(' ', style: Theme.of(context).textTheme.bodySmall),
      ),
    );
  }

  bool _hasDuration() {
    final minutes = int.tryParse(_durationMinutesController.text) ?? 0;
    final seconds = int.tryParse(_durationSecondsController.text) ?? 0;
    return minutes > 0 || seconds > 0;
  }

  Future<void> _openPlateCalculator(String unit) async {
    final barWeightKg =
        context.read<UserProvider>().barWeightFor(widget.exercise);
    final resultKg = await showPlateCalculatorSheet(
      context,
      initialTargetWeightKg: parseWeightToKg(_weightController.text, unit: unit),
      barWeightKg: barWeightKg,
    );
    if (resultKg == null || !mounted) return;
    setState(() {
      _weightController.text = formatWeightValue(resultKg, unit: unit);
    });
  }

  Future<void> _pickRpe() async {
    final choice = await showRpePicker(context, current: _rpe);
    if (choice == null || !mounted) return;
    setState(() => _rpe = choice.rpe);
  }

  void _clearForm() {
    _weightController.clear();
    _repsController.clear();
    _partialRepsController.clear();
    _durationMinutesController.clear();
    _durationSecondsController.clear();
    _notesController.clear();
    setState(() {
      _isWarmup = false;
      _continuesSet = false;
      _notesOpen = false;
      _rpe = null;
    });
    // Drop any validation errors along with the text, so an emptied form
    // doesn't sit there still showing "Required".
    _formKey.currentState?.reset();
  }

  Future<void> _submitSet(String unit) async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;
    _isSubmitting = true;
    try {
      await _submitSetBody(unit);
    } finally {
      _isSubmitting = false;
    }
  }

  Future<void> _submitSetBody(String unit) async {

    // The field holds the display unit; storage is always kg.
    final weight = widget.exercise.isWeightBased
        ? parseWeightToKg(_weightController.text, unit: unit)
        : null;

    final reps = widget.exercise.isRepsBased
        ? int.tryParse(_repsController.text)
        : null;

    Duration? duration;
    if (widget.exercise.isTimeBased) {
      final minutes = int.tryParse(_durationMinutesController.text) ?? 0;
      final seconds = int.tryParse(_durationSecondsController.text) ?? 0;
      if (minutes > 0 || seconds > 0) {
        duration = Duration(minutes: minutes, seconds: seconds);
      }
    }

    // Read the settings again rather than trusting the controllers: a value
    // typed before the switch was turned off must not be logged.
    final userProvider = context.read<UserProvider>();
    final settings = userProvider.settings;
    final notesText = settings(WorkoutSettings.note) == NoteField.off
        ? ''
        : _notesController.text.trim();
    final notes = notesText.isEmpty ? null : notesText;
    final isWarmup = _isWarmup && settings(WorkoutSettings.warmupButton);
    // The last set may have been deleted since.
    final continuesSet = _continuesSet &&
        widget.lastSet != null &&
        settings(WorkoutSettings.continuesSet);
    final typedPartials = int.tryParse(_partialRepsController.text);
    final partialReps = userProvider.partialRepsEnabled &&
            widget.exercise.isRepsBased &&
            typedPartials != null &&
            typedPartials > 0
        ? typedPartials
        : null;
    final rpe = userProvider.rpeEnabled ? _rpe : null;

    if (!await confirmOddSet(
      context,
      exercise: widget.exercise,
      weightKg: weight,
      reps: reps,
    )) {
      return;
    }
    if (!mounted) return;

    try {
      await widget.onSetAdded(
        weight,
        reps,
        duration,
        notes,
        isWarmup,
        partialReps,
        rpe,
        continuesSet,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).commonSaveFailed('$e')),
        ),
      );
      return;
    }
    if (!mounted) return;
    final undo = widget.undoLastSet?.call();
    _clearForm();
    FocusManager.instance.primaryFocus?.unfocus();
    _opening = false;
    _reveal();

    // Show success feedback with rest timer option. Deliberately no color
    // override — this uses the theme's default inverseSurface SnackBar
    // styling; the new row's own settle-in animation (ExerciseSetsCard) is
    // the visible "this landed" signal, not the SnackBar's color.
    final resting = widget.isRestTimerActive?.call() ?? false;
    final onRest = resting ? null : widget.onRestTimerRequested;
    final next = widget.next;
    final l10n = AppLocalizations.of(context);
    final text = Text(l10n.setAdded);
    final undoAction = undo == null
        ? null
        : SnackBarAction(label: l10n.backupsUndo, onPressed: undo);
    // Mid-superset/circuit the next exercise is up immediately; after its
    // last one the rest is, and then the first again.
    final goOn = widget.isLastInGroup && onRest != null
        ? SnackBarAction(label: l10n.setStartRest, onPressed: onRest)
        : next != null
            ? SnackBarAction(
                label: l10n.setNextExercise(next.name),
                onPressed: next.open,
              )
            : null;
    final both = undoAction != null && goOn != null;
    ScaffoldMessenger.of(context)
      // The Undo of a set that is no longer the last would do nothing.
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          // A SnackBar has room for one action of its own.
          content: both
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    text,
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      overflowAlignment: OverflowBarAlignment.end,
                      spacing: AppSpacing.sm,
                      children: [undoAction, goOn],
                    ),
                  ],
                )
              : text,
          // With a screen reader the buttons are a few swipes away.
          duration: MediaQuery.accessibleNavigationOf(context)
              ? const Duration(seconds: 20)
              : Duration(
                    seconds: undoAction != null
                        ? 4
                        : goOn != null
                        ? 3
                        : 1,
                  ) *
                  settings(WorkoutSettings.messageTime).factor,
          // With an action, Flutter otherwise keeps it up until dismissed,
          // across screens.
          persist: false,
          action: both ? null : undoAction ?? goOn,
        ),
      );
  }
}
