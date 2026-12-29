import 'dart:async';

import 'package:flutter/foundation.dart';

import '../body/weight_trend.dart' as trend;
import '../body/weight_trend.dart' show DayWeight;
import '../coach/today_plan.dart';
import '../models/body_measurement.dart';
import '../food/macros.dart';
import '../models/daily_habits.dart';
import '../models/food.dart';
import '../models/weight_entry.dart';
import '../services/food_repository.dart';
import '../services/habit_repository.dart';
import '../services/measurement_repository.dart';
import '../services/weight_repository.dart';
import '../services/workout_repository.dart';
import '../utils/app_date.dart';
import '../utils/daily_weight.dart' as daily;

/// What the Body screen and its Home card read from the database: the recent
/// workouts' sets, the measurements, the weigh-ins, the habits and the food.
///
/// Loaded when one of them first asks ([ensureLoaded]) and again when the
/// history or the weigh-ins change; what is there stays on screen meanwhile.
/// `BodyState` turns it into what is shown.
class BodyProvider extends ChangeNotifier {
  final WorkoutRepository _workouts = WorkoutRepository();
  final MeasurementRepository _measurements = MeasurementRepository();
  final WeightRepository _weights = WeightRepository();
  final HabitRepository _habitRows = HabitRepository();
  final FoodRepository _foodRows = FoodRepository();

  /// Tests pin the day.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;
  static DateTime now() => clock();

  /// How far back the workouts with their sets go: twelve weeks.
  static const historyDays = 84;

  /// How far back the habits and the food go: five weeks.
  static const diaryDays = 35;

  bool _wanted = false;
  bool _loaded = false;
  bool _disposed = false;
  int _generation = 0;
  int _foodGeneration = 0;
  int? _historyVersion;
  int? _weighInVersion;
  DateTime? _day;

  List<TrainedSession> _sessions = const [];
  List<BodyMeasurement> _measured = const [];
  List<WeightEntry> _weighIns = const [];
  List<DayWeight> _dailyWeights = const [];
  List<DayWeight> _weightTrend = const [];
  Map<String, DailyHabits> _habits = const {};
  List<DateTime> _workoutDates = const [];
  List<Food> _foods = const [];
  Map<String, List<FoodEntry>> _eaten = const {};

  /// The habits being written, if any.
  Future<void>? _writing;

  /// The days tapped since the last [refresh] began: what it reads may be
  /// from before.
  final Map<String, DailyHabits> _tapped = {};

  /// False until everything below was read once.
  bool get isLoaded => _loaded;

  /// The completed workouts of the last [historyDays], oldest first.
  List<TrainedSession> get sessions => _sessions;

  /// Every measurement, oldest first.
  List<BodyMeasurement> get measurements => _measured;

  /// Every weigh-in, oldest first.
  List<WeightEntry> get weighIns => _weighIns;

  /// The last weigh-in of each day, oldest first, and the trend through them.
  List<DayWeight> get dailyWeights => _dailyWeights;
  List<DayWeight> get weightTrend => _weightTrend;

  /// Every distinct calendar date with a completed workout, oldest first.
  List<DateTime> get workoutDates => _workoutDates;

  /// The first workout ever completed.
  DateTime? get firstWorkout => _workoutDates.firstOrNull;

  DailyHabits habitsOn(DateTime day) {
    final key = DailyHabits.keyOf(day);
    return _habits[key] ?? DailyHabits(day: key);
  }

  DailyHabits get today => habitsOn(now());

  /// The foods the lifter typed in, by name.
  List<Food> get foods => _foods;

  /// What was eaten on [day], in the order it was logged.
  List<FoodEntry> eatenOn(DateTime day) =>
      _eaten[DailyHabits.keyOf(day)] ?? const [];

  Macros macrosOn(DateTime day) =>
      eatenOn(day).fold(Macros.zero, (sum, entry) => sum + entry.macros);

