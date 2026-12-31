// Stored muscle groups and category names: the defaults show in the app's
// language, anything the lifter typed shows as typed.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/data_labels.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/utils/body_regions.dart';
import 'package:gym_app/utils/muscle_region_mapping.dart';

void main() {
  final it = lookupAppLocalizations(const Locale('it'));
  final en = lookupAppLocalizations(const Locale('en'));

  test('default muscle groups are translated, whatever the case', () {
    expect(muscleGroupLabel(it, 'Chest'), 'Petto');
    expect(muscleGroupLabel(it, ' rear delts '), 'Deltoidi posteriori');
    expect(muscleGroupLabel(it, ' Lower  Back '), 'Lombari');
    expect(muscleGroupLabel(it, 'Untagged'), 'Senza gruppo');
    expect(muscleGroupLabel(en, 'chest'), 'Chest');
  });

  test('custom muscle groups and categories stay as typed', () {
    expect(
      muscleGroupLabel(it, 'Wingspan Stabilizers'),
      'Wingspan Stabilizers',
    );
    expect(categoryLabel(it, 'My Circuit'), 'My Circuit');
  });

  test('lists join after translating', () {
    expect(muscleGroupsLabel(it, ['Chest', 'Triceps']), 'Petto, Tricipiti');
    expect(
      muscleGroupsLabel(it, ['Back', 'Lats'], separator: ' • '),
      'Schiena • Dorsali',
    );
  });

  test('default categories and the uncategorised bucket', () {
    expect(categoryLabel(it, 'Push'), 'Push');
    expect(categoryLabel(it, 'Full Body'), 'Corpo intero');
    expect(categoryLabel(it, 'Uncategorised'), 'Senza categoria');
  });

  test('every offered muscle group is known to both figures and localised', () {
    expect(knownMuscleGroups, isNotEmpty);
    final normalized = knownMuscleGroups.map(normalizeMuscleGroup).toList();
    expect(normalized.toSet(), hasLength(knownMuscleGroups.length));

    for (final name in knownMuscleGroups) {
      // 3D Body figure: every offered group lights at least one BodyRegion.
      expect(
        bodyRegionsOf([name]),
        isNotEmpty,
        reason: '"$name" must map to at least one 3D BodyRegion',
      );

      // 2D flutter_body_atlas figure: every offered group is recognised
      // (Lower Back is explicitly known-but-undrawable in the 2D artwork).
      expect(
        isKnownMuscleGroup(name),
        isTrue,
        reason: '"$name" must be recognised by muscle_region_mapping',
      );
      if (name != 'Lower Back') {
        expect(
          musclesForMuscleGroup(name),
          isNotEmpty,
          reason: '"$name" must draw at least one muscle on the 2D atlas',
        );
      }

      // Non-fallback translations in both Italian and English: passing padded
      // upper-case catches any missing switch arm (even when Italian == English,
      // as for "Core").
      final probe = '  ${name.toUpperCase()}  ';
      final itLabel = muscleGroupLabel(it, probe);
      final enLabel = muscleGroupLabel(en, probe);
      expect(itLabel, isNot(probe), reason: '"$name" lacks Italian label');
      expect(itLabel.trim(), isNotEmpty);
      expect(enLabel, isNot(probe), reason: '"$name" lacks English label');
      expect(enLabel.trim(), isNotEmpty);
    }
  });

  test('every default exercise muscle group is in the offered canonical list', () {
    final offered = knownMuscleGroups.toSet();
    for (final exercise in Exercise.getDefaultExercises()) {
      expect(exercise.muscleGroups, isNotEmpty, reason: exercise.name);
      for (final group in exercise.muscleGroups) {
        expect(
          offered,
          contains(group),
          reason: '${exercise.name} uses "$group" missing from knownMuscleGroups',
        );
        expect(bodyRegionsOf([group]), isNotEmpty, reason: group);
        expect(musclesForMuscleGroup(group), isNotEmpty, reason: group);
      }
    }
  });
}
