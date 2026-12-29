import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../coach/coach_goal.dart';
import '../models/exercise.dart';
import '../models/reminder_schedule.dart';
import '../models/user_profile.dart';
import '../models/weight_goal.dart';
import '../services/notification_service.dart';
import '../services/weight_repository.dart';
import '../utils/weight_format.dart';

class UserProvider extends ChangeNotifier {
  final WeightRepository _weightRepository = WeightRepository();
  
  UserProfile? _userProfile;
  bool _isLoading = false;
  Future<void>? _writeChain;
  
  UserProfile? get userProfile => _userProfile;
  bool get isLoading => _isLoading;

  /// Swaps in [profile] without touching the database, so widget tests can
  /// render against specific settings. Not for use by app code.
  @visibleForTesting
  void setProfileForTesting(UserProfile profile) {
    _userProfile = profile;
    notifyListeners();
  }
  
  String get weightUnit => _userProfile?.weightUnit ?? 'kg';
  double? get currentWeight => _userProfile?.currentWeight;
  String get userName => _userProfile?.name ?? 'User';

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
          name: 'User',
          createdDate: DateTime.now(),
          weightUnit: 'kg',
        );
        
        final id = await _weightRepository.insertUserProfile(_userProfile!);
        _userProfile = _userProfile!.copyWith(id: id);
      }
    } catch (e) {
      debugPrint('Error loading user profile: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateUserName(String name) =>
      _mutate((p) => p.copyWith(name: name), 'user name');

  Future<void> updateWeightUnit(String unit) =>
      _mutate((p) => p.copyWith(weightUnit: unit), 'weight unit');

  Future<void> updateThemeMode(ThemeMode mode) {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    return _mutate((p) => p.copyWith(themeMode: value), 'theme mode');
  }

  Future<void> updateCurrentWeight(double weight) => _mutate((p) {
        // A goal set before any weight was logged has no starting point; the
        // first weigh-in after it becomes one, so the progress bar can appear.
        final needsGoalStart =
            p.targetWeight != null && p.targetWeightStart == null;
        return p.copyWith(
          currentWeight: weight,
          targetWeightStart: needsGoalStart ? weight : null,
        );
      }, 'current weight');

  Future<void> clearCurrentWeight() =>
      _mutate((p) => p.copyWith(clearCurrentWeight: true), 'current weight');

  /// Serializes every profile mutation so concurrent updates (e.g. rapid
  /// Settings toggles or RestTimerController saving restTimerSeconds during
  /// another update) always transform the latest [_userProfile] and never
  /// clobber each other's columns. Uses a nullable chain so each uncontended
  /// write runs directly in the caller's Zone.
  Future<void> _mutate(
    UserProfile Function(UserProfile current) change,
    String what,
  ) async {
    final prev = _writeChain;
    final done = Completer<void>();
    _writeChain = done.future;
    if (prev != null) {
      await prev;
    }
    try {
      final current = _userProfile;
      if (current == null) return;
      final updated = change(current);
      await _weightRepository.updateUserProfile(updated);
      _userProfile = updated;
      notifyListeners();
    } catch (e) {
      debugPrint('Error updating $what: $e');
    } finally {
      done.complete();
      if (identical(_writeChain, done.future)) _writeChain = null;
    }
  }

  Future<void> updateDefaultBarWeight(double kg) =>
      _mutate((p) => p.copyWith(defaultBarWeightKg: kg), 'default bar weight');

  Future<void> updateWeeklyWorkoutGoal(int goal) =>
      _mutate((p) => p.copyWith(weeklyWorkoutGoal: goal), 'weekly workout goal');

  Future<void> updateThemeColors({
    int? accentLight,
    int? accentDark,
    int? highlightLight,
    int? highlightDark,
  }) =>
      _mutate(
        (p) => p.copyWith(
          accentColorLight: accentLight,
          accentColorDark: accentDark,
          highlightColorLight: highlightLight,
          highlightColorDark: highlightDark,
        ),
        'theme colors',
      );

  /// Drops every custom color so the app falls back to AppTheme's palette.
  Future<void> resetThemeColors() =>
      _mutate((p) => p.copyWith(clearThemeColors: true), 'theme colors');

  Future<void> updateHomeLayout(String? layout) => _mutate(
        (p) => layout == null
            ? p.copyWith(clearHomeLayout: true)
            : p.copyWith(homeLayout: layout),
        'home layout',
      );

  Future<void> updateAutoBackupEnabled(bool enabled) => _mutate(
      (p) => p.copyWith(autoBackupEnabled: enabled), 'auto backup setting');

  Future<void> updatePartialRepsEnabled(bool enabled) => _mutate(
      (p) => p.copyWith(partialRepsEnabled: enabled), 'partial reps setting');

  Future<void> updateRpeEnabled(bool enabled) =>
      _mutate((p) => p.copyWith(rpeEnabled: enabled), 'RPE setting');

  /// [languageCode] null means "follow the system language".
  Future<void> updateLanguage(String? languageCode) => _mutate(
        (p) => p.copyWith(
          languageCode: languageCode,
          clearLanguageCode: languageCode == null,
        ),
        'language',
      );

  Future<void> updateCoachEnabled(bool enabled) =>
      _mutate((p) => p.copyWith(coachEnabled: enabled), 'coach setting');

  Future<void> updateReadinessPrompt(bool enabled) =>
      _mutate((p) => p.copyWith(readinessPrompt: enabled), 'check-in setting');

  Future<void> updateTemplateRotation(bool enabled) => _mutate(
      (p) => p.copyWith(templateRotation: enabled), 'template rotation');

  Future<void> updateCoachGoal(CoachGoal goal) =>
      _mutate((p) => p.copyWith(coachGoal: goal), 'training goal');

  Future<void> updateNotificationSoundEnabled(bool enabled) async {
    await _mutate(
      (p) => p.copyWith(notificationSoundEnabled: enabled),
      'notification sound setting',
    );
    // Already-scheduled reminders carry their channel with them.
    await syncReminders();
  }

  /// Sets the goal and restarts its progress from today's weight: a new goal
  /// is measured from where you are now, not from where an old one began.
  Future<void> updateTargetWeight(double kg) => _mutate((p) {
        final start = p.currentWeight;
        return start == null
            ? p.copyWith(targetWeight: kg, clearTargetWeightStart: true)
            : p.copyWith(targetWeight: kg, targetWeightStart: start);
      }, 'target weight');

  Future<void> clearTargetWeight() =>
      _mutate((p) => p.copyWith(clearTargetWeight: true), 'target weight');

  Future<void> updateWorkoutReminder(ReminderSchedule schedule) async {
    final days = schedule.encodeDays();
    await _mutate(
      (p) => days == null
          ? p.copyWith(
              clearWorkoutReminder: true,
              workoutReminderMinutes: schedule.minutesOfDay,
            )
          : p.copyWith(
              workoutReminderDays: days,
              workoutReminderMinutes: schedule.minutesOfDay,
            ),
      'workout reminder',
    );
    await _afterReminderChange(schedule);
  }

  Future<void> updateWeighInReminder(ReminderSchedule schedule) async {
    final days = schedule.encodeDays();
    await _mutate(
      (p) => days == null
          ? p.copyWith(
              clearWeighInReminder: true,
              weighInReminderMinutes: schedule.minutesOfDay,
            )
          : p.copyWith(
              weighInReminderDays: days,
              weighInReminderMinutes: schedule.minutesOfDay,
            ),
      'weigh-in reminder',
    );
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
    );
  }

  Future<void> updateProgressDateRange(String rangeName) => _mutate(
      (p) => p.copyWith(progressDateRange: rangeName), 'progress date range');

  /// Remembers the Progress screen's selected exercise. Pass null to forget
  /// it — needed when the saved exercise has since been deleted, and the
  /// reason [UserProfile.copyWith] grew a `clear` flag for this field.
  Future<void> updateLastProgressExercise(int? exerciseId) => _mutate(
        (p) => exerciseId == null
            ? p.copyWith(clearLastProgressExercise: true)
            : p.copyWith(lastProgressExerciseId: exerciseId),
        'last progress exercise',
      );

  Future<void> updateRestTimerDuration(Duration duration) => _mutate(
        (p) => p.copyWith(restTimerSeconds: duration.inSeconds),
        'rest timer duration',
      );

  Future<void> recordBackupAt(DateTime timestamp) => _mutate(
      (p) => p.copyWith(lastBackupAt: timestamp), 'last backup time');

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