import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../utils/app_spacing.dart';
import 'app_sheet.dart';

/// Allowed bounds for a workout's recorded duration (plan 13, A3).
const Duration minWorkoutDuration = Duration(minutes: 1);
const Duration maxWorkoutDuration = Duration(hours: 24);

/// Opens a sheet to edit or add a workout's duration in hours and minutes
/// (1 minute to 24 hours).
///
/// Warns — without refusing — when [setsSpan] is longer than the chosen
/// duration, and refuses a duration that would put [workoutDate] + duration
/// in the future (matching Change date's end-of-workout validation).
Future<Duration?> showWorkoutDurationSheet(
  BuildContext context, {
  Duration? initial,
  required DateTime workoutDate,
  Duration setsSpan = Duration.zero,
  DateTime Function()? clock,
}) {
  return showAppSheet<Duration>(
    context: context,
    builder: (_) => _WorkoutDurationSheet(
      initial: initial,
      workoutDate: workoutDate,
      setsSpan: setsSpan,
      clock: clock ?? DateTime.now,
    ),
  );
}

class _WorkoutDurationSheet extends StatefulWidget {
  const _WorkoutDurationSheet({
    required this.initial,
    required this.workoutDate,
    required this.setsSpan,
    required this.clock,
  });

  final Duration? initial;
  final DateTime workoutDate;
  final Duration setsSpan;
  final DateTime Function() clock;

  @override
  State<_WorkoutDurationSheet> createState() => _WorkoutDurationSheetState();
}

class _WorkoutDurationSheetState extends State<_WorkoutDurationSheet> {
  late final TextEditingController _hoursController;
  late final TextEditingController _minutesController;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _hoursController = TextEditingController(
      text: initial == null ? '' : '${initial.inHours}',
    );
    _minutesController = TextEditingController(
      text: initial == null ? '' : '${initial.inMinutes % 60}',
    );
  }

  @override
  void dispose() {
    _hoursController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  bool get _hasInput =>
      _hoursController.text.trim().isNotEmpty ||
      _minutesController.text.trim().isNotEmpty;

  /// The entered duration if it parses and falls within [minWorkoutDuration]..
  /// [maxWorkoutDuration]; otherwise null.
  Duration? _parseValidDuration() {
    final hText = _hoursController.text.trim();
    final mText = _minutesController.text.trim();
    if (hText.isEmpty && mText.isEmpty) return null;
    final hours = hText.isEmpty ? 0 : int.tryParse(hText);
    final minutes = mText.isEmpty ? 0 : int.tryParse(mText);
    if (hours == null || minutes == null || hours < 0 || minutes < 0) {
      return null;
    }
    final total = Duration(minutes: hours * 60 + minutes);
    if (total < minWorkoutDuration || total > maxWorkoutDuration) return null;
    return total;
  }

  void _save() {
    final duration = _parseValidDuration();
    if (duration == null) return;
    if (widget.workoutDate.add(duration).isAfter(widget.clock())) {
      setState(() {});
      return;
    }
    Navigator.of(context).pop(duration);
  }

  String _formatDuration(AppLocalizations l10n, Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    return hours > 0
        ? l10n.durationHoursMinutes(hours, minutes)
        : l10n.durationMinutes(minutes);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final duration = _parseValidDuration();
    final outOfRange = _hasInput && duration == null;
    final endsInFuture =
        duration != null &&
        widget.workoutDate.add(duration).isAfter(widget.clock());
    final shorterThanSets =
        duration != null &&
        !endsInFuture &&
        widget.setsSpan.inMinutes > duration.inMinutes;
    final canSave = duration != null && !endsInFuture;
    final bottomInset = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.paddingOf(context).bottom,
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.lg + bottomInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.detailChangeDuration, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _hoursController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: l10n.detailDurationHours,
                    hintText: '0',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: TextField(
                  controller: _minutesController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: l10n.detailDurationMinutes,
                    hintText: '0',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (outOfRange)
            Text(
              l10n.detailDurationRangeError,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
            )
          else if (endsInFuture)
            Text(
              l10n.detailDurationEndsInFuture,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
            )
          else if (shorterThanSets)
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colors.tertiaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: colors.tertiary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.detailDurationShorterThanSets(
                        _formatDuration(l10n, widget.setsSpan),
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Text(
              l10n.detailDurationHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: canSave ? _save : null,
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
  }
}
