import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../l10n/backup_errors.dart';
import '../providers/user_provider.dart';
import '../services/backup_rotation.dart';
import '../services/backup_service.dart';
import '../services/database_helper.dart';
import '../services/db_snapshots.dart';
import '../widgets/system_nav_bar_spacer.dart';
import 'settings/restore_flow.dart';

/// Settings → Backups (plan 2): the last automatic backup, "Back up now",
/// and the dated copies in `Download/PlateLog/auto/`, each restorable.
class BackupsScreen extends StatefulWidget {
  const BackupsScreen({super.key});

  @override
  State<BackupsScreen> createState() => _BackupsScreenState();
}

class _BackupsScreenState extends State<BackupsScreen> {
  List<AutoBackupEntry>? _dated;
  UndoableChange? _undo;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final dated = await BackupService.datedBackups();
    final undo = await DbSnapshots.pendingUndo();
    if (mounted) {
      setState(() {
        _dated = dated;
        _undo = undo;
      });
    }
  }

  Future<void> _backUpNow() async {
    setState(() => _busy = true);
    final userProvider = context.read<UserProvider>();
    final outcome = await BackupService.run();
    if (outcome.succeeded) await userProvider.recordBackupAt(DateTime.now());
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          outcome.succeeded
              ? (outcome.shrank ? l10n.workoutBackupShrank : l10n.backupsSaved)
              : l10n.settingsExportFailed(
                  outcome.error ?? l10n.commonUnknownError,
                ),
        ),
      ),
    );
  }

  Future<void> _restore(AutoBackupEntry entry) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final String? contents;
      try {
        contents = await BackupService.readDated(entry.fileName);
      } catch (e) {
        if (mounted) {
          await showRestoreError(context, l10n.settingsReadFailed('$e'));
        }
        return;
      }
      if (!mounted) return;
      if (contents == null) {
        await showRestoreError(context, l10n.backupsMissing);
        return;
      }
      final ({Map<String, dynamic> backup, BackupSummary summary}) picked;
      try {
        picked = BackupService.readBackup(contents);
      } on FormatException catch (e) {
        await showRestoreError(context, backupErrorText(l10n, e));
        return;
      }
      if (!mounted) return;
      await confirmAndRestore(context, picked);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undoChange(UndoableChange change) async {
    final l10n = AppLocalizations.of(context);
    final reload = providerReloader(context);
    final lost = await BackupService.workoutsLoggedSince(change);
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_undoTitle(l10n, change)),
        content: Text([
          l10n.backupsUndoConfirm,
          if (lost > 0) l10n.backupsUndoDropsWorkouts(lost),
        ].join('\n\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.backupsUndo),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await BackupService.undo(change);
      await reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.backupsUndone)),
      );
    } catch (e) {
      if (mounted) {
        await showRestoreError(context, l10n.settingsRestoreFailedBody('$e'));
      }
    } finally {
      await _load();
      if (mounted) setState(() => _busy = false);
    }
  }

  String _undoTitle(AppLocalizations l10n, UndoableChange change) =>
      change.reason == DbSnapshots.clearReason
          ? l10n.backupsUndoClear
          : l10n.backupsUndoRestore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lastBackup = context.watch<UserProvider>().lastBackupAt;
    final dated = _dated;
    final undo = _undo;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.backupsTitle)),
      bottomNavigationBar: const SystemNavBarSpacer(),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lastBackup == null
                        ? l10n.backupsNever
                        : l10n.settingsLastBackup(
                            formatBackupTime(context, lastBackup),
                          ),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.settingsAutoBackupBody,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _backUpNow,
                    icon: const Icon(Icons.backup_outlined),
                    label: Text(l10n.backupsNow),
                  ),
                ],
              ),
            ),
          ),
          if (undo != null) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.undo),
                title: Text(_undoTitle(l10n, undo)),
                subtitle: Text(
                  l10n.backupsUndoBody(formatBackupTime(context, undo.at)),
                ),
                trailing: TextButton(
                  onPressed: _busy ? null : () => _undoChange(undo),
                  child: Text(l10n.backupsUndo),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(l10n.backupsDatedTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l10n.backupsDatedBody, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          if (dated == null)
            const Center(child: CircularProgressIndicator())
          else if (dated.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(l10n.backupsDatedEmpty),
            )
          else
            for (final entry in dated)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(formatBackupTime(context, entry.writtenAt)),
                  subtitle: Text(
                    l10n.settingsBackupSummary(
                      entry.workouts,
                      entry.sets,
                      entry.weightEntries,
                    ),
                  ),
                  trailing: TextButton(
                    onPressed: _busy ? null : () => _restore(entry),
                    child: Text(l10n.settingsRestoreButton),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
