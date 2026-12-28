import 'dart:async';

import 'package:flutter/foundation.dart';

import '../coach/today_plan.dart';
import '../models/body_measurement.dart';
import '../models/daily_habits.dart';
import '../models/weight_entry.dart';
import '../services/habit_repository.dart';
import '../services/measurement_repository.dart';
import '../services/weight_repository.dart';
import '../services/workout_repository.dart';
import '../utils/app_date.dart';

/// What the Body screen and its Home card read from the database: the recent
/// workouts' sets, the measurements, the weigh-ins and the habits.
///
/// Loaded when one of them first asks ([ensureLoaded]) and again when the
/// history or the weigh-ins change; what is there stays on screen meanwhile.
/// `BodyState` turns it into what is shown.
class BodyProvider extends ChangeNotifier {
  final WorkoutRepository _workouts = WorkoutRepository();
  final MeasurementRepository _measurements = MeasurementRepository();
  final WeightRepository _weights = WeightRepository();
  final HabitRepository _habitRows = HabitRepository();

  /// Tests pin the day.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;
  static DateTime now() => clock();

  /// How far back the workouts with their sets go: twelve weeks.
  static const historyDays = 84;

  bool _wanted = false;
  bool _loaded = false;
  bool _disposed = false;
  int _generation = 0;
  int? _historyVersion;
  int? _weighInVersion;
  DateTime? _day;

  List<TrainedSession> _sessions = const [];
  List<BodyMeasurement> _measured = const [];
  List<WeightEntry> _weighIns = const [];
  Map<String, DailyHabits> _habits = const {};
  List<DateTime> _workoutDates = const [];

  /// The habits being written, if any.
  Future<void>? _writing;

  /// False until everything below was read once.
  bool get isLoaded => _loaded;

  /// The completed workouts of the last [historyDays], oldest first.
  List<TrainedSession> get sessions => _sessions;

  /// Every measurement, oldest first.
  List<BodyMeasurement> get measurements => _measured;

  /// Every weigh-in, oldest first.
  List<WeightEntry> get weighIns => _weighIns;

  /// Every distinct calendar date with a completed workout, oldest first.
  List<DateTime> get workoutDates => _workoutDates;

  /// The first workout ever completed.
  DateTime? get firstWorkout => _workoutDates.firstOrNull;

  DailyHabits habitsOn(DateTime day) {
    final key = DailyHabits.keyOf(day);
    return _habits[key] ?? DailyHabits(day: key);
  }

  DailyHabits get today => habitsOn(now());

  /// The newest value of [type], or null.
  BodyMeasurement? latest(MeasurementType type) {
    for (final entry in _measured.reversed) {
      if (entry.type == type) return entry;
    }
    return null;
  }

  /// Called by the proxy provider on every notify of the workouts and the
  /// profile; reads again only when what is shown here changed.
  void update({int? historyVersion, int? weighInVersion}) {
    final day = startOfDay(now());
    final changed =
        historyVersion != _historyVersion ||
        weighInVersion != _weighInVersion ||
        day != _day;
    _historyVersion = historyVersion;
    _weighInVersion = weighInVersion;
    _day = day;
    if (changed && _wanted) unawaited(refresh());
  }

  /// Loads what isn't there yet.
  Future<void> ensureLoaded() async {
    if (_wanted) return;
    await refresh();
  }

  /// Reads everything again. Also for data changed behind its back: the
  /// Measurements tab, a restore.
  Future<void> refresh() async {
    _wanted = true;
    final generation = ++_generation;
    final today = startOfDay(now());
    try {
      await _writing;
      final results = await Future.wait<Object?>([
        _workouts.getTrainedSessionsSince(addDays(today, 1 - historyDays)),
        _measurements.getAll(),
        _weights.getWeightEntriesByDateRange(null, null),
        _habitRows.getSince(DailyHabits.keyOf(addDays(today, -34))),
        _workouts.getWorkoutDates(),
      ]);
      // A newer call has overtaken this one.
      if (_disposed || generation != _generation) return;
      _sessions = results[0]! as List<TrainedSession>;
      _measured = results[1]! as List<BodyMeasurement>;
      _weighIns = results[2]! as List<WeightEntry>;
      _habits = {
        for (final day in results[3]! as List<DailyHabits>) day.day: day,
      };
      _workoutDates = results[4]! as List<DateTime>;
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading the body data: $e');
      if (_disposed || generation != _generation) return;
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> changeHabit(Habit habit, double by) =>
      _saveDay(today.changed(habit, by));

  Future<void> setEnergy(int level) => _saveDay(today.withEnergy(level));

  /// Shown at once, written behind: a row of quick taps lands in order.
  Future<void> _saveDay(DailyHabits day) {
    _habits = {..._habits, day.day: day};
    notifyListeners();
    final before = _writing;
    return _writing = () async {
      await before;
      try {
        await _habitRows.save(day);
      } catch (e) {
        debugPrint('Error saving the habits: $e');
      }
    }();
  }

  /// Logs [value] (cm or percent) for today, over today's own entry if there
  /// is one, so correcting a typo doesn't leave two.
  Future<void> logMeasurement(
    MeasurementType type,
    double value, {
    String? notes,
  }) async {
    final at = now();
    final last = latest(type);
    if (last != null && isSameDay(last.date, at)) {
      await _measurements.updateMeasurement(
        BodyMeasurement(
          id: last.id,
          type: type,
          value: value,
          date: last.date,
          notes: notes ?? last.notes,
        ),
      );
    } else {
      await _measurements.insertMeasurement(
        BodyMeasurement(type: type, value: value, date: at, notes: notes),
      );
    }
    await refresh();
  }

  /// Logs a weigh-in for today, over today's own if there is one. The caller
  /// tells `UserProvider`, whose current weight it becomes.
  Future<void> logWeight(double kg) async {
    final at = now();
    final last = _weighIns.lastOrNull;
    if (last != null && isSameDay(last.date, at)) {
      await _weights.updateWeightEntry(
        WeightEntry(
          id: last.id,
          weight: kg,
          date: last.date,
          notes: last.notes,
        ),
      );
    } else {
      await _weights.insertWeightEntry(WeightEntry(weight: kg, date: at));
    }
    await refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
