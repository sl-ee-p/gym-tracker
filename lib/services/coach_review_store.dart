import 'package:shared_preferences/shared_preferences.dart';

import '../coach/coach_models.dart';
import '../coach/training_block.dart';

/// The coach's per-device state, kept in SharedPreferences rather than the
/// database so it never travels in a backup:
/// - which weekly-review suggestions the lifter dismissed, for the week they
///   were dismissed in (`<week start yyyy-mm-dd>|<suggestion key>`; other
///   weeks' entries are dropped on the next write);
/// - the deload weeks the lifter started (`<start>|<end>`);
/// - the training block running (`<start>|<weeks>`);
/// - the linear blocks, done ones too (`<start>|<weeks>|<end>`).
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
    // Kept apart: a version of the app from before linear blocks reads a third
    // part here as no block at all, and without one as a steady block.
    final linear = (await linearBlocks()).any((b) => b.start == start);
    return TrainingBlock(start, weeks, linear: linear);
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

  static const String linearKey = 'coach_linear_blocks';

  /// The linear weeks the lifter started (docs/COACH.md § 20), oldest first,
  /// kept as long as the deload weeks: what was lifted in them was light or
  /// heavy on purpose, and the history can't say so.
  Future<List<LinearBlock>> linearBlocks() async {
    final prefs = await SharedPreferences.getInstance();
    return [
      for (final entry in prefs.getStringList(linearKey) ?? const <String>[])
        ?_parseLinear(entry),
    ]..sort((a, b) => a.start.compareTo(b.start));
  }

  /// Saves [block], replacing one with the same start (how it is ended
  /// early), and forgets those older than [keepDeloadDays].
  Future<void> saveLinearBlock(LinearBlock block, {DateTime? now}) async {
    final today = now ?? DateTime.now();
    final cutoff = DateTime(
      today.year,
      today.month,
      today.day - keepDeloadDays,
    );
    await _writeLinear([
      for (final b in await linearBlocks())
        if (b.start != block.start && b.end.isAfter(cutoff)) b,
      block,
    ]);
  }

  Future<void> removeLinearBlock(DateTime start) async => _writeLinear([
    for (final b in await linearBlocks())
      if (b.start != start) b,
  ]);

  Future<void> _writeLinear(List<LinearBlock> blocks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(linearKey, [
      for (final b in blocks) '${_week(b.start)}|${b.weeks}|${_week(b.end)}',
    ]);
  }

  static LinearBlock? _parseLinear(String entry) {
    final parts = entry.split('|');
    if (parts.length != 3) return null;
    final start = DateTime.tryParse(parts[0]);
    final weeks = int.tryParse(parts[1]);
    final end = DateTime.tryParse(parts[2]);
    if (start == null || end == null || !end.isAfter(start)) return null;
    if (!LinearBlock.plan.containsKey(weeks)) return null;
    return LinearBlock(start, weeks!, end);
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
