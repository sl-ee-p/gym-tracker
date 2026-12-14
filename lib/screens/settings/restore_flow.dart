import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/backup_errors.dart';
import '../../l10n/l10n_format.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/workout_provider.dart';
import '../../services/backup_service.dart';
import '../../services/data_reload.dart';
import '../../services/database_helper.dart';
import '../../utils/app_date.dart';

/// "Today at 18:04" / "Yesterday at 18:04" / "12/3/2026 at 18:04".
String formatBackupTime(BuildContext context, DateTime time) {
  final l10n = AppLocalizations.of(context);
  final days = daysBetween(time, DateTime.now());
  final clock =
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  if (days == 0) return l10n.settingsTimeToday(clock);
  if (days == 1) return l10n.settingsTimeYesterday(clock);
  return l10n.settingsTimeDate(L10nFormat.date(time), clock);
}

/// Reloads every provider from the database, after it was replaced.
Future<void> reloadProviders(BuildContext context) => reloadAllData(
  userProvider: context.read<UserProvider>(),
  exerciseProvider: context.read<ExerciseProvider>(),
  workoutProvider: context.read<WorkoutProvider>(),
  progressProvider: context.read<ProgressProvider>(),
);

Future<void> showRestoreError(BuildContext context, String message) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(AppLocalizations.of(context).settingsRestoreFailed),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppLocalizations.of(context).commonOk),
        ),
      ],
    ),
  );
}

/// Shows what [picked] holds, and on confirmation writes a safety copy of
/// the current data, restores, and reloads the app. Shared by Restore from
/// a picked file and by the dated copies on the Backups screen. Returns
/// whether the data was replaced.
Future<bool> confirmAndRestore(
  BuildContext context,
  ({Map<String, dynamic> backup, BackupSummary summary}) picked,
) async {
  final summary = picked.summary;
  final exportedAt = summary.exportedAt;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(AppLocalizations.of(context).settingsRestore),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (exportedAt != null)
            Text(
              AppLocalizations.of(context)
                  .settingsBackupFrom(formatBackupTime(context, exportedAt)),
            ),
          const SizedBox(height: 8),
          Text(
            [
              AppLocalizations.of(context).settingsBackupSummary(
                summary.workouts,
                summary.sets,
                summary.weightEntries,
              ),
              if (summary.measurements > 0)
                AppLocalizations.of(context)
                    .settingsBackupMeasurements(summary.measurements),
            ].join(' · '),
          ),
          const SizedBox(height: 12),
          Text(AppLocalizations.of(context).settingsRestoreWarning),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(AppLocalizations.of(context).commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(AppLocalizations.of(context).settingsRestoreButton),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;

  final String safetyCopy;
  try {
    safetyCopy = await BackupService.writeSafetyCopy();
  } catch (e) {
    if (context.mounted) {
      await showRestoreError(
        context,
        AppLocalizations.of(context).settingsSafetyCopyFailed('$e'),
      );
    }
    return false;
  }

  try {
    await BackupService.restoreUndoable(picked.backup);
  } catch (e) {
    if (context.mounted) {
      final l10n = AppLocalizations.of(context);
      await showRestoreError(
        context,
        l10n.settingsRestoreFailedBody(
          e is FormatException ? backupErrorText(l10n, e) : '$e',
        ),
      );
    }
    return false;
  }
  if (!context.mounted) return true;
  await reloadProviders(context);
  if (!context.mounted) return true;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(AppLocalizations.of(context).settingsRestored(safetyCopy)),
      duration: const Duration(seconds: 6),
    ),
  );
  return true;
}
