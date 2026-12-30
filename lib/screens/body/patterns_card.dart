import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/adaptive_energy.dart' show energyWeeks;
import '../../body/habit_patterns.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/body_provider.dart';
import '../../providers/coach_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../widgets/body/body_state.dart';
import 'panel_parts.dart';
import 'weight_note.dart';

/// How workouts went after good and after poor days, once there are enough of
/// both. Nothing until then.
class PatternsCard extends StatefulWidget {
  const PatternsCard({super.key, required this.state});

  final BodyState state;

  @override
  State<PatternsCard> createState() => _PatternsCardState();
}

class _PatternsCardState extends State<PatternsCard> {
  List<HabitPattern> _patterns = const [];
  bool _loadedOnce = false;
  int _lastWorkoutCount = -1;
  int _lastProteinTarget = -1;

  @override
  void initState() {
    super.initState();
    _maybeLoad();
  }

  @override
  void didUpdateWidget(PatternsCard old) {
    super.didUpdateWidget(old);
    _maybeLoad();
  }

  void _maybeLoad() {
    final body = context.read<BodyProvider>();
    if (!body.isLoaded) return;
    final workoutCount = body.workoutDates.length;
    final proteinTarget = widget.state.proteinTarget;
    if (_loadedOnce &&
        workoutCount == _lastWorkoutCount &&
        proteinTarget == _lastProteinTarget) {
      return;
    }
    _loadedOnce = true;
    _lastWorkoutCount = workoutCount;
    _lastProteinTarget = proteinTarget;
    _load();
  }

  Future<void> _load() async {
    final body = context.read<BodyProvider>();
    final coach = context.read<CoachProvider?>();
    if (coach == null || widget.state.isMinor) return;
    // Reading how every workout went takes a moment: not for someone who has
    // hardly logged a workout over the last half year.
    final from = addDays(startOfDay(BodyProvider.now()), -7 * energyWeeks);
    final recentWorkouts = body.workoutDates
        .where((date) => !date.isBefore(from))
        .length;
    if (recentWorkouts < HabitPattern.leastWorkouts) return;
    try {
      final days = await body.trainedDays(
        await coach.workoutPerformances(),
        proteinTarget: widget.state.proteinTarget,
      );
      if (!mounted) return;
      final patterns = habitPatterns(days);
      setState(() => _patterns = patterns);
    } catch (e) {
      debugPrint('Body: could not compare the workouts: $e');
    }
  }

  static String _percent(double change) =>
      '${formatSigned((change * 1000).roundToDouble() / 10)}%';

  @override
  Widget build(BuildContext context) {
    if (_patterns.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    String group(PatternGroup group) =>
        l10n.patternGroup(group.workouts, '${group.sets.round()}');
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: PanelCard(
        title: l10n.patternsTitle,
        children: [
          PanelNote(l10n.patternsIntro),
          for (final pattern in _patterns) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(switch (pattern.kind) {
              PatternKind.sleep => l10n.patternSleep,
              PatternKind.protein => l10n.patternProtein,
              PatternKind.energy => l10n.patternEnergy,
            }, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            PanelFigures([
              PanelFigure(
                value: _percent(pattern.good.change),
                label: [
                  switch (pattern.kind) {
                    PatternKind.sleep => l10n.patternSleepGood,
                    PatternKind.protein => l10n.patternProteinGood,
                    PatternKind.energy => l10n.patternEnergyGood,
                  },
                  group(pattern.good),
                ].join('\n'),
              ),
              PanelFigure(
                value: _percent(pattern.poor.change),
                label: [
                  switch (pattern.kind) {
                    PatternKind.sleep => l10n.patternSleepPoor,
                    PatternKind.protein => l10n.patternProteinPoor,
                    PatternKind.energy => l10n.patternEnergyPoor,
                  },
                  group(pattern.poor),
                ].join('\n'),
              ),
            ]),
            const SizedBox(height: AppSpacing.xs),
            Text(
              pattern.isClear ? l10n.patternClear : l10n.patternUnclear,
              style: theme.textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          PanelNote(l10n.patternsNote),
        ],
      ),
    );
  }
}
