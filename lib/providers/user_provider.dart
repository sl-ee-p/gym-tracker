import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../coach/coach_goal.dart';
import '../models/exercise.dart';
import '../models/reminder_schedule.dart';
import '../models/body_settings.dart';
import '../models/feature_settings.dart';
import '../models/user_profile.dart';
import '../models/weight_goal.dart';
import '../services/notification_service.dart';
import '../services/weight_repository.dart';
import '../utils/weight_format.dart';

class UserProvider extends ChangeNotifier {
  final WeightRepository _weightRepository = WeightRepository();
  
  UserProfile? _userProfile;
  FeatureSettings _settings = const FeatureSettings();
  bool _isLoading = false;
  Future<void>? _writing;
  int _weighInVersion = 0;
  
  UserProfile? get userProfile => _userProfile;
  bool get isLoading => _isLoading;

  /// Swaps in [profile] without touching the database, so widget tests can
  /// render against specific settings. Not for use by app code.
  @visibleForTesting
  void setProfileForTesting(
    UserProfile profile, {
    FeatureSettings settings = const FeatureSettings(),
  }) {
    _userProfile = profile;
    _settings = settings;
    notifyListeners();
  }
  
  /// What the lifter set about the app's features (plan 14). A widget selects
  /// the ones it shows: `context.setting(WorkoutSettings.stepButtons)`.
  FeatureSettings get settings => _settings;

  String get weightUnit => _userProfile?.weightUnit ?? 'kg';
  double? get currentWeight => _userProfile?.currentWeight;

  /// Goes up whenever the weigh-ins changed, for the coach: an edited old
  /// one moves its figures but not [currentWeight].
  int get weighInVersion => _weighInVersion;
  String get userName => _userProfile?.name ?? _noName;

  /// What a profile is called before the lifter types a name: stored, never
  /// shown.
  static const _noName = 'User';
  bool get hasName => userName.trim().isNotEmpty && userName != _noName;

  /// Bar weight in kg for exercises that don't override it.
  double get defaultBarWeightKg => _userProfile?.defaultBarWeightKg ?? 20.0;

  /// Bar weight in kg to use for [exercise] — its own, or the global default.
  double barWeightFor(Exercise exercise) =>
      exercise.barWeightKg ?? defaultBarWeightKg;

  int get weeklyWorkoutGoal => _userProfile?.weeklyWorkoutGoal ?? 3;

  int? get accentColorLight => _userProfile?.accentColorLight;
  int? get accentColorDark => _userProfile?.accentColorDark;
  int? get highlightColorLight => _userProfile?.highlightColorLight;
  int? get highlightColorDark => _userProfile?.highlightColorDark;

  String? get homeLayout => _userProfile?.homeLayout;
  bool get autoBackupEnabled => _userProfile?.autoBackupEnabled ?? true;
  DateTime? get lastBackupAt => _userProfile?.lastBackupAt;
  String? get progressDateRange => _userProfile?.progressDateRange;
  int? get lastProgressExerciseId => _userProfile?.lastProgressExerciseId;

  /// The rest duration to open the timer picker on. 90 s until the user has
  /// started one, which is what the picker has always defaulted to.
  Duration get restTimerDuration =>
      Duration(seconds: _userProfile?.restTimerSeconds ?? 90);

  bool get partialRepsEnabled => _userProfile?.partialRepsEnabled ?? false;
  bool get rpeEnabled => _userProfile?.rpeEnabled ?? false;
  bool get notificationSoundEnabled =>
      _userProfile?.notificationSoundEnabled ?? true;

  /// What the end of a rest does (`RestSettings.end`).
  bool get restSounds => settings(RestSettings.end)
      .sounds(notificationSound: notificationSoundEnabled);
  bool get restVibrates => settings(RestSettings.end).vibrates;

  bool get coachEnabled => _userProfile?.coachEnabled ?? true;
  bool get readinessPrompt => _userProfile?.readinessPrompt ?? false;
  CoachGoal get coachGoal => _userProfile?.coachGoal ?? CoachGoal.balanced;
  bool get templateRotation => _userProfile?.templateRotation ?? false;

  /// The chosen app language, or null to follow the system. MaterialApp
  /// falls back to English when the system language isn't supported.
  Locale? get locale {
    final code = _userProfile?.languageCode;
    return code == null ? null : Locale(code);
  }

