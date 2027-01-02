import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../l10n/load_format.dart';
import '../models/exercise.dart';
import '../models/feature_settings.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../utils/app_spacing.dart';
import '../utils/odd_set.dart';

/// Asks "Is that right?" before a set whose weight or reps are far over
/// anything logged of [exercise] so far (`odd_set.dart`); answers whether to
/// save it. True without asking for every other set, when the lifter doesn't
/// want the question, and when the history can't be read: this must never
/// keep a set from being logged.
///
/// [except] is the set being edited, which is no measure of itself.
Future<bool> confirmOddSet(
  BuildContext context, {
  required Exercise exercise,
  double? weightKg,
  int? reps,
  int? except,
}) async {
  // Null without one above (widget tests).
  final workouts = context.read<WorkoutProvider?>();
  final id = exercise.id;
  if (workouts == null || id == null) return true;
  if (!context.read<UserProvider>().settings(WorkoutSettings.oddSetQuestion)) {
    return true;
  }
  final ({double? weight, int? reps}) best;
  try {
    best = await workouts.mostLoggedOf(id, except: except);
  } catch (e) {
    debugPrint('Could not compare the set with the others: $e');
    return true;
  }
  final oddWeight = weightKg != null && isOddWeight(weightKg, best.weight);
  final oddReps = reps != null && isOddReps(reps, best.reps);
  if (!oddWeight && !oddReps || !context.mounted) return true;

  final unit = context.read<UserProvider>().weightUnit;
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      final theme = Theme.of(context).textTheme;
      String load(double kg) =>
          formatLoad(kg, unit: unit, type: exercise.loadType, l10n: l10n);
      return AlertDialog(
        title: Text(l10n.oddSetTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (typed, most) in [
              if (oddWeight)
                (
                  load(weightKg),
                  switch (best.weight) {
                    final kg? => load(kg),
                    null => null,
                  },
                ),
              if (oddReps)
                (l10n.commonRepCount(reps), l10n.commonRepCount(best.reps!)),
            ]) ...[
              Text(typed, style: theme.titleMedium),
              if (most != null) Text(l10n.oddSetMost(most)),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.oddSetCorrect),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonSave),
          ),
        ],
      );
    },
  );
  return answer ?? false;
}
