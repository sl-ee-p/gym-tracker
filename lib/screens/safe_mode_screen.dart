import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../services/database_helper.dart';
import '../services/export_service.dart';

/// Shown instead of the app when the database can't be opened, almost
/// always a schema upgrade that threw (plan 2, S2). The file was already
/// put back as it was, so this only offers a way to keep a copy, report the
/// error, and try again.
class SafeModeScreen extends StatefulWidget {
  const SafeModeScreen({
    super.key,
    required this.failure,
    required this.onRetry,
  });

  final DatabaseOpenFailure failure;
  final VoidCallback onRetry;

  @override
  State<SafeModeScreen> createState() => _SafeModeScreenState();
}

class _SafeModeScreenState extends State<SafeModeScreen> {
  bool _exporting = false;

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _exporting = true);
    try {
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      // The -wal and -shm files keep their SQLite names next to the main
      // file, so the three open together as one database.
      String? location;
      for (final file in await DatabaseHelper.databaseFiles(
        widget.failure.path,
      )) {
        final suffix = file.path.substring(widget.failure.path.length);
        final saved = await ExportService.exportBytesToDownloads(
          fileName: 'platelog_database_$stamp.db$suffix',
          bytes: await file.readAsBytes(),
        );
        location ??= saved;
      }
      if (location == null) {
        throw FileSystemException('Not found', widget.failure.path);
      }
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.safeModeExported(location))),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.settingsExportFailed('$e'))),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final error = '${widget.failure.error}';
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(Icons.healing, size: 56, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(l10n.safeModeTitle, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 12),
            Text(
              widget.failure.snapshot != null
                  ? l10n.safeModeBody
                  : l10n.safeModeBodyOpen,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                error,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _exporting ? null : _export,
              icon: const Icon(Icons.save_alt),
              label: Text(l10n.safeModeExport),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: error));
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.safeModeCopied)),
                );
              },
              icon: const Icon(Icons.copy),
              label: Text(l10n.safeModeCopyError),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: widget.onRetry,
              child: Text(l10n.commonRetry),
            ),
          ],
        ),
      ),
    );
  }
}
