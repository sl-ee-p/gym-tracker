import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/backup_errors.dart';
import '../../l10n/l10n_format.dart';
import '../../providers/body_provider.dart';
import '../../providers/coach_provider.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/rest_timer_controller.dart';
import '../../providers/user_provider.dart';
import '../../providers/workout_provider.dart';
import '../../services/backup_service.dart';
import '../../services/data_reload.dart';
import '../../services/db_snapshots.dart';
import '../../services/device_storage.dart';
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

/// What Undo would take back: "Undo the last restore".
String undoTitle(AppLocalizations l10n, UndoableChange change) =>
    switch (change.reason) {
      DbSnapshots.clearReason => l10n.backupsUndoClear,
      DbSnapshots.mergeReason => l10n.backupsUndoMerge,
      DbSnapshots.coachResetReason => l10n.backupsUndoCoachReset,
      DbSnapshots.repairReason => l10n.backupsUndoRepair,
      _ => l10n.backupsUndoRestore,
    };

/// Reloads every provider from the database, after it was replaced.
Future<void> reloadProviders(BuildContext context) =>
    providerReloader(context)();

/// [reloadProviders] with the providers read now, from a mounted [context],
/// so it still runs if the screen is gone by the time the data is replaced.
Future<void> Function() providerReloader(BuildContext context) {
  final user = context.read<UserProvider>();
  final exercises = context.read<ExerciseProvider>();
  final workouts = context.read<WorkoutProvider>();
  final progress = context.read<ProgressProvider>();
  CoachProvider? coach;
  try {
    coach = context.read<CoachProvider>();
  } on ProviderNotFoundException {
    coach = null; // Some screens' tests run without the coach.
  }
  RestTimerController? restTimer;
  try {
    restTimer = context.read<RestTimerController>();
  } on ProviderNotFoundException {
    restTimer = null; // Nor the rest timer.
  }
  final body = context.read<BodyProvider?>(); // Nor the Body screen's data.
  return () => reloadAllData(
    userProvider: user,
    exerciseProvider: exercises,
    workoutProvider: workouts,
    progressProvider: progress,
    coachProvider: coach,
    bodyProvider: body,
    restTimer: restTimer,
  );
}

Future<void> showRestoreError(
  BuildContext context,
  String message, {
  String? title,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title ?? AppLocalizations.of(context).settingsRestoreFailed),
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

/// Shows what [picked] holds, and on confirmation tries it out in a separate
/// database, writes a safety copy of the current data, restores, and reloads
/// the app. Shared by Restore from
/// a picked file and by the dated copies on the Backups screen. Returns
/// whether the data was replaced.
Future<bool> confirmAndRestore(
  BuildContext context,
  ReadableBackup picked,
) async {
  final reload = providerReloader(context);
  final summary = picked.summary;
  final exportedAt = summary.exportedAt;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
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
          for (final warning in backupWarningTexts(
            AppLocalizations.of(context),
            picked.warnings,
          )) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 20,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(warning)),
              ],
            ),
          ],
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

  try {
    await BackupService.trialRestore(picked.backup, file: picked.file);
  } catch (e) {
    if (context.mounted) {
      final l10n = AppLocalizations.of(context);
      await showRestoreError(
        context,
        // No room is not the backup's fault.
        e is StorageFull
            ? l10n.settingsRestoreFailedBody(dataErrorText(l10n, e))
            : l10n.settingsTrialFailed(trialErrorText(l10n, e)),
      );
    }
    return false;
  }

  final String safetyCopy;
  try {
    safetyCopy = await BackupService.writeSafetyCopy();
  } catch (e) {
    if (context.mounted) {
      final l10n = AppLocalizations.of(context);
      await showRestoreError(
        context,
        l10n.settingsSafetyCopyFailed(dataErrorText(l10n, e)),
      );
    }
    return false;
  }

  try {
    await BackupService.restoreUndoable(picked.backup, file: picked.file);
  } catch (e) {
    if (context.mounted) {
      final l10n = AppLocalizations.of(context);
      await showRestoreError(
        context,
        l10n.settingsRestoreFailedBody(dataErrorText(l10n, e)),
      );
    }
    return false;
  }
  // Even if the lifter left the screen meanwhile: the database is new.
  await reload();
  if (!context.mounted) return true;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(AppLocalizations.of(context).settingsRestored(safetyCopy)),
      duration: const Duration(seconds: 6),
    ),
  );
  return true;
}
