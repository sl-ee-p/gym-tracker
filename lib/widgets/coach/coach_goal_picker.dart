import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../coach/coach_goal.dart';
import '../../coach/coach_models.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/coach_provider.dart';
import '../../providers/user_provider.dart';

/// The goal's name ("Strength").
String coachGoalName(AppLocalizations l10n, CoachGoal goal) => switch (goal) {
  CoachGoal.balanced => l10n.coachGoalBalanced,
  CoachGoal.strength => l10n.coachGoalStrength,
  CoachGoal.size => l10n.coachGoalSize,
  CoachGoal.maintain => l10n.coachGoalMaintain,
};

/// What the goal does, in one line.
String coachGoalBody(AppLocalizations l10n, CoachGoal goal) => switch (goal) {
  CoachGoal.balanced => l10n.coachGoalBalancedBody,
  CoachGoal.strength => l10n.coachGoalStrengthBody,
  CoachGoal.size => l10n.coachGoalSizeBody,
  CoachGoal.maintain => l10n.coachGoalMaintainBody,
};

/// A running block's name ("Strength block").
String coachBlockName(AppLocalizations l10n, CoachGoal goal) => switch (goal) {
  CoachGoal.balanced => l10n.coachBlockNameBalanced,
  CoachGoal.strength => l10n.coachBlockNameStrength,
  CoachGoal.size => l10n.coachBlockNameSize,
  CoachGoal.maintain => l10n.coachBlockNameMaintain,
};

/// The rep-range line of the coach card and the Why sheet: learned, the
/// default, moved by the training goal, or chosen by the lifter.
String coachRangeText(BuildContext context, RepRange range) {
  final l10n = AppLocalizations.of(context);
  if (range.blockWeek) return l10n.coachRepRangeBlock;
  if (range.own) {
    return range.bothSides
        ? l10n.coachRepRangeOwnBothSides(
            range.lo,
            range.hi,
            range.lo ~/ 2,
            range.hi ~/ 2,
          )
        : l10n.coachRepRangeOwn(range.lo, range.hi);
  }
  if (range.goalAdjusted && range.bothSides) {
    return l10n.coachRepRangeGoalBothSides(
      range.lo,
      range.hi,
      coachGoalName(l10n, context.read<CoachProvider>().goal),
      range.lo ~/ 2,
      range.hi ~/ 2,
      range.usualHi!,
    );
  }
  if (range.goalAdjusted) {
    return l10n.coachRepRangeGoal(
      range.lo,
      range.hi,
      coachGoalName(l10n, context.read<CoachProvider>().goal),
      range.usualHi!,
    );
  }
  return range.learned
      ? l10n.coachRepRangeLearned(range.lo, range.hi)
      : l10n.coachRepRangeDefault(range.lo, range.hi);
}

/// The four goals as radio rows, each with its one-line description.
class CoachGoalChoices extends StatelessWidget {
  const CoachGoalChoices({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final CoachGoal value;
  final ValueChanged<CoachGoal> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return RadioGroup<CoachGoal>(
      groupValue: value,
      onChanged: (g) {
        if (g != null) onChanged(g);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final goal in CoachGoal.values)
            RadioListTile<CoachGoal>(
              contentPadding: EdgeInsets.zero,
              value: goal,
              title: Text(coachGoalName(l10n, goal)),
              subtitle: Text(coachGoalBody(l10n, goal)),
            ),
        ],
      ),
    );
  }
}

/// Settings → Training goal: picks a goal and saves it on tap.
Future<void> showCoachGoalDialog(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final user = context.read<UserProvider>();
  final goal = await showDialog<CoachGoal>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.coachGoalSettingTitle),
      contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      content: SingleChildScrollView(
        child: CoachGoalChoices(
          value: user.coachGoal,
          onChanged: (g) => Navigator.of(context).pop(g),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
      ],
    ),
  );
  if (goal != null && goal != user.coachGoal) await user.updateCoachGoal(goal);
}
