import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../coach/today_plan.dart' show calendarDaysBetween;
import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';
import '../l10n/load_format.dart';
import '../models/exercise.dart';
import '../models/exercise_set.dart';
import '../models/feature_settings.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../services/workout_repository.dart' show PastSession;
import '../theme/numeric_text_styles.dart';
import '../utils/app_spacing.dart';
import 'app_sheet.dart';

/// Reads what was done of [exercise] the last few times, newest first, and
/// again only when a finished workout changes: one read for all that shows it.
class LastSessions extends StatefulWidget {
  const LastSessions({
    super.key,
    required this.exercise,
    required this.builder,
  });

  final Exercise exercise;
  final Widget Function(BuildContext context, List<PastSession> sessions)
  builder;

  @override
  State<LastSessions> createState() => _LastSessionsState();
}

class _LastSessionsState extends State<LastSessions> {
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
    return widget.builder(context, _sessions);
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
}

/// What the lifter did the last time, above the fields they are filling in
/// (roadmap P4-M2): the working sets, with the one that matches the next set
/// standing out. A tap on one hands it to [onUse], a tap beside them shows
/// the last three sessions. Nothing for an exercise that was never done. As
/// [LastTimeView.line] it is that one set beside the date.
class LastSessionLine extends StatelessWidget {
  const LastSessionLine({
    super.key,
    required this.exercise,
    required this.sessions,
    required this.nextSet,
    required this.onUse,
  });

  final Exercise exercise;

  /// From [LastSessions].
  final List<PastSession> sessions;

  /// 1 for the first working set of today.
  final int nextSet;

  final ValueChanged<ExerciseSet> onUse;

  @override
  Widget build(BuildContext context) {
    final backfill = context.select<WorkoutProvider, bool>(
      (workouts) => workouts.backfillStart != null,
    );
    final view = context.setting(WorkoutSettings.lastTime);
    if (sessions.isEmpty || view == LastTimeView.off) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final last = sessions.first;
    final unit = context.select<UserProvider, String>((u) => u.weightUnit);
    final sets = last.sets.joined;
    final matching = sets.elementAtOrNull(nextSet - 1) ?? sets.lastOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Semantics(
        container: true,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => _showSessions(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.history,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        backfill
                            ? l10n.lastSessionOn(
                                L10nFormat.dayMonthYear(last.date),
                              )
                            : l10n.lastSessionAgo(
                                calendarDaysBetween(last.date, DateTime.now()),
                              ),
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                    if (view == LastTimeView.line && matching != null)
                      Text(
                        _joinedText(matching, exercise, unit, l10n),
                        style: NumericTextStyles.body(color: scheme.onSurface)
                            .copyWith(fontSize: 14),
                      ),
                    Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                  ],
                ),
                if (view == LastTimeView.sets)
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      for (final (i, set) in sets.indexed)
                        _SetChip(
                          exercise: exercise,
                          set: set,
                          next: nextSet == i + 1,
                          onUse: () => onUse(set.first),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showSessions(BuildContext context) {
    // Or the keyboard comes back over the form when the sheet closes.
    FocusManager.instance.primaryFocus?.unfocus();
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
                  _SetList(exercise: exercise, sets: session.sets),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One set of last time, "95 kg × 8 +2", with what completed it after it. The
/// [next] one stands out.
class _SetChip extends StatelessWidget {
  const _SetChip({
    required this.exercise,
    required this.set,
    required this.next,
    required this.onUse,
  });

  final Exercise exercise;
  final List<ExerciseSet> set;
  final bool next;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final unit = context.select<UserProvider, String>((u) => u.weightUnit);
    return ActionChip(
      tooltip: l10n.lastSessionFill,
      backgroundColor: next ? scheme.secondaryContainer : null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      label: Text(
        _joinedText(set, exercise, unit, l10n),
        style:
            NumericTextStyles.body(
              color: next ? scheme.onSecondaryContainer : scheme.onSurface,
            ).copyWith(
              fontSize: 14,
              fontWeight: next ? FontWeight.w700 : FontWeight.w400,
            ),
      ),
      onPressed: onUse,
    );
  }
}

/// "95 kg × 8 @8   92.5 kg × 6 +2 @9": the sets of one session in the sheet.
class _SetList extends StatelessWidget {
  const _SetList({required this.exercise, required this.sets});

  final Exercise exercise;
  final List<ExerciseSet> sets;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final unit = context.select<UserProvider, String>((u) => u.weightUnit);
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: 2,
      children: [
        for (final set in sets.joined)
          Text(
            _joinedText(set, exercise, unit, l10n, rpe: true),
            style: NumericTextStyles.body(color: scheme.onSurface)
                .copyWith(fontSize: 14, fontWeight: FontWeight.w400),
          ),
      ],
    );
  }
}

/// "100 kg × 3 + 80 kg × 3".
String _joinedText(
  List<ExerciseSet> parts,
  Exercise exercise,
  String unit,
  AppLocalizations l10n, {
  bool rpe = false,
}) =>
    [for (final part in parts) _setText(part, exercise, unit, l10n, rpe: rpe)]
        .join(' + ');

String _setText(
  ExerciseSet set,
  Exercise exercise,
  String unit,
  AppLocalizations l10n, {
  bool rpe = false,
}) {
  final load = exercise.isWeightBased && set.weight != null
      ? formatLoad(set.weight!, unit: unit, type: exercise.loadType, l10n: l10n)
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
