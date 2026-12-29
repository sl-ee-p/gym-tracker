import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_models.dart';
import '../../coach/deload_week.dart';
import '../../coach/today_plan.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/coach_provider.dart';
import '../../utils/app_spacing.dart';
import 'coach_today.dart';

/// The top of the Coach tab when a deload week across lifts is due or
/// running (docs/COACH.md § 13): the suggestion with "Start deload week" /
/// "Not now", or the running week with its calendar strip and, for a week
/// the lifter started, "End deload week". Nothing otherwise.
class DeloadPlanner extends StatelessWidget {
  const DeloadPlanner({super.key});

  @override
  Widget build(BuildContext context) {
    final today = CoachToday.of(context);
    final active = today.activeDeloadWeek;
    final advice = today.deloadAdvice;
    final Widget child;
    if (active != null) {
      child = _Running(week: active, today: today);
    } else if (advice != null) {
      child = _Advice(advice: advice, today: today);
    } else {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: child,
    );
  }
}

class _Advice extends StatelessWidget {
  const _Advice({required this.advice, required this.today});

  final DeloadWeekAdvice advice;
  final CoachToday today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final coach = context.read<CoachProvider>();
    final names = [
      for (final id in advice.stalledLifts) today.library[id]?.name ?? '–',
    ].join(', ');
    return Card(
      color: scheme.tertiaryContainer,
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.battery_charging_full,
                  color: scheme.onTertiaryContainer,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.coachDeloadAdviceTitle(
                      advice.stalledLifts.length,
                      advice.mainLifts,
                    ),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.coachDeloadAdviceBody(names),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onTertiaryContainer,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              children: [
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onTertiaryContainer,
                  ),
                  onPressed: () {
                    // Hidden for the rest of the review's week (Monday on).
                    final now = CoachToday.now();
                    final monday = DateTime(
                      now.year,
                      now.month,
                      now.day - (now.weekday - DateTime.monday),
                    );
                    coach.dismissSuggestion(monday, [CoachToday.deloadWeekKey]);
                  },
                  child: Text(l10n.coachNotNow),
                ),
                FilledButton(
                  onPressed: () => coach.startDeloadWeek(now: CoachToday.now()),
                  child: Text(l10n.coachDeloadAdviceStart),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Running extends StatelessWidget {
  const _Running({required this.week, required this.today});

  final DeloadWindow week;
  final CoachToday today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final coach = context.watch<CoachProvider>();
    final planned = coach.plannedDeloadWeeks.contains(week);
    return Card(
      color: scheme.tertiaryContainer,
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
                Icon(
                  Icons.battery_charging_full,
                  color: scheme.onTertiaryContainer,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.coachDeloadWeekTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.coachDeloadWeekBody(
                DateFormat.MMMEd(locale).format(week.end),
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onTertiaryContainer,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DeloadStrip(week: week, sessions: today.sessions ?? const []),
            if (planned)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onTertiaryContainer,
                  ),
                  onPressed: () => _confirmEnd(context),
                  child: Text(l10n.coachDeloadWeekEnd),
                ),
              )
            else
              const SizedBox(height: AppSpacing.sm),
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
        title: Text(l10n.coachDeloadWeekEndTitle),
        content: Text(l10n.coachDeloadWeekEndBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.coachDeloadWeekEndConfirm),
          ),
        ],
      ),
    );
    if (end ?? false) await coach.endDeloadWeek(week, now: CoachToday.now());
  }
}

/// The deload week as a strip of days, then the day normal progression
/// resumes: deload days tinted, today outlined, a dot under days with a
/// workout logged.
class DeloadStrip extends StatelessWidget {
  const DeloadStrip({super.key, required this.week, required this.sessions});

  final DeloadWindow week;
  final List<TrainedSession> sessions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final now = CoachToday.now();
    final days = calendarDaysBetween(week.start, week.end);
    final trained = {
      for (final s in sessions) DateTime(s.date.year, s.date.month, s.date.day),
    };
    return Semantics(
      label: l10n.coachDeloadStripLabel,
      child: Row(
        children: [
          for (var i = 0; i <= days; i++)
            Expanded(
              child: _Day(
                date: DateTime(
                  week.start.year,
                  week.start.month,
                  week.start.day + i,
                ),
                deload: i < days,
                today: calendarDaysBetween(week.start, now) == i,
                trained: trained.contains(
                  DateTime(
                    week.start.year,
                    week.start.month,
                    week.start.day + i,
                  ),
                ),
                locale: locale,
                scheme: scheme,
              ),
            ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.deload,
    required this.today,
    required this.trained,
    required this.locale,
    required this.scheme,
  });

  final DateTime date;
  final bool deload;
  final bool today;
  final bool trained;
  final String locale;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = deload ? scheme.onTertiary : scheme.onSurface;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: deload ? scheme.tertiary : scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: today ? Border.all(color: scheme.primary, width: 2) : null,
      ),
      child: Column(
        children: [
          Text(
            DateFormat.E(locale).format(date),
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: theme.textTheme.labelSmall?.copyWith(color: fg),
          ),
          Text(
            '${date.day}',
            style: theme.textTheme.titleSmall?.copyWith(color: fg),
          ),
          // One height for the dot and the arrow, or the last day stands out.
          SizedBox(
            height: 12,
            child: Icon(
              deload ? Icons.circle : Icons.play_arrow,
              size: deload ? 6 : 12,
              color: deload
                  ? (trained ? fg : Colors.transparent)
                  : scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}
