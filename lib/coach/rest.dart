import 'coach_models.dart';

/// Muscle groups that make a lift a compound one when they work together
/// with another group.
const _bigGroups = {
  'chest',
  'back',
  'lats',
  'shoulders',
  'quadriceps',
  'hamstrings',
  'glutes',
};

/// Groups that come along for the ride and never make a lift compound.
const _minorGroups = {
  'forearms',
  'lower back',
  'rear delts',
  'calves',
  'abs',
  'core',
  'obliques',
};

/// Name fragments of multi-joint lifts, English and Italian. Exercise names
/// are the lifter's own, so this is a fallback for lifts tagged with a
/// single muscle group ("Chest Press": Chest).
final _compoundName = RegExp(
  r'press(?!down)|\brow\b|squat|deadlift|pull-?up|pulldown|chin-?up|\bdips?\b'
  r'|lunge|thrust|panca|rematore|stacco|trazion|pressa|affond',
  caseSensitive: false,
);

/// Whether a lift is multi-joint (docs/COACH_V2.md A6): plate-loaded, two or
/// more groups including a big one, or a name that says so.
bool isCompoundLift({
  required String name,
  required List<String> muscleGroups,
  required bool plateLoaded,
}) {
  if (plateLoaded) return true;
  final groups = {
    for (final g in muscleGroups)
      if (!_minorGroups.contains(g.trim().toLowerCase()))
        g.trim().toLowerCase(),
  };
  if (groups.length >= 2 && groups.any(_bigGroups.contains)) return true;
  return _compoundName.hasMatch(name);
}

/// The suggested rest before the next set, in seconds (A6): easy sets
/// 60–90 s, normal 90–150 s, hard sets and step-downs another 30 s or more.
/// A suggestion only; the rest timer's own default is never changed.
int suggestedRestSeconds(NextSetRest rest, {required bool compound}) =>
    switch ((rest, compound)) {
      (NextSetRest.short, false) => 60,
      (NextSetRest.normal, false) => 90,
      (NextSetRest.long, false) => 120,
      (NextSetRest.short, true) => 90,
      (NextSetRest.normal, true) => 150,
      (NextSetRest.long, true) => 180,
    };

/// Whether two exercises paired in a superset work non-overlapping primary
/// muscle groups (antagonist pair, e.g. Chest + Back or Biceps + Triceps).
bool isAntagonistPair(
  List<String> firstMuscles,
  List<String> secondMuscles,
) {
  Set<String> major(List<String> gs) => {
    for (final g in gs)
      if (!_minorGroups.contains(g.trim().toLowerCase()) && g.trim().isNotEmpty)
        g.trim().toLowerCase(),
  };
  final a = major(firstMuscles);
  final b = major(secondMuscles);
  if (a.isEmpty || b.isEmpty) return false;
  return a.intersection(b).isEmpty;
}

/// Rest between consecutive exercises of a superset (when [exerciseMuscles]
/// is NOT the last exercise in the round): antagonist pairs halve the normal
/// rest (rounded to 15 s, clamped 30–90 s); agonist pairs trim 15 s (min 60 s).
int supersetRestSeconds(
  NextSetRest rest, {
  required bool compound,
  required List<String> exerciseMuscles,
  required List<String> nextPartnerMuscles,
}) {
  final base = suggestedRestSeconds(rest, compound: compound);
  if (isAntagonistPair(exerciseMuscles, nextPartnerMuscles)) {
    final half = ((base / 2) / 15).round() * 15;
    return half.clamp(30, 90);
  }
  return (base - 15).clamp(60, base);
}
