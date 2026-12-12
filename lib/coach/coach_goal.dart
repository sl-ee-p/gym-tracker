/// The lifter's training goal (docs/COACH.md § 15). It only tunes the
/// coach's rules ([CoachConfig.forGoal]); [balanced] is the v1 coach.
enum CoachGoal {
  balanced,
  strength,
  size,
  maintain;

  /// The stored name; anything unknown (an older or newer build) reads as
  /// [balanced].
  static CoachGoal parse(String? name) {
    for (final g in values) {
      if (g.name == name) return g;
    }
    return balanced;
  }
}
