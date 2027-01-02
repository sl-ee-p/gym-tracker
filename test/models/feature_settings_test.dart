// What the lifter sets about the app's features (plan 14): every setting
// declared is stored, read back and reset, and nothing unreadable throws.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/feature_settings.dart';

/// Every value a setting can take.
List<Object?> valuesOf(Setting<Object?> setting) => switch (setting) {
  FlagSetting() => [true, false],
  ChoiceSetting(:final values) => values,
  NumberSetting(:final values) => values,
  AutoNumberSetting(:final values) => [null, ...values],
  NumbersSetting(:final fallback) => [
    fallback,
    [15, 45, 900],
    [15, 30, 45, 60, 75, 90, 105, 120],
  ],
};

void main() {
  const all = [...WorkoutSettings.all, ...RestSettings.all];

  test('each has a key of its own, and its default among its values', () {
    expect({for (final setting in all) setting.key}, hasLength(all.length));
    for (final setting in all) {
      expect(
        valuesOf(setting),
        contains(setting.fallback),
        reason: setting.key,
      );
      expect(
        const FeatureSettings()(setting),
        setting.fallback,
        reason: setting.key,
      );
    }
  });

  test('every value is read back as it was written', () {
    for (final setting in all) {
      for (final value in valuesOf(setting)) {
        final text = const FeatureSettings()
            .withValue<Object?>(setting, value)
            .encode();
        expect(
          FeatureSettings.parse(text)(setting),
          value,
          reason: '${setting.key} = $value',
        );
        // A default isn't stored: a better one must reach the lifter.
        expect(
          text == null,
          '$value' == '${setting.fallback}',
          reason: setting.key,
        );
      }
    }
  });

  test('the keys are the ones in backups out there', () {
    // Add to this list, never change it.
    expect(
      [for (final setting in all) setting.key],
      [
        'workout.stepButtons',
        'workout.weightStepKg',
        'workout.weightStepLbs',
        'workout.repsStep',
        'workout.lastTime',
        'workout.copyLast',
        'workout.note',
        'workout.warmupButton',
        'workout.plateCalculator',
        'workout.oddSetQuestion',
        'workout.counts',
        'workout.muscles',
        'workout.restButton',
        'workout.supersetButton',
        'workout.coachRow',
        'workout.coachPlates',
        'workout.coachReason',
        'workout.coachWarmup',
        'workout.coachRest',
        'workout.coachRating',
        'workout.deloadOffer',
        'workout.continuesSet',
        'workout.messageTime',
        'rest.afterSet',
        'rest.superset',
        'rest.presets',
        'rest.steps',
        'rest.end',
        'rest.ongoing',
      ],
    );
  });

  test('what it cannot read is the default', () {
    for (final text in [null, '', 'no json', '[1]', '"a"', '{"a": null}']) {
      expect(FeatureSettings.parse(text).isDefault(all), isTrue, reason: text);
    }
    final odd = FeatureSettings.parse(
      jsonEncode({
        WorkoutSettings.stepButtons.key: 'sideways',
        WorkoutSettings.weightStepKg.key: 3.7,
        WorkoutSettings.repsStep.key: 'two',
        WorkoutSettings.counts.key: 1,
      }),
    );
    for (final setting in all) {
      expect(odd(setting), setting.fallback, reason: setting.key);
    }
  });

  test('times are few, different, in order and within the timer’s', () {
    List<int> read(Object? raw) => FeatureSettings.parse(
      jsonEncode({RestSettings.presets.key: raw}),
    )(RestSettings.presets);
    expect(read([120, 45, 60]), [45, 60, 120]);
    for (final odd in [
      [45, 60],
      [45, 60, 90, 90],
      [45, 60, 1.5],
      [5, 45, 60],
      [45, 60, 901],
      [for (var i = 1; i < 10; i++) i * 15],
      '45,60,120',
    ]) {
      expect(read(odd), RestSettings.presets.fallback, reason: '$odd');
    }
  });

  test('a newer version’s settings survive a change and a reset', () {
    final changed = FeatureSettings.parse('{"later.thing": ["a"]}')
        .withValue(WorkoutSettings.repsStep, 2)
        .withDefaults(all);
    expect(changed.encode(), '{"later.thing":["a"]}');
  });

  test('a reset touches only what it names', () {
    final settings = const FeatureSettings()
        .withValue(WorkoutSettings.repsStep, 2)
        .withValue(WorkoutSettings.counts, false)
        .withDefaults([WorkoutSettings.counts]);
    expect(settings(WorkoutSettings.counts), isTrue);
    expect(settings(WorkoutSettings.repsStep), 2);
    expect(settings.isDefault([WorkoutSettings.counts]), isTrue);
    expect(settings.isDefault(all), isFalse);
  });
}
