import 'app_localizations.dart';

// Muscle groups and category names are stored as typed: the defaults in
// English, custom ones in whatever the lifter wrote. The UI shows the
// defaults (and the common extras) in the app's language and anything else
// as typed. The stored text never changes, so backups and matching keep
// working.

/// [stored] muscle group in the app's language, or as typed if unknown.
String muscleGroupLabel(AppLocalizations l, String stored) =>
    switch (stored.trim().toLowerCase()) {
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
