import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/body_light.dart';
import '../../body/body_math.dart';
import '../../l10n/app_localizations.dart';
import '../../models/habit_definition.dart';
import '../../providers/body_provider.dart';
import '../../screens/body/body_labels.dart';
import '../../screens/body/body_screen.dart';
import '../../screens/body/habit_sheet.dart';
import '../../screens/body/macros_screen.dart';
import '../../utils/app_spacing.dart';
import 'body_scene.dart';
import 'body_state.dart';
import 'habit_icon.dart';
import 'macro_ring.dart';
import 'macro_tile.dart';

/// Home's way into the Body screen: the figure with today's work, the day's
/// score and the habits so far.
class BodyHomeCard extends StatefulWidget {
  const BodyHomeCard({super.key});

  @override
  State<BodyHomeCard> createState() => _BodyHomeCardState();
}

class _BodyHomeCardState extends State<BodyHomeCard> {
  @override
  void initState() {
    super.initState();
    // Again each time Home is shown: measurements change without a notify.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<BodyProvider>().refresh());
    });
  }

  /// What was built last, kept while another page covers it (`BodyScreen`).
  Widget? _card;

  @override
  Widget build(BuildContext context) {
    final card = _card;
    if (card != null && !TickerMode.valuesOf(context).enabled) return card;
    return _card = _build(context);
  }

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final state = BodyState.of(context);
    final score = state.score;
    final workout = state.workout;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const BodyScreen())),
        child: SizedBox(
          height: math.max(
            232,
            232 * MediaQuery.textScalerOf(context).scale(14) / 14,
          ),
          child: Stack(
            // As wide as the card, not as the words on its right half.
            fit: StackFit.expand,
            children: [
              // Behind the whole card, so its light isn't cut off anywhere.
              Positioned.fill(
                child: ExcludeSemantics(
                  child: IgnorePointer(
                    child: LayoutBuilder(
                      builder: (context, constraints) => BodyScene(
                        shape: state.shape,
                        heat: state.heat(GlowPeriod.today),
                        light: state.settings.light ?? BodyLight.at(state.now),
                        score: state.settings.hideDayScore
                            ? null
                            : score.points / 100,
                        background: scheme.surfaceContainerLow,
                        padding: EdgeInsets.fromLTRB(
                          4,
                          10,
                          constraints.maxWidth * .53,
                          6,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              FractionallySizedBox(
                alignment: Alignment.centerRight,
                widthFactor: .53,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.bodyTitle,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                      const Spacer(),
                      if (!state.settings.hideDayScore)
                        Semantics(
                          label: l10n.bodyScoreLabel(score.points),
                          excludeSemantics: true,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '${score.points}',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontSize: 32,
                                  color: scheme.secondary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(l10n.bodyScoreOf, style: muted),
                              ),
                            ],
                          ),
                        ),
                      Text(
                        state.isRestDay
                            ? l10n.bodyRestDay
                            : workout == null || workout.planned == 0
                            ? l10n.bodyNoWorkout
                            : workout.count(l10n, l10n.bodyCardSets),
                        maxLines: 2,
                        style: muted,
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          for (final habit in state.pinnedHabits) ...[
                            _Habit(habit: habit, state: state),
                          ],
                          if (!state.isMinor) ...[
                            _QuickTap(
                              label: l10n.macroTitle,
                              value: macroSummary(context, state),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const MacrosScreen(),
                                ),
                              ),
                              child: MacroRing(
                                progress: state.macroProgress(
                                  state.eaten,
                                  state.now,
                                ),
                                isProteinOnly: state.settings.hideCalories,
                                size: 28,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Habit extends StatelessWidget {
  const _Habit({required this.habit, required this.state});

  final HabitDefinition habit;
  final BodyState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final format = HabitFormat(context, state.settings);
    final value = format.full(habit, state.habitValue(habit));
    return _QuickTap(
      label: habit.label(l10n),
      value: habit.isCheck
          ? value
          : l10n.bodyHabitProgress(
              value,
              format.full(habit, state.habitTarget(habit)),
            ),
      onTap: () => showHabitSheet(context, habit),
      child: HabitIcon(
        habit: habit,
        progress: state.habitProgress(habit),
        size: 28,
      ),
    );
  }
}

/// A small drawing on the card that opens its own page: a glass of water is
/// logged from Home without a stop at the figure. As much room for a finger as
/// four of them leave one another.
class _QuickTap extends StatelessWidget {
  const _QuickTap({
    required this.label,
    required this.value,
    required this.onTap,
    required this.child,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    value: value,
    excludeSemantics: true,
    onTap: onTap,
    child: InkResponse(
      onTap: onTap,
      radius: 22,
      child: SizedBox(width: 36, height: 44, child: Center(child: child)),
    ),
  );
}
