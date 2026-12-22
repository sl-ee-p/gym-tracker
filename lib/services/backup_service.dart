import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../app_version.dart';
import 'backup_inspector.dart';
import 'backup_rotation.dart';
import 'backup_verification.dart';
import 'coach_review_store.dart';
import 'database_consistency.dart';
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
    this.failure,
    this.shrank = false,
  });

  /// Every file was written, read back and found restorable.
  final bool succeeded;

  /// Human-readable destination, e.g. `Downloads/PlateLog/…`.
  final String? location;

  final BackupFailure? failure;

  /// The new backup holds under half the workouts of the previous one
  /// ([isSuspiciousShrink]): every older dated copy was kept, and the
  /// lifter should be told once.
  final bool shrank;
}

/// A folder backups are written to. The app's own implementation is
/// `Download/PlateLog/` through [ExportService]; tests use a folder.
abstract class BackupFileStore {
  /// Writes [content] as [fileName] (replacing a file of that name) and
  /// returns where, ending in the name it was saved under. MediaStore can
  /// pick another one ("… (1).json") when a file of that name belongs to an
  /// earlier install.
  Future<String> write(String fileName, String content);

  /// The file's text, or null if it is gone.
  Future<String?> read(String fileName);

  /// True when the file is gone afterwards.
  Future<bool> delete(String fileName);
}

class DownloadsBackupFileStore implements BackupFileStore {
  /// The dated copies' folder, `auto/`.
  const DownloadsBackupFileStore() : subfolder = 'auto';

  /// `Download/PlateLog/` itself.
  const DownloadsBackupFileStore.root() : subfolder = null;

  final String? subfolder;

  @override
  Future<String> write(String fileName, String content) =>
      ExportService.exportToDownloads(
        fileName: fileName,
        content: content,
        subfolder: subfolder,
      );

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
///
/// Every JSON file is read back after writing it (roadmap P2-M6): a backup
/// only counts once storage returns exactly what was handed to it.
class BackupService {
  const BackupService._();

  static const jsonFileName = 'platelog_auto_backup.json';
  static const csvFileName = 'platelog_auto_backup.csv';

  /// SharedPreferences key of the dated copies written so far (a JSON list
  /// of [AutoBackupEntry]); MediaStore can't list a folder.
  static const indexKey = 'backup_auto_index';

  /// SharedPreferences key of the last backup's [BackupVerification].
  static const verifiedKey = 'backup_last_verified';

  /// SharedPreferences key of the last test restore that passed, a
  /// [BackupVerification] too.
  static const trialKey = 'backup_last_trial';

  /// How long storage gets to write or read one file. The MediaStore plugin
  /// never answers when either throws on the Android side.
  static const storageTimeout = Duration(seconds: 30);

  /// Where the dated copies go.
  @visibleForTesting
  static BackupFileStore store = const DownloadsBackupFileStore();

  /// Where the fixed files, the manual exports and the safety copies go.
  @visibleForTesting
  static BackupFileStore rootStore = const DownloadsBackupFileStore.root();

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
  static Future<String?> readDated(String fileName) =>
      store.read(fileName).timeout(storageTimeout);

  /// The last backup's check, or null before the first one.
  static Future<BackupVerification?> lastVerification() =>
      _readRecord(verifiedKey);

  /// The last [testRestore] that passed, or null before the first one.
  static Future<BackupVerification?> lastTrial() => _readRecord(trialKey);

