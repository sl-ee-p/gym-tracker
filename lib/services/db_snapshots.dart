import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// A snapshot that can be swapped back in from Settings → Backups.
class UndoableChange {
  const UndoableChange({
    required this.file,
    required this.at,
    required this.reason,
    this.prefs,
    this.lastWorkoutId,
  });

  final File file;

  /// The backed-up preferences from before a restore, put back by Undo.
  final Map<String, dynamic>? prefs;
  final DateTime at;

  /// [DbSnapshots.restoreReason] or [DbSnapshots.clearReason].
  final String reason;

  /// The highest workout id right after the change, so Undo can say how
  /// many workouts were logged since; null in a record from before 1.10.2.
  final int? lastWorkoutId;
}

/// Copies of the SQLite file, taken before anything replaces the data
/// wholesale: a restore, Clear all data, or a schema upgrade (plan 2, S2).
/// They live in the app's private support folder, never in Downloads, and
/// only the newest [keep] are kept (plus the one Undo still points at).
class DbSnapshots {
  const DbSnapshots._();

  static const keep = 3;
  static const restoreReason = 'restore';
  static const clearReason = 'clear';
  static const undoReason = 'undo';

  /// How long "Undo" stays on offer after a restore or a clear.
  static const undoWindow = Duration(days: 7);

  static const _undoKey = 'db_snapshot_undo';

  @visibleForTesting
  static Future<Directory> Function()? directoryOverride;

  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  /// Takes the plain-copy path of [ofOpenDatabase], as on SQLite < 3.27.
  @visibleForTesting
  static bool forceFileCopyForTesting = false;

  static Future<Directory> _directory() async {
    final dir = directoryOverride != null
        ? await directoryOverride!()
        : Directory(
            p.join((await getApplicationSupportDirectory()).path, 'snapshots'),
          );
    await dir.create(recursive: true);
    return dir;
  }

  /// `20261214T180412123-pre-restore.db`: the name sorts by time.
  static Future<File> _target(String reason) async {
    final t = now();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp =
        '${t.year}${two(t.month)}${two(t.day)}T'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}'
        '${t.millisecond.toString().padLeft(3, '0')}';
    var file = File(p.join((await _directory()).path, '$stamp-pre-$reason.db'));
    for (var i = 2; await file.exists(); i++) {
      file = File(p.join(file.parent.path, '$stamp-$i-pre-$reason.db'));
    }
    return file;
  }

  /// A consistent copy of the open database [db]. `VACUUM INTO` copies
  /// through SQLite itself, so a write in flight can't tear it; SQLite
  /// before 3.27 (Android 10 and older) lacks it, and gets a plain file
  /// copy, taken between transactions.
  static Future<File> ofOpenDatabase(Database db, String reason) async {
    final target = await _target(reason);
    var copied = false;
    if (!forceFileCopyForTesting) {
      try {
        await db.execute('VACUUM INTO ?', [target.path]);
        copied = true;
      } on DatabaseException {
        if (await target.exists()) await target.delete();
      }
    }
    if (!copied) {
      // Android 9+ opens databases in WAL mode, where the last commits can
      // still be in the -wal file: write them into the main file first.
      await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      await File(db.path).copy(target.path);
    }
    await prune();
    return target;
  }

  /// A copy of the closed database file at [path].
  static Future<File> ofClosedFile(String path, String reason) async {
    final target = await _target(reason);
    await File(path).copy(target.path);
    await prune();
    return target;
  }

  /// Every snapshot, newest first.
  static Future<List<File>> all() async {
    final dir = await _directory();
    final files = [
      for (final entity in dir.listSync())
        if (entity is File && entity.path.endsWith('.db')) entity,
    ]..sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));
    return files;
  }

  /// Deletes all but the newest [keep], never the one Undo points at.
  static Future<void> prune() async {
    final undo = await pendingUndo();
    final files = await all();
    for (final file in files.skip(keep)) {
      if (undo != null && p.equals(file.path, undo.file.path)) continue;
      try {
        await file.delete();
      } catch (e) {
        debugPrint('Could not delete snapshot ${file.path}: $e');
      }
    }
  }

  /// Remembers [snapshot] as the way back from a restore or a clear.
  static Future<void> recordUndo(
    File snapshot,
    String reason, {
    Map<String, Object>? prefs,
    int? lastWorkoutId,
  }) async {
    final store = await SharedPreferences.getInstance();
    await store.setString(
      _undoKey,
      jsonEncode({
        'file': snapshot.path,
        'at': now().toIso8601String(),
        'reason': reason,
        'prefs': ?prefs,
        'lastWorkoutId': ?lastWorkoutId,
      }),
    );
  }

  /// The change Undo can still revert: recorded within [undoWindow], with
  /// its snapshot still on disk.
  static Future<UndoableChange?> pendingUndo() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_undoKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final change = UndoableChange(
        file: File(json['file'] as String),
        at: DateTime.parse(json['at'] as String),
        reason: json['reason'] as String,
        prefs: json['prefs'] as Map<String, dynamic>?,
        lastWorkoutId: (json['lastWorkoutId'] as num?)?.toInt(),
      );
      if (now().difference(change.at) > undoWindow) return null;
      if (!await change.file.exists()) return null;
      return change;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearUndo() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_undoKey);
  }
}
