import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/workout_provider.dart';
import '../../services/backup_service.dart';
import '../../services/database_helper.dart';
import '../../services/export_service.dart';
import '../../services/pdf_report_service.dart';
import '../../utils/app_date.dart';
import '../../widgets/app_overflow_menu.dart';
import '../../services/data_reload.dart';

/// What an export writes. [label] is the menu entry; [extension] and
/// [description] feed the filename and the completion dialog.
enum _ExportFormat {
  json('Everything (JSON)', 'json',
      'every table, the format to keep for a full backup'),
  csvSets('Sets (CSV)', 'csv', 'one row per logged set'),
  csvWorkouts('Workouts (CSV)', 'csv', 'one row per completed workout'),
  csvWeight('Body weight (CSV)', 'csv', 'one row per weight entry'),
  csvMeasurements('Measurements (CSV)', 'csv', 'one row per body measurement'),
  pdf('Workout report (PDF)', 'pdf', 'a printable history of your workouts');

  const _ExportFormat(this.label, this.extension, this.description);

  final String label;
  final String extension;
  final String description;

  /// [label] in the app's language.
  String labelOf(AppLocalizations l10n) => switch (this) {
        json => l10n.exportJson,
        csvSets => l10n.exportSets,
        csvWorkouts => l10n.exportWorkouts,
        csvWeight => l10n.exportWeight,
        csvMeasurements => l10n.exportMeasurements,
        pdf => l10n.exportPdf,
      };

  /// [description] in the app's language.
  String descriptionOf(AppLocalizations l10n) => switch (this) {
        json => l10n.exportJsonBody,
        csvSets => l10n.exportSetsBody,
        csvWorkouts => l10n.exportWorkoutsBody,
        csvWeight => l10n.exportWeightBody,
        csvMeasurements => l10n.exportMeasurementsBody,
        pdf => l10n.exportPdfBody,
      };

  /// Distinguishes the CSVs from each other on disk — they used to be a
  /// single "csv" export, so the bare timestamped name is no longer enough.
  String get fileSuffix => switch (this) {
        _ExportFormat.json => 'export',
        _ExportFormat.csvSets => 'sets',
        _ExportFormat.csvWorkouts => 'workouts',
        _ExportFormat.csvWeight => 'weight',
        _ExportFormat.csvMeasurements => 'measurements',
        _ExportFormat.pdf => 'report',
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
                            : AppLocalizations.of(context).settingsLastBackup(_formatBackupTime(lastBackup)))
                        : AppLocalizations.of(context).settingsAutoBackupOff,
                  ),
                  value: userProvider.autoBackupEnabled,
                  onChanged: userProvider.updateAutoBackupEnabled,
                );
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
                      label: format.labelOf(AppLocalizations.of(context)),
                      icon: switch (format) {
                        _ExportFormat.json => Icons.data_object,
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

  /// "Today at 18:04" / "Yesterday at 18:04" / "12/3/2026 at 18:04".
  String _formatBackupTime(DateTime time) {
    final days = daysBetween(time, DateTime.now());
    final clock =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    if (days == 0) return AppLocalizations.of(context).settingsTimeToday(clock);
    if (days == 1) return AppLocalizations.of(context).settingsTimeYesterday(clock);
    return AppLocalizations.of(context).settingsTimeDate(L10nFormat.date(time), clock);
  }

  Future<void> _exportData(_ExportFormat format) async {
    if (_isDataActionInProgress) return;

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
          weightUnit: context.read<UserProvider>().weightUnit,
        );
        exportLocationDescription = await ExportService.exportBytesToDownloads(
          fileName: fileName,
          bytes: bytes,
        );
      } else {
        final content = switch (format) {
          _ExportFormat.json => await databaseHelper.exportAllTablesAsJson(),
          _ExportFormat.csvSets => await databaseHelper.exportAllSetsAsCsv(),
          _ExportFormat.csvWorkouts =>
            await databaseHelper.exportWorkoutsAsCsv(),
          _ExportFormat.csvWeight =>
            await databaseHelper.exportWeightEntriesAsCsv(),
          _ExportFormat.csvMeasurements =>
            await databaseHelper.exportMeasurementsAsCsv(),
          _ExportFormat.pdf => '', // unreachable, handled above
        };
        exportLocationDescription = await ExportService.exportToDownloads(
          fileName: fileName,
          content: content,
        );
      }

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppLocalizations.of(context).settingsExportDone),
          content: SelectableText(
            AppLocalizations.of(context).settingsExportedTo(format.descriptionOf(AppLocalizations.of(context)), exportLocationDescription),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppLocalizations.of(context).commonOk),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).settingsExportFailed('$e'))),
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

    final ({Map<String, dynamic> backup, BackupSummary summary}) picked;
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: AppLocalizations.of(context).settingsChooseBackup,
        // Any, not custom ['json']: several Android file providers label a
        // .json in Downloads as a generic binary and grey it out. The
        // contents are validated below instead.
        type: FileType.any,
      );
      if (file == null) return;
      picked = BackupService.readBackup(utf8.decode(await file.readAsBytes()));
    } on FormatException catch (e) {
      if (!mounted) return;
      await _showRestoreError(e.message);
      return;
    } catch (e) {
      if (!mounted) return;
      await _showRestoreError(AppLocalizations.of(context).settingsReadFailed('$e'));
      return;
    }
    if (!mounted) return;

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
              Text(AppLocalizations.of(context).settingsBackupFrom(_formatBackupTime(exportedAt))),
            const SizedBox(height: 8),
            Text(
              [
                AppLocalizations.of(context).settingsBackupSummary(summary.workouts, summary.sets, summary.weightEntries),
                if (summary.measurements > 0)
                  AppLocalizations.of(context).settingsBackupMeasurements(summary.measurements),
              ].join(' · '),
            ),
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context).settingsRestoreWarning,
            ),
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
    if (confirmed != true || !mounted) return;

    setState(() => _isDataActionInProgress = true);
    try {
      final String safetyCopy;
      try {
        safetyCopy = await BackupService.writeSafetyCopy();
      } catch (e) {
        if (!mounted) return;
        await _showRestoreError(
            AppLocalizations.of(context).settingsSafetyCopyFailed('$e'));
        return;
      }

      await BackupService.restore(picked.backup);
      if (!mounted) return;
      await reloadAllData(
        userProvider: context.read<UserProvider>(),
        exerciseProvider: context.read<ExerciseProvider>(),
        workoutProvider: context.read<WorkoutProvider>(),
        progressProvider: context.read<ProgressProvider>(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).settingsRestored(safetyCopy)),
          duration: const Duration(seconds: 6),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      await _showRestoreError(
          AppLocalizations.of(context).settingsRestoreFailedBody('$e'));
    } finally {
      if (mounted) setState(() => _isDataActionInProgress = false);
    }
  }

  Future<void> _showRestoreError(String message) {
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

  Future<void> _clearAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).settingsClearAll),
        content: Text(
          AppLocalizations.of(context).settingsClearAllConfirm,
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

    setState(() {
      _isDataActionInProgress = true;
    });

    try {
      await DatabaseHelper().clearAllData(reseedDefaults: true);

      if (!mounted) return;
      await reloadAllData(
        userProvider: context.read<UserProvider>(),
        exerciseProvider: context.read<ExerciseProvider>(),
        workoutProvider: context.read<WorkoutProvider>(),
        progressProvider: context.read<ProgressProvider>(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).settingsCleared)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).settingsClearFailed('$e'))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDataActionInProgress = false;
        });
      }
    }
  }
}
