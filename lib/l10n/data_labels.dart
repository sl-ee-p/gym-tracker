import 'app_localizations.dart';

// Muscle groups and category names are stored as typed: the defaults in
// English, custom ones in whatever the lifter wrote. The UI shows the
// defaults (and the common extras) in the app's language and anything else
// as typed. The stored text never changes, so backups and matching keep
// working.

/// [stored] muscle group in the app's language, or as typed if unknown.
String muscleGroupLabel(AppLocalizations l, String stored) =>
    switch (stored.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ')) {
      'abs' => l.muscleAbs,
      'back' => l.muscleBack,
      'biceps' => l.muscleBiceps,
      'calves' => l.muscleCalves,
      'chest' => l.muscleChest,
      'core' => l.muscleCore,
      'forearms' => l.muscleForearms,
      'full body' => l.muscleFullBody,
      'glutes' => l.muscleGlutes,
      'hamstrings' => l.muscleHamstrings,
      'obliques' => l.muscleObliques,
      'quadriceps' || 'quads' => l.muscleQuadriceps,
      'shoulders' => l.muscleShoulders,
      'triceps' => l.muscleTriceps,
      'front delts' => l.muscleFrontDelts,
      'side delts' => l.muscleSideDelts,
      'rear delts' => l.muscleRearDelts,
      'lats' => l.muscleLats,
      'lower back' => l.muscleLowerBack,
      'traps' => l.muscleTraps,
      'adductors' => l.muscleAdductors,
      'neck' => l.muscleNeck,
      'untagged' => l.muscleUntagged,
      _ => stored,
    };

/// Several muscle groups, joined with [separator].
String muscleGroupsLabel(
  AppLocalizations l,
  Iterable<String> stored, {
  String separator = ', ',
}) => stored.map((g) => muscleGroupLabel(l, g)).join(separator);

/// [stored] category name in the app's language, or as typed if unknown.
String categoryLabel(AppLocalizations l, String stored) =>
    switch (stored.trim().toLowerCase()) {
      'push' => l.categoryPush,
      'pull' => l.categoryPull,
      'legs' => l.categoryLegs,
      'arms' => l.categoryArms,
      'core' => l.categoryCore,
      'full body' => l.categoryFullBody,
      'uncategorised' => l.categoryNone,
      _ => stored,
    };

/// The canonical stored English muscle group names offered in the exercise form
/// and translated by [muscleGroupLabel].
const knownMuscleGroups = [
  'Chest',
  'Back',
  'Lats',
  'Traps',
  'Lower Back',
  'Shoulders',
  'Front Delts',
  'Side Delts',
  'Rear Delts',
  'Biceps',
  'Triceps',
  'Forearms',
  'Abs',
  'Obliques',
  'Core',
  'Quadriceps',
  'Hamstrings',
  'Glutes',
  'Adductors',
  'Calves',
  'Neck',
  'Full Body',
];
const _knownCategories = ['Push', 'Pull', 'Legs', 'Arms', 'Core', 'Full Body'];

/// The stored English names of default muscle groups and categories whose
/// label in the app's language contains [query], for search (plan 3, H4):
/// "petto" in Italian also finds what is stored as "Chest".
List<String> storedNamesMatching(AppLocalizations l, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  return {
    for (final m in knownMuscleGroups)
      if (muscleGroupLabel(l, m).toLowerCase().contains(q)) m,
    for (final c in _knownCategories)
      if (categoryLabel(l, c).toLowerCase().contains(q)) c,
  }.where((stored) => !stored.toLowerCase().contains(q)).toList();
}
