import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/workout_session.dart';

/// The running workout's own list of exercises, kept outside the database so
/// it survives Android ending the process (plan 13, A0).
///
/// Bound to both [workoutId] and [workoutDate] because a restored database can
/// reuse an id for a different workout. Serialised as a JSON object so later
/// milestones (such as A1's `swappedFrom`) can add optional fields without
/// breaking older or newer outlines.
class ActiveOutline {
  const ActiveOutline({
    required this.workoutId,
    required this.workoutDate,
    required this.exerciseIds,
    this.swappedFrom = const {},
  });

  final int workoutId;
  final DateTime workoutDate;
  final List<int> exerciseIds;

  /// Maps a swapped-in exercise id currently in the workout to the original
  /// template exercise id it replaced (plan 13, A1), so planned set counts
  /// survive restarts and chained swaps.
  final Map<int, int> swappedFrom;

  /// Whether this outline belongs to [workout].
  bool fits(WorkoutSession workout) =>
      workout.id == workoutId && workout.date == workoutDate;

  /// Returns a copy with [sourceId] replaced by [targetId] in place, or
  /// dropped when [targetId] is already listed, and rewrites both keys and
  /// values in [swappedFrom]. Returns `this` unchanged when [sourceId] does
  /// not appear anywhere in this outline.
  ActiveOutline replaceExercise(int sourceId, int targetId) {
    if (sourceId == targetId) return this;
    final hasSourceInList = exerciseIds.contains(sourceId);
    final hasSourceInSwaps =
        swappedFrom.containsKey(sourceId) ||
        swappedFrom.containsValue(sourceId);
    if (!hasSourceInList && !hasSourceInSwaps) return this;

    final hasTarget = exerciseIds.contains(targetId);
    final updatedIds = hasSourceInList
        ? List<int>.unmodifiable([
            for (final id in exerciseIds)
              if (id == sourceId) ...[if (!hasTarget) targetId] else id,
          ])
        : exerciseIds;

    final updatedSwaps = <int, int>{};
    for (final MapEntry(key: currentId, value: origId) in swappedFrom.entries) {
      final nextOrig = origId == sourceId ? targetId : origId;
      if (currentId == sourceId) {
        if (!hasTarget &&
            !swappedFrom.containsKey(targetId) &&
            targetId != nextOrig) {
          updatedSwaps[targetId] = nextOrig;
        }
      } else if (currentId != nextOrig) {
        updatedSwaps[currentId] = nextOrig;
      }
    }

    return ActiveOutline(
      workoutId: workoutId,
      workoutDate: workoutDate,
      exerciseIds: updatedIds,
      swappedFrom: Map<int, int>.unmodifiable(updatedSwaps),
    );
  }

  Map<String, Object?> toJson() => {
    'workoutId': workoutId,
    'workoutDate': workoutDate.toIso8601String(),
    'exerciseIds': exerciseIds,
    if (swappedFrom.isNotEmpty)
      'swappedFrom': {
        for (final key in swappedFrom.keys.toList()..sort())
          '$key': swappedFrom[key]!,
      },
  };

