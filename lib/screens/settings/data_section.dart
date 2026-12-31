import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../dialogs/passphrase_dialogs.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/backup_errors.dart';
import '../../providers/user_provider.dart';
import '../../services/backup_encryption.dart';
import '../../services/backup_service.dart';
import '../../services/body_photo_store.dart';
import '../../services/backup_verification.dart';
import '../../services/database_helper.dart';
import '../../services/export_service.dart';
import '../../services/file_share.dart';
import '../../services/pdf_report_service.dart';
import '../../widgets/app_overflow_menu.dart';
import '../backups_screen.dart';
import 'restore_flow.dart';

/// What an export writes. [label] is the menu entry; [extension] and
/// [description] feed the filename and the completion dialog.
enum _ExportFormat {
  json('Everything (JSON)', 'json',
      'every table, the format to keep for a full backup'),
  zip('Everything (.zip)', 'zip', 'the full backup and every spreadsheet'),
  csvSets('Sets (CSV)', 'csv', 'one row per logged set'),
  csvWorkouts('Workouts (CSV)', 'csv', 'one row per completed workout'),
  csvWeight('Body weight (CSV)', 'csv', 'one row per weight entry'),
  csvMeasurements('Measurements (CSV)', 'csv', 'one row per body measurement'),
  csvHabits('Habits (CSV)', 'csv', 'one row per habit and day'),
  csvFood('Food (CSV)', 'csv', 'one row per food eaten'),
  pdf('Workout report (PDF)', 'pdf', 'a printable history of your workouts');

  const _ExportFormat(this.label, this.extension, this.description);

  final String label;
  final String extension;
  final String description;

  /// [label] in the app's language.
  String labelOf(AppLocalizations l10n) => switch (this) {
        json => l10n.exportJson,
        zip => l10n.exportZip,
        csvSets => l10n.exportSets,
        csvWorkouts => l10n.exportWorkouts,
        csvWeight => l10n.exportWeight,
        csvMeasurements => l10n.exportMeasurements,
        csvHabits => l10n.exportHabits,
        csvFood => l10n.exportFood,
        pdf => l10n.exportPdf,
      };

  /// [description] in the app's language.
  String descriptionOf(AppLocalizations l10n) => switch (this) {
        json => l10n.exportJsonBody,
        zip => l10n.exportZipBody,
        csvSets => l10n.exportSetsBody,
        csvWorkouts => l10n.exportWorkoutsBody,
        csvWeight => l10n.exportWeightBody,
        csvMeasurements => l10n.exportMeasurementsBody,
        csvHabits => l10n.exportHabitsBody,
        csvFood => l10n.exportFoodBody,
        pdf => l10n.exportPdfBody,
      };

  /// Distinguishes the CSVs from each other on disk — they used to be a
  /// single "csv" export, so the bare timestamped name is no longer enough.
  String get fileSuffix => switch (this) {
        _ExportFormat.json || _ExportFormat.zip => 'export',
        _ExportFormat.csvSets => 'sets',
        _ExportFormat.csvWorkouts => 'workouts',
        _ExportFormat.csvWeight => 'weight',
        _ExportFormat.csvMeasurements => 'measurements',
        _ExportFormat.csvHabits => 'habits',
        _ExportFormat.csvFood => 'food',
        _ExportFormat.pdf => 'report',
      };

  String get mimeType => switch (extension) {
        'json' => 'application/json',
        'zip' => 'application/zip',
        'pdf' => 'application/pdf',
        _ => 'text/csv',
      };
}

/// Settings: backup, export, restore and clear.
class DataSection extends StatefulWidget {
  const DataSection({super.key});

  @override
  State<DataSection> createState() => _DataSectionState();
}

class _DataSectionState extends State<DataSection> {
  bool _isDataActionInProgress = false;

  /// The full export is an encrypted file then (`BackupEncryption`).
  bool _isSealed = false;

  @override
  void initState() {
    super.initState();
    _readLock();
  }

  Future<void> _readLock() async {
    final isSealed = await BackupEncryption.state() != BackupLock.off;
    if (mounted) setState(() => _isSealed = isSealed);
  }