  static Future<BackupVerification?> _readRecord(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      return BackupVerification.fromJson(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  static Future<void> _recordVerification(
    BackupSummary? summary, {
    String? fileName,
    BackupFailure? failure,
  }) async {
    final verification = BackupVerification(
      at: now(),
      fileName: failure?.fileName ?? fileName,
      workouts: summary?.workouts ?? 0,
      sets: summary?.sets ?? 0,
      weightEntries: summary?.weightEntries ?? 0,
      failure: failure,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(verifiedKey, jsonEncode(verification.toJson()));
    } catch (e) {
      // The caller still reports the outcome itself.
      debugPrint('Could not record the backup check: $e');
    }
  }

  static BackupFailure _asFailure(Object error) => error is BackupFailure
      ? error
      : BackupFailure(BackupProblem.notWritten, detail: '$error');

  static Future<String> _write(
    BackupFileStore store,
    String fileName,
    String content,
  ) async {
    try {
      return await store.write(fileName, content).timeout(storageTimeout);
    } catch (e) {
      throw BackupFailure(BackupProblem.notWritten,
          fileName: fileName, detail: '$e');
    }
  }

  /// Writes [json] and reads it back; returns where it is. Throws a
  /// [BackupFailure] unless the file holds exactly [json].
  @visibleForTesting
  static Future<String> writeVerified(
    BackupFileStore store,
    String fileName,
    String json,
  ) async {
    final location = await _write(store, fileName, json);
    final saved = _nameIn(location);
    final String? contents;
    try {
      contents = await store.read(saved).timeout(storageTimeout);
    } on FormatException {
      // Cut in the middle of an accented letter: not valid UTF-8.
      throw BackupFailure(BackupProblem.damaged, fileName: saved);
    } catch (e) {
      throw BackupFailure(BackupProblem.unreadable,
          fileName: saved, detail: '$e');
    }
    if (contents == null) {
      throw BackupFailure(BackupProblem.missing, fileName: saved);
    }
    if (contents != json) {
      throw BackupFailure(BackupProblem.damaged, fileName: saved);
    }
    return location;
  }

  static String _nameIn(String location) => location.split('/').last;

  /// Throws a [BackupFailure] if a restore would refuse [data]. Inspecting
  /// the export covers the files too, once they are known to equal it.
  static void _checkRestorable(Map<String, dynamic> data, String fileName) {
    final errors = BackupInspector.inspect(data).errors;
    if (errors.isEmpty) return;
    throw BackupFailure(BackupProblem.notRestorable,
        fileName: fileName, detail: errors.join('; '));
  }

  /// Never throws. A backup failing must not be able to fail the workout that
  /// triggered it — the previous implementation swallowed errors for that
  /// reason, but also swallowed the fact that anything had happened at all, so
  /// a permission or MediaStore problem was completely invisible. The outcome
  /// is returned instead, and kept for Settings → Backups
  /// ([lastVerification]).
  static Future<BackupOutcome> run() async {
    BackupSummary? summary;
    try {
      final data = await exportAll();
      final json = const JsonEncoder.withIndent('  ').convert(data);
      summary = DatabaseHelper.validateBackup(data);
      String? location;
      BackupFailure? failure;
      if (writeFixedFiles) {
        // A problem here must not cost the dated copy too.
        try {
          location = await writeVerified(rootStore, jsonFileName, json);
          final csv = await DatabaseHelper().exportAllSetsAsCsv();
          await _write(rootStore, csvFileName, csv);
        } catch (e) {
          failure = _asFailure(e);
        }
      }

      final dated = await _writeDatedCopy(data, json, summary);
      if (failure != null) throw failure;
      await _recordVerification(summary, fileName: dated.fileName);
      return BackupOutcome(
          succeeded: true, location: location, shrank: dated.shrank);
    } catch (e) {
      debugPrint('Auto-backup after workout completion failed: $e');
      final failure = _asFailure(e);
      await _recordVerification(summary, failure: failure);
      return BackupOutcome(succeeded: false, failure: failure);
    }
  }

  /// The manual JSON export: writes it to Downloads as [fileName], checks
  /// it like [run] and returns where it is. Throws a [BackupFailure].
  static Future<String> exportToDownloads(String fileName) async {
    BackupSummary? summary;
    try {
      final data = await exportAll();
      final json = const JsonEncoder.withIndent('  ').convert(data);
      summary = DatabaseHelper.validateBackup(data);
      final location = await writeVerified(rootStore, fileName, json);
      _checkRestorable(data, _nameIn(location));
      await _recordVerification(summary, fileName: _nameIn(location));
      return location;
    } catch (e) {
      final failure = _asFailure(e);
      await _recordVerification(summary, failure: failure);
      throw failure;
    }
  }

  /// Writes today's dated copy and prunes the old ones; returns its name and
  /// whether the data shrank suspiciously, in which case today's earlier copy
  /// (if any) is kept under its own name and nothing is pruned. A copy that
  /// doesn't pass its check isn't put on record, and prunes nothing either.
  static Future<({String fileName, bool shrank})> _writeDatedCopy(
    Map<String, dynamic> data,
    String json,
    BackupSummary summary,
  ) async {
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
    final String saved;
    try {
      saved = _nameIn(await writeVerified(store, fileName, json));
      _checkRestorable(data, saved);
    } on BackupFailure catch (e) {
      // It replaced today's earlier copy: that one is no longer there.
      if (e.problem.fileIsLost) {
        entries.removeWhere((entry) => entry.fileName == e.fileName);
        await _saveIndex(entries);
      }
      rethrow;
    }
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
          if (await store.delete(name).timeout(storageTimeout)) {
            entries.removeWhere((e) => e.fileName == name);
          }
        } catch (e) {
          debugPrint('Could not prune $name: $e');
        }
      }
    }
    await _saveIndex(entries);
    return (fileName: saved, shrank: shrank);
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

