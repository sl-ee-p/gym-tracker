import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/workout_session.dart';
import '../providers/rest_timer_controller.dart';

/// Keeps the rest on show in SharedPreferences, so it is still there after
/// Android ends the app's process (roadmap P4-M5). Not in the database: it is
/// worthless in a backup, and it changes with every tap on ±15 s.
///
/// It is kept with the workout it belongs to, and given back only while that
/// workout is still the open one: a rest that outlived its workout (finished,
/// or replaced by a restore) is nobody's. The date is compared too, because a
/// restored database may give the same id to another workout.
class PrefsRestTimerStore implements RestTimerStore {
  const PrefsRestTimerStore(this._activeWorkout);

  static const String prefsKey = 'rest_timer_state';

  final WorkoutSession? Function() _activeWorkout;

  @override
  Future<SavedRest?> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final text = prefs.getString(prefsKey);
      final workout = _activeWorkout();
      if (text == null || workout == null) return null;
      final json = jsonDecode(text) as Map<String, dynamic>;
      if (json['workoutId'] != workout.id ||
          json['workoutDate'] != workout.date.toIso8601String()) {
        return null;
      }
      return SavedRest.fromJson(json['rest'] as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Could not read the saved rest: $e');
      return null;
    }
  }

  @override
  Future<void> write(SavedRest? rest) async {
    // Before the first await: the workout may be over by the time it returns.
    final workout = _activeWorkout();
    final text = rest == null || workout == null
        ? null
        : jsonEncode({
            'workoutId': workout.id,
            'workoutDate': workout.date.toIso8601String(),
            'rest': rest.toJson(),
          });
    try {
      final prefs = await SharedPreferences.getInstance();
      if (text == null) {
        await prefs.remove(prefsKey);
      } else {
        await prefs.setString(prefsKey, text);
      }
    } catch (e) {
      debugPrint('Could not save the rest: $e');
    }
  }
}
