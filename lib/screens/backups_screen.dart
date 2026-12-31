import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../dialogs/passphrase_dialogs.dart';
import '../l10n/app_localizations.dart';
import '../l10n/backup_errors.dart';
import '../providers/user_provider.dart';
import '../services/backup_encryption.dart';
import '../services/backup_rotation.dart';
import '../services/backup_service.dart';
import '../services/backup_verification.dart';
import '../services/database_helper.dart';
import '../services/db_snapshots.dart';
import '../widgets/app_overflow_menu.dart';
import '../widgets/system_nav_bar_spacer.dart';
import 'settings/restore_flow.dart';
import '../widgets/loading_indicator.dart';

/// Settings → Backups (plan 2): the last automatic backup and whether it
/// passed its check, "Back up now", and the dated copies in `Download/PlateLog/auto/`, each restorable.
class BackupsScreen extends StatefulWidget {
  const BackupsScreen({super.key});

  @override
  State<BackupsScreen> createState() => _BackupsScreenState();
}

class _BackupsScreenState extends State<BackupsScreen> {
  List<AutoBackupEntry>? _dated;

  /// The dated copies whose file was deleted outside the app.
  Set<String> _gone = const {};
  UndoableChange? _undo;
  BackupVerification? _verification;
  BackupVerification? _trial;
  BackupLock? _lock;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final dated = await BackupService.datedBackups();
    final undo = await DbSnapshots.pendingUndo();
    final verification = await BackupService.lastVerification();
    final trial = await BackupService.lastTrial();
    final lock = await BackupEncryption.state();
    if (mounted) {
      setState(() {
        _dated = dated;
        _undo = undo;
        _verification = verification;
        _trial = trial;
        _lock = lock;
      });
    }
    // On its own: storage can take long to answer, or never do.
    final gone = await BackupService.goneOf(dated);
    if (mounted && gone != null && identical(_dated, dated)) {
      setState(() => _gone = gone);
    }
  }

  Future<void> _forget(AutoBackupEntry entry) async {
    setState(() => _busy = true);
    try {
      await BackupService.forgetGone(entry.fileName);
      await _load();
    } catch (e) {
      debugPrint('Could not take ${entry.fileName} off the list: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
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
    final failure = outcome.failure;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failure != null
              ? l10n.backupsFailed(backupFailureText(l10n, failure))
              : outcome.shrunk.isNotEmpty
                  ? backupShrankText(l10n, outcome.shrunk)
                  : l10n.backupsSaved,
        ),
      ),
    );
  }

  /// Encrypts the backups from now on, writes the first one, and offers to
  /// delete what anyone can still read.
  Future<void> _encrypt() async {
    final l10n = AppLocalizations.of(context);
    final user = context.read<UserProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final isChange = _lock == BackupLock.on;
    setState(() => _busy = true);
    try {
      final done = await showNewPassphraseDialog(
        context,
        title: isChange ? l10n.backupLockChange : l10n.backupLockTitle,
        explanation: [
          l10n.backupLockNewBody,
          if (isChange) l10n.backupLockChangeBody,
        ].join('\n\n'),
        onChosen: BackupEncryption.turnOn,
      );
      if (!done) return;
      final outcome = await BackupService.run();
      if (outcome.succeeded) await user.recordBackupAt(DateTime.now());
      await _load();
      if (outcome.failure case final failure?) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              l10n.backupsFailed(backupFailureText(l10n, failure)),
            ),
          ),
        );
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(l10n.backupLockDone)));
      // One that shrank may be missing something the older ones have.
      if (outcome.shrunk.isEmpty) await _offerToDeletePlain();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _offerToDeletePlain() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final int count;
    try {
      count = await BackupService.countPlainCopies();
    } catch (e) {
      debugPrint('Could not look for the readable copies: $e');
      return;
    }
    if (count == 0 || !mounted) return;
    final delete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.backupPlainTitle),
        content: Text(l10n.backupPlainBody(count)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.backupPlainKeep),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (delete != true) return;
    final left = await BackupService.deletePlainCopies();
    if (left > 0) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.backupPlainLeft(left))),
      );
    }
    await _load();
  }

  Future<void> _stopEncrypting() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.backupLockTitle),
        content: Text(l10n.backupLockOffConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.backupLockTurnOff),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await BackupEncryption.turnOff();
    await _load();
  }

  /// The copy's contents, or null once a dialog (titled [errorTitle]) has
  /// said why they can't be restored.
  Future<ReadableBackup?> _read(
    AutoBackupEntry entry, {
    String? errorTitle,
  }) async {
    final l10n = AppLocalizations.of(context);
    String error;
    try {
      final contents = await BackupService.readDated(entry.fileName);
      if (contents != null) {
        return await BackupService.readBackupFile(
          contents,
          ask: (opens) async =>
              mounted && await showPassphraseDialog(context, opens),
        );
      }
      error = l10n.backupsMissing;
    } on PassphraseNotGiven {
      return null;
    } on BackupValidationError catch (e) {
      error = backupErrorText(l10n, e);
    } catch (e) {
      error = l10n.settingsReadFailed('$e');
    }
    if (mounted) await showRestoreError(context, error, title: errorTitle);
    return null;
  }

  Future<void> _restore(AutoBackupEntry entry) async {
    setState(() => _busy = true);
    try {
      final picked = await _read(entry);
      if (picked == null || !mounted) return;
      await confirmAndRestore(context, picked);
      if (mounted) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _testRestore(AutoBackupEntry entry) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final picked = await _read(entry, errorTitle: l10n.backupsTestFailed);
      if (picked == null) return;
      await BackupService.testRestore(picked, fileName: entry.fileName);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.backupsTestPassed)),
      );
    } catch (e) {
      if (!mounted) return;
      await showRestoreError(context, trialErrorText(l10n, e),
          title: l10n.backupsTestFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undoChange(UndoableChange change) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _confirmAndUndo(change);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmAndUndo(UndoableChange change) async {
    final l10n = AppLocalizations.of(context);
    final reload = providerReloader(context);
    final lost = await BackupService.workoutsLoggedSince(change);
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(undoTitle(l10n, change)),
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
            child: Text(l10n.backupsUndoConfirmButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await BackupService.undo(change);
      await reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.backupsUndone)),
      );
    } catch (e) {
      if (mounted) {
        await showRestoreError(
          context,
          l10n.settingsRestoreFailedBody(dataErrorText(l10n, e)),
        );
      }
    } finally {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lastBackup = context.watch<UserProvider>().lastBackupAt;
    final dated = _dated;
    final undo = _undo;
    final verification = _verification;
    final trial = _trial;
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
                  if (verification != null) ...[
                    const SizedBox(height: 12),
                    _VerificationLine(verification),
                  ],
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
                title: Text(undoTitle(l10n, undo)),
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
          if (_lock case final lock?) ...[
            const SizedBox(height: 16),
            _LockCard(
              lock: lock,
              enabled: !_busy,
              onEncrypt: _encrypt,
              onStop: _stopEncrypting,
            ),
          ],
          const SizedBox(height: 16),
          Text(l10n.backupsDatedTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l10n.backupsDatedBody, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          if (dated == null)
            const LoadingIndicator()
          else if (dated.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(l10n.backupsDatedEmpty),
            )
          else ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.fact_check_outlined),
                title: Text(l10n.backupsTest),
                subtitle: Text([
                  l10n.backupsTestBody,
                  if (trial != null)
                    l10n.backupsTestLast(formatBackupTime(context, trial.at)),
                ].join('\n')),
                trailing: TextButton(
                  onPressed: _busy ? null : () => _testRestore(dated.first),
                  child: Text(l10n.backupsTestButton),
                ),
              ),
            ),
            for (final entry in dated)
              Card(
                child: ListTile(
                  leading: Icon(
                    entry.fileName.endsWith(BackupService.sealedExtension)
                        ? Icons.lock_outline
                        : Icons.description_outlined,
                  ),
                  title: Text(formatBackupTime(context, entry.writtenAt)),
                  subtitle: Text(
                    _gone.contains(entry.fileName)
                        ? l10n.backupsGone
                        : l10n.settingsBackupSummary(
                            entry.workouts,
                            entry.sets,
                            entry.weightEntries,
                          ),
                  ),
                  trailing: _gone.contains(entry.fileName)
                      ? TextButton(
                          onPressed: _busy ? null : () => _forget(entry),
                          child: Text(l10n.backupsForget),
                        )
                      : TextButton(
                          onPressed: _busy ? null : () => _restore(entry),
                          child: Text(l10n.settingsRestoreButton),
                        ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Whether the backups are encrypted, and the way to change it.
class _LockCard extends StatelessWidget {
  const _LockCard({
    required this.lock,
    required this.enabled,
    required this.onEncrypt,
    required this.onStop,
  });

  final BackupLock lock;
  final bool enabled;
  final VoidCallback onEncrypt;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = lock == BackupLock.keyMissing
        ? Theme.of(context).colorScheme.error
        : null;
    return Card(
      child: ListTile(
        leading: Icon(
          lock == BackupLock.off ? Icons.lock_open_outlined : Icons.lock_outline,
          color: error,
        ),
        title: Text(l10n.backupLockTitle),
        subtitle: Text(
          switch (lock) {
            BackupLock.off => l10n.backupLockOff,
            BackupLock.on => l10n.backupLockOn,
            BackupLock.keyMissing => l10n.backupLockMissing,
          },
          style: error == null ? null : TextStyle(color: error),
        ),
        trailing: lock == BackupLock.off
            ? TextButton(
                onPressed: enabled ? onEncrypt : null,
                child: Text(l10n.backupLockTurnOn),
              )
            : AppOverflowMenu(
                enabled: enabled,
                items: [
                  AppMenuItem(
                    label: l10n.backupLockChange,
                    icon: Icons.password,
                    onSelected: onEncrypt,
                  ),
                  AppMenuItem(
                    label: l10n.backupLockTurnOff,
                    icon: Icons.lock_open_outlined,
                    onSelected: onStop,
                  ),
                ],
              ),
      ),
    );
  }
}

/// What the last backup's check found: what the file holds, or in the error
/// color why it can't be counted on.
class _VerificationLine extends StatelessWidget {
  const _VerificationLine(this.verification);

  final BackupVerification verification;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final time = formatBackupTime(context, verification.at);
    final failure = verification.failure;
    final color =
        failure == null ? theme.colorScheme.primary : theme.colorScheme.error;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          failure == null ? Icons.verified_outlined : Icons.error_outline,
          size: 20,
          color: color,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                failure == null
                    ? l10n.backupsVerified(time)
                    : l10n.backupsNotVerified(time),
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: failure == null ? null : color),
              ),
              Text(
                failure == null
                    ? l10n.settingsBackupSummary(
                        verification.workouts,
                        verification.sets,
                        verification.weightEntries,
                      )
                    : backupFailureText(l10n, failure),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
