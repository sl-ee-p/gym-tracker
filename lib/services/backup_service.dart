import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../app_version.dart';
import '../crypto/sealed_file.dart';
import '../models/feature_settings.dart';
import 'active_outline_store.dart';
import 'backup_encryption.dart';
import 'backup_inspector.dart';
import 'backup_rotation.dart';
import 'backup_verification.dart';
import 'coach_review_store.dart';
import 'data_journal.dart';
import 'database_consistency.dart';
import 'database_helper.dart';
import 'db_snapshots.dart';
import 'device_storage.dart';
import 'exercise_repository.dart';
import 'export_service.dart';
import 'key_lifts_store.dart';
import 'leftover_repair.dart';
import 'workout_repository.dart';

/// A backup file that can be restored: its contents, as read and as they
/// were in the [file], what it holds, and what the lifter should know before
/// restoring it.
typedef ReadableBackup = ({
  Map<String, dynamic> backup,
  Uint8List file,
  BackupSummary summary,
  List<BackupIssue> warnings,
});

/// Asks for the passphrase of an encrypted file and tries it with `opens`,
/// which takes a few seconds and says whether it was right, until it is.
/// False when the lifter gives up.
typedef AskPassphrase = Future<bool> Function(
  Future<bool> Function(String passphrase) opens,
);

/// The passphrase of an encrypted file wasn't given.
class PassphraseNotGiven implements Exception {
  const PassphraseNotGiven();
}

/// An export ready to be written ([BackupService._export]): what goes into the
/// file, which is [json] itself or, encrypted, something else.
typedef _PreparedExport = ({
  Uint8List json,
  Uint8List file,
  bool isSealed,
  BackupSummary summary,
  List<BackupIssue> errors,
});

/// What a backup attempt did, so the caller can record it and say so.
class BackupOutcome {
  const BackupOutcome({
    required this.succeeded,
    this.location,
    this.failure,
    this.shrunk = const {},
  });

  /// Every file was written, read back and found restorable.
  final bool succeeded;

  /// Human-readable destination, e.g. `Downloads/PlateLog/…`.
  final String? location;

  final BackupFailure? failure;

  /// What the new backup holds under half as much of as the previous one
  /// ([shrunkContents]): every older dated copy was kept, and the lifter
  /// should be told once.
  final Set<BackupContent> shrunk;
}

/// A folder backups are written to. The app's own implementation is
/// `Download/PlateLog/` through [ExportService]; tests use a folder.
abstract class BackupFileStore {
  /// Writes [bytes] as [fileName] (replacing a file of that name) and
  /// returns where, ending in the name it was saved under. MediaStore can
  /// pick another one ("… (1).json") when a file of that name belongs to an
  /// earlier install.
  Future<String> write(String fileName, Uint8List bytes);

  /// What the file holds, or null if it is gone.
  Future<Uint8List?> read(String fileName);

  Future<bool> exists(String fileName);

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
  Future<String> write(String fileName, Uint8List bytes) =>
      ExportService.exportBytesToDownloads(
        fileName: fileName,
        bytes: bytes,
        subfolder: subfolder,
      );

  @override
  Future<Uint8List?> read(String fileName) =>
      ExportService.readFromDownloads(fileName: fileName, subfolder: subfolder);

  @override
  Future<bool> exists(String fileName) =>
      ExportService.existsInDownloads(fileName: fileName, subfolder: subfolder);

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

  /// What an encrypted file ends in, instead of `.json` ([BackupEncryption]).
  static const sealedExtension = '.platelog';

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
  static const storageTimeout = ExportService.storageTimeout;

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
  /// the training block and the deload weeks; and what the lifter set about
  /// the app's features (plan 14). A whitelist, so nothing else
  /// (a purchase entitlement above all, docs/MONETIZATION.md) ever leaves.
  static const backedUpPrefs = [
    CoachReviewStore.prefsKey,
    CoachReviewStore.deloadKey,
    CoachReviewStore.blockKey,
    CoachReviewStore.linearKey,
    KeyLiftsStore.prefsKey,
    FeatureSettings.prefsKey,
  ];

  /// Every table plus [backedUpPrefs] and the `"integrity"` block
  /// [BackupInspector] checks: what the JSON export, the automatic backups
  /// and the safety copy all write.
  static Future<Map<String, dynamic>> exportAll() async {
    final data = await _tablesAndPrefs();
    data['integrity'] = await compute(
      _integrityOf,
      data['tables'] as Map<String, dynamic>,
    );
    return data;
  }

  static Future<Map<String, dynamic>> _tablesAndPrefs() async =>
      (await DatabaseHelper().exportAllTables())
        ..['prefs'] = await currentPrefs();

  static Map<String, dynamic> _integrityOf(Map<String, dynamic> tables) =>
      BackupInspector.integrityOf(
        tables,
        appVersion: '$appVersion+$appBuildNumber',
        commit: gitSha,
      );

  @visibleForTesting
  static Future<String> exportAllAsJson() async =>
      utf8.decode((await _export(plain: true)).json);

  /// [exportAll] as it goes into a file, what it holds, and what a restore
  /// would refuse in it. All on another isolate, in one trip: a backup runs
  /// after every workout, and on a long history each of these held the screen
  /// up for several frames.
  ///
  /// Encrypted when the lifter wants the backups so, unless [plain].
  static Future<_PreparedExport> _export({bool plain = false}) async {
    final key = plain ? null : await BackupEncryption.key();
    return compute(_prepared, (await _tablesAndPrefs(), key));
  }

