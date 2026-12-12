import 'package:shared_preferences/shared_preferences.dart';

import '../coach/coach_models.dart';
import '../coach/training_block.dart';

/// The coach's per-device state, kept in SharedPreferences rather than the
/// database so it never travels in a backup:
/// - which weekly-review suggestions the lifter dismissed, for the week they
///   were dismissed in (`<week start yyyy-mm-dd>|<suggestion key>`; other
///   weeks' entries are dropped on the next write);
/// - the deload weeks the lifter started (`<start>|<end>`);
/// - the training block running (`<start>|<weeks>`).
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

  static const String deloadKey = 'coach_deload_weeks';

  /// Weeks older than this are forgotten: by then the history (or the
  /// window restarts they caused) no longer depends on them.
  static const int keepDeloadDays = 180;

  /// The deload weeks the lifter started (and maybe ended early), oldest
  /// first. They make the engine read that week's light sessions as
  /// deloads; detection from the history covers a restored backup.
  Future<List<DeloadWindow>> plannedDeloadWeeks() async {
    final prefs = await SharedPreferences.getInstance();
    return [
      for (final entry in prefs.getStringList(deloadKey) ?? const <String>[])
        ?_parseWindow(entry),
    ]..sort((a, b) => a.start.compareTo(b.start));
  }

  /// Saves [week], replacing a stored week with the same start (how a week
  /// is ended early), and forgets weeks older than [keepDeloadDays].
  Future<void> saveDeloadWeek(DeloadWindow week, {DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final today = now ?? DateTime.now();
    final cutoff = DateTime(
      today.year,
      today.month,
      today.day - keepDeloadDays,
    );
    final kept = [
      for (final w in await plannedDeloadWeeks())
        if (w.start != week.start && w.end.isAfter(cutoff)) w,
      week,
    ];
    await prefs.setStringList(deloadKey, [
      for (final w in kept) '${_week(w.start)}|${_week(w.end)}',
    ]);
  }

  /// Forgets the planned week starting on [start] (a training block's
  /// deload week when the block ends before it).
  Future<void> removeDeloadWeek(DateTime start) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(deloadKey, [
      for (final w in await plannedDeloadWeeks())
        if (w.start != start) '${_week(w.start)}|${_week(w.end)}',
    ]);
  }

  static const String blockKey = 'coach_block';

  /// The training block the lifter started (docs/COACH.md § 15), or null.
  /// Per-device like the deload weeks.
  Future<TrainingBlock?> trainingBlock() async {
    final prefs = await SharedPreferences.getInstance();
    final parts = (prefs.getString(blockKey) ?? '').split('|');
    if (parts.length != 2) return null;
    final start = DateTime.tryParse(parts[0]);
    final weeks = int.tryParse(parts[1]);
    if (start == null ||
        weeks == null ||
        weeks < TrainingBlock.minWeeks ||
        weeks > TrainingBlock.maxWeeks) {
      return null;
    }
    return TrainingBlock(start, weeks);
  }

  /// Saves [block], or forgets the stored one when null.
  Future<void> saveTrainingBlock(TrainingBlock? block) async {
    final prefs = await SharedPreferences.getInstance();
    if (block == null) {
      await prefs.remove(blockKey);
    } else {
      await prefs.setString(blockKey, '${_week(block.start)}|${block.weeks}');
    }
  }

  static DeloadWindow? _parseWindow(String entry) {
    final parts = entry.split('|');
    if (parts.length != 2) return null;
    final start = DateTime.tryParse(parts[0]);
    final end = DateTime.tryParse(parts[1]);
    if (start == null || end == null || !end.isAfter(start)) return null;
    return DeloadWindow(start, end);
  }

  static String _week(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
