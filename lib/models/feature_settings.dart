import 'dart:convert';

/// One thing the lifter can set about a feature (plan 14): its key, what it
/// is until they do, and how it is stored. Declared once, in a list like
/// [WorkoutSettings.all].
sealed class Setting<T> {
  const Setting(this.key, this.fallback);

  /// Written to storage and to backups. Never rename one: the lifter's choice
  /// would read as never made.
  final String key;
  final T fallback;

  /// [raw] as read from storage; the [fallback] for anything unusable.
  T decode(Object? raw);

  /// A JSON value, or null for what can only be the [fallback].
  Object? encode(T value);

  /// Not of type [T], for the reason at [NumberSetting.encode].
  bool isFallback(Object? value) => value == fallback;
}

/// On or off.
class FlagSetting extends Setting<bool> {
  const FlagSetting(super.key, super.fallback);

  @override
  bool decode(Object? raw) => raw is bool ? raw : fallback;

  @override
  Object? encode(bool value) => value;
}

/// One of a few ways, stored by name.
class ChoiceSetting<T extends Enum> extends Setting<T> {
  const ChoiceSetting(super.key, super.fallback, this.values);

  final List<T> values;

  @override
  T decode(Object? raw) =>
      values.firstWhere((value) => value.name == raw, orElse: () => fallback);

  @override
  Object? encode(T value) => value.name;
}

/// One of a list of numbers.
class NumberSetting extends Setting<double> {
  const NumberSetting(super.key, super.fallback, this.values);

  final List<double> values;

  @override
  double decode(Object? raw) =>
      raw is num && values.contains(raw.toDouble()) ? raw.toDouble() : fallback;

  /// Any number: Dart lets a caller write 2 for 2.0 here, and it would only
  /// fail while the app runs.
  @override
  Object? encode(num value) => value.toDouble();
}

/// One of a list of numbers, or null: the app works it out.
class AutoNumberSetting extends Setting<double?> {
  const AutoNumberSetting(String key, this.values) : super(key, null);

  final List<double> values;

  @override
  double? decode(Object? raw) =>
      raw is num && values.contains(raw.toDouble()) ? raw.toDouble() : null;

  @override
  Object? encode(num? value) => value?.toDouble();
}

/// From [fewest] to [most] different whole numbers between [low] and [high],
/// smallest first.
class NumbersSetting extends Setting<List<int>> {
  const NumbersSetting(
    super.key,
    super.fallback, {
    required this.fewest,
    required this.most,
    required this.low,
    required this.high,
  });

  final int fewest;
  final int most;
  final int low;
  final int high;

  @override
  List<int> decode(Object? raw) {
    if (raw is! List) return fallback;
    final numbers = {
      for (final number in raw)
        if (number is int && number >= low && number <= high) number,
    }.toList()..sort();
    return numbers.length == raw.length &&
            numbers.length >= fewest &&
            numbers.length <= most
        ? numbers
        : fallback;
  }

  @override
  Object? encode(List<int> value) => value;

  /// Two lists with the same numbers are two objects.
  @override
  bool isFallback(Object? value) =>
      value is List && value.join(',') == fallback.join(',');
}

/// Everything the lifter set, by [Setting]. Holds only what differs from the
/// defaults, so that a better default reaches those who never chose; and
/// keeps what it doesn't know, which a newer version may have written.
class FeatureSettings {
  const FeatureSettings() : _values = const {};

  const FeatureSettings._(this._values);

  /// SharedPreferences key, carried by every backup
  /// (`BackupService.backedUpPrefs`).
  static const prefsKey = 'feature_settings';

  /// What [encode] wrote. Never throws: an unreadable text is the defaults.
  factory FeatureSettings.parse(String? text) {
    if (text == null) return const FeatureSettings();
    try {
      if (jsonDecode(text) case final Map<String, dynamic> map) {
        return FeatureSettings._({
          for (final MapEntry(:key, :value) in map.entries) key: ?value,
        });
      }
    } on FormatException {
      // The defaults.
    }
    return const FeatureSettings();
  }

  final Map<String, Object> _values;

  T call<T>(Setting<T> setting) => setting.decode(_values[setting.key]);

  FeatureSettings withValue<T>(Setting<T> setting, T value) =>
      FeatureSettings._({
        for (final entry in _values.entries)
          if (entry.key != setting.key) entry.key: entry.value,
        if (!setting.isFallback(value)) setting.key: ?setting.encode(value),
      });

  /// [settings] as they were before the lifter changed them.
  FeatureSettings withDefaults(Iterable<Setting<Object?>> settings) {
    final keys = {for (final setting in settings) setting.key};
    return FeatureSettings._({
      for (final entry in _values.entries)
        if (!keys.contains(entry.key)) entry.key: entry.value,
    });
  }

  bool isDefault(Iterable<Setting<Object?>> settings) =>
      settings.every((setting) => !_values.containsKey(setting.key));

  /// Null when nothing was set.
  String? encode() => _values.isEmpty ? null : jsonEncode(_values);
}

/// Which fields of the set form get − and +.
enum StepButtons {
  both,
  weight,
  reps,
  off;

  bool get hasWeight => this == both || this == weight;
  bool get hasReps => this == both || this == reps;
}

/// How much of the last session stands above the fields.
enum LastTimeView { sets, line, off }

/// What "Same as last" writes into the fields.
enum CopyLast { weight, weightAndReps, off }

/// Where a set's note is typed.
enum NoteField { chip, open, off }

