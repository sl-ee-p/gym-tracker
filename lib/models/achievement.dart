import 'exercise.dart';

/// Something worth telling the user about, shown under the heatmap.
///
/// This replaces the streak counter. A streak rewards not missing a day, which
/// for strength training is the wrong target — rest days are part of the
/// programme — and it punishes a single missed session by resetting to zero,
/// which is demotivating exactly when motivation is already low. Achievements
/// are additive: they only ever accumulate.
class Achievement {
  const Achievement({
    required this.kind,
    required this.title,
    this.detail = '',
    required this.date,
    this.weightKg,
    this.loadType = LoadType.external,
    this.reps,
    this.exerciseId,
    this.workouts,
    this.sets,
    this.volume,
  });

  final AchievementKind kind;

  /// The headline, e.g. an exercise name or "100 workouts".
  final String title;

  /// Supporting text for a milestone, e.g. "logged since you started".
  ///
  /// Empty for personal records: those carry [weightKg] and [reps] instead,
  /// and the widget formats them in the user's display unit. Pre-formatting
  /// the record here is what once produced "100 × 8 kg" — the unit tacked on
  /// after the reps, and the kg number never converted for lbs users.
  final String detail;

  final DateTime date;

  /// The record set's weight, always kg. Only set for personal records.
  final double? weightKg;

  /// What [weightKg] means: a bodyweight record is weight added, an assisted
  /// one help taken away.
  final LoadType loadType;

  /// The record set's reps. Only set for personal records.
  final int? reps;

  /// The workout total of a milestone. When set, the UI words the title and
  /// detail itself, in the app's language; [title] and [detail] are the
  /// English fallback.
  final int? workouts;

  /// The same for a round total of working sets, or of weight times reps in
  /// the lifter's own unit.
  final int? sets;
  final int? volume;

  /// The exercise of a personal record; null when it is gone.
  final int? exerciseId;
}

enum AchievementKind {
  /// A set no earlier set matched on both weight and reps — see
  /// `findRepRecords` in utils/personal_records.dart.
  personalRecord,

  /// A round total of completed workouts, working sets or weight moved.
  milestone,
}