  /// The last thing logged of each food in the last [diaryDays], newest
  /// first.
  List<FoodEntry> get lastEaten {
    final all = [for (final day in _eaten.values) ...day]
      ..sort((a, b) => b.id! - a.id!);
    final seen = <Object>{};
    return [
      for (final entry in all)
        if (entry.catalogKey ?? entry.foodId case final Object food
            when seen.add(food))
          entry,
    ];
  }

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

  /// Reads again if a new day has begun: "today" is another one now.
  void checkDayRollover() =>
      update(historyVersion: _historyVersion, weighInVersion: _weighInVersion);

  /// After the database was replaced: [refresh], unless nothing here was
  /// ever on screen.
  Future<void> reload() async {
    if (_wanted) await refresh();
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
    _tapped.clear();
    try {
      await _writing;
      final results = await Future.wait<Object?>([
        _workouts.getTrainedSessionsSince(addDays(today, 1 - historyDays)),
        _measurements.getAll(),
        _weights.getWeightEntriesByDateRange(null, null),
        _habitRows.getSince(DailyHabits.keyOf(addDays(today, 1 - diaryDays))),
        _workouts.getWorkoutDates(),
        _readFood(),
      ]);
      // A newer call has overtaken this one.
      if (_disposed || generation != _generation) return;
      _sessions = results[0]! as List<TrainedSession>;
      _measured = results[1]! as List<BodyMeasurement>;
      _weighIns = results[2]! as List<WeightEntry>;
      _dailyWeights = daily.dailyWeights(_weighIns);
      _weightTrend = trend.weightTrend(_dailyWeights);
      _habits = {
        for (final day in results[3]! as List<DailyHabits>) day.day: day,
        ..._tapped,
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
    _tapped[day.day] = day;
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

  /// Its own guard: food logged while [refresh] is still reading stays.
  Future<void> _readFood() async {
    final generation = ++_foodGeneration;
    final since = DailyHabits.keyOf(addDays(startOfDay(now()), 1 - diaryDays));
    final foods = await _foodRows.getFoods();
    final entries = await _foodRows.getEntriesSince(since);
    if (_disposed || generation != _foodGeneration) return;
    _foods = foods;
    _eaten = {};
    for (final entry in entries) {
      (_eaten[entry.day] ??= []).add(entry);
    }
  }

  Future<void> _afterFood() async {
    await _readFood();
    if (!_disposed) notifyListeners();
  }

  /// Logs [entry], or writes it over itself if it has an id.
  Future<void> saveEntry(FoodEntry entry) async {
    await _foodRows.saveEntry(entry);
    await _afterFood();
  }

  Future<void> deleteEntry(int id) async {
    await _foodRows.deleteEntry(id);
    await _afterFood();
  }

  /// Keeps [food] among the lifter's own and returns it with its id.
  Future<Food> saveFood(Food food) async {
    final id = await _foodRows.saveFood(food);
    await _afterFood();
    return Food.fromMap({...food.toMap(), 'id': id});
  }

  Future<void> deleteFood(int id) async {
    await _foodRows.deleteFood(id);
    await _afterFood();
  }

  /// Logs [values] (cm or percent) for today, each over today's own entry if
  /// there is one, so correcting a typo doesn't leave two.
  Future<void> logMeasurements(
    Map<MeasurementType, double> values, {
    String? notes,
  }) async {
    for (final MapEntry(key: type, :value) in values.entries) {
      await _logMeasurement(type, value, notes);
    }
    await refresh();
  }

  Future<void> logMeasurement(MeasurementType type, double value) =>
      logMeasurements({type: value});

  Future<void> _logMeasurement(
    MeasurementType type,
    double value,
    String? notes,
  ) async {
    final at = now();
    // Asked of the database: what is loaded may be from before the last
    // change, or not there yet.
    final last = (await _measurements.getEntries(type))
        .where((entry) => isSameDay(entry.date, at))
        .lastOrNull;
    if (last != null) {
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
  }

  /// Logs a weigh-in for today, over today's own if there is one. The caller
  /// tells `UserProvider`, whose current weight it becomes.
  Future<void> logWeight(double kg) async {
    final at = now();
    final last = await _weights.getWeightEntryForDate(at);
    if (last != null) {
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
