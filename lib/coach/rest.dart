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
