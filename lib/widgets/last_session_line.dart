import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../coach/today_plan.dart' show calendarDaysBetween;
import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';
import '../l10n/load_format.dart';
import '../models/exercise.dart';
import '../models/exercise_set.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../services/workout_repository.dart' show PastSession;
import '../theme/numeric_text_styles.dart';
import '../utils/app_spacing.dart';
import 'app_sheet.dart';

/// What the lifter did the last time, above the fields they are filling in
/// (roadmap P4-M2): the working sets, with the one that matches the next set
/// standing out. A tap shows the last three sessions. Nothing for an
/// exercise that was never done.
class LastSessionLine extends StatefulWidget {
  const LastSessionLine({
    super.key,
    required this.exercise,
    required this.nextSet,
  });

  final Exercise exercise;

  /// 1 for the first working set of today.
  final int nextSet;

  @override
  State<LastSessionLine> createState() => _LastSessionLineState();
}

class _LastSessionLineState extends State<LastSessionLine> {
  List<PastSession> _sessions = const [];

  /// What [_sessions] was read for: the exercise, the finished workouts, the
  /// start of a workout logged after the fact.
  (int?, int, DateTime?)? _readFor;

  @override
  Widget build(BuildContext context) {
    final readFor = context.select<WorkoutProvider, (int?, int, DateTime?)>(
      (workouts) =>
          (widget.exercise.id, workouts.historyVersion, workouts.backfillStart),
    );
    if (readFor != _readFor) {
      if (readFor.$1 != _readFor?.$1) _sessions = const [];
      _readFor = readFor;
      _read(readFor);
    }
    if (_sessions.isEmpty) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final last = _sessions.first;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: _showSessions,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Icon(Icons.history, size: 18, color: scheme.onSurfaceVariant),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          readFor.$3 == null
                              ? l10n.lastSessionAgo(
                                  calendarDaysBetween(
                                    last.date,
                                    DateTime.now(),
                                  ),
                                )
                              : l10n.lastSessionOn(
                                  L10nFormat.dayMonthYear(last.date),
                                ),
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 2),
                        _SetList(
                          exercise: widget.exercise,
                          sets: last.sets,
                          nextSet: widget.nextSet,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _read((int?, int, DateTime?) readFor) async {
    final id = readFor.$1;
    if (id == null) return;
    try {
      final sessions = await context.read<WorkoutProvider>().lastSessions(id);
      if (mounted && readFor == _readFor) setState(() => _sessions = sessions);
    } catch (e) {
      debugPrint('Could not read the last sessions: $e');
    }
  }

  void _showSessions() {
    // Or the keyboard comes back over the form when the sheet closes.
    FocusManager.instance.primaryFocus?.unfocus();
    final exercise = widget.exercise, sessions = _sessions;
    showAppSheet<void>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context).textTheme;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              0,
              AppSpacing.xl,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // A sheet is only as wide as what's in it.
                const SizedBox(width: double.infinity),
                Text(exercise.name, style: theme.titleLarge),
                if (exercise.repsBothSides)
                  Text(
                    AppLocalizations.of(context).exerciseFormRepsBothSides,
                    style: theme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                for (final session in sessions) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    L10nFormat.dayMonthYear(session.date),
                    style: theme.labelLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _SetList(exercise: exercise, sets: session.sets, rpe: true),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// "95 kg × 8   92.5 kg × 6 +2", each with its RPE when [rpe]. With
/// [nextSet], that one stands out and the others step back.
class _SetList extends StatelessWidget {
  const _SetList({
    required this.exercise,
    required this.sets,
    this.nextSet,
    this.rpe = false,
  });

  final Exercise exercise;
  final List<ExerciseSet> sets;
  final int? nextSet;
  final bool rpe;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final unit = context.select<UserProvider, String>((u) => u.weightUnit);
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: 2,
      children: [
        for (final (i, set) in sets.indexed)
          Text(
            _text(set, unit, l10n),
            style:
                NumericTextStyles.body(
                  color: nextSet == null || nextSet == i + 1
                      ? scheme.onSurface
                      : scheme.onSurfaceVariant,
                ).copyWith(
                  fontSize: 14,
                  fontWeight: nextSet == i + 1
                      ? FontWeight.w700
                      : FontWeight.w400,
                ),
          ),
      ],
    );
  }

  String _text(ExerciseSet set, String unit, AppLocalizations l10n) {
    final load = exercise.isWeightBased && set.weight != null
        ? formatLoad(
            set.weight!,
            unit: unit,
            type: exercise.loadType,
            l10n: l10n,
          )
        : null;
    final reps = set.reps == null
        ? null
        : load == null
        ? l10n.commonRepCount(set.reps!)
        : l10n.coachWeightTimesReps(load, '${set.reps}');
    return [
      [
        reps ?? load,
        if (set.duration != null) set.formattedDuration,
      ].nonNulls.join(', '),
      if (set.hasPartialReps) '+${set.partialReps}',
      if (rpe && set.rpe != null) '@${formatRpe(set.rpe!)}',
    ].where((part) => part.isNotEmpty).join(' ');
  }
}
