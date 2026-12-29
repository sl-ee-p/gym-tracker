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
    this.previous,
  });

  final File file;

  /// The backed-up preferences from before the change, put back by Undo;
  /// null when it didn't touch them (a merge, a coach reset).
  final Map<String, dynamic>? prefs;
  final DateTime at;

  /// [DbSnapshots.restoreReason], [DbSnapshots.clearReason],
  /// [DbSnapshots.mergeReason] or [DbSnapshots.coachResetReason].
  final String reason;

  /// The highest workout id right after the change, so Undo can say how
  /// many workouts were logged since; null in a record from before 1.10.2.
  final int? lastWorkoutId;

  /// The record of the change before this one, on offer again once this one
  /// is undone.
  final Map<String, dynamic>? previous;
}

/// Copies of the SQLite file, taken before anything replaces the data
/// wholesale: a restore, Clear all data, or a schema upgrade (plan 2, S2),
/// and before an exercise merge or a coach reset (roadmap P2-M8). They live
/// in the app's private support folder, never in Downloads, and only the
/// newest [keep] are kept (plus the ones Undo still needs).
class DbSnapshots {
  const DbSnapshots._();

  static const keep = 3;
  static const restoreReason = 'restore';
  static const clearReason = 'clear';
  static const undoReason = 'undo';
  static const mergeReason = 'merge';
  static const coachResetReason = 'coachReset';

  /// How long "Undo" stays on offer after a change.
  static const undoWindow = Duration(days: 7);

  static const _undoKey = 'db_snapshot_undo';

  @visibleForTesting
  static Future<Directory> Function()? directoryOverride;

  /// Replaced in tests.
  static DateTime Function() now = DateTime.now;

  /// Takes the plain-copy path of [ofOpenDatabase], as on SQLite < 3.27.
  @visibleForTesting
  static bool forceFileCopyForTesting = false;

  /// The snapshots' folder, created if missing.
  static Future<Directory> directory() async {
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
    var file = File(p.join((await directory()).path, '$stamp-pre-$reason.db'));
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
      } on DatabaseException catch (e) {
        if (await target.exists()) await target.delete();
        // Only fall back to file copy when SQLite lacks VACUUM INTO syntax;
        // real errors (disk full, corruption) must surface immediately.
        final msg = e.toString().toLowerCase();
        if (!msg.contains('syntax') && !msg.contains('near "into"')) {
          rethrow;
        }
      }
    }
    if (!copied) {
      // Android 9+ opens databases in WAL mode, where the last commits can
      // still be in the -wal file: write them into the main file first.
      final checkpoint = await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      if (checkpoint.isNotEmpty) {
        final row = checkpoint.first;
        final busy = (row['busy'] as num?)?.toInt() ?? 0;
        if (busy != 0) {
          throw StateError(
            'Could not checkpoint WAL before snapshot (database busy).',
          );
        }
      }
      // Copy via a sibling temp file + flush + rename so a mid-copy kill
      // never leaves a truncated .db in snapshots/.
      final temp = File('${target.path}.tmp');
      try {
        await File(db.path).copy(temp.path);
        final raf = await temp.open(mode: FileMode.append);
        try {
          await raf.flush();
        } finally {
          await raf.close();
        }
        await temp.rename(target.path);
      } catch (_) {
        if (await temp.exists()) await temp.delete();
        rethrow;
      }
    }
    await prune();
    return target;
  }

  /// Every snapshot, newest first.
  static Future<List<File>> all() async {
    final dir = await directory();
    final files = [
      for (final entity in dir.listSync())
        if (entity is File && entity.path.endsWith('.db')) entity,
    ]..sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));
    return files;
  }

  /// Deletes all but the newest [keep], never one Undo can still get to.
  static Future<void> prune() async {
    final needed = <String>[];
    for (
      var change = _parse(await undoRecord());
      change != null;
      change = _parse(change.previous)
    ) {
      if (!_isOver(change)) needed.add(change.file.path);
    }
    final files = await all();
    for (final file in files.skip(keep)) {
      if (needed.any((path) => p.equals(file.path, path))) continue;
      try {
        await file.delete();
      } catch (e) {
        debugPrint('Could not delete snapshot ${file.path}: $e');
      }
    }
  }

  /// Remembers [snapshot] as the way back from a change made [at] (now, when
  /// null). [previous] is the record it takes over from: undoing this change
  /// puts that one back on offer, up to [keep] changes deep.
  static Future<void> recordUndo(
    File snapshot,
    String reason, {
    Map<String, dynamic>? prefs,
    int? lastWorkoutId,
    DateTime? at,
    Map<String, dynamic>? previous,
  }) => putUndoRecord({
    'file': snapshot.path,
    'at': (at ?? now()).toIso8601String(),
    'reason': reason,
    'prefs': ?prefs,
    'lastWorkoutId': ?lastWorkoutId,
    'previous': ?_cut(previous, keep - 1),
  });

  static Map<String, dynamic>? _cut(Map<String, dynamic>? record, int depth) {
    if (record == null || depth == 0) return null;
    return {
      ...record,
      'previous': _cut(record['previous'] as Map<String, dynamic>?, depth - 1),
    };
  }

  /// The record [recordUndo] last wrote, or null.
  static Future<Map<String, dynamic>?> undoRecord() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_undoKey);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Puts back a record read with [undoRecord]; null leaves nothing to undo.
  static Future<void> putUndoRecord(Map<String, dynamic>? record) async {
    if (record == null) return clearUndo();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_undoKey, jsonEncode(record));
  }

  static UndoableChange? _parse(Map<String, dynamic>? json) {
    if (json == null) return null;
    try {
      return UndoableChange(
        file: File(json['file'] as String),
        at: DateTime.parse(json['at'] as String),
        reason: json['reason'] as String,
        prefs: json['prefs'] as Map<String, dynamic>?,
        lastWorkoutId: (json['lastWorkoutId'] as num?)?.toInt(),
        previous: json['previous'] as Map<String, dynamic>?,
      );
    } catch (_) {
      return null;
    }
  }

  static bool _isOver(UndoableChange change) =>
      now().difference(change.at) > undoWindow;

  /// The change Undo can still revert: recorded within [undoWindow], with
  /// its snapshot still on disk.
  static Future<UndoableChange?> pendingUndo() async {
    final change = _parse(await undoRecord());
    if (change == null || _isOver(change)) return null;
    return await change.file.exists() ? change : null;
  }

  static Future<void> clearUndo() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_undoKey);
  }
}
