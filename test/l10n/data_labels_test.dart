// Stored muscle groups and category names: the defaults show in the app's
// language, anything the lifter typed shows as typed.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/data_labels.dart';

void main() {
  final it = lookupAppLocalizations(const Locale('it'));
  final en = lookupAppLocalizations(const Locale('en'));

  test('default muscle groups are translated, whatever the case', () {
    expect(muscleGroupLabel(it, 'Chest'), 'Petto');
    expect(muscleGroupLabel(it, ' rear delts '), 'Deltoidi posteriori');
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
    expect(categoryLabel(it, 'Push'), 'Spinta');
    expect(categoryLabel(it, 'Full Body'), 'Corpo intero');
    expect(categoryLabel(it, 'Uncategorised'), 'Senza categoria');
  });
}