  /// Parses an outline from decoded JSON, returning `null` if any required
  /// field is missing or has the wrong type. Unknown keys are ignored for
  /// forward compatibility.
  static ActiveOutline? fromJson(Object? json) {
    if (json is! Map) return null;
    final workoutId = json['workoutId'];
    final rawDate = json['workoutDate'];
    final rawIds = json['exerciseIds'];
    if (workoutId is! int || rawDate is! String || rawIds is! List) {
      return null;
    }
    final workoutDate = DateTime.tryParse(rawDate);
    if (workoutDate == null) return null;
    final seen = <int>{};
    final exerciseIds = <int>[];
    for (final item in rawIds) {
      if (item is! int) return null;
      if (seen.add(item)) exerciseIds.add(item);
    }

    final swappedFrom = <int, int>{};
    final rawSwapped = json['swappedFrom'];
    if (rawSwapped != null) {
      if (rawSwapped is! Map) return null;
      for (final entry in rawSwapped.entries) {
        final rawKey = entry.key;
        final rawVal = entry.value;
        if (rawKey is! String || rawVal is! int) return null;
        final key = int.tryParse(rawKey);
        if (key == null) return null;
        if (key != rawVal) swappedFrom[key] = rawVal;
      }
    }

    return ActiveOutline(
      workoutId: workoutId,
      workoutDate: workoutDate,
      exerciseIds: List<int>.unmodifiable(exerciseIds),
      swappedFrom: Map<int, int>.unmodifiable(swappedFrom),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActiveOutline &&
          workoutId == other.workoutId &&
          workoutDate == other.workoutDate &&
          listEquals(exerciseIds, other.exerciseIds) &&
          mapEquals(swappedFrom, other.swappedFrom);

  @override
  int get hashCode => Object.hash(
    workoutId,
    workoutDate,
    Object.hashAll(exerciseIds),
    Object.hashAllUnordered(
      swappedFrom.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );
}

/// Persists the running workout's [ActiveOutline] in SharedPreferences
/// (plan 13, A0). Not in backups (`BackupService.backedUpPrefs`).
///
/// Writes are serialised — one in flight at a time, with the latest value
/// winning — so rapid list edits or a finish/cancel clearing the key cannot
/// overtake each other out of order. Never throws.
class ActiveOutlineStore {
  ActiveOutlineStore({
    Future<String?> Function()? readRaw,
    Future<void> Function(String? value)? writeRaw,
  }) : _readRaw = readRaw ?? _prefsRead,
       _writeRaw = writeRaw ?? _prefsWrite;

  static const String prefsKey = 'active_workout_outline';

  final Future<String?> Function() _readRaw;
  final Future<void> Function(String? value) _writeRaw;

  bool _writing = false;
  bool _hasPending = false;
  String? _pendingRaw;
  Completer<void>? _drainCompleter;

  /// The saved outline, or `null` if absent, unreadable, or damaged.
  Future<ActiveOutline?> read() async {
    try {
      await _drainCompleter?.future;
      final raw = await _readRaw();
      if (raw == null || raw.isEmpty) return null;
      return ActiveOutline.fromJson(jsonDecode(raw));
    } catch (e) {
      debugPrint('Could not read the active workout outline: $e');
      return null;
    }
  }

  /// Persists [outline], or removes the stored outline when `null`.
  Future<void> write(ActiveOutline? outline) {
    final encoded = outline == null ? null : jsonEncode(outline.toJson());
    return _enqueueWrite(encoded);
  }

  /// Removes any stored outline.
  Future<void> clear() => write(null);

  /// Rewrites a stored outline after [sourceId] was merged into [targetId].
  Future<void> replaceExercise(int sourceId, int targetId) async {
    final current = await read();
    if (current == null) return;
    final updated = current.replaceExercise(sourceId, targetId);
    if (identical(updated, current)) return;
    await write(updated);
  }

  Future<void> _enqueueWrite(String? raw) {
    _pendingRaw = raw;
    _hasPending = true;
    final completer = _drainCompleter ??= Completer<void>();
    if (!_writing) {
      _writing = true;
      unawaited(_drain());
    }
    return completer.future;
  }

  Future<void> _drain() async {
    try {
      while (_hasPending) {
        final next = _pendingRaw;
        _pendingRaw = null;
        _hasPending = false;
        try {
          await _writeRaw(next);
        } catch (e) {
          debugPrint('Could not save the active workout outline: $e');
        }
      }
    } finally {
      _writing = false;
      final completer = _drainCompleter;
      _drainCompleter = null;
      completer?.complete();
    }
  }

  static Future<String?> _prefsRead() async {
    try {
      return (await SharedPreferences.getInstance()).getString(prefsKey);
    } on MissingPluginException {
      return null; // No preferences (some tests).
    }
  }

  static Future<void> _prefsWrite(String? value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value == null) {
        await prefs.remove(prefsKey);
      } else {
        await prefs.setString(prefsKey, value);
      }
    } on MissingPluginException {
      // No preferences (some tests).
    }
  }
}
