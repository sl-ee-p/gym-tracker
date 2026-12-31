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
  });

  final int workoutId;
  final DateTime workoutDate;
  final List<int> exerciseIds;

  /// Whether this outline belongs to [workout].
  bool fits(WorkoutSession workout) =>
      workout.id == workoutId && workout.date == workoutDate;

  /// Returns a copy with [sourceId] replaced by [targetId] in place, or
  /// dropped when [targetId] is already listed. Returns `this` unchanged when
  /// [sourceId] is absent.
  ActiveOutline replaceExercise(int sourceId, int targetId) {
    if (sourceId == targetId || !exerciseIds.contains(sourceId)) return this;
    final hasTarget = exerciseIds.contains(targetId);
    final updated = <int>[
      for (final id in exerciseIds)
        if (id == sourceId) ...[if (!hasTarget) targetId] else id,
    ];
    return ActiveOutline(
      workoutId: workoutId,
      workoutDate: workoutDate,
      exerciseIds: List<int>.unmodifiable(updated),
    );
  }

  Map<String, Object?> toJson() => {
    'workoutId': workoutId,
    'workoutDate': workoutDate.toIso8601String(),
    'exerciseIds': exerciseIds,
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
    return ActiveOutline(
      workoutId: workoutId,
      workoutDate: workoutDate,
      exerciseIds: List<int>.unmodifiable(exerciseIds),
    );
  }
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
