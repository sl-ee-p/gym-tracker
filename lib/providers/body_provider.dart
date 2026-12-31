import 'dart:async';

import 'package:flutter/foundation.dart';

import '../body/adaptive_energy.dart';
import '../body/habit_patterns.dart';
import '../body/weight_trend.dart' as trend;
import '../body/weight_trend.dart' show DayWeight;
import '../coach/today_plan.dart';
import '../models/body_measurement.dart';
import '../food/macros.dart';
import '../models/daily_habits.dart';
import '../models/food.dart';
import '../models/habit_definition.dart';
import '../models/weight_entry.dart';
import '../services/food_repository.dart';
import '../services/habit_repository.dart';
import '../services/measurement_repository.dart';
import '../services/weight_repository.dart';
import '../services/workout_repository.dart';
import '../utils/app_date.dart';
import '../utils/daily_weight.dart' as daily;

/// What is read together, and read again when it changed.
enum _Part { workouts, girths, weights, diary, habits, food }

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

  /// How far back the daily kcal go: half a year, and the four weeks before
  /// its first estimate.
  static const energyDays = 7 * (energyWeeks + 1) + energyWindow;

  bool _wanted = false;
  bool _loaded = false;
  bool _disposed = false;
  int? _historyVersion;
  int? _weighInVersion;
  DateTime? _day;

  List<TrainedSession> _sessions = const [];
  List<BodyMeasurement> _measured = const [];
  List<WeightEntry> _weighIns = const [];
  List<DayWeight> _dailyWeights = const [];
  List<DayWeight> _weightTrend = const [];
  Map<String, DailyHabits> _habits = const {};
  List<HabitDefinition> _definitions = allHabits(const []);

  /// By day and habit id: what is in `habit_logs`.
  Map<(String, int), double> _logs = const {};
  Map<Object, String> _firstDays = const {};
  Set<int> _weighInDays = const {};

  /// The first day requested of the habits, when it is further back than
  /// [diaryDays].
  DateTime? _diaryFrom;

  /// The first day that is in [_habits] and [_logs]: [_diaryFrom] once it was
  /// read.
  DateTime? _loadedDiaryFrom;

  /// The reading of the diary under way, if any.
  Future<void>? _readingDiary;

  /// Something couldn't be read: the next reading is of everything.
  bool _failed = false;
  List<DateTime> _workoutDates = const [];
  Set<int> _workoutDays = const {};
  Map<MeasurementType, BodyMeasurement> _latest = const {};
  List<Food> _foods = const [];
  Map<String, List<FoodEntry>> _eaten = const {};
  List<SavedMeal> _meals = const [];
  Map<int, Macros> _totals = const {};
  Map<int, double> _dailyKcal = const {};

  /// The habits being written, if any.
  Future<void>? _writing;

  /// The days tapped since the last [refresh] began: what it reads may be
  /// from before.
  final Map<String, DailyHabits> _tapped = {};
  final Map<(String, int), double> _tappedLogs = {};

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

  /// The same as `epochDay`s.
  Set<int> get workoutDays => _workoutDays;

  /// The first workout ever completed.
  DateTime? get firstWorkout => _workoutDates.firstOrNull;

  DailyHabits habitsOn(DateTime day) {
    final key = DailyHabits.keyOf(day);
    return _habits[key] ?? DailyHabits(day: key);
  }

  DailyHabits get today => habitsOn(now());

  /// Every habit in the order it is shown, the archived ones too.
  List<HabitDefinition> get allHabitDefinitions => _definitions;

  List<HabitDefinition> get habits => [
    for (final habit in _definitions)
      if (!habit.isArchived) habit,
  ];

  /// Whether what was done on [day] has been read ([reachBack]).
  bool hasDiaryOf(DateTime day) {
    final loaded = _loadedDiaryFrom ?? _usualDiaryStart;
    return !startOfDay(day).isBefore(loaded);
  }

  DateTime get _usualDiaryStart => addDays(startOfDay(now()), 1 - diaryDays);

  DateTime get _diaryStart {
    final usual = _usualDiaryStart;
    final from = _diaryFrom;
    return from != null && from.isBefore(usual) ? from : usual;
  }

  /// How much of [habit] was done on [day], in its own unit.
  double valueOn(HabitDefinition habit, DateTime day) {
    if (habit.isAutomatic) return _weighInDays.contains(epochDay(day)) ? 1 : 0;
    if (habit.core case final core?) return habitsOn(day)[core];
    return _logs[(DailyHabits.keyOf(day), habit.id ?? -1)] ?? 0;
  }

  /// The first day anything of [habit] was logged, ever.
  DateTime? firstDayOf(HabitDefinition habit) {
    if (habit.isAutomatic) return _weighIns.firstOrNull?.date;
    final day = _firstDays[habit.core ?? habit.id];
    return day == null ? null : DateTime.parse(day);
  }

  /// The foods the lifter typed in, by name.
  List<Food> get foods => _foods;

  /// The kcal of each day logged (`epochDay`), as far back as the energy
  /// estimate looks.
  Map<int, double> get dailyKcal => _dailyKcal;

  /// What each of those days came to.
  Map<int, Macros> get dailyTotals => _totals;

  /// The meals kept to log again, by name.
  List<SavedMeal> get meals => _meals;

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
  BodyMeasurement? latest(MeasurementType type) => _latest[type];

  /// [energyHistory] on what was logged. Several parts of a screen ask for
  /// it on every build, and it goes through half a year.
  EnergyHistory energyOverTime({
    required double prior,
    required double basal,
    required int monday,
  }) {
    final from = (_dailyKcal, _weightTrend, prior, basal, monday);
    if (from != _estimatedFrom) {
      _estimatedFrom = from;
      _energy = energyHistory(
        eaten: _dailyKcal,
        trend: _weightTrend,
        prior: prior,
        basal: basal,
        monday: monday,
      );
    }
    return _energy;
  }

  (Map<int, double>, List<DayWeight>, double, double, int)? _estimatedFrom;
  EnergyHistory _energy = (weeks: const [], now: null);

  /// Called by the proxy provider on every notify of the workouts and the
  /// profile; reads again only when what is shown here changed.
  void update({int? historyVersion, int? weighInVersion}) {
    final day = startOfDay(now());
    final changed = day != _day
        ? _Part.values.toSet()
        : {
            if (historyVersion != _historyVersion) _Part.workouts,
            if (weighInVersion != _weighInVersion) _Part.weights,
          };
    _historyVersion = historyVersion;
    _weighInVersion = weighInVersion;
    _day = day;
    if (changed.isNotEmpty && _wanted) unawaited(_reload(changed));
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
  Future<void> refresh() => _reload(_Part.values.toSet());

  /// Counts the readings of each part: one overtaken by a newer reading of
  /// the same is dropped.
  final Map<_Part, int> _asked = {};

  /// Reads [parts] again. An edit names what it changed: all of it is years
  /// of weigh-ins, girths and workouts. The first time that is all there is.
  Future<void> _reload(Set<_Part> parts) {
    if (!_wanted || _failed) parts = _Part.values.toSet();
    late final Future<void> run;
    run = _read(parts).whenComplete(() {
      if (identical(_readingDiary, run)) _readingDiary = null;
    });
    if (parts.contains(_Part.diary)) _readingDiary = run;
    return run;
  }

  Future<void> _read(Set<_Part> parts) async {
    _wanted = true;
    final asked = {
      for (final part in parts) part: _asked[part] = (_asked[part] ?? 0) + 1,
    };
    final today = startOfDay(now());
    final all = parts.length == _Part.values.length;
    final diary = parts.contains(_Part.diary);
    if (diary) {
      _tapped.clear();
      _tappedLogs.clear();
    }
    final sinceDate = _diaryStart;
    final since = DailyHabits.keyOf(sinceDate);
    try {
      await _writing;
      // Each reads its part and says how to put it in place, once all are in.
      final placed = await Future.wait([
        for (final part in parts)
          (switch (part) {
            _Part.workouts => _readWorkouts(addDays(today, 1 - historyDays)),
            _Part.girths => _readGirths(),
            _Part.weights => _readWeights(),
            _Part.diary => _readDiary(since),
            _Part.habits => _readHabits(),
            _Part.food => _readFood(),
          }).then((place) => (part, place)),
      ]);
      if (_disposed) return;
      var isNew = false;
      for (final (part, place) in placed) {
        if (asked[part] != _asked[part]) continue;
        place();
        isNew = true;
        if (part == _Part.diary) _loadedDiaryFrom = sinceDate;
      }
      if (!isNew) return;
      if (all) {
        _loaded = true;
        _failed = false;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading the body data: $e');
      if (_disposed ||
          parts.every((part) => asked[part] != _asked[part])) {
        return;
      }
      if (diary) _diaryFrom = _loadedDiaryFrom;
      if (all) _loaded = true;
      _failed = true;
      notifyListeners();
    }
  }

  Future<void Function()> _readWorkouts(DateTime from) async {
    final (sessions, dates) = await (
      _workouts.getTrainedSessionsSince(from),
      _workouts.getWorkoutDates(),
    ).wait;
    return () {
      _sessions = sessions;
      _workoutDates = dates;
      _workoutDays = {for (final date in dates) epochDay(date)};
    };
  }

  Future<void Function()> _readGirths() async {
    final measured = await _measurements.getAll();
    return () {
      _measured = measured;
      _latest = {for (final entry in measured) entry.type: entry};
    };
  }

  Future<void Function()> _readWeights() async {
    final weighIns = await _weights.getWeightEntriesByDateRange(null, null);
    return () {
      _weighIns = weighIns;
      _dailyWeights = daily.dailyWeights(weighIns);
      _weightTrend = trend.weightTrend(_dailyWeights);
      _weighInDays = {for (final each in _dailyWeights) each.day};
    };
  }

  Future<void Function()> _readDiary(String since) async {
    final (days, logs) = await (
      _habitRows.getSince(since),
      _habitRows.getLogsSince(since),
    ).wait;
    return () {
      _habits = {for (final day in days) day.day: day, ..._tapped};
      _logs = {
        for (final log in logs) (log.day, log.habitId): log.value,
        ..._tappedLogs,
      };
    };
  }

  Future<void Function()> _readHabits() async {
    final (definitions, firstDays) = await (
      _habitRows.getDefinitions(),
      _habitRows.getFirstDays(),
    ).wait;
    return () {
      _definitions = allHabits(definitions);
      _firstDays = firstDays;
    };
  }

  /// Reads the habits back to [day], if they weren't yet: before showing, and
  /// above all before changing a day that far back, whose row is written
  /// whole.
  Future<void> reachBack(DateTime day) async {
    final target = startOfDay(day);
    if (hasDiaryOf(target)) return;
    if (_diaryFrom != null &&
        !target.isBefore(_diaryFrom!) &&
        _readingDiary != null) {
      await _readingDiary;
      if (hasDiaryOf(target)) return;
    }
    if (_diaryFrom == null || target.isBefore(_diaryFrom!)) {
      _diaryFrom = target;
    }
    await _reload({_Part.diary});
  }

  /// [reachBack] for a build, for a day that dropped out of the diary while
  /// it was on screen (midnight). Every read ends in a notify, and so in
  /// another build: one that failed isn't tried again from here.
  void keepDiaryOf(DateTime day) {
    if (_failed || _readingDiary != null || hasDiaryOf(day)) return;
    unawaited(reachBack(day));
  }

  /// The workouts of the last half year with what is known of their day.
  /// [performances] says how each went, by its id; [proteinTarget] is the
  /// lifter's present one.
  Future<List<TrainedDay>> trainedDays(
    Map<int, double> performances, {
    required int proteinTarget,
  }) async {
    final from = addDays(startOfDay(now()), -7 * energyWeeks);
    final sessions = await _workouts.getTrainedSessionsSince(from);
    final habits = {
      for (final day in await _habitRows.getSince(DailyHabits.keyOf(from)))
        day.day: day,
    };
    return [
      for (final session in sessions)
        if (performances[session.workoutId] case final change?)
          () {
            final day = habits[DailyHabits.keyOf(session.date)];
            final sleep = day?[Habit.sleep] ?? 0;
            final eaten = _totals[epochDay(session.date) - 1];
            return TrainedDay(
              change: change,
              sets: session.workingSets.values.fold(0, (a, b) => a + b),
              sleep: sleep > 0 ? sleep : null,
              protein: eaten == null ? null : eaten.protein / proteinTarget,
              energy: day?.energy,
            );
          }(),
    ];
  }

  /// Adds [by] to what was done of [habit] on [day], or today.
  Future<void> changeHabit(HabitDefinition habit, double by, {DateTime? day}) =>
      setHabit(habit, valueOn(habit, day ?? now()) + by, day: day);

  /// Writes how much was done of [habit] on [day], or today.
  Future<void> setHabit(HabitDefinition habit, double value, {DateTime? day}) {
    if (habit.isAutomatic) return Future.value();
    final on = day ?? now();
    final clean = habit.clean(value);
    if (habit.core case final core?) {
      if (clean > 0) _logged(core, on);
      if (!hasDiaryOf(on)) {
        return reachBack(on).then((_) async {
          if (_disposed || !hasDiaryOf(on)) return;
          await _saveDay(habitsOn(on).withValue(core, clean));
        });
      }
      return _saveDay(habitsOn(on).withValue(core, clean));
    }
    final id = habit.id!;
    if (clean > 0) _logged(id, on);
    final key = (DailyHabits.keyOf(on), id);
    _logs = {..._logs, key: clean};
    _tappedLogs[key] = clean;
    notifyListeners();
    return _write(
      () => _habitRows.saveLog((day: key.$1, habitId: id, value: clean)),
    );
  }

  /// Keeps the first day of a habit right until the next reading.
  void _logged(Object habit, DateTime day) {
    final key = DailyHabits.keyOf(day);
    final first = _firstDays[habit];
    if (first == null || key.compareTo(first) < 0) {
      _firstDays = {..._firstDays, habit: key};
    }
  }

  Future<void> setEnergy(int level, {DateTime? day}) {
    final on = day ?? now();
    if (!hasDiaryOf(on)) {
      return reachBack(on).then((_) async {
        if (_disposed || !hasDiaryOf(on)) return;
        await _saveDay(habitsOn(on).withEnergy(level));
      });
    }
    return _saveDay(habitsOn(on).withEnergy(level));
  }

  /// Writes [habit] as changed, or as a new one. Only [HabitDefinition.
  /// maxPinned] fit beside the figure: one more takes the last one's place.
  Future<void> saveHabit(HabitDefinition habit) async {
    final others = [
      for (final other in habits)
        if (!other.isSameAs(habit) && other.isPinned) other,
    ];
    await _habitRows.saveDefinitions([
      habit,
      if (habit.isPinned && !habit.isArchived)
        for (final other in others.skip(HabitDefinition.maxPinned - 1))
          other.copyWith(isPinned: false),
    ]);
    await _reload({_Part.habits});
  }

  /// Takes [habit] off the list. What was logged of it stays, and it can come
  /// back; one that never was logged is gone.
  Future<void> removeHabit(HabitDefinition habit) async {
    if (habit.core == null && habit.id != null && firstDayOf(habit) == null) {
      await _habitRows.deleteDefinition(habit.id!);
      await _reload({_Part.habits});
    } else {
      await saveHabit(habit.copyWith(archivedAt: now, isPinned: false));
    }
  }

  /// Deletes [habit] and everything logged of it.
  Future<void> deleteHabit(HabitDefinition habit) async {
    await _writing;
    await _habitRows.deleteDefinition(habit.id!);
    await _reload({_Part.habits, _Part.diary});
  }

  /// Shown at once, written behind: a row of quick taps lands in order.
  Future<void> _saveDay(DailyHabits day) {
    _habits = {..._habits, day.day: day};
    _tapped[day.day] = day;
    notifyListeners();
    return _write(() => _habitRows.save(day));
  }

  Future<void> _write(Future<void> Function() write) {
    final before = _writing;
    return _writing = () async {
      await before;
      try {
        await write();
      } catch (e) {
        debugPrint('Error saving the habits: $e');
      }
    }();
  }

  Future<void Function()> _readFood() async {
    final since = DailyHabits.keyOf(addDays(startOfDay(now()), 1 - diaryDays));
    final (foods, entries, meals, totals) = await (
      _foodRows.getFoods(),
      _foodRows.getEntriesSince(since),
      _foodRows.getMeals(),
      _foodRows.getTotalsSince(
        DailyHabits.keyOf(addDays(startOfDay(now()), -energyDays)),
      ),
    ).wait;
    return () {
      _foods = foods;
      _meals = meals;
      _totals = {
        for (final MapEntry(key: day, :value) in totals.entries)
          epochDay(DateTime.parse(day)): value,
      };
      _dailyKcal = {
        for (final MapEntry(key: day, :value) in _totals.entries)
          day: value.kcal,
      };
      _eaten = {};
      for (final entry in entries) {
        (_eaten[entry.day] ??= []).add(entry);
      }
    };
  }

  Future<void> _afterFood() => _reload({_Part.food});

  /// Logs [entry], or writes it over itself if it has an id.
  Future<void> saveEntry(FoodEntry entry) async {
    await _foodRows.saveEntry(entry);
    await _afterFood();
  }

  Future<void> deleteEntry(int id) async {
    await _foodRows.deleteEntry(id);
    await _afterFood();
  }

  /// Logs [entries] and returns their ids, for Undo.
  Future<List<int>> addEntries(List<FoodEntry> entries) async {
    final ids = await _foodRows.addEntries(entries);
    await _afterFood();
    return ids;
  }

  Future<void> deleteEntries(List<int> ids) async {
    await _foodRows.deleteEntries(ids);
    await _afterFood();
  }

  /// Logs on [day] what was eaten the day before, all of it or one meal.
  /// Nothing when [day], or that meal of it, has something already.
  Future<List<int>> copyDayBefore(DateTime day, {MealSlot? slot}) async {
    final entries = await _foodRows.getEntriesSince(
      DailyHabits.keyOf(addDays(day, -1)),
    );
    final before = DailyHabits.keyOf(addDays(day, -1));
    final ids = await _foodRows.addEntries(
      [
        for (final entry in entries)
          if (entry.day == before && (slot == null || entry.slot == slot))
            entry.on(DailyHabits.keyOf(day)),
      ],
      onlyIfEmpty: true,
      slot: slot,
    );
    await _afterFood();
    return ids;
  }

  Future<void> saveMeal(SavedMeal meal) async {
    await _foodRows.saveMeal(meal);
    await _afterFood();
  }

  Future<void> deleteMeal(int id) async {
    await _foodRows.deleteMeal(id);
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
    await _measurements.upsertForDate(values, now(), notes: notes);
    await _reload({_Part.girths});
  }

  Future<void> logMeasurement(MeasurementType type, double value) =>
      logMeasurements({type: value});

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
    await _reload({_Part.weights});
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
