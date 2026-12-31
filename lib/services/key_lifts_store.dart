import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../metrics/key_lifts.dart' show maxKeyLifts;

/// The lifter's pinned Key Lifts (Plan 13 A6, roadmap P4-M6), kept in
/// SharedPreferences and carried in JSON backups (`BackupService.backedUpPrefs`).
///
/// Empty / unset means "auto": the card uses the coach's main lifts
/// (`DeloadWeekPlanner.mainLifts`). On restore, any id not present in the
/// restored `exercises` table is dropped.
class KeyLiftsStore {
  static const String prefsKey = 'key_lift_ids';

  /// Pinned exercise ids in user-chosen order, deduplicated and capped at
  /// [maxKeyLifts]. Empty when unset (auto mode).
  Future<List<int>> pinnedIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return parseStored(prefs.getStringList(prefsKey));
    } on MissingPluginException {
      return const []; // No preferences (some tests).
    }
  }

  /// Parses raw SharedPreferences string-list values into valid positive
  /// exercise ids, deduplicated and capped at [maxKeyLifts].
  static List<int> parseStored(List<String>? raw) {
    if (raw == null || raw.isEmpty) return const [];
    final out = <int>[];
    final seen = <int>{};
    for (final item in raw) {
      final id = int.tryParse(item.trim());
      if (id == null || id <= 0) continue;
      if (seen.add(id)) {
        out.add(id);
        if (out.length == maxKeyLifts) break;
      }
    }
    return out;
  }

  /// Saves [ids] (deduplicated, capped at [maxKeyLifts]). Saving an empty list
  /// clears the preference so the card returns to auto mode.
  Future<void> savePinnedIds(List<int> ids) async {
    final prefs = await SharedPreferences.getInstance();
    final cleaned = <String>[];
    final seen = <int>{};
    for (final id in ids) {
      if (id <= 0) continue;
      if (seen.add(id)) {
        cleaned.add('$id');
        if (cleaned.length == maxKeyLifts) break;
      }
    }
    if (cleaned.isEmpty) {
      await prefs.remove(prefsKey);
    } else {
      await prefs.setStringList(prefsKey, cleaned);
    }
  }

  /// Resets to auto mode (coach's main lifts).
  Future<void> clearPinnedIds() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(prefsKey);
  }

  /// The pins [ids] after [sourceId] was merged into [targetId]: it takes the
  /// place, or goes when the target is pinned already.
  static List<int> merged(List<int> ids, int sourceId, int targetId) => [
    for (final id in ids)
      if (id != sourceId)
        id
      else if (!ids.contains(targetId))
        targetId,
  ];

  /// Drops any pinned id not in [existingExerciseIds] (called after a backup
  /// restore). If nothing was pinned, leaves the preference absent.
  Future<void> pruneMissing(Set<int> existingExerciseIds) async {
    final current = await pinnedIds();
    if (current.isEmpty) return;
    final kept = [
      for (final id in current)
        if (existingExerciseIds.contains(id)) id,
    ];
    if (kept.length == current.length) return;
    await savePinnedIds(kept);
  }
}
