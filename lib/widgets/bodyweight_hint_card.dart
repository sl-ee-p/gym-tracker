import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../models/exercise.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/workout_provider.dart';
import '../utils/app_spacing.dart';

/// "Looks like a bodyweight lift. Mark it?" (plan 5, B1), on an exercise's
/// details page when every working set was logged under 1 kg, the way the
/// owner logs pull-ups (0.1 kg). Marking it can also rewrite those
/// placeholder weights to 0 kg added: the lifter's explicit choice, in one
/// transaction, after a database snapshot. "Not now" hides it for good.
class BodyweightHintCard extends StatefulWidget {
  const BodyweightHintCard({super.key, required this.exercise});

  final Exercise exercise;

  /// The ids whose hint was dismissed, in SharedPreferences.
  static const dismissedKey = 'bodyweight_hint_dismissed';

  @override
  State<BodyweightHintCard> createState() => _BodyweightHintCardState();
}

class _BodyweightHintCardState extends State<BodyweightHintCard> {
  /// The placeholder set count, or null when the hint doesn't apply.
  late Future<int?> _placeholders;

  /// Dismissed, or marked: gone at once, without waiting on the database.
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    _placeholders = _load();
  }

  Future<int?> _load() async {
    final exercise = widget.exercise;
    if (exercise.id == null ||
        !exercise.isWeightBased ||
        exercise.loadType != LoadType.external) {
      return null;
    }
    final prefs = await SharedPreferences.getInstance();
    final dismissed =
        prefs.getStringList(BodyweightHintCard.dismissedKey) ?? const [];
    if (dismissed.contains('${exercise.id}')) return null;
    if (!mounted) return null;
    return context.read<ExerciseProvider>().placeholderWorkingSets(
      exercise.id!,
    );
  }

  Future<void> _dismiss() async {
    setState(() => _hidden = true);
    final prefs = await SharedPreferences.getInstance();
    final dismissed =
        prefs.getStringList(BodyweightHintCard.dismissedKey) ?? const [];
    await prefs.setStringList(
      BodyweightHintCard.dismissedKey,
      {...dismissed, '${widget.exercise.id}'}.toList(),
    );
  }

  Future<void> _mark() async {
    final l = AppLocalizations.of(context);
    final rewrite = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.bodyweightHintDialogTitle(widget.exercise.name)),
        content: Text(l.bodyweightHintDialogBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l.commonCancel),
          ),
          TextButton(
            key: const ValueKey('bodyweightKeepWeights'),
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.bodyweightHintKeep),
          ),
          FilledButton(
            key: const ValueKey('bodyweightRewrite'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.bodyweightHintRewrite),
          ),
        ],
      ),
    );
    if (rewrite == null || !mounted) return;
    setState(() => _hidden = true);
    WorkoutProvider? workouts;
    ProgressProvider? progress;
    try {
      workouts = context.read<WorkoutProvider>();
    } on ProviderNotFoundException {
      workouts = null;
    }
    try {
      progress = context.read<ProgressProvider>();
    } on ProviderNotFoundException {
      progress = null;
    }
    final int rewritten;
    try {
      rewritten = await context.read<ExerciseProvider>().markBodyweight(
        widget.exercise.id!,
        rewritePlaceholders: rewrite,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _hidden = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.commonSaveFailed('$e'))),
      );
      return;
    }
    // Switching loadType recalculates personal records even when placeholder
    // weights are kept, so refresh workouts and progress without stopping an
    // active rest timer via reloadAllData.
    await workouts?.loadActiveWorkout();
    await workouts?.loadWorkoutHistory();
    await progress?.reload();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l.bodyweightHintDone(rewritten))));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int?>(
      future: _placeholders,
      builder: (context, snapshot) {
        final sets = snapshot.data;
        if (sets == null || _hidden) return const SizedBox.shrink();
        final l = AppLocalizations.of(context);
        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          child: Card(
            key: const ValueKey('bodyweightHintCard'),
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.bodyweightHintTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(l.bodyweightHintBody(sets)),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: AppSpacing.sm,
                    children: [
                      TextButton(
                        onPressed: _dismiss,
                        child: Text(l.bodyweightHintNotNow),
                      ),
                      FilledButton(
                        key: const ValueKey('bodyweightMark'),
                        onPressed: _mark,
                        child: Text(l.bodyweightHintMark),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
