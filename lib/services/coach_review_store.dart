import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which weekly-review suggestions the lifter dismissed, for the
/// week they were dismissed in. Kept in SharedPreferences, not the database:
/// it is per-device UI state and must not travel in a backup.
///
/// Entries are `<week start yyyy-mm-dd>|<suggestion key>`; entries of other
/// weeks are dropped on the next write.
class CoachReviewStore {
  static const String prefsKey = 'coach_review_dismissed';

  Future<Set<String>> dismissed(DateTime weekStart) async {
    final prefs = await SharedPreferences.getInstance();
    final prefix = '${_week(weekStart)}|';
    return {
      for (final entry in prefs.getStringList(prefsKey) ?? const <String>[])
        if (entry.startsWith(prefix)) entry.substring(prefix.length),
    };
  }

  Future<void> dismiss(DateTime weekStart, String key) async {
    final prefs = await SharedPreferences.getInstance();
    final week = _week(weekStart);
    final kept = [
      for (final entry in prefs.getStringList(prefsKey) ?? const <String>[])
        if (entry.startsWith('$week|')) entry,
      '$week|$key',
    ];
    await prefs.setStringList(prefsKey, kept.toSet().toList());
  }

  static String _week(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
