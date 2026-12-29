import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../coach/readiness.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/coach_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_spacing.dart';

/// The readiness check-in (docs/COACH.md § 14) at the top of a workout:
/// sleep, soreness and energy, one tap each, then Save; or Skip. Only with
/// the Settings switch on and the coach on, before the workout's first set,
/// and only until the workout has a check-in or it was skipped.
class ReadinessCheckInCard extends StatefulWidget {
  const ReadinessCheckInCard({
    super.key,
    required this.workoutId,
    required this.hasSets,
  });

  final int? workoutId;

  /// The workout already has a set: too late to ask.
  final bool hasSets;

  @override
  State<ReadinessCheckInCard> createState() => _ReadinessCheckInCardState();
}

class _ReadinessCheckInCardState extends State<ReadinessCheckInCard> {
  int? _sleep;
  int? _soreness;
  int? _energy;

  @override
  void didUpdateWidget(ReadinessCheckInCard old) {
    super.didUpdateWidget(old);
    // Another workout, another day: nothing tapped for the last one holds.
    if (old.workoutId != widget.workoutId) {
      _sleep = _soreness = _energy = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final asks = context.select<UserProvider, bool>((u) => u.readinessPrompt);
    final coach = context.watch<CoachProvider>();
    final id = widget.workoutId;
    if (!asks ||
        !coach.enabled ||
        id == null ||
        widget.hasSets ||
        coach.readinessSkipped(id) ||
        coach.readinessFor(id) != null ||
        !coach.readinessLoaded(id)) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final complete = _sleep != null && _soreness != null && _energy != null;

    // The first item of the workout's list, which pads the sides.
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Card(
        // Lined up with the exercise cards below (the list's default card
        // margin).
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.bedtime_outlined,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.readinessTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.readinessSubtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _Question(
                label: l10n.readinessSleep,
                answers: [
                  l10n.readinessSleepBad,
                  l10n.readinessSleepOk,
                  l10n.readinessSleepGood,
                ],
                value: _sleep,
                onChanged: (v) => setState(() => _sleep = v),
              ),
              _Question(
                label: l10n.readinessSoreness,
                answers: [
                  l10n.readinessSorenessBad,
                  l10n.readinessSorenessOk,
                  l10n.readinessSorenessGood,
                ],
                value: _soreness,
                onChanged: (v) => setState(() => _soreness = v),
              ),
              _Question(
                label: l10n.readinessEnergy,
                answers: [
                  l10n.readinessEnergyBad,
                  l10n.readinessEnergyOk,
                  l10n.readinessEnergyGood,
                ],
                value: _energy,
                onChanged: (v) => setState(() => _energy = v),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    TextButton(
                      onPressed: () => coach.skipReadiness(id),
                      child: Text(l10n.readinessSkip),
                    ),
                    FilledButton.tonal(
                      onPressed: complete
                          ? () => coach.saveReadiness(
                              id,
                              ReadinessCheckIn(
                                date: DateTime.now(),
                                sleep: _sleep!,
                                soreness: _soreness!,
                                energy: _energy!,
                              ),
                            )
                          : null,
                      child: Text(l10n.readinessSave),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One question: its label over three answers, 1 (bad) to 3 (good).
class _Question extends StatelessWidget {
  const _Question({
    required this.label,
    required this.answers,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<String> answers;
  final int? value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: AppSpacing.xs),
          SegmentedButton<int>(
            segments: [
              for (var i = 0; i < answers.length; i++)
                ButtonSegment(value: i + 1, label: Text(answers[i])),
            ],
            selected: {?value},
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            onSelectionChanged: (s) {
              if (s.isNotEmpty) onChanged(s.first);
            },
          ),
        ],
      ),
    );
  }
}
