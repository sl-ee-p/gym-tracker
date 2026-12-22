import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/backup_errors.dart';
import '../../providers/coach_provider.dart';

/// "Reset what the coach learned" (docs/COACH.md § 14): deletes the
/// lifter's ratings of [exerciseId] ([exerciseName] for the dialog), or of
/// every exercise when null, after a confirm dialog that says how many.
/// Settings → Backups can undo it.
Future<void> confirmCoachReset(
  BuildContext context, {
  int? exerciseId,
  String? exerciseName,
}) async {
  final coach = context.read<CoachProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  final count = await coach.ratingCount(exerciseId: exerciseId);
  if (!context.mounted) return;
  if (count == 0) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.coachResetNothing)));
    return;
  }
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.coachResetConfirmTitle),
      content: Text(
        exerciseId == null
            ? l10n.coachResetAllBody(count)
            : l10n.coachResetExerciseBody(count, exerciseName ?? ''),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.coachResetConfirm),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    await coach.resetLearned(exerciseId: exerciseId);
    messenger.showSnackBar(SnackBar(content: Text(l10n.coachResetDone)));
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.coachResetFailed(dataErrorText(l10n, e)))),
    );
  }
}
