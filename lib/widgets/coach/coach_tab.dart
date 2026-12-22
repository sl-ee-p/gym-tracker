import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/coach_provider.dart';
import '../../screens/settings_screen.dart';
import '../../utils/app_spacing.dart';
import 'coach_insights_sheet.dart';
import 'coach_today.dart';
import 'deload_planner.dart';
import 'lift_board.dart';
import 'next_workout_card.dart';
import 'training_block_card.dart';
import 'weekly_review_card.dart';

/// The Coach tab (it replaced Weight in the bottom bar): the Today hub with
/// the next workout, the weekly review and the lift board. See docs/COACH.md
/// §§ 11–15.
class CoachTab extends StatelessWidget {
  const CoachTab({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final enabled = context.select<CoachProvider, bool>((c) => c.enabled);
    if (!enabled) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.coachTitle)),
        body: const _CoachOff(),
      );
    }
    final today = CoachToday.compute(context);
    return CoachTodayScope(
      today: today,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.coachTitle),
          actions: [
            IconButton(
              icon: const Icon(Icons.analytics_outlined),
              tooltip: l10n.coachInsightsTitle,
              onPressed: () => showCoachInsightsSheet(context, today: today),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: const [
            DeloadPlanner(),
            NextWorkoutCard(),
            SizedBox(height: AppSpacing.lg),
            WeeklyReviewCard(),
            SizedBox(height: AppSpacing.lg),
            TrainingBlockCard(),
            SizedBox(height: AppSpacing.sm),
            LiftBoard(),
          ],
        ),
      ),
    );
  }
}

/// The tab stays when the coach is switched off; it only says how to turn
/// it back on.
class _CoachOff extends StatelessWidget {
  const _CoachOff();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_graph, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: AppSpacing.lg),
            Text(l10n.coachTabOffTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.coachTabOffBody,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
              icon: const Icon(Icons.settings),
              label: Text(l10n.coachTabOpenSettings),
            ),
          ],
        ),
      ),
    );
  }
}