  @override
  Widget build(BuildContext context) {
    // Data Management
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).settingsDataManagement,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            
            Consumer<UserProvider>(
              builder: (context, userProvider, child) {
                final lastBackup = userProvider.lastBackupAt;
                return SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.backup_outlined),
                  title: Text(AppLocalizations.of(context).settingsAutoBackup),
                  subtitle: Text(
                    userProvider.autoBackupEnabled
                        ? (lastBackup == null
                            ? AppLocalizations.of(context).settingsAutoBackupBody
                            : AppLocalizations.of(context).settingsLastBackup(formatBackupTime(context, lastBackup)))
                        : AppLocalizations.of(context).settingsAutoBackupOff,
                  ),
                  value: userProvider.autoBackupEnabled,
                  onChanged: userProvider.updateAutoBackupEnabled,
                );
              },
            ),

            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history),
              title: Text(AppLocalizations.of(context).backupsTitle),
              subtitle: Text(AppLocalizations.of(context).settingsBackupsBody),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BackupsScreen(),
                  ),
                );
                await _readLock();
              },
            ),

            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.upload_file),
              title: Text(AppLocalizations.of(context).settingsExportData),
              subtitle: Text(AppLocalizations.of(context).settingsExportDataBody),
              trailing: AppOverflowMenu(
                enabled: !_isDataActionInProgress,
                items: [
                  for (final format in _ExportFormat.values)
                    AppMenuItem(
                      label: format == _ExportFormat.json && _isSealed
                          ? AppLocalizations.of(context).exportSealed
                          : format.labelOf(AppLocalizations.of(context)),
                      icon: switch (format) {
                        _ExportFormat.json =>
                          _isSealed ? Icons.lock_outline : Icons.data_object,
                        _ExportFormat.zip => Icons.folder_zip_outlined,
                        _ExportFormat.pdf => Icons.picture_as_pdf_outlined,
                        _ => Icons.table_chart_outlined,
                      },
                      onSelected: () => _exportData(format),
                    ),
                ],
                child: Text(AppLocalizations.of(context).settingsExport),
              ),
            ),

            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.settings_backup_restore),
              title: Text(AppLocalizations.of(context).settingsRestore),
              subtitle: Text(
                AppLocalizations.of(context).settingsRestoreBody,
              ),
              trailing: TextButton(
                onPressed:
                    _isDataActionInProgress ? null : _restoreFromBackup,
                child: Text(AppLocalizations.of(context).settingsRestoreButton),
              ),
            ),

            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.delete_forever,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                AppLocalizations.of(context).settingsClearAll,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
              subtitle: Text(AppLocalizations.of(context).settingsClearAllBody),
              trailing: TextButton(
                onPressed: _isDataActionInProgress ? null : _clearAllData,
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                child: Text(AppLocalizations.of(context).commonClear),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// How far back the report goes, and whether it also tells about the body
  /// and the habits; null when it isn't wanted after all. Off to start with: a
  /// report is easily shown to someone.
  Future<({ReportPeriod period, bool withBody})?> _askAboutReport() async {
    final l10n = AppLocalizations.of(context);
    final counts = await PdfReportService.countWorkouts();
    if (!mounted) return null;
    var withBody = false;
    var period = ReportPeriod.days90;
    return showDialog<({ReportPeriod period, bool withBody})>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(l10n.exportPdf),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.pdfPeriodTitle,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              RadioGroup<ReportPeriod>(
                groupValue: period,
                onChanged: (picked) => setState(() => period = picked!),
                child: Column(
                  children: [
                    for (final each in ReportPeriod.values)
                      RadioListTile<ReportPeriod>(
                        contentPadding: EdgeInsets.zero,
                        value: each,
                        title: Text(switch (each) {
                          ReportPeriod.year => l10n.pdfPeriodYear,
                          ReportPeriod.all => l10n.pdfPeriodAll,
                          _ => l10n.pdfPeriodDays(each.days!),
                        }),
                        subtitle: Text(l10n.pdfPeriodCount(counts[each]!)),
                      ),
                  ],
                ),
              ),
              const Divider(),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(l10n.pdfWithBody),
                subtitle: Text(l10n.pdfWithBodyHint),
                value: withBody,
                onChanged: (on) => setState(() => withBody = on!),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context)
                      .pop((period: period, withBody: withBody)),
              child: Text(l10n.settingsExport),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportData(_ExportFormat format) async {
    if (_isDataActionInProgress) return;
    final user = context.read<UserProvider>();
    var report = (period: ReportPeriod.all, withBody: false);
    if (format == _ExportFormat.pdf) {
      final answer = await _askAboutReport();
      if (answer == null || !mounted) return;
      report = answer;
    }

    setState(() {
      _isDataActionInProgress = true;
    });

    try {
      final timestamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;

      final databaseHelper = DatabaseHelper();
      final fileName =
          'platelog_${format.fileSuffix}_$timestamp.${format.extension}';

      // The PDF is bytes rather than text, so it takes the other
      // ExportService entry point; everything else is a string.
      final String exportLocationDescription;
      if (format == _ExportFormat.pdf) {
        final bytes = await PdfReportService.buildWorkoutHistoryReport(
          weightUnit: user.weightUnit,
          period: report.period,
          body: report.withBody ? user.body : null,
        );
        exportLocationDescription = await ExportService.exportBytesToDownloads(
          fileName: fileName,
          bytes: bytes,
        );
      } else if (format == _ExportFormat.json) {
        // The one that can be restored, so it is checked after writing.
        exportLocationDescription =
            await BackupService.exportToDownloads(fileName);
      } else if (format == _ExportFormat.zip) {
        exportLocationDescription =
            await BackupService.exportZipToDownloads(fileName);
      } else {
        final content = switch (format) {
          _ExportFormat.csvSets => await databaseHelper.exportAllSetsAsCsv(),
          _ExportFormat.csvWorkouts =>
            await databaseHelper.exportWorkoutsAsCsv(),
          _ExportFormat.csvWeight =>
            await databaseHelper.exportWeightEntriesAsCsv(),
          _ExportFormat.csvMeasurements =>
            await databaseHelper.exportMeasurementsAsCsv(),
          _ExportFormat.csvHabits => await databaseHelper.exportHabitsAsCsv(),
          _ExportFormat.csvFood => await databaseHelper.exportFoodAsCsv(),
          _ExportFormat.json ||
          _ExportFormat.zip ||
          _ExportFormat.pdf =>
            '', // unreachable, handled above
        };
        exportLocationDescription = await ExportService.exportToDownloads(
          fileName: fileName,
          content: content,
        );
      }

      if (!mounted) return;
      final isSealed =
          exportLocationDescription.endsWith(BackupService.sealedExtension);
      final share = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppLocalizations.of(context).settingsExportDone),
          content: SelectableText(
            AppLocalizations.of(context).settingsExportedTo(
              isSealed
                  ? AppLocalizations.of(context).exportSealedBody
                  : format.descriptionOf(AppLocalizations.of(context)),
              exportLocationDescription,
            ),
          ),
          actions: [
            if (FileShare.isAvailable)
              TextButton.icon(
                onPressed: () => Navigator.of(context).pop(true),
                icon: const Icon(Icons.share_outlined),
                label: Text(AppLocalizations.of(context).exportShare),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppLocalizations.of(context).commonOk),
            ),
          ],
        ),
      );
      if (share != true) return;
      final shared = await FileShare.share(
        // As it was saved: "… (1).json" when the name was taken.
        exportLocationDescription.split('/').last,
        mimeType: isSealed ? 'application/octet-stream' : format.mimeType,
      );
      if (shared || !mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).exportShareFailed)),
      );
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final reason = e is BackupFailure
          ? backupFailureText(l10n, e)
          : dataErrorText(l10n, e);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsExportFailed(reason))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDataActionInProgress = false;
        });
      }
    }
  }

  /// Replaces all data with a picked JSON backup — after confirming what it
  /// holds, and only once a safety copy of the current data is written.
  Future<void> _restoreFromBackup() async {
    if (_isDataActionInProgress) return;
    setState(() => _isDataActionInProgress = true);
    try {
      final picked = await _pickBackup();
      if (picked != null && mounted) await confirmAndRestore(context, picked);
    } finally {
      if (mounted) setState(() => _isDataActionInProgress = false);
    }
  }

  /// The backup the lifter picked, or null without one, or once a dialog has
  /// said what is wrong with it.
  Future<ReadableBackup?> _pickBackup() async {
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: AppLocalizations.of(context).settingsChooseBackup,
        // Any, not custom ['json']: several Android file providers label a
        // .json in Downloads as a generic binary and grey it out. The
        // contents are validated below instead.
        type: FileType.any,
      );
      if (file == null) return null;
      return await BackupService.readBackupStream(
        file.readAsByteStream(),
        ask: (opens) async =>
            mounted && await showPassphraseDialog(context, opens),
      );
    } on PassphraseNotGiven {
      return null;
    } on FormatException catch (e) {
      if (!mounted) return null;
      await _showRestoreError(
          backupErrorText(AppLocalizations.of(context), e));
    } catch (e) {
      if (!mounted) return null;
      await _showRestoreError(AppLocalizations.of(context).settingsReadFailed('$e'));
    }
    return null;
  }

  Future<void> _showRestoreError(String message) =>
      showRestoreError(context, message);

  Future<void> _clearAllData() async {
    if (_isDataActionInProgress) return;
    setState(() => _isDataActionInProgress = true);
    try {
      await _confirmAndClear();
    } finally {
      if (mounted) setState(() => _isDataActionInProgress = false);
    }
  }

  Future<void> _confirmAndClear() async {
    // The one thing it leaves alone: photos have no copy to undo from.
    var hasPhotos = false;
    try {
      hasPhotos = (await BodyPhotoStore().load()).isNotEmpty;
    } catch (e) {
      debugPrint('Could not look for body photos: $e');
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).settingsClearAll),
        content: Text(
          [
            AppLocalizations.of(context).settingsClearAllConfirm,
            if (hasPhotos) AppLocalizations.of(context).bodyClearKeepsPhotos,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(AppLocalizations.of(context).settingsClearAll),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    final reload = providerReloader(context);
    try {
      await BackupService.clearUndoable();
      await reload();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).settingsCleared)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).settingsClearFailed(dataErrorText(AppLocalizations.of(context), e)))),
      );
    }
  }
}
