import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_version.dart';
import 'backup_inspector.dart';
import 'backup_rotation.dart';
import 'coach_review_store.dart';
import 'database_helper.dart';
import 'db_snapshots.dart';
import 'exercise_repository.dart';
import 'export_service.dart';
import 'workout_repository.dart';

/// A backup file that can be restored: its contents, what it holds, and
/// what the lifter should know before restoring it.
typedef ReadableBackup = ({
  Map<String, dynamic> backup,
  BackupSummary summary,
  List<BackupIssue> warnings,
});

/// What a backup attempt did, so the caller can record it and say so.
class BackupOutcome {
  const BackupOutcome({
    required this.succeeded,
    this.location,
    this.error,
    this.shrank = false,
  });

  final bool succeeded;

  /// Human-readable destination, e.g. `Downloads/PlateLog/…`.
  final String? location;

  final String? error;

  /// The new backup holds under half the workouts of the previous one
  /// ([isSuspiciousShrink]): every older dated copy was kept, and the
  /// lifter should be told once.
  final bool shrank;
}

/// Where the dated automatic backups live. The app's own implementation is
/// `Download/PlateLog/auto/` through [ExportService]; tests use a folder.
abstract class BackupFileStore {
  /// Writes [content] as [fileName] (replacing a file of that name) and
  /// returns the name it was saved under. MediaStore can pick another one
  /// ("… (1).json") when a file of that name belongs to an earlier install.
  Future<String> write(String fileName, String content);

  /// The file's text, or null if it is gone.
  Future<String?> read(String fileName);

  /// True when the file is gone afterwards.
  Future<bool> delete(String fileName);
}

class DownloadsBackupFileStore implements BackupFileStore {
  const DownloadsBackupFileStore();

  static const subfolder = 'auto';

  @override
  Future<String> write(String fileName, String content) async {
    // The location ends in the name MediaStore used.
    final location = await ExportService.exportToDownloads(
      fileName: fileName,
      content: content,
      subfolder: subfolder,
    );
    return location.split('/').last;
  }

  @override
  Future<String?> read(String fileName) =>
      ExportService.readFromDownloads(fileName: fileName, subfolder: subfolder);

  @override
  Future<bool> delete(String fileName) => ExportService.deleteFromDownloads(
        fileName: fileName,
        subfolder: subfolder,
      );
}

/// Writes the automatic backup that runs after each completed workout.
///
/// Two fixed filenames, overwritten every time, so a sync tool or the
/// lifter can find the latest by name: JSON is the restorable snapshot of
/// every table, the CSV the same set data for a spreadsheet. Next to them,
/// a dated JSON copy per day goes to `PlateLog/auto/` and old ones are
/// pruned by [BackupRetention], so one bad day can't overwrite the only
/// good copy (plan 2, S1).
class BackupService {
  const BackupService._();

  static const jsonFileName = 'platelog_auto_backup.json';
  static const csvFileName = 'platelog_auto_backup.csv';

  /// SharedPreferences key of the dated copies written so far (a JSON list
  /// of [AutoBackupEntry]); MediaStore can't list a folder.
  static const indexKey = 'backup_auto_index';

  @visibleForTesting
  static BackupFileStore store = const DownloadsBackupFileStore();

  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  /// Writes the fixed files too; off in tests, which only check the dated
  /// copies.
  @visibleForTesting
  static bool writeFixedFiles = true;

  static const retention = BackupRetention();

  /// The SharedPreferences keys a backup carries, under `"prefs"` (plan 2,
  /// S5): the coach's per-device state, so a restore onto a new phone keeps
  /// the training block and the deload weeks. A whitelist, so nothing else
  /// (a purchase entitlement above all, docs/MONETIZATION.md) ever leaves.
  static const backedUpPrefs = [
    CoachReviewStore.prefsKey,
    CoachReviewStore.deloadKey,
    CoachReviewStore.blockKey,
  ];

  /// Every table plus [backedUpPrefs] and the `"integrity"` block
  /// [BackupInspector] checks: what the JSON export, the automatic backups
  /// and the safety copy all write.
  static Future<Map<String, dynamic>> exportAll() async {
    final data = await DatabaseHelper().exportAllTables();
    data['prefs'] = await currentPrefs();
    data['integrity'] = BackupInspector.integrityOf(
      data['tables'] as Map<String, dynamic>,
      appVersion: '$appVersion+$appBuildNumber',
      commit: gitSha,
    );
    return data;
  }

  static Future<String> exportAllAsJson() async =>
      const JsonEncoder.withIndent('  ').convert(await exportAll());

