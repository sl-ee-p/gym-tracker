import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'db_snapshots.dart';

/// The changes that replace or delete data wholesale. The names double as
/// the snapshot reasons ([DbSnapshots.restoreReason] and so on).
enum ChangeOperation { restore, clear, undo, merge, coachReset, repair }

/// Where a change can be cut off; a test can stop it after each.
enum ChangeStage {
  /// The snapshot is taken (and a restore's backup stashed); nothing in the
  /// app has changed and nothing is on record.
  prepared,
  journaled,
  undoRecorded,

  /// The database holds the new data, but the journal doesn't say so yet.
  changed,
  changeNoted,

  /// Records and repairs done.
  databaseFinished,
  prefsApplied,

  /// Only closing the journal is left.
  undoCompleted,
}

/// Thrown by a test's fault hook to stand in for Android killing the app: no
/// clean-up runs, as in a real kill.
class SimulatedKill implements Exception {
  const SimulatedKill();
}

/// One change under way: enough to finish it, or to take it back, after the
/// app was killed in the middle.
class DataChange {
  const DataChange({
    required this.operation,
    required this.snapshot,
    required this.at,
    required this.prefsBefore,
    this.undoBefore,
    this.outlineBefore,
    this.arguments = const {},
    this.changed = false,
    this.attempts = 0,
  });

  final ChangeOperation operation;

  /// The database from before the change.
  final File snapshot;
  final DateTime at;

  /// `BackupService.currentPrefs` from before the change.
  final Map<String, dynamic> prefsBefore;

  /// The Undo record from before the change ([DbSnapshots.undoRecord]).
  final Map<String, dynamic>? undoBefore;

  /// The running workout's list of exercises from before the change
  /// (`ActiveOutline.toJson`), if there was one.
  final Map<String, dynamic>? outlineBefore;

  /// What the operation works on, by name; JSON values only.
  final Map<String, dynamic> arguments;

  /// The database part is committed, and must not run again.
  final bool changed;

  /// How many launches have tried to finish it.
  final int attempts;

  DataChange copyWith({bool? changed, int? attempts}) => DataChange(
    operation: operation,
    snapshot: snapshot,
    at: at,
    prefsBefore: prefsBefore,
    undoBefore: undoBefore,
    outlineBefore: outlineBefore,
    arguments: arguments,
    changed: changed ?? this.changed,
    attempts: attempts ?? this.attempts,
  );

  Map<String, Object?> toJson() => {
    'operation': operation.name,
    'snapshot': snapshot.path,
    'at': at.toIso8601String(),
    'prefsBefore': prefsBefore,
    'undoBefore': undoBefore,
    'outlineBefore': outlineBefore,
    'arguments': arguments,
    'changed': changed,
    'attempts': attempts,
  };

  static DataChange fromJson(Map<String, dynamic> json) => DataChange(
    operation: ChangeOperation.values.byName(json['operation'] as String),
    snapshot: File(json['snapshot'] as String),
    at: DateTime.parse(json['at'] as String),
    prefsBefore: json['prefsBefore'] as Map<String, dynamic>,
    undoBefore: json['undoBefore'] as Map<String, dynamic>?,
    outlineBefore: json['outlineBefore'] as Map<String, dynamic>?,
    arguments: json['arguments'] as Map<String, dynamic>,
    changed: json['changed'] as bool,
    attempts: json['attempts'] as int,
  );
}

/// The journal of the change under way (roadmap P2-M8), in SharedPreferences:
/// written before the data changes and cleared last, so a journal found at
/// startup means the app was killed in between.
/// `BackupService.resumeInterrupted` then finishes the job.
class DataJournal {
  const DataJournal._();

  static const prefsKey = 'data_journal';

  /// The change left open, or null. One that can't be read counts as none.
  static Future<DataChange?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefsKey);
    if (raw == null) return null;
    try {
      return DataChange.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('The data journal is unreadable: $e');
      return null;
    }
  }

  /// Throws if it can't be stored: no change may start without it.
  static Future<void> write(DataChange change) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(prefsKey, jsonEncode(change.toJson()))) {
      throw const FileSystemException('Could not write the data journal');
    }
  }

  /// Ends the change under way, if any, and drops its stash.
  static Future<void> close() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(prefsKey);
    final stash = await _stash();
    if (await stash.exists()) await stash.delete();
  }

  /// The backup being restored, kept with the snapshots until the restore is
  /// done: the picked file may be out of reach after a relaunch.
  static Future<File> _stash() async =>
      File(p.join((await DbSnapshots.directory()).path, 'restoring.json'));

  static Future<void> stashBackup(List<int> json) async =>
      (await _stash()).writeAsBytes(json, flush: true);

  static Future<Map<String, dynamic>> stashedBackup() async =>
      jsonDecode(await (await _stash()).readAsString()) as Map<String, dynamic>;
}
