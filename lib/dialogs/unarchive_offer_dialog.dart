import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/exercise.dart';
import '../providers/exercise_provider.dart';

/// A name typed for a new exercise belongs to an archived one (audit I5):
/// offer that exercise back instead of a dead end, since an archived name
/// can't be reused. Returns whether it was unarchived.
Future<bool> offerUnarchive(BuildContext context, Exercise archived) async {
  final l10n = AppLocalizations.of(context);
  final provider = context.read<ExerciseProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.exerciseArchivedTitle(archived.name)),
      content: Text(l10n.exerciseArchivedBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.exercisesUnarchive),
        ),
      ],
    ),
  );
  if (confirmed != true || archived.id == null) return false;
  await provider.unarchive(archived.id!);
  messenger.showSnackBar(
    SnackBar(content: Text(l10n.exerciseUnarchived(archived.name))),
  );
  return true;
}