/// How much of the coach's row shows in the set form.
enum CoachRow { all, target, off }

/// How long the message after a set stays. It holds Undo, so there is no off.
enum MessageTime {
  short(0.5),
  normal(1),
  long(2);

  const MessageTime(this.factor);

  final double factor;
}

/// The workout screen (plan 14, M1), and the coach's row in it (M2).
abstract final class WorkoutSettings {
  static const stepButtons = ChoiceSetting(
    'workout.stepButtons',
    StepButtons.both,
    StepButtons.values,
  );

  /// In the unit it is for; null is the step the coach learned for the lift.
  static const weightStepKg = AutoNumberSetting('workout.weightStepKg', [
    0.5,
    1,
    1.25,
    2,
    2.5,
    5,
    10,
  ]);
  static const weightStepLbs = AutoNumberSetting('workout.weightStepLbs', [
    1,
    2.5,
    5,
    10,
  ]);
  static AutoNumberSetting weightStep(String unit) =>
      unit == 'lbs' ? weightStepLbs : weightStepKg;

  static const repsStep = NumberSetting('workout.repsStep', 1, [1, 2, 3, 5]);
  static const lastTime = ChoiceSetting(
    'workout.lastTime',
    LastTimeView.sets,
    LastTimeView.values,
  );
  static const copyLast = ChoiceSetting(
    'workout.copyLast',
    CopyLast.weight,
    CopyLast.values,
  );
  static const note = ChoiceSetting(
    'workout.note',
    NoteField.chip,
    NoteField.values,
  );
  static const warmupButton = FlagSetting('workout.warmupButton', true);
  static const plateCalculator = FlagSetting('workout.plateCalculator', true);
  static const oddSetQuestion = FlagSetting('workout.oddSetQuestion', true);
  static const counts = FlagSetting('workout.counts', true);
  static const muscles = FlagSetting('workout.muscles', true);

  /// Off moves it to the screen's menu, like [supersetButton].
  static const restButton = FlagSetting('workout.restButton', true);
  static const supersetButton = FlagSetting('workout.supersetButton', true);

  static const coachRow = ChoiceSetting(
    'workout.coachRow',
    CoachRow.all,
    CoachRow.values,
  );

  /// These four are parts of the row, with [CoachRow.all] only.
  static const coachPlates = FlagSetting('workout.coachPlates', true);
  static const coachReason = FlagSetting('workout.coachReason', true);
  static const coachWarmup = FlagSetting('workout.coachWarmup', true);
  static const coachRest = FlagSetting('workout.coachRest', true);

  /// "How did it feel?" and the deload banner: not without the row, whose
  /// target they are about.
  static const coachRating = FlagSetting('workout.coachRating', true);
  static const deloadOffer = FlagSetting('workout.deloadOffer', true);

  /// "Completes last set" (plan 15), once there is a set to complete.
  static const continuesSet = FlagSetting('workout.continuesSet', true);

  static const messageTime = ChoiceSetting(
    'workout.messageTime',
    MessageTime.normal,
    MessageTime.values,
  );

  static const List<Setting<Object?>> all = [
    stepButtons,
    weightStepKg,
    weightStepLbs,
    repsStep,
    lastTime,
    copyLast,
    note,
    warmupButton,
    plateCalculator,
    oddSetQuestion,
    counts,
    muscles,
    restButton,
    supersetButton,
    coachRow,
    coachPlates,
    coachReason,
    coachWarmup,
    coachRest,
    coachRating,
    deloadOffer,
    continuesSet,
    messageTime,
  ];
}

/// What a set that was just added does about the rest after it.
enum RestAfterSet { ask, start, nothing }

/// The two − and + of a rest, in seconds. The notification has room for one.
enum RestSteps {
  s15and30(15, 30),
  s5and15(5, 15),
  s10and30(10, 30),
  s30and60(30, 60);

  const RestSteps(this.less, this.more);

  final int less;
  final int more;
}

/// What the end of a rest does besides showing. [automatic] is how it was
/// before there was a choice: the sound follows the switch for all
/// notifications.
enum RestEnd {
  automatic,
  both,
  sound,
  vibration,
  silent;

  bool sounds({required bool notificationSound}) => switch (this) {
    automatic => notificationSound,
    both || sound => true,
    vibration || silent => false,
  };

  bool get vibrates => this != sound && this != silent;
}

/// The rest timer (plan 14, M3).
abstract final class RestSettings {
  static const afterSet = ChoiceSetting(
    'rest.afterSet',
    RestAfterSet.ask,
    RestAfterSet.values,
  );

  /// Seconds, offered between two exercises of a superset; 0 offers none.
  static const superset = NumberSetting('rest.superset', 20, [
    0,
    10,
    15,
    20,
    30,
    45,
    60,
  ]);

  /// Seconds.
  static const presets = NumbersSetting(
    'rest.presets',
    [30, 60, 90, 120, 180, 300],
    fewest: 3,
    most: 8,
    low: 15,
    high: 900,
  );
  static const steps = ChoiceSetting(
    'rest.steps',
    RestSteps.s15and30,
    RestSteps.values,
  );
  static const end = ChoiceSetting(
    'rest.end',
    RestEnd.automatic,
    RestEnd.values,
  );
  static const ongoing = FlagSetting('rest.ongoing', true);

  static const List<Setting<Object?>> all = [
    afterSet,
    superset,
    presets,
    steps,
    end,
    ongoing,
  ];
}
