/// Deload weeks across lifts (docs/COACH.md § 13): when to recommend one,
/// which past weeks were one, and which one is running. Pure Dart like the
/// rest of `lib/coach/`; [ProgressionEngine.analyze] takes the windows.
library;

import 'coach_models.dart';
import 'today_plan.dart';

/// "Most of your main lifts have stalled: take a deload week."
class DeloadWeekAdvice {
  const DeloadWeekAdvice({required this.stalledLifts, required this.mainLifts});

  /// The stalled main lifts, in main-lift order.
  final List<int> stalledLifts;

  /// How many main lifts there are (up to [DeloadWeekPlanner.mainLiftCount]).
  final int mainLifts;
}

class DeloadWeekPlanner {
  const DeloadWeekPlanner();

  /// The lifter's main lifts: the most trained in the window.
  static const int mainLiftCount = 6;

  /// Stalled main lifts that call for a deload week.
  static const int minStalled = 3;

  /// A past calendar week was a deload week when at least this many lifts
  /// had a light session in it...
  static const int minLightLifts = 3;

  /// ...and they were at least this share of the lifts trained that week.
  static const double minLightShare = 0.4;

  static const int weekDays = 7;

  /// No new recommendation this soon after a deload week ended.
  static const int cooldownDays = 28;

  /// Main lifts among [supported] exercises: most sessions in [sessions]
  /// first, then the most recently trained, then the lower id.
  List<int> mainLifts(
    List<TrainedSession> sessions,
    bool Function(int exerciseId) supported,
  ) {
    final counts = <int, int>{};
    final last = <int, DateTime>{};
    for (final s in sessions) {
      for (final id in s.exerciseIds) {
        if (!supported(id)) continue;
        counts[id] = (counts[id] ?? 0) + 1;
        final known = last[id];
        if (known == null || s.date.isAfter(known)) last[id] = s.date;
      }
    }
    final ids = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        if (byCount != 0) return byCount;
        final byDate = last[b]!.compareTo(last[a]!);
        return byDate != 0 ? byDate : a.compareTo(b);
      });
    return ids.take(mainLiftCount).toList();
  }

  /// Recommends a deload week when at least [stalledNeeded] (the goal's
  /// [CoachConfig.deloadWeekStalled], 0 for never) of [mainLifts] are
  /// stalled ([statuses] holds each lift's report status, null while it
  /// loads). Nothing while a week or a training block runs (the block ends
  /// in one), or within [cooldownDays] after a week.
  DeloadWeekAdvice? recommend({
    required List<int> mainLifts,
    required Map<int, CoachStatus?> statuses,
    required List<DeloadWindow> weeks,
    required DateTime now,
    int stalledNeeded = minStalled,
    bool blockRunning = false,
  }) {
    if (stalledNeeded <= 0 || blockRunning) return null;
    for (final w in weeks) {
      // Ignore trivial 1–2 day windows (e.g. a planned deload cancelled early)
      // so accidental starts don't lock out deload advice for 28 days.
      final span = calendarDaysBetween(w.start, w.end);
      if (span < 3 && !w.contains(now)) continue;
      if (!now.isBefore(w.start) &&
          calendarDaysBetween(w.end, now) < cooldownDays) {
        return null;
      }
    }
    final stalled = [
      for (final id in mainLifts)
        if (statuses[id] == CoachStatus.stalled) id,
    ];
    if (stalled.length < stalledNeeded) return null;
    return DeloadWeekAdvice(stalledLifts: stalled, mainLifts: mainLifts.length);
  }

  /// The calendar weeks (starting on [firstWeekday]) that the history shows
  /// were deload weeks. [lightDates] are each lift's light sessions
  /// ([ProgressionEngine.lightSessionDates]); [sessionDates] are each lift's
  /// sessions; both for the lifts the coach steers.
  List<DeloadWindow> detect({
    required Map<int, List<DateTime>> lightDates,
    required Map<int, List<DateTime>> sessionDates,
    int firstWeekday = DateTime.monday,
  }) {
    DateTime weekOf(DateTime d) =>
        DateTime(d.year, d.month, d.day - (d.weekday - firstWeekday) % 7);

    final trained = <DateTime, Set<int>>{};
    sessionDates.forEach((id, dates) {
      for (final d in dates) {
        trained.putIfAbsent(weekOf(d), () => {}).add(id);
      }
    });
    final light = <DateTime, Set<int>>{};
    lightDates.forEach((id, dates) {
      for (final d in dates) {
        light.putIfAbsent(weekOf(d), () => {}).add(id);
      }
    });

    final weeks = [
      for (final entry in light.entries)
        if (entry.value.length >= minLightLifts &&
            entry.value.length >=
                minLightShare * (trained[entry.key]?.length ?? 0))
          DeloadWindow(
            entry.key,
            DateTime(entry.key.year, entry.key.month, entry.key.day + weekDays),
          ),
    ]..sort((a, b) => a.start.compareTo(b.start));

    // Also catch mid-week 7-day deloads (e.g. Wed–Tue) split across two
    // Monday–Sunday calendar weeks, without overlapping calendar-aligned ones.
    DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
    final candidateStarts = {
      for (final dates in lightDates.values)
        for (final d in dates) dayOf(d),
    }.toList()..sort();

    bool overlapsAny(DeloadWindow w) =>
        weeks.any((e) => e.start.isBefore(w.end) && w.start.isBefore(e.end));

    for (final start in candidateStarts) {
      final end = DateTime(start.year, start.month, start.day + weekDays);
      final candidate = DeloadWindow(start, end);
      if (overlapsAny(candidate)) continue;
      final lightInWindow = <int>{};
      lightDates.forEach((id, dates) {
        if (dates.any((d) => candidate.contains(dayOf(d)))) {
          lightInWindow.add(id);
        }
      });
      if (lightInWindow.length < minLightLifts) continue;
      final trainedInWindow = <int>{};
      sessionDates.forEach((id, dates) {
        if (dates.any((d) => candidate.contains(dayOf(d)))) {
          trainedInWindow.add(id);
        }
      });
      if (lightInWindow.length >= minLightShare * trainedInWindow.length) {
        weeks.add(candidate);
      }
    }
    weeks.sort((a, b) => a.start.compareTo(b.start));
    return weeks;
  }

  /// The deload week the lifter starts today: seven days from today's
  /// midnight.
  DeloadWindow startingOn(DateTime day) => DeloadWindow(
    DateTime(day.year, day.month, day.day),
    DateTime(day.year, day.month, day.day + weekDays),
  );

  /// [planned] weeks plus the [detected] ones that don't overlap them,
  /// oldest first.
  List<DeloadWindow> merge(
    List<DeloadWindow> planned,
    List<DeloadWindow> detected,
  ) {
    bool overlaps(DeloadWindow a, DeloadWindow b) =>
        a.start.isBefore(b.end) && b.start.isBefore(a.end);
    return [
      ...planned,
      for (final d in detected)
        if (!planned.any((p) => overlaps(p, d))) d,
    ]..sort((a, b) => a.start.compareTo(b.start));
  }

  /// The week running at [now], if any.
  DeloadWindow? active(List<DeloadWindow> weeks, DateTime now) {
    for (final w in weeks) {
      if (w.contains(now)) return w;
    }
    return null;
  }
}