  /// The [backedUpPrefs] that are set, by key.
  static Future<Map<String, Object>> currentPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (final key in backedUpPrefs)
        if (prefs.get(key) case final Object value) key: value,
    };
  }

  /// Sets every key of [backedUpPrefs] from [values], removing the ones it
  /// lacks. Only string and string-list values are written.
  static Future<void> applyPrefs(Map<String, dynamic> values) async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in backedUpPrefs) {
      final value = values[key];
      if (value is String) {
        await prefs.setString(key, value);
      } else if (value is List) {
        await prefs.setStringList(key, [for (final v in value) '$v']);
      } else {
        await prefs.remove(key);
      }
    }
  }

  /// The dated copies on record, newest first.
  static Future<List<AutoBackupEntry>> datedBackups() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(indexKey);
    if (raw == null) return [];
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return [];
    }
    if (decoded is! List) return [];
    return [
      for (final item in decoded) ?AutoBackupEntry.fromJson(item),
    ]..sort((a, b) => b.writtenAt.compareTo(a.writtenAt));
  }

  static Future<void> _saveIndex(List<AutoBackupEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      indexKey,
      jsonEncode([for (final entry in entries) entry.toJson()]),
    );
  }

  /// The text of a dated copy, or null if the file is gone (deleted in the
  /// Files app, or written by an earlier install).
  static Future<String?> readDated(String fileName) => store.read(fileName);

  /// Never throws. A backup failing must not be able to fail the workout that
  /// triggered it — the previous implementation swallowed errors for that
  /// reason, but also swallowed the fact that anything had happened at all, so
  /// a permission or MediaStore problem was completely invisible. The outcome
  /// is returned instead.
  static Future<BackupOutcome> run() async {
    try {
      final databaseHelper = DatabaseHelper();
      final data = await exportAll();
      final json = const JsonEncoder.withIndent('  ').convert(data);
      String? location;
      if (writeFixedFiles) {
        location = await ExportService.exportToDownloads(
          fileName: jsonFileName,
          content: json,
        );
        final csv = await databaseHelper.exportAllSetsAsCsv();
        await ExportService.exportToDownloads(
          fileName: csvFileName,
          content: csv,
        );
      }

      final summary = DatabaseHelper.validateBackup(data);
      final shrank = await _writeDatedCopy(json, summary);
      return BackupOutcome(succeeded: true, location: location, shrank: shrank);
    } catch (e) {
      debugPrint('Auto-backup after workout completion failed: $e');
      return BackupOutcome(succeeded: false, error: e.toString());
    }
  }

  /// Writes today's dated copy and prunes the old ones; returns whether the
  /// data shrank suspiciously, in which case today's earlier copy (if any)
  /// is kept under its own name and nothing is pruned.
  static Future<bool> _writeDatedCopy(String json, BackupSummary summary) async {
    final when = now();
    final entries = await datedBackups();
    final shrank = entries.isNotEmpty &&
        isSuspiciousShrink(
          previousWorkouts: entries.first.workouts,
          newWorkouts: summary.workouts,
        );
    var fileName = datedBackupFileName(when);
    if (shrank && entries.any((e) => e.fileName == fileName)) {
      fileName = datedBackupFileName(when, withTime: true);
    }
    // On record under the name it got, so Restore and pruning find it.
    final saved = await store.write(fileName, json);
    entries
      ..removeWhere((e) => e.fileName == fileName || e.fileName == saved)
      ..add(AutoBackupEntry(
        fileName: saved,
        writtenAt: when,
        workouts: summary.workouts,
        sets: summary.sets,
        weightEntries: summary.weightEntries,
      ));
    if (!shrank) {
      for (final name in retention.toPrune(entries)) {
        // A file that can't be deleted stays on record, to be tried again.
        try {
          if (await store.delete(name)) {
            entries.removeWhere((e) => e.fileName == name);
          }
        } catch (e) {
          debugPrint('Could not prune $name: $e');
        }
      }
    }
    await _saveIndex(entries);
    return shrank;
  }

  /// Decodes a picked backup file and checks it can be restored
  /// ([BackupInspector]). Throws a [FormatException] with a user-readable
  /// message for anything that isn't a complete JSON export.
  static ReadableBackup readBackup(String contents) {
    final Object? decoded;
    try {
      decoded = jsonDecode(contents);
    } on FormatException {
      if (contents.contains(DatabaseHelper.exportFormat)) {
        throw const BackupValidationError(BackupErrorCode.truncated,
            'The backup is cut short or damaged.');
      }
      throw const BackupValidationError(
          BackupErrorCode.notJson, 'The file is not valid JSON.');
    }
    final summary = DatabaseHelper.validateBackup(decoded);
    final backup = decoded as Map<String, dynamic>;
    final inspection = BackupInspector.inspect(backup);
    if (inspection.errors.isNotEmpty) {
      throw BackupValidationError(BackupErrorCode.damaged,
          'The backup is damaged: ${inspection.errors.join('; ')}.',
          issues: inspection.errors);
    }
    return (backup: backup, summary: summary, warnings: inspection.warnings);
  }

  /// [readBackup] for a file's bytes. A file cut in the middle of an
  /// accented letter isn't valid UTF-8, so the rest is decoded leniently
  /// only to tell a damaged backup from another kind of file.
  static ReadableBackup readBackupBytes(List<int> bytes) {
    final String contents;
    try {
      contents = utf8.decode(bytes);
    } on FormatException {
      final isBackup = utf8
          .decode(bytes, allowMalformed: true)
          .contains(DatabaseHelper.exportFormat);
      throw BackupValidationError(
          isBackup ? BackupErrorCode.truncated : BackupErrorCode.notJson,
          'The file is not valid UTF-8.');
    }
    return readBackup(contents);
  }

  /// Writes the current data to Downloads before a restore overwrites it,
  /// and returns where. Throws on failure — a restore must not go ahead
  /// without its safety copy.
  static Future<String> writeSafetyCopy() async {
    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    return ExportService.exportToDownloads(
      fileName: 'platelog_pre_restore_$timestamp.json',
      content: await exportAllAsJson(),
    );
  }

  /// [restore] for the app: the current database is copied aside first,
  /// so Settings → Backups can undo it for [DbSnapshots.undoWindow].
  static Future<void> restoreUndoable(Map<String, dynamic> backup) async {
    final snapshot =
        await DatabaseHelper().snapshot(DbSnapshots.restoreReason);
    final prefs = await currentPrefs();
    await restore(backup);
    await _forgetBackfill();
    await DbSnapshots.recordUndo(snapshot, DbSnapshots.restoreReason,
        prefs: prefs, lastWorkoutId: await _lastWorkoutId());
  }

  /// Clear all data, undoable the same way as [restoreUndoable]. The
  /// coach's [backedUpPrefs] go too (a training block on an empty history
  /// makes no sense) and come back with Undo.
  static Future<void> clearUndoable() async {
    final snapshot = await DatabaseHelper().snapshot(DbSnapshots.clearReason);
    final prefs = await currentPrefs();
    await DatabaseHelper().clearAllData(reseedDefaults: true);
    await applyPrefs(const {});
    await _forgetBackfill();
    await DbSnapshots.recordUndo(snapshot, DbSnapshots.clearReason,
        prefs: prefs, lastWorkoutId: await _lastWorkoutId());
  }

  /// The highest workout id ever handed out: every workout logged after an
  /// undoable change has a larger one, backfilled ones included.
  static Future<int> _lastWorkoutId() async {
    final rows = await DatabaseHelper().rawQuery(
      "SELECT seq FROM sqlite_sequence WHERE name = 'workout_sessions'",
    );
    return rows.isEmpty ? 0 : (rows.first['seq'] as num?)?.toInt() ?? 0;
  }

  /// How many finished workouts Undo of [change] would take away: the ones
  /// logged after it. 0 for a change recorded before this was tracked.
  static Future<int> workoutsLoggedSince(UndoableChange change) async {
    final last = change.lastWorkoutId;
    if (last == null) return 0;
    final rows = await DatabaseHelper().rawQuery(
      'SELECT COUNT(*) AS n FROM workout_sessions WHERE isCompleted = 1 AND id > ?',
      [last],
    );
    return (rows.first['n'] as num?)?.toInt() ?? 0;
  }

  /// The workout a backfill mark (`WorkoutProvider.backfillKey`) names is
  /// gone, or another workout may now have its id, after a clear or a
  /// restore.
  static Future<void> _forgetBackfill() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('backfill_workout_id');
  }

  /// Puts back the data from before [change]. What is there now is copied
  /// aside first too (kept with the newest snapshots, for a developer to
  /// recover; the app has no way back to it).
  static Future<void> undo(UndoableChange change) async {
    await DatabaseHelper().snapshot(DbSnapshots.undoReason);
    await DatabaseHelper().replaceWithFile(change.file);
    await _forgetBackfill();
    final prefs = change.prefs;
    if (prefs != null) await applyPrefs(prefs);
    await DbSnapshots.clearUndo();
  }

  /// Replaces all data with [backup], then recomputes every personal-record
  /// flag: a backup from before v8 carries flags from the old
  /// heaviest-weight rule, and the badges must match what this build logs.
  static Future<void> restore(Map<String, dynamic> backup) async {
    await DatabaseHelper().importAllTables(backup);
    await ExerciseRepository().repairOrphanedSets();
    await WorkoutRepository().recalculateAllPersonalRecords();
    // A backup from before S5 has no prefs: this device's stay as they are.
    final prefs = backup['prefs'];
    if (prefs is Map<String, dynamic>) await applyPrefs(prefs);
  }
}