  /// Tries [backup] out in a database of its own (roadmap P2-M7): the same
  /// import, repair and record rule as [restore], then a check that every
  /// row arrived and the file is sound. The app's data and prefs aren't
  /// touched. Throws a [TrialFailure], or a [FormatException] for a backup
  /// [readBackup] would have refused.
  ///
  /// Rows that point at nothing don't fail it: old backups have them, and
  /// the restore dialog has already warned (`BackupIssueKind.isWarning`).
  static Future<void> trialRestore(Map<String, dynamic> backup) async {
    try {
      await DatabaseHelper().withTrialDatabase((trial) async {
        final repaired = await _load(backup, into: trial);
        await trialFaultForTesting?.call(trial);

        final tables = backup['tables'] as Map<String, dynamic>;
        final incomplete = <BackupIssue>[];
        for (final table in DatabaseHelper.dataTables) {
          final expected = ((tables[table] as List?)?.length ?? 0) +
              (table == 'exercises' ? repaired : 0);
          final rows = await trial.rawQuery('SELECT COUNT(*) AS n FROM $table');
          final found = (rows.first['n'] as num).toInt();
          if (found == expected) continue;
          incomplete.add(BackupIssue(BackupIssueKind.countMismatch,
              table: table, count: found, expected: expected));
        }
        if (incomplete.isNotEmpty) {
          throw TrialFailure(TrialProblem.incomplete, issues: incomplete);
        }

        final report = await DatabaseConsistency.check(trial);
        final unsound = [
          ?report[ConsistencyCheck.integrity],
          // The repair is there to leave none.
          ?report[ConsistencyCheck.setWithoutExercise],
        ];
        if (unsound.isNotEmpty) {
          throw TrialFailure(TrialProblem.unsound, detail: unsound.join('; '));
        }
      });
    } on TrialFailure {
      rethrow;
    } on FormatException {
      rethrow;
    } catch (e) {
      throw TrialFailure(TrialProblem.failed, detail: '$e');
    }
  }

  /// Runs in the trial database once the backup is in, before the checks, so
  /// a test can spoil it.
  @visibleForTesting
  static Future<void> Function(Database trial)? trialFaultForTesting;

  /// Settings → Backups → Test restore: [trialRestore], remembered when it
  /// passes ([lastTrial]).
  static Future<void> testRestore(
    ReadableBackup picked, {
    required String fileName,
  }) async {
    await trialRestore(picked.backup);
    final passed = BackupVerification(
      at: now(),
      fileName: fileName,
      workouts: picked.summary.workouts,
      sets: picked.summary.sets,
      weightEntries: picked.summary.weightEntries,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(trialKey, jsonEncode(passed.toJson()));
  }

  /// Writes the current data to Downloads before a restore overwrites it,
  /// and returns where. Throws a [BackupFailure] unless the file reads back
  /// as written — a restore must not go ahead without its safety copy.
  ///
  /// Data a restore would refuse is no reason to stop: that is when a good
  /// backup is needed most. Nor is this copy recorded as the last backup,
  /// since what it holds is about to be replaced.
  static Future<String> writeSafetyCopy() async {
    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    return writeVerified(
      rootStore,
      'platelog_pre_restore_$timestamp.json',
      await exportAllAsJson(),
    );
  }

  /// [restore] for the app: the current database is copied aside first,
  /// so Settings → Backups can undo it for [DbSnapshots.undoWindow]. Run
  /// [trialRestore] and [writeSafetyCopy] before it (`confirmAndRestore`).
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
    await _load(backup);
    // A backup from before S5 has no prefs: this device's stay as they are.
    final prefs = backup['prefs'];
    if (prefs is Map<String, dynamic>) await applyPrefs(prefs);
  }

  /// The part of a restore that a trial does as well, in the trial's
  /// database [into] or in the app's own. Returns how many exercises
  /// `repairOrphanedSets` added.
  static Future<int> _load(Map<String, dynamic> backup,
      {Database? into}) async {
    await DatabaseHelper().importAllTables(backup, into: into);
    final repaired = await ExerciseRepository().repairOrphanedSets(on: into);
    await WorkoutRepository().recalculateAllPersonalRecords(on: into);
    return repaired;
  }
}