  static Future<_PreparedExport> _prepared(
    (Map<String, dynamic>, SealKey?) from,
  ) async {
    final (data, key) = from;
    data['integrity'] = _integrityOf(data['tables'] as Map<String, dynamic>);
    // Straight to bytes: as text, five years are 18 MB more in memory, and
    // the app's own isolate would have to encode them for every file.
    final json = JsonUtf8Encoder('  ').convert(data) as Uint8List;
    return (
      json: json,
      file: key == null ? json : await _seal(json, key),
      isSealed: key != null,
      summary: DatabaseHelper.validateBackup(data),
      // Its checksum was taken a line above.
      errors: BackupInspector.inspect(data, checksum: false).errors,
    );
  }

  /// [json] as an encrypted file. Zipped first: it is a tenth then, and
  /// encrypting it a tenth of the work. Opened once more here, as nobody can
  /// look into the file to see whether it is right.
  static Future<Uint8List> _seal(Uint8List json, SealKey key) async {
    final file = await sealBytes(
      Uint8List.fromList(gzip.encode(json)),
      kind: SealedKind.backup,
      key: key,
    );
    if (!sameBytes(await _unseal(file, key), json)) {
      throw StateError('The encrypted backup does not open as it was.');
    }
    return file;
  }

  /// The JSON in an encrypted [file]. Throws a [SealedFileException].
  static Future<Uint8List> _unseal(Uint8List file, SealKey key) async =>
      Uint8List.fromList(gzip.decode(await openBytes(file, key)));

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

  /// What a dated copy holds, or null if the file is gone (deleted in the
  /// Files app, or written by an earlier install).
  static Future<Uint8List?> readDated(String fileName) =>
      store.read(fileName).timeout(storageTimeout);

  /// How many of [entries] are still in the folder, or null when storage
  /// doesn't say.
  static Future<int?> countPresent(List<AutoBackupEntry> entries) async {
    final gone = await goneOf(entries);
    return gone == null ? null : entries.length - gone.length;
  }

  /// The file names of [entries] that are no longer in the folder, or null
  /// when storage doesn't say.
  static Future<Set<String>?> goneOf(List<AutoBackupEntry> entries) async {
    final gone = <String>{};
    try {
      for (final entry in entries) {
        if (!await store.exists(entry.fileName).timeout(storageTimeout)) {
          gone.add(entry.fileName);
        }
      }
    } catch (e) {
      debugPrint('Could not look for the dated copies: $e');
      return null;
    }
    return gone;
  }

  /// Takes the dated copy [fileName] off the list. Only one that really is
  /// gone: a file left behind would never be pruned.
  static Future<void> forgetGone(String fileName) => _inTurn(() async {
        if (await store.exists(fileName).timeout(storageTimeout)) return;
        await _saveIndex([
          for (final entry in await datedBackups())
            if (entry.fileName != fileName) entry,
        ]);
      });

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

  /// The name this install's [fileName] has in [store], for writing over it.
  /// While a file of an earlier install holds the name, MediaStore saves ours
  /// as "… (1).json", and asked for [fileName] again it would start another
  /// one each time, up to 31: from there on it refuses.
  static Future<String> _ownName(BackupFileStore store, String fileName) async {
    final stem = p.basenameWithoutExtension(fileName);
    final extension = p.extension(fileName);
    try {
      for (var i = 0; i <= 31; i++) {
        final name = i == 0 ? fileName : '$stem ($i)$extension';
        if (await store.exists(name).timeout(storageTimeout)) return name;
      }
    } catch (e) {
      // The write itself reports what is wrong with storage.
      debugPrint('Could not look for $fileName: $e');
    }
    return fileName;
  }