  ReminderSchedule get workoutReminder => ReminderSchedule.parse(
        _userProfile?.workoutReminderDays,
        _userProfile?.workoutReminderMinutes ?? 18 * 60,
      );

  ReminderSchedule get weighInReminder => ReminderSchedule.parse(
        _userProfile?.weighInReminderDays,
        _userProfile?.weighInReminderMinutes ?? 7 * 60 + 30,
      );

  double? get targetWeight => _userProfile?.targetWeight;

  /// Progress towards [targetWeight], or null when no goal is set.
  WeightGoalProgress? get weightGoalProgress {
    final target = targetWeight;
    if (target == null) return null;
    return WeightGoalProgress.compute(
      targetKg: target,
      startKg: _userProfile?.targetWeightStart,
      currentKg: currentWeight,
    );
  }

  ThemeMode get themeMode {
    switch (_userProfile?.themeMode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> loadUserProfile() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      _userProfile = await _weightRepository.getUserProfile();
      
      // If no user profile exists, create a default one
      if (_userProfile == null) {
        _userProfile = UserProfile(
          name: _noName,
          createdDate: DateTime.now(),
          weightUnit: 'kg',
        );
        
        final id = await _weightRepository.insertUserProfile(_userProfile!);
        _userProfile = _userProfile!.copyWith(id: id);
      }
    } catch (e) {
      debugPrint('Error loading user profile: $e');
    }
    try {
      _settings = FeatureSettings.parse(
        (await SharedPreferences.getInstance())
            .getString(FeatureSettings.prefsKey),
      );
    } catch (e) {
      debugPrint('Error loading the feature settings: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateUserName(String name) =>
      _change((p) => p.copyWith(name: name), 'user name');

  Future<void> clearUserName() => updateUserName(_noName);

  Future<void> updateWeightUnit(String unit) =>
      _change((p) => p.copyWith(weightUnit: unit), 'weight unit');

  Future<void> updateThemeMode(ThemeMode mode) {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    return _change((p) => p.copyWith(themeMode: value), 'theme mode');
  }

  /// Called after every change to the weigh-ins, even one that leaves the
  /// latest weight as it was: see [weighInVersion].
  Future<void> updateCurrentWeight(double weight) {
    _weighInVersion++;
    return _change((p) {
      // A goal set before any weight was logged has no starting point; the
      // first weigh-in after it becomes one, so the progress bar can appear.
      final needsGoalStart =
          p.targetWeight != null && p.targetWeightStart == null;
      return p.copyWith(
        currentWeight: weight,
        targetWeightStart: needsGoalStart ? weight : null,
      );
    }, 'current weight');
  }

  Future<void> clearCurrentWeight() {
    _weighInVersion++;
    // The goal starts again from the next weigh-in: this one is gone, and may
    // have been a typo.
    return _change(
        (p) => p.copyWith(clearCurrentWeight: true, clearTargetWeightStart: true),
        'current weight');
  }

  /// Applies [change] to the profile, writes it to the database and swaps
  /// it in on success. Every setter funnels through here so persistence and
  /// the in-memory copy can't disagree. One at a time, each on the result of
  /// the one before: the row is written whole, so two changes made from the
  /// same copy would undo one another.
  Future<void> _change(
    UserProfile Function(UserProfile) change,
    String what,
  ) {
    final previous = _writing;
    return _writing = () async {
      await previous;
      final profile = _userProfile;
      if (profile == null) return;
      try {
        final updated = change(profile);
        await _weightRepository.updateUserProfile(updated);
        _userProfile = updated;
        notifyListeners();
      } catch (e) {
        debugPrint('Error updating $what: $e');
      }
    }();
  }

  Future<void> changeSetting<T>(Setting<T> setting, T value) =>
      _changeSettings((settings) => settings.withValue(setting, value));

  /// Back to how [settings] were before the lifter changed them.
  Future<void> resetSettings(Iterable<Setting<Object?>> settings) =>
      _changeSettings((now) => now.withDefaults(settings));

  /// In the same queue as [_change], for the same reason.
  Future<void> _changeSettings(
    FeatureSettings Function(FeatureSettings) change,
  ) {
    final previous = _writing;
    return _writing = () async {
      await previous;
      try {
        final updated = change(_settings);
        final prefs = await SharedPreferences.getInstance();
        final text = updated.encode();
        text == null
            ? await prefs.remove(FeatureSettings.prefsKey)
            : await prefs.setString(FeatureSettings.prefsKey, text);
        _settings = updated;
        notifyListeners();
      } catch (e) {
        debugPrint('Error updating the feature settings: $e');
      }
    }();
  }

  Future<void> updateDefaultBarWeight(double kg) async {
    await _change(
      (p) => p.copyWith(defaultBarWeightKg: kg),
      'default bar weight',
    );
  }

  Future<void> updateWeeklyWorkoutGoal(int goal) async {
    await _change(
      (p) => p.copyWith(weeklyWorkoutGoal: goal),
      'weekly workout goal',
    );
  }

  Future<void> updateThemeColors({
    int? accentLight,
    int? accentDark,
    int? highlightLight,
    int? highlightDark,
  }) async {
    await _change(
      (p) => p.copyWith(
        accentColorLight: accentLight,
        accentColorDark: accentDark,
        highlightColorLight: highlightLight,
        highlightColorDark: highlightDark,
      ),
      'theme colors',
    );
  }

  /// Drops every custom color so the app falls back to AppTheme's palette.
  Future<void> resetThemeColors() async {
    await _change(
      (p) => p.copyWith(clearThemeColors: true),
      'theme colors',
    );
  }

  Future<void> updateHomeLayout(String? layout) async {
    await _change(
      layout == null
          ? (p) => p.copyWith(clearHomeLayout: true)
          : (p) => p.copyWith(homeLayout: layout),
      'home layout',
    );
  }

  Future<void> updateAutoBackupEnabled(bool enabled) async {
    await _change(
      (p) => p.copyWith(autoBackupEnabled: enabled),
      'auto backup setting',
    );
  }

  Future<void> updatePartialRepsEnabled(bool enabled) async {
    await _change(
      (p) => p.copyWith(partialRepsEnabled: enabled),
      'partial reps setting',
    );
  }

  Future<void> updateRpeEnabled(bool enabled) async {
    await _change(
      (p) => p.copyWith(rpeEnabled: enabled),
      'RPE setting',
    );
  }

  /// [languageCode] null means "follow the system language".
  Future<void> updateLanguage(String? languageCode) async {
    await _change(
      (p) => p.copyWith(
        languageCode: languageCode,
        clearLanguageCode: languageCode == null,
      ),
      'language',
    );
  }

  Future<void> updateCoachEnabled(bool enabled) async {
    await _change(
      (p) => p.copyWith(coachEnabled: enabled),
      'coach setting',
    );
  }

  Future<void> updateReadinessPrompt(bool enabled) async {
    await _change(
      (p) => p.copyWith(readinessPrompt: enabled),
      'check-in setting',
    );
  }

  Future<void> updateTemplateRotation(bool enabled) async {
    await _change(
      (p) => p.copyWith(templateRotation: enabled),
      'template rotation',
    );
  }

  BodySettings get body => _userProfile?.body ?? const BodySettings();

  /// Changes the Body screen's part of the profile.
  Future<void> updateBody(BodySettings Function(BodySettings) change) =>
      _change((p) => p.copyWith(body: change(p.body)), 'body profile');

  Future<void> updateCoachGoal(CoachGoal goal) async {
    await _change((p) => p.copyWith(coachGoal: goal), 'training goal');
  }

  Future<void> updateNotificationSoundEnabled(bool enabled) async {
    await _change(
      (p) => p.copyWith(notificationSoundEnabled: enabled),
      'notification sound setting',
    );
    // Already-scheduled reminders carry their channel with them.
    await syncReminders();
  }

  /// Sets the goal and restarts its progress from today's weight: a new goal
  /// is measured from where you are now, not from where an old one began.
  Future<void> updateTargetWeight(double kg) async {
    await _change(
      (p) => p.copyWith(
        targetWeight: kg,
        targetWeightStart: p.currentWeight,
        clearTargetWeightStart: p.currentWeight == null,
      ),
      'target weight',
    );
  }

  Future<void> clearTargetWeight() async {
    await _change(
      (p) => p.copyWith(clearTargetWeight: true),
      'target weight',
    );
  }

  Future<void> updateWorkoutReminder(ReminderSchedule schedule) async {
    final days = schedule.encodeDays();
    await _change(
      days == null
          ? (p) => p.copyWith(
              clearWorkoutReminder: true,
              workoutReminderMinutes: schedule.minutesOfDay)
          : (p) => p.copyWith(
              workoutReminderDays: days,
              workoutReminderMinutes: schedule.minutesOfDay),
      'workout reminder',
    );
    await _afterReminderChange(schedule);
  }

  Future<void> updateWeighInReminder(ReminderSchedule schedule) async {
    final days = schedule.encodeDays();
    await _change(
      days == null
          ? (p) => p.copyWith(
              clearWeighInReminder: true,
              weighInReminderMinutes: schedule.minutesOfDay)
          : (p) => p.copyWith(
              weighInReminderDays: days,
              weighInReminderMinutes: schedule.minutesOfDay),
      'weigh-in reminder',
    );
    await _afterReminderChange(schedule);
  }

  Future<void> updateHabitReminder(ReminderSchedule schedule) async {
    await updateBody((b) => b.copyWith(habitReminder: schedule));
    await _afterReminderChange(schedule);
  }

  Future<void> _afterReminderChange(ReminderSchedule schedule) async {
    // Asked at the moment it's obviously needed — the user just switched a
    // reminder on — not at launch.
    if (schedule.isEnabled) {
      await NotificationService.instance.requestNotificationPermission();
    }
    await syncReminders();
  }

  /// Schedules the OS reminders to match the saved settings. Called at
  /// startup and after anything that replaces the profile (Clear, Restore).
  Future<void> syncReminders() {
    NotificationService.instance.soundEnabled = notificationSoundEnabled;
    return NotificationService.instance.syncReminders(
      workout: workoutReminder,
      weighIn: weighInReminder,
      habits: body.habitReminder,
    );
  }

  Future<void> updateProgressDateRange(String rangeName) async {
    await _change(
      (p) => p.copyWith(progressDateRange: rangeName),
      'progress date range',
    );
  }

  /// Remembers the Progress screen's selected exercise. Pass null to forget
  /// it — needed when the saved exercise has since been deleted, and the
  /// reason [UserProfile.copyWith] grew a `clear` flag for this field.
  Future<void> updateLastProgressExercise(int? exerciseId) async {
    await _change(
      exerciseId == null
          ? (p) => p.copyWith(clearLastProgressExercise: true)
          : (p) => p.copyWith(lastProgressExerciseId: exerciseId),
      'last progress exercise',
    );
  }

  Future<void> updateRestTimerDuration(Duration duration) async {
    await _change(
      (p) => p.copyWith(restTimerSeconds: duration.inSeconds),
      'rest timer duration',
    );
  }

  Future<void> recordBackupAt(DateTime timestamp) async {
    await _change(
      (p) => p.copyWith(lastBackupAt: timestamp),
      'last backup time',
    );
  }

  // Helper method to convert weight between units. Delegates to
  // utils/weight_format.dart so there is exactly one conversion factor in the
  // app — a second copy here would let display and storage drift apart.
  double convertWeight(double weight, String fromUnit, String toUnit) {
    if (fromUnit == toUnit) return weight;
    if (fromUnit == 'kg') return kgToUnit(weight, toUnit);
    if (toUnit == 'kg') return unitToKg(weight, fromUnit);
    return weight;
  }

  // Format weight with appropriate unit. [weight] is assumed to be stored in
  // [fromUnit] (all persisted weights in this app are kg) and is converted
  // to the display unit before formatting — it must not just be relabeled.
  String formatWeight(double weight, {String? unit, String fromUnit = 'kg'}) {
    final displayUnit = unit ?? weightUnit;
    final displayWeight = convertWeight(weight, fromUnit, displayUnit);
    return '${formatDecimal(displayWeight)} $displayUnit';
  }

  // Get weight in user's preferred unit
  double getWeightInPreferredUnit(double weight, String currentUnit) {
    return convertWeight(weight, currentUnit, weightUnit);
  }

  Future<void> initialize() async {
    await loadUserProfile();
  }
}

extension SettingOf on BuildContext {
  /// What [setting] is now, building again only when it changes.
  T setting<T>(Setting<T> setting) =>
      select<UserProvider, T>((user) => user.settings(setting));
}