  static Future<String> _write(
    BackupFileStore store,
    String fileName,
    Uint8List bytes,
  ) async {
    try {
      return await store.write(fileName, bytes).timeout(storageTimeout);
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
    Uint8List json,
  ) async {
    final location = await _write(store, fileName, json);
    final saved = _nameIn(location);
    final Uint8List? contents;
    try {
      contents = await store.read(saved).timeout(storageTimeout);
    } catch (e) {
      throw BackupFailure(BackupProblem.unreadable,
          fileName: saved, detail: '$e');
    }
    if (contents == null) {
      throw BackupFailure(BackupProblem.missing, fileName: saved);
    }
    if (!sameBytes(contents, json)) {
      throw BackupFailure(BackupProblem.damaged, fileName: saved);
    }
    return location;
  }

  /// Whether [a] and [b] hold the same. Eight bytes at a time: a few
  /// milliseconds for a long history, where reading the file back as text and
  /// comparing that held the screen up after every workout.
  @visibleForTesting
  static bool sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var i = 0;
    if (a.offsetInBytes % 8 == 0 && b.offsetInBytes % 8 == 0) {
      final words = a.length ~/ 8;
      final x = Uint64List.view(a.buffer, a.offsetInBytes, words);
      final y = Uint64List.view(b.buffer, b.offsetInBytes, words);
      for (; i < words; i++) {
        if (x[i] != y[i]) return false;
      }
      i = words * 8;
    }
    for (; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static String _nameIn(String location) => location.split('/').last;

  /// Throws a [BackupFailure] if a restore would refuse [export]. Inspecting
  /// the export covers the files too, once they are known to equal it.
  static void _checkRestorable(_PreparedExport export, String fileName) {
    if (export.errors.isEmpty) return;
    throw BackupFailure(BackupProblem.notRestorable,
        fileName: fileName, detail: export.errors.join('; '));
  }

  static Future<void>? _last;

  /// Runs [work] after the backup, trial or change before it: two at once
  /// would write the same files, the same trial database or the same journal.
  /// Nothing in here may wait for another turn, or both wait for ever. One
  /// that hangs would hold up the rest, so every storage call has its
  /// [storageTimeout].
  static Future<T> _inTurn<T>(Future<T> Function() work) {
    final before = _last;
    final result = before == null ? work() : before.then((_) => work());
    late final Future<void> done;
    void end() {
      if (identical(_last, done)) _last = null;
    }

    _last = done = result.then((_) => end(), onError: (_) => end());
    return result;
  }

  /// What a widget test left unfinished never ends: its clock is gone.
  @visibleForTesting
  static void resetTurns() => _last = null;

  /// Never throws. A backup failing must not be able to fail the workout that
  /// triggered it — the previous implementation swallowed errors for that
  /// reason, but also swallowed the fact that anything had happened at all, so
  /// a permission or MediaStore problem was completely invisible. The outcome
  /// is returned instead, and kept for Settings → Backups
  /// ([lastVerification]).
  static Future<BackupOutcome> run() => _inTurn(_run);

  static Future<BackupOutcome> _run() async {
    BackupSummary? summary;
    try {
      final export = await _export();
      final extension = export.isSealed ? sealedExtension : '.json';
      summary = export.summary;
      String? location;
      BackupFailure? failure;
      if (writeFixedFiles) {
        // A problem here must not cost the dated copy too.
        try {
          location = await writeVerified(
            rootStore,
            await _ownName(
              rootStore,
              p.setExtension(jsonFileName, extension),
            ),
            export.file,
          );
          // The same sets for anyone to read would undo the encryption.
          if (!export.isSealed) {
            final csv = await DatabaseHelper().exportAllSetsAsCsv();
            await _write(
              rootStore,
              await _ownName(rootStore, csvFileName),
              utf8.encode(csv),
            );
          }
        } catch (e) {
          failure = _asFailure(e);
        }
      }

      final dated = await _writeDatedCopy(export);
      if (failure != null) throw failure;
      await _recordVerification(summary, fileName: dated.fileName);
      return BackupOutcome(
          succeeded: true, location: location, shrunk: dated.shrunk);
    } catch (e) {
      debugPrint('Auto-backup after workout completion failed: $e');
      final failure = _asFailure(e);
      await _recordVerification(summary, failure: failure);
      return BackupOutcome(succeeded: false, failure: failure);
    }
  }

  /// The manual JSON export: writes it to Downloads as [fileName], checks
  /// it like [run] and returns where it is. With encrypted backups it is one
  /// too, and ends in [sealedExtension]. Throws a [BackupFailure].
  static Future<String> exportToDownloads(String fileName) =>
      _inTurn(() => _exportToDownloads(fileName));

  static Future<String> _exportToDownloads(String fileName) async {
    BackupSummary? summary;
    try {
      final export = await _export();
      summary = export.summary;
      final location = await writeVerified(
        rootStore,
        export.isSealed ? p.setExtension(fileName, sealedExtension) : fileName,
        export.file,
      );
      _checkRestorable(export, _nameIn(location));
      await _recordVerification(summary, fileName: _nameIn(location));
      return location;
    } catch (e) {
      final failure = _asFailure(e);
      await _recordVerification(summary, failure: failure);
      throw failure;
    }
  }

  /// The backup's name inside a zip. It is the first in there, so a zip that
  /// isn't one of ours is known by its first bytes.
  static const zippedBackup = 'platelog_backup.json';

  /// "Everything (.zip)": the JSON export and every CSV as [fileName] in
  /// Downloads. Never encrypted: it is for other programs to read. Checked like [exportToDownloads], and once more by opening the
  /// zip: its JSON must be the one that went in. Throws a [BackupFailure].
  static Future<String> exportZipToDownloads(String fileName) =>
      _inTurn(() => _exportZip(fileName));

  static Future<String> _exportZip(String fileName) async {
    BackupSummary? summary;
    try {
      final export = await _export(plain: true);
      summary = export.summary;
      final db = DatabaseHelper();
      final zip = await compute(zipper, (
        json: export.json,
        others: {
          'platelog_sets.csv': await db.exportAllSetsAsCsv(),
          'platelog_workouts.csv': await db.exportWorkoutsAsCsv(),
          'platelog_weight.csv': await db.exportWeightEntriesAsCsv(),
          'platelog_measurements.csv': await db.exportMeasurementsAsCsv(),
          'platelog_habits.csv': await db.exportHabitsAsCsv(),
          'platelog_food.csv': await db.exportFoodAsCsv(),
        },
      ));
      final location = await writeVerified(rootStore, fileName, zip);
      // The file holds these very bytes, so they can stand in for it.
      if (!await compute(_opensAs, (zip: zip, json: export.json))) {
        throw BackupFailure(BackupProblem.damaged,
            fileName: _nameIn(location));
      }
      _checkRestorable(export, _nameIn(location));
      await _recordVerification(summary, fileName: _nameIn(location));
      return location;
    } catch (e) {
      final failure = _asFailure(e);
      await _recordVerification(summary, failure: failure);
      throw failure;
    }
  }

  /// Packs the zip; replaced in tests by one that packs it wrong.
  @visibleForTesting
  static Uint8List Function(
    ({Uint8List json, Map<String, String> others}) contents,
  ) zipper = _zipped;

  static Uint8List _zipped(
    ({Uint8List json, Map<String, String> others}) contents,
  ) {
    final archive = Archive()
      ..addFile(ArchiveFile.bytes(zippedBackup, contents.json));
    contents.others.forEach(
      (name, text) =>
          archive.addFile(ArchiveFile.bytes(name, utf8.encode(text))),
    );
    return ZipEncoder().encodeBytes(archive);
  }

  static bool _opensAs(({Uint8List zip, Uint8List json}) both) {
    try {
      return sameBytes(_unzipped(both.zip), both.json);
    } on BackupValidationError {
      return false;
    }
  }

  /// The JSON inside a zip of [exportZipToDownloads]. Throws a
  /// [BackupValidationError] for a zip that is cut short or damaged.
  static Uint8List _unzipped(Uint8List zip) {
    const cut = BackupValidationError(
        BackupErrorCode.truncated, 'The zip is cut short or damaged.');
    try {
      final file = ZipDecoder().decodeBytes(zip).find(zippedBackup);
      if (file == null || file.size > _maxBackupBytes) throw cut;
      final json = file.readBytes();
      // The decoder leaves the checksum to its caller.
      if (json == null || getCrc32(json) != file.crc32) throw cut;
      return json;
    } on BackupValidationError {
      rethrow;
    } catch (e) {
      debugPrint('Could not open the zip: $e');
      throw cut;
    }
  }

  /// Whether [bytes] begin like a zip of [exportZipToDownloads]; null while
  /// there are too few of them to say.
  static bool? _isOurZip(Uint8List bytes) {
    // A local file header: its mark, 26 bytes about the file, its name.
    final start = [0x50, 0x4b, 0x03, 0x04];
    for (var i = 0; i < start.length; i++) {
      if (i == bytes.length) return null;
      if (bytes[i] != start[i]) return false;
    }
    final name = utf8.encode(zippedBackup);
    if (bytes.length < 30 + name.length) return null;
    return sameBytes(
      Uint8List.fromList(bytes.sublist(30, 30 + name.length)),
      name,
    );
  }

  /// Writes today's dated copy and prunes the old ones; returns its name and
  /// what of the data shrank suspiciously, if any: then today's earlier copy
  /// (if any) is kept under its own name and nothing is pruned. A copy that
  /// doesn't pass its check isn't put on record, and prunes nothing either;
  /// one a restore would refuse doesn't replace today's earlier copy.
  static Future<({String fileName, Set<BackupContent> shrunk})>
      _writeDatedCopy(
    _PreparedExport export,
  ) async {
    final summary = export.summary;
    final when = now();
    final entries = await datedBackups();
    AutoBackupEntry entryAs(String fileName) => AutoBackupEntry(
          fileName: fileName,
          writtenAt: when,
          workouts: summary.workouts,
          sets: summary.sets,
          weightEntries: summary.weightEntries,
          foodEntries: summary.foodEntries,
          habitDays: summary.habitDays,
          measurements: summary.measurements,
        );
    final shrunk = entries.isEmpty
        ? const <BackupContent>{}
        : shrunkContents(entries.first.contents, entryAs('').contents);
    // The name it got earlier today, which can be "… (1).json" ([_ownName]).
    final extension = export.isSealed ? sealedExtension : '.json';
    final today = p.basenameWithoutExtension(datedBackupFileName(when));
    var fileName = entries
            .map((entry) => entry.fileName)
            .where((name) =>
                name == '$today$extension' ||
                name.startsWith('$today (') && name.endsWith(extension))
            .firstOrNull ??
        '$today$extension';
    if ((shrunk.isNotEmpty || export.errors.isNotEmpty) &&
        entries.any((e) => e.fileName == fileName)) {
      fileName = datedBackupFileName(
        when,
        withTime: true,
        extension: extension,
      );
    }
    // On record under the name it got, so Restore and pruning find it.
    final String saved;
    try {
      saved = _nameIn(await writeVerified(store, fileName, export.file));
      _checkRestorable(export, saved);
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
      ..add(entryAs(saved));
    if (shrunk.isEmpty) {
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
    return (fileName: saved, shrunk: shrunk);
  }

  /// Decodes a picked backup file and checks it can be restored
  /// ([BackupInspector]). Throws a [FormatException] with a user-readable
  /// message for anything that isn't a complete JSON export.
  static ReadableBackup readBackup(String contents) =>
      _readable(contents, utf8.encode(contents));

  static ReadableBackup _readable(String contents, Uint8List file) {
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
    return (
      backup: backup,
      file: file,
      summary: summary,
      warnings: inspection.warnings,
    );
  }

  /// [readBackup] for a file's bytes. A file cut in the middle of an
  /// accented letter isn't valid UTF-8, so the rest is decoded leniently
  /// only to tell a damaged backup from another kind of file.
  ///
  /// A zip of [exportZipToDownloads] is read as the JSON inside it.
  static ReadableBackup readBackupBytes(Uint8List file) {
    final bytes = _isOurZip(file) == true ? _unzipped(file) : file;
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
    return _readable(contents, bytes);
  }

  /// More than any backup holds: 20 years of daily workouts come to about
  /// 40 MB.
  static const _maxBackupBytes = 200 << 20;

  /// [readBackupBytes] off the screen's isolate, and for an encrypted file
  /// too: with this phone's own key if it was made with that one, or else with
  /// the passphrase [ask] brings. Throws [PassphraseNotGiven] without one.
  static Future<ReadableBackup> readBackupFile(
    Uint8List file, {
    AskPassphrase? ask,
  }) async {
    if (SealedHeader.isStartOf(file) != true) {
      return compute(readBackupBytes, file);
    }
    final SealedHeader header;
    try {
      header = SealedHeader.read(file) ??
          (throw const SealedFileException(SealedProblem.damaged));
    } on SealedFileException catch (e) {
      throw e.problem == SealedProblem.newer
          ? const BackupValidationError(BackupErrorCode.sealedNewer,
              'The file is from a newer version of PlateLog.')
          : _sealedDamaged;
    }
    if (header.kind != SealedKind.backup) {
      throw const BackupValidationError(
          BackupErrorCode.photos, 'The file is an archive of photos.');
    }

    SealKey? own;
    try {
      own = await BackupEncryption.key();
    } on BackupFailure {
      // Not on this phone: the passphrase will do.
    }
    if (own != null && own.opens(header)) {
      try {
        return await compute(_readSealed, (file, own));
      } on SealedFileException {
        throw _sealedDamaged;
      }
    }

    ReadableBackup? read;
    Object? refusal;
    final given = await ask?.call((passphrase) async {
      try {
        read = await compute(_readWithPassphrase, (file, passphrase));
      } on SealedFileException {
        return false;
      } on FormatException catch (e) {
        // It was the right one: what is inside can't be restored.
        refusal = e;
      }
      return true;
    });
    if (refusal != null) throw refusal!;
    if (given != true || read == null) throw const PassphraseNotGiven();
    return read!;
  }

  static const _sealedDamaged = BackupValidationError(
      BackupErrorCode.sealedDamaged, 'The encrypted file is damaged.');

  static Future<ReadableBackup> _readSealed((Uint8List, SealKey) from) async =>
      readBackupBytes(await _unseal(from.$1, from.$2));

  static Future<ReadableBackup> _readWithPassphrase(
    (Uint8List, String) from,
  ) async {
    final (file, passphrase) = from;
    final header = SealedHeader.read(file)!;
    final key = await SealKey.derive(
      passphrase,
      salt: header.salt,
      rounds: header.rounds,
    );
    return _readSealed((file, key));
  }

  /// The copies the app has written by itself that anyone can still read: what
  /// is left to delete once backups are encrypted. Not the lifter's own
  /// exports or the copies made before a restore, which have no list.
  static Future<List<(BackupFileStore, String)>> _plainCopies() async => [
        for (final name in [jsonFileName, csvFileName])
          if (await _ownName(rootStore, name) case final own
              when await rootStore.exists(own).timeout(storageTimeout))
            (rootStore, own),
        for (final entry in await datedBackups())
          if (!entry.fileName.endsWith(sealedExtension) &&
              await store.exists(entry.fileName).timeout(storageTimeout))
            (store, entry.fileName),
      ];

  static Future<int> countPlainCopies() async => (await _plainCopies()).length;

  /// Deletes [countPlainCopies]'s files and returns how many are still there.
  /// None goes unless the last backup is an encrypted one that passed.
  static Future<int> deletePlainCopies() => _inTurn(() async {
        final copies = await _plainCopies();
        final last = await lastVerification();
        if (last == null ||
            !last.ok ||
            !(last.fileName ?? '').endsWith(sealedExtension)) {
          return copies.length;
        }
        var left = 0;
        final gone = <String>{};
        for (final (folder, name) in copies) {
          try {
            if (await folder.delete(name).timeout(storageTimeout)) {
              if (identical(folder, store)) gone.add(name);
              continue;
            }
          } catch (e) {
            debugPrint('Could not delete $name: $e');
          }
          left++;
        }
        await _saveIndex([
          for (final entry in await datedBackups())
            if (!gone.contains(entry.fileName)) entry,
        ]);
        return left;
      });

  /// [readBackupFile] for a picked file, which can be anything on the phone:
  /// a film is turned down at its first bytes instead of being loaded into
  /// memory whole.
  static Future<ReadableBackup> readBackupStream(
    Stream<List<int>> stream, {
    AskPassphrase? ask,
    @visibleForTesting int maxBytes = _maxBackupBytes,
  }) async {
    const notJson = BackupValidationError(
        BackupErrorCode.notJson, 'The file is not a JSON object.');
    final bytes = BytesBuilder(copy: false);
    var begun = false;
    await for (final chunk in stream) {
      bytes.add(chunk);
      if (!begun) {
        final read = bytes.toBytes();
        // A byte order mark or blanks may come first.
        final first = read.indexWhere(
            (b) => !const [0xef, 0xbb, 0xbf, 0x20, 0x09, 0x0a, 0x0d].contains(b));
        begun = first >= 0;
        if (begun && read[first] != 0x7b) { // {
          final isOurs = [_isOurZip(read), SealedHeader.isStartOf(read)];
          if (isOurs.every((is_) => is_ == false)) throw notJson;
          begun = isOurs.contains(true);
        }
      }
      if (bytes.length > maxBytes) throw notJson;
    }
    return readBackupFile(bytes.takeBytes(), ask: ask);
  }

  /// Tries [backup] out in a database of its own (roadmap P2-M7): the same
  /// import, repair and record rule as [restore], then a check that every
  /// row arrived and the file is sound. The app's data and prefs aren't
  /// touched. Throws a [TrialFailure], or a [FormatException] for a backup
  /// [readBackup] would have refused.
  ///
  /// Rows that point at nothing don't fail it: old backups have them, and
  /// the restore dialog has already warned (`BackupIssueKind.isWarning`).
  /// Throws a [StorageFull] first if the restore wouldn't have the room.
  /// [file] is what [backup] was read from; left out, it is encoded again.
  static Future<void> trialRestore(
    Map<String, dynamic> backup, {
    Uint8List? file,
  }) => _inTurn(() => _trialRestore(backup, file));

  static Future<void> _trialRestore(
    Map<String, dynamic> backup,
    Uint8List? file,
  ) async {
    final Uint8List bytes = file ?? await compute(_encoded, backup);
    await ensureRoom(backupBytes: bytes.length);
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

  static Uint8List _encoded(Map<String, dynamic> backup) =>
      utf8.encode(jsonEncode(backup));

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
    await trialRestore(picked.backup, file: picked.file);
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
    final export = await _export();
    final extension = export.isSealed ? sealedExtension : '.json';
    return writeVerified(
      rootStore,
      'platelog_pre_restore_$timestamp$extension',
      export.file,
    );
  }

  /// Throws a [StorageFull] unless there is room for twice the database (the
  /// copy set aside, and the change itself) plus [backupBytes].
  static Future<void> ensureRoom({int backupBytes = 0}) async {
    final path = (await DatabaseHelper().database).path;
    final free = await DeviceStorage.freeBytes(p.dirname(path));
    if (free == null) return;
    var size = 0;
    for (final file in await DatabaseHelper.databaseFiles(path)) {
      size += await file.length();
    }
    final needed = 2 * size + backupBytes;
    if (free < needed) throw StorageFull(needed: needed, free: free);
  }

  /// [restore] for the app: the current database is copied aside first,
  /// so Settings → Backups can undo it for [DbSnapshots.undoWindow], and a
  /// restore the app is killed in the middle of is finished at the next
  /// start ([resumeInterrupted]). Run [trialRestore] and [writeSafetyCopy]
  /// before it (`confirmAndRestore`). [file] as in [trialRestore].
  static Future<void> restoreUndoable(
    Map<String, dynamic> backup, {
    Uint8List? file,
  }) async {
    await _change(ChangeOperation.restore, backup: backup, file: file, arguments: {
      'prefs': _prefsOf(backup),
      'lastBackup': await _lastBackup(),
    });
  }

  /// When this phone last made a backup, as the profile keeps it.
  static Future<String?> _lastBackup() async {
    final db = await DatabaseHelper().database;
    final rows =
        await db.query('user_profiles', columns: ['lastBackupAt'], limit: 1);
    return rows.firstOrNull?['lastBackupAt'] as String?;
  }

  /// Clear all data, undoable the same way as [restoreUndoable]. The
  /// coach's [backedUpPrefs] go too (a training block on an empty history
  /// makes no sense) and come back with Undo.
  static Future<void> clearUndoable() => _change(ChangeOperation.clear);

  /// Merges the exercise [sourceId] into [targetId]
  /// ([ExerciseRepository.mergeExercises]) and recomputes the records of the
  /// one history that makes. Undoable like [restoreUndoable].
  static Future<MergeCounts> mergeUndoable(int sourceId, int targetId) async =>
      (await _change(ChangeOperation.merge,
          arguments: {'source': sourceId, 'target': targetId}))! as MergeCounts;

  /// Deletes the coach's ratings of [exerciseId], or every rating when null,
  /// and returns how many went. Undoable like [restoreUndoable].
  static Future<int> resetCoachUndoable({int? exerciseId}) async =>
      (await _change(ChangeOperation.coachReset,
          arguments: {'exercise': exerciseId}))! as int;

  /// Removes what points at nothing ([LeftoverRepair]) and returns what went.
  /// Undoable like [restoreUndoable].
  static Future<LeftoverCounts> repairUndoable() async =>
      (await _change(ChangeOperation.repair))! as LeftoverCounts;

  /// Puts back the data from before [change]. What is there now is copied
  /// aside first too (kept with the newest snapshots, for a developer to
  /// recover; the app has no way back to it).
  static Future<void> undo(UndoableChange change) =>
      _change(ChangeOperation.undo, arguments: {
        'file': change.file.path,
        'reason': change.reason,
        'prefs': change.prefs,
        'merge': change.merge,
        'previous': change.previous,
      });

  /// How many launches try to finish a change before giving up on it: one
  /// may be cut short by the lifter closing the app again.
  static const _maxAttempts = 2;

  /// Runs after each stage of a change, so a test can fail it or
  /// "kill" the app there ([SimulatedKill]).
  @visibleForTesting
  static Future<void> Function(ChangeStage stage)? changeFaultForTesting;

  static Future<void> _reached(ChangeStage stage) async =>
      changeFaultForTesting?.call(stage);

  /// Runs [operation] on the journal (roadmap P2-M8). A failure takes
  /// everything back; a kill leaves the journal open, and
  /// [resumeInterrupted] finishes the change. The journal never stays open
  /// while the app goes on running: what is logged next would be lost.
  static Future<Object?> _change(
    ChangeOperation operation, {
    Map<String, dynamic> arguments = const {},
    Map<String, dynamic>? backup,
    Uint8List? file,
  }) => _inTurn(
        () => _runChange(operation, arguments, backup, file),
      );

  static Future<Object?> _runChange(
    ChangeOperation operation,
    Map<String, dynamic> arguments,
    Map<String, dynamic>? backup,
    Uint8List? file,
  ) async {
    final stash =
        backup == null ? null : file ?? await compute(_encoded, backup);
    await ensureRoom(backupBytes: stash?.length ?? 0);
    DataChange? change;
    var changed = false;
    try {
      if (stash != null) await DataJournal.stashBackup(stash);
      change = DataChange(
        operation: operation,
        snapshot: await DatabaseHelper().snapshot(operation.name),
        at: DbSnapshots.now(),
        prefsBefore: await currentPrefs(),
        undoBefore: await DbSnapshots.undoRecord(),
        outlineBefore: (await ActiveOutlineStore().read())?.toJson(),
        arguments: arguments,
      );
      await _reached(ChangeStage.prepared);
      await DataJournal.write(change);
      await _reached(ChangeStage.journaled);
      return await _complete(change,
          backup: backup, onChanged: () => changed = true);
    } on SimulatedKill {
      rethrow;
    } catch (_) {
      if (change == null) {
        await _closeJournal();
      } else {
        await _takeBack(change, changed: changed);
      }
      rethrow;
    }
  }

  /// Finishes the change the app was killed in the middle of, or takes it
  /// back if that fails. Runs at startup, before anything reads the data.
  /// Never throws: the app must start either way.
  static Future<void> resumeInterrupted() async {
    try {
      final open = await DataJournal.read();
      if (open == null) return await DataJournal.close();
      final change = open.copyWith(attempts: open.attempts + 1);
      await DataJournal.write(change);
      if (change.attempts <= _maxAttempts) {
        try {
          await _complete(change);
          return;
        } on SimulatedKill {
          rethrow;
        } catch (e) {
          debugPrint('Could not finish the ${change.operation.name}: $e');
        }
      }
      if (change.attempts <= _maxAttempts + 1) {
        // The snapshot is what the data was, whether it changed or not.
        await _takeBack(change, changed: true);
      } else {
        await DataJournal.close();
      }
    } on SimulatedKill {
      rethrow;
    } catch (e) {
      debugPrint('Could not resume an interrupted change: $e');
    }
  }

  /// Every step from the journal on. Each can run again after a kill, so a
  /// relaunch starts over from the top; only the database change is skipped
  /// once it is noted as done.
  static Future<Object?> _complete(
    DataChange change, {
    Map<String, dynamic>? backup,
    void Function()? onChanged,
  }) async {
    final isUndo = change.operation == ChangeOperation.undo;
    if (!isUndo) await _recordUndoOf(change);
    await _reached(ChangeStage.undoRecorded);

    Object? result;
    if (!change.changed) {
      result = await _changeDatabase(change, backup);
      onChanged?.call();
      await _reached(ChangeStage.changed);
      await DataJournal.write(change.copyWith(changed: true));
    }
    await _reached(ChangeStage.changeNoted);

    final arguments = change.arguments;
    switch (change.operation) {
      case ChangeOperation.restore:
        await _repair(now: change.at);
        // The file's own is from before it was written, or another phone's.
        final lastBackup = arguments['lastBackup'] as String?;
        if (lastBackup != null) {
          await (await DatabaseHelper().database)
              .update('user_profiles', {'lastBackupAt': lastBackup});
        }
      case ChangeOperation.merge:
        await WorkoutRepository()
            .recalculatePersonalRecords(arguments['target'] as int);
      case ChangeOperation.clear:
      case ChangeOperation.coachReset:
      case ChangeOperation.repair:
      case ChangeOperation.undo:
        break;
    }
    await _reached(ChangeStage.databaseFinished);

    switch (change.operation) {
      case ChangeOperation.restore:
      case ChangeOperation.undo:
        final prefs = arguments['prefs'] as Map<String, dynamic>?;
        if (prefs != null) await applyPrefs(prefs);
      case ChangeOperation.clear:
        await applyPrefs(const {});
      case ChangeOperation.merge:
      case ChangeOperation.coachReset:
      case ChangeOperation.repair:
        break;
    }
    await _updatePinnedKeyLifts(change);
    await _forgetBackfill(change);
    await _updateActiveOutline(change);
    await _reached(ChangeStage.prefsApplied);

    if (isUndo) {
      await DbSnapshots.putUndoRecord(
          arguments['previous'] as Map<String, dynamic>?);
    } else {
      await _recordUndoOf(change, lastWorkoutId: await _lastWorkoutId());
    }
    await _reached(ChangeStage.undoCompleted);
    await DataJournal.close();
    return result;
  }

  /// The part of [change] that replaces or deletes data: all of it lands, or
  /// none. [backup] is read from the stash when null.
  static Future<Object?> _changeDatabase(
    DataChange change,
    Map<String, dynamic>? backup,
  ) async {
    final arguments = change.arguments;
    switch (change.operation) {
      case ChangeOperation.restore:
        await DatabaseHelper()
            .importAllTables(backup ?? await DataJournal.stashedBackup());
        return null;
      case ChangeOperation.clear:
        await DatabaseHelper().clearAllData(reseedDefaults: true);
        return null;
      case ChangeOperation.undo:
        await DatabaseHelper()
            .replaceWithFile(File(arguments['file'] as String));
        return null;
      case ChangeOperation.merge:
        final source = arguments['source'] as int;
        // Killed right after the merge was committed: it is done.
        if (change.attempts > 0 &&
            await ExerciseRepository().getExerciseById(source) == null) {
          return null;
        }
        return ExerciseRepository()
            .mergeExercises(source, arguments['target'] as int);
      case ChangeOperation.coachReset:
        return WorkoutRepository()
            .deleteCoachFeedback(exerciseId: arguments['exercise'] as int?);
      case ChangeOperation.repair:
        return LeftoverRepair.run(
          await DatabaseHelper().database,
          now: change.at,
        );
    }
  }

  static Future<void> _recordUndoOf(DataChange change, {int? lastWorkoutId}) {
    final touchesPrefs = change.operation == ChangeOperation.restore ||
        change.operation == ChangeOperation.clear;
    return DbSnapshots.recordUndo(
      change.snapshot,
      change.operation.name,
      at: change.at,
      prefs: touchesPrefs ? change.prefsBefore : null,
      lastWorkoutId: lastWorkoutId,
      merge: change.operation == ChangeOperation.merge
          ? {
              ...change.arguments,
              'outline': change.outlineBefore,
              'keyLifts': change.prefsBefore[KeyLiftsStore.prefsKey],
            }
          : null,
      previous: change.undoBefore,
    );
  }

  /// Leaves everything as it was before [change]. If even that fails, the
  /// Undo record stays, as the lifter's own way back.
  static Future<void> _takeBack(
    DataChange change, {
    required bool changed,
  }) async {
    try {
      if (changed) await DatabaseHelper().replaceWithFile(change.snapshot);
      await applyPrefs(change.prefsBefore);
      await DbSnapshots.putUndoRecord(change.undoBefore);
      await ActiveOutlineStore()
          .write(ActiveOutline.fromJson(change.outlineBefore));
    } catch (e) {
      debugPrint('Could not take the ${change.operation.name} back: $e');
    }
    await _closeJournal();
  }

  /// [DataJournal.close] for a failure path, which has its own error to
  /// report.
  static Future<void> _closeJournal() async {
    try {
      await DataJournal.close();
    } catch (e) {
      debugPrint('Could not close the data journal: $e');
    }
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
  /// restore, and after undoing one. Undoing a merge or a coach reset only
  /// takes away the workouts started since.
  static Future<void> _forgetBackfill(DataChange change) async {
    final reason = change.operation == ChangeOperation.undo
        ? change.arguments['reason']
        : change.operation.name;
    final prefs = await SharedPreferences.getInstance();
    final marked = prefs.getInt(_backfillKey);
    if (marked == null) return;
    if (reason != DbSnapshots.restoreReason &&
        reason != DbSnapshots.clearReason) {
      final rows = await DatabaseHelper()
          .query('workout_sessions', where: 'id = ?', whereArgs: [marked]);
      if (rows.isNotEmpty) return;
    }
    await prefs.remove(_backfillKey);
  }

  static const _backfillKey = 'backfill_workout_id';

  /// Keeps the running workout's outline ([ActiveOutlineStore]) in step with
  /// [change]: cleared with a restore or a clear, and with undoing one, and
  /// rewritten when an exercise merge swaps the source for the target.
  /// Undoing a merge or a coach reset leaves the same workout running
  /// ([_forgetBackfill]), so its list stays. Safe to run twice after a kill.
  static Future<void> _updateActiveOutline(DataChange change) async {
    final store = ActiveOutlineStore();
    final arguments = change.arguments;
    switch (change.operation) {
      case ChangeOperation.restore:
      case ChangeOperation.clear:
        await store.clear();
      case ChangeOperation.merge:
        await store.replaceExercise(
            arguments['source'] as int, arguments['target'] as int);
      case ChangeOperation.undo:
        final reason = arguments['reason'];
        if (reason == DbSnapshots.restoreReason ||
            reason == DbSnapshots.clearReason) {
          await store.clear();
        } else if (arguments['merge'] != null) {
          await _unmergeOutline(arguments['merge'] as Map<String, dynamic>);
        }
      case ChangeOperation.coachReset:
      case ChangeOperation.repair:
        break;
    }
  }

  /// Puts the list from before [merge] back, if it is still what the merge
  /// made of it. One changed since stays: what the snapshot doesn't know
  /// goes when the workout is loaded.
  static Future<void> _unmergeOutline(Map<String, dynamic> merge) async {
    final store = ActiveOutlineStore();
    final before = ActiveOutline.fromJson(merge['outline']);
    final now = await store.read();
    if (before == null || now == null) return;
    final merged = before.replaceExercise(
        merge['source'] as int, merge['target'] as int);
    if (jsonEncode(merged.toJson()) == jsonEncode(now.toJson())) {
      await store.write(before);
    }
  }

  /// Replaces all data with [backup], then recomputes every personal-record
  /// flag: a backup from before v8 carries flags from the old
  /// heaviest-weight rule, and the badges must match what this build logs.
  static Future<void> restore(Map<String, dynamic> backup) async {
    await _load(backup);
    final prefs = _prefsOf(backup);
    if (prefs != null) await applyPrefs(prefs);
    await ActiveOutlineStore().clear();
    await _prunePinnedKeyLifts();
  }

  /// Keeps the pinned key lifts ([KeyLiftsStore]) on exercises that exist: a
  /// restore can bring fewer, and a merge takes one away. Undo of a merge puts
  /// it back, unless other lifts were pinned since. A clear and the other
  /// Undos bring their own ([applyPrefs]). Safe to run twice after a kill.
  static Future<void> _updatePinnedKeyLifts(DataChange change) async {
    final arguments = change.arguments;
    final store = KeyLiftsStore();
    switch (change.operation) {
      case ChangeOperation.restore:
        await _prunePinnedKeyLifts();
      case ChangeOperation.merge:
        final pinned = await store.pinnedIds();
        await store.savePinnedIds(KeyLiftsStore.merged(pinned,
            arguments['source'] as int, arguments['target'] as int));
      case ChangeOperation.undo:
        final merge = arguments['merge'] as Map<String, dynamic>?;
        if (merge == null) return;
        final before = KeyLiftsStore.parseStored(
            (merge['keyLifts'] as List?)?.cast<String>());
        final merged = KeyLiftsStore.merged(
            before, merge['source'] as int, merge['target'] as int);
        if (listEquals(merged, await store.pinnedIds())) {
          await store.savePinnedIds(before);
        }
      case ChangeOperation.clear:
      case ChangeOperation.coachReset:
      case ChangeOperation.repair:
        break;
    }
  }

  /// Drops any pinned key lift id that does not exist in the restored
  /// `exercises` table (Plan 13 A6).
  static Future<void> _prunePinnedKeyLifts() async {
    final store = KeyLiftsStore();
    if ((await store.pinnedIds()).isEmpty) return;
    final db = await DatabaseHelper().database;
    final rows = await db.rawQuery('SELECT id FROM exercises');
    final existing = {for (final r in rows) (r['id'] as num).toInt()};
    await store.pruneMissing(existing);
  }

  /// Null for a backup from before S5: this device's prefs stay as they are.
  static Map<String, dynamic>? _prefsOf(Map<String, dynamic> backup) =>
      switch (backup['prefs']) {
        final Map<String, dynamic> prefs => prefs,
        _ => null,
      };

  /// The part of a restore that a trial does as well, in the trial's
  /// database [into] or in the app's own. Returns how many exercises
  /// `repairOrphanedSets` added.
  static Future<int> _load(Map<String, dynamic> backup,
      {Database? into}) async {
    await DatabaseHelper().importAllTables(backup, into: into);
    return _repair(on: into);
  }

  static Future<int> _repair({Database? on, DateTime? now}) async {
    await DatabaseHelper.repairExerciseCategories(
        on ?? await DatabaseHelper().database);
    final repaired =
        await ExerciseRepository().repairOrphanedSets(on: on, now: now);
    await WorkoutRepository().recalculateAllPersonalRecords(on: on);
    return repaired;
  }
}
