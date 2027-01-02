import 'package:material_ui/material_ui.dart';
import '../body/weight_trend.dart';
import '../coach/body_load.dart';
import '../metrics/metrics.dart';
import '../models/achievement.dart';
import '../models/exercise.dart';
import '../models/progress_date_range.dart';
import '../models/user_profile.dart';
import '../models/weight_entry.dart';
import '../models/workout_session.dart';
import '../services/exercise_repository.dart';
import '../services/workout_repository.dart';
import '../services/weight_repository.dart';
import '../utils/app_date.dart';
import '../utils/daily_weight.dart';
import '../utils/personal_records.dart';
import '../l10n/app_locale.dart';

class ProgressProvider extends ChangeNotifier {
  final WorkoutRepository _workoutRepository = WorkoutRepository();
  final WeightRepository _weightRepository = WeightRepository();
  
  // Chart data
  List<Map<String, dynamic>> _exerciseProgressData = [];
  List<Map<String, dynamic>> _weightProgressData = [];
  double? _weeklyWeightChange;

  // Streak / frequency heatmap data — deliberately independent of the
  // date-range filter below: always a fixed trailing window, not coupled
  // to whatever range the Progress tabs have selected.
  List<DateTime> _workoutDates = [];

  /// Replaces the old streak counters. See [Achievement] for why.
  int _workoutsThisWeek = 0;
  List<Achievement> _achievements = const [];
  
  // Filters
  DateTime? _startDate;
  DateTime? _endDate;
  int? _selectedExerciseId;
  LoadType _exerciseLoadType = LoadType.external;
  bool _exerciseHasBodyWeight = false;

  bool _isExerciseLoading = false;
  bool _isWeightLoading = false;

  int? _loadedExerciseId;
  Map<String, dynamic>? _exerciseRecords;
  List<RepMax> _exerciseRepMaxes = const [];
  bool _weightLoaded = false;

  /// The latest load of each chart. A slower, older one (another exercise or
  /// range picked meanwhile) must not overwrite it.
  int _exerciseLoad = 0;
  int _weightLoad = 0;

  // A failed query used to be indistinguishable from "no data": both loaders
  // caught, debugPrint'ed and left the list empty, so the UI showed its
  // friendly "No Progress Data" state for what was actually a broken read.
  String? _exerciseError;
  String? _weightError;
  
  // Getters
  List<Map<String, dynamic>> get exerciseProgressData => _exerciseProgressData;
  /// Each with its 'trend': the weight without the daily ups and downs.
  List<Map<String, dynamic>> get weightProgressData => _weightProgressData;

  /// The kg gained or lost a week lately; null with too few weigh-ins.
  double? get weeklyWeightChange => _weeklyWeightChange;
  List<DateTime> get workoutDates => _workoutDates;
  int get workoutsThisWeek => _workoutsThisWeek;
  List<Achievement> get achievements => _achievements;
  DateTime? get startDate => _startDate;
  DateTime? get endDate => _endDate;
  int? get selectedExerciseId => _selectedExerciseId;

  /// What [exerciseProgressData]'s weights mean (plan 5): for a bodyweight
  /// lift 'maxWeight' is the most added, for an assisted one the least
  /// assistance; e1RM and volume are on body weight ± that.
  LoadType get exerciseLoadType => _exerciseLoadType;

  /// Whether a body weight was known for the bodyweight lift's sessions,
  /// i.e. whether its volume and e1RM could be counted.
  bool get exerciseHasBodyWeight => _exerciseHasBodyWeight;
  /// The exercise [exerciseProgressData] is of, null before the first load.
  /// While it is loaded again, the figures from before stay.
  int? get loadedExerciseId => _loadedExerciseId;

  /// The all-time bests of [loadedExerciseId], whatever the date range. They
  /// come with [exerciseProgressData]: a card of its own a moment later would
  /// push the chart down.
  Map<String, dynamic>? get exerciseRecords => _exerciseRecords;
  List<RepMax> get exerciseRepMaxes => _exerciseRepMaxes;

  /// Whether [weightProgressData] has been read at all.
  bool get weightLoaded => _weightLoaded;

  bool get isExerciseLoading => _isExerciseLoading;
  bool get isWeightLoading => _isWeightLoading;
  String? get exerciseError => _exerciseError;
  String? get weightError => _weightError;

  // Date range management
  void setDateRange(DateTime? start, DateTime? end) {
    _startDate = start;
    _endDate = end;
    notifyListeners();
  }

  void setSelectedExercise(int? exerciseId) {
    _selectedExerciseId = exerciseId;
    notifyListeners();
  }

  // Load exercise progress data
  Future<void> loadExerciseProgress(int exerciseId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final load = ++_exerciseLoad;
    _isExerciseLoading = true;
    _selectedExerciseId = exerciseId;
    _exerciseError = null;
    notifyListeners();
    
    try {
      final exercise = await ExerciseRepository().getExerciseById(exerciseId);
      final loadType = exercise?.loadType ?? LoadType.external;
      final bothSides = exercise?.repsBothSides ?? false;
      final external = loadType == LoadType.external;
      final (rawData, records, repMaxes, weighIns, profile) = await (
        _workoutRepository.getExerciseProgressData(
          exerciseId,
          startDate: startDate ?? _startDate,
          endDate: endDate ?? _endDate,
        ),
        getPersonalRecords(exerciseId, type: loadType),
        getRepMaxes(exerciseId, loadType),
        external
            ? Future.value(const <WeightEntry>[])
            : _weightRepository.getAllWeightEntries(),
        external
            ? Future<UserProfile?>.value()
            : _weightRepository.getUserProfile(),
      ).wait;
      if (load != _exerciseLoad) return;
      final bodyWeights = [for (final e in weighIns) (date: e.date, kg: e.weight)];
      // With no weigh-in to go by, the profile's body weight, as the coach
      // uses (P2-M3, D8).
      final profileKg = profile?.currentWeight;
      _exerciseRecords = records;
      _exerciseRepMaxes = repMaxes;
      _exerciseLoadType = loadType;
      _exerciseHasBodyWeight = false;

      // Process data for charts - group by workout date and calculate max weight/volume
      final Map<String, List<Map<String, dynamic>>> groupedData = {};
      
      for (final entry in rawData) {
        final date = entry['workoutDate'] as String;
        final dateKey = DateTime.parse(date).toIso8601String().split('T')[0]; // Date only
        
        groupedData.putIfAbsent(dateKey, () => []).add(entry);
      }

      _exerciseProgressData = [];
      
      groupedData.forEach((dateKey, sets) {
        if (loadType != LoadType.external) {
          final day = _bodyLoadDay(
              dateKey, sets, loadType, bodyWeights, bothSides, profileKg);
          if (day != null) _exerciseProgressData.add(day);
          return;
        }
        double maxWeight = 0;
        double totalVolume = 0;
        int totalReps = 0;
        // Working sets only (P2-M3, N6), like every other set count.
        final totalSets = sets
            .where((s) => isCountedSet(s['isWarmup'], s['continuesSet']))
            .length;
        String? maxWeightNote;

        // Tracks whether any non-warm-up set that day actually carried a
        // weight. A time-based exercise, or crunches, has weight NULL on
        // every set, and coercing those to 0 charted a flat line along the
        // axis that looked like real data. Without one the day has no top
        // set, and without reps either there is nothing to chart.
        var hasWeightedSet = false;
        // Best Epley estimate of the day. Null when no set qualifies — a
        // 20-rep set has no meaningful 1RM estimate, see estimateOneRepMax.
        double? maxEstimated1RM;

        for (final set in sets) {
          final weight = (set['weight'] as num?)?.toDouble();
          final reps = (set['reps'] as int?) ?? 0;
          final note = (set['notes'] as String?)?.trim();

          if (!isWorkingSet(set['isWarmup'])) continue;
          totalReps += reps;
          if (weight == null) continue;

          hasWeightedSet = true;
          if (weight > maxWeight) {
            maxWeight = weight;
            maxWeightNote = (note != null && note.isNotEmpty) ? note : null;
          }
          totalVolume += setVolume(LoadType.external, weight, reps);

          final estimate = estimateOneRepMax(
              weight, repsPerSide(reps, bothSides: bothSides));
          if (estimate != null &&
              (maxEstimated1RM == null || estimate > maxEstimated1RM)) {
            maxEstimated1RM = estimate;
          }
        }

        if (!hasWeightedSet && totalReps == 0) return;

        // Collect every note recorded that day so they remain readable from
        // the chart even when they belong to a non-max-weight set.
        final allNotes = sets
            .map((set) => (set['notes'] as String?)?.trim())
            .where((note) => note != null && note.isNotEmpty)
            .cast<String>()
            .toList();

        _exerciseProgressData.add({
          'date': DateTime.parse(dateKey),
          // The session behind this point, so the Recent Sessions list can
          // open it. A day with two workouts collapses into one point; the
          // last one logged is the one this opens.
          'workoutId': (sets.last['workoutId'] as num?)?.toInt(),
          'maxWeight': hasWeightedSet ? maxWeight : null,
          'estimated1RM': maxEstimated1RM,
          'totalVolume': totalVolume,
          'totalReps': totalReps,
          'totalSets': totalSets,
          'avgWeight': totalReps > 0 ? totalVolume / totalReps : 0,
          'note': maxWeightNote,
          'notes': allNotes,
        });
      });

      // Sort by date
      _exerciseProgressData.sort((a, b) => 
          (a['date'] as DateTime).compareTo(b['date'] as DateTime));
      _loadedExerciseId = exerciseId;
      
    } catch (e) {
      debugPrint('Error loading exercise progress: $e');
      if (load != _exerciseLoad) return;
      _exerciseProgressData = [];
      _loadedExerciseId = null;
      _exerciseError = AppLocale.l10n.progressExerciseLoadError;
    } finally {
      if (load == _exerciseLoad) {
        _isExerciseLoading = false;
        notifyListeners();
      }
    }
  }

  // Load weight progress data
  Future<void> loadWeightProgress({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final load = ++_weightLoad;
    _isWeightLoading = true;
    _weightError = null;
    notifyListeners();
    
    try {
      // No 365-day fallback. clearDateRange() nulls both dates to mean "all
      // time", and substituting a year here quietly capped it — so "All Time"
      // hid older entries on this tab while the exercise tab, which has no
      // such fallback, showed everything.
      // From the first one, whatever the range: the trend carries over from
      // what came before it.
      final entries = await _weightRepository.getWeightEntriesByDateRange(
        null,
        endDate ?? _endDate,
      );
      if (load != _weightLoad) return;

      final smooth = weightTrend(dailyWeights(entries));
      final trend = {for (final each in smooth) each.day: each.kg};
      _weeklyWeightChange =
          weeklyRate(smooth, today: epochDay(DateTime.now()));
      final start = startDate ?? _startDate;
      _weightProgressData = [
        for (final entry in entries)
          if (start == null || !entry.date.isBefore(start))
            {
              'date': entry.date,
              'weight': entry.weight,
              'trend': trend[epochDay(entry.date)],
              'notes': entry.notes,
            },
      ];
      
      // Sort by date (should already be sorted, but just in case)
      _weightProgressData.sort((a, b) => 
          (a['date'] as DateTime).compareTo(b['date'] as DateTime));
      _weightLoaded = true;
      
    } catch (e) {
      debugPrint('Error loading weight progress: $e');
      if (load != _weightLoad) return;
      _weightProgressData = [];
      _weightLoaded = false;
      _weightError = AppLocale.l10n.progressWeightLoadError;
    } finally {
      if (load == _weightLoad) {
        _isWeightLoading = false;
        notifyListeners();
      }
    }
  }

  /// Completed workouts since Monday of the current week, for the goal ring.
  Future<int> _readThisWeekWorkoutCount() {
    final weekStart = startOfWeek(DateTime.now());
    return _workoutRepository.countCompletedWorkouts(
      start: weekStart,
      end: addDays(weekStart, 7),
    );
  }

  /// Recent personal records plus the most recent workout-count milestone,
  /// newest first.
  Future<List<Achievement>> _readAchievements({int limit = 3}) async {
    final records =
        await _workoutRepository.getRecentPersonalRecords(limit: limit);
    final achievements = <Achievement>[
      for (final row in records)
        recordOf(row),
    ];

    final milestone = await _loadLatestMilestone();
    if (milestone != null) achievements.add(milestone);

    achievements.sort((a, b) => b.date.compareTo(a.date));
    return achievements.take(limit).toList();
  }

  /// A row of `getRecentPersonalRecords`.
  static Achievement recordOf(Map<String, dynamic> row) => Achievement(
        kind: AchievementKind.personalRecord,
        title: (row['exerciseName'] as String?) ??
            AppLocale.l10n.commonDeletedExercise,
        date: DateTime.parse(row['timestamp'] as String),
        weightKg: (row['weight'] as num?)?.toDouble(),
        loadType: LoadType.fromStored(row['loadType']),
        reps: (row['reps'] as num?)?.toInt(),
        exerciseId: (row['exerciseId'] as num?)?.toInt(),
      );

  /// The highest round workout total the user has passed, dated to the
  /// workout that crossed it. Null before the first milestone.
  Future<Achievement?> _loadLatestMilestone() async {
    const milestones = [10, 25, 50, 100, 150, 200, 250, 300, 400, 500, 750, 1000];
    final total = await _workoutRepository.countCompletedWorkouts();
    final passed = milestones.where((m) => m <= total);
    if (passed.isEmpty) return null;

    final latest = passed.last;
    final date = await _workoutRepository.getNthWorkoutDate(latest);
    if (date == null) return null;

    return Achievement(
      kind: AchievementKind.milestone,
      title: '$latest workouts',
      detail: 'logged since you started',
      date: date,
      workouts: latest,
    );
  }

  /// The exercise's best weight at 1/3/5/8/10/12+ reps, all-time. Empty on
  /// error — the card simply doesn't show.
  Future<List<RepMax>> getRepMaxes(int exerciseId, LoadType type) async {
    try {
      return await _repMaxesFor(exerciseId, type);
    } catch (e) {
      debugPrint('Error loading rep maxes: $e');
      return const [];
    }
  }

  /// One day of a bodyweight or assisted lift for the chart: 'maxWeight'
  /// is the best logged number (most added, least assistance), e1RM and
  /// volume are on that day's body weight ± the logged weight, and null /
  /// 0 when no body weight is known.
  Map<String, dynamic>? _bodyLoadDay(
    String dateKey,
    List<Map<String, dynamic>> sets,
    LoadType loadType,
    List<BodyWeightEntry> bodyWeights,
    bool bothSides,
    double? profileKg,
  ) {
    final date = DateTime.parse(dateKey);
    final bw =
        BodyLoad.bodyWeightAt(date, bodyWeights, fallbackKg: profileKg);
    final assisted = loadType == LoadType.assisted;
    double? top;
    String? topNote;
    double volume = 0;
    var reps = 0;
    double? best1RM;
    for (final set in sets) {
      if (!isWorkingSet(set['isWarmup'])) continue;
      var weight = (set['weight'] as num?)?.toDouble();
      if (weight == null) continue;
      weight = addedLoad(loadType, weight);
      final r = (set['reps'] as int?) ?? 0;
      if (top == null || (assisted ? weight < top : weight > top)) {
        top = weight;
        final note = (set['notes'] as String?)?.trim();
        topNote = (note != null && note.isNotEmpty) ? note : null;
      }
      reps += r;
      if (bw != null) {
        final effective = effectiveLoad(loadType, bw, weight);
        volume += effective * r;
        final estimate =
            estimateOneRepMax(effective, repsPerSide(r, bothSides: bothSides));
        if (estimate != null && (best1RM == null || estimate > best1RM)) {
          best1RM = estimate;
        }
      }
    }
    if (top == null) return null;
    if (bw != null) _exerciseHasBodyWeight = true;
    return {
      'date': date,
      'workoutId': (sets.last['workoutId'] as num?)?.toInt(),
      'maxWeight': top,
      'estimated1RM': best1RM,
      'totalVolume': volume,
      'totalReps': reps,
      'totalSets': sets
          .where((s) => isCountedSet(s['isWarmup'], s['continuesSet']))
          .length,
      'avgWeight': reps > 0 ? volume / reps : 0,
      'note': topNote,
      'notes': [
        for (final set in sets)
          if (((set['notes'] as String?)?.trim() ?? '').isNotEmpty)
            (set['notes'] as String).trim(),
      ],
    };
  }

  /// [computeRepMaxes] in the exercise's own terms: added weight for a
  /// bodyweight lift (placeholders as none), least assistance for an
  /// assisted one.
  Future<List<RepMax>> _repMaxesFor(int exerciseId, LoadType type) async {
    final sets = await _workoutRepository.getRepMaxSets(exerciseId);
    switch (type) {
      case LoadType.external:
        return computeRepMaxes(sets);
      case LoadType.bodyweight:
        return computeRepMaxes([
          for (final s in sets)
            (weight: recordWeight(type, s.weight), reps: s.reps, date: s.date),
        ]);
      case LoadType.assisted:
        // Least assistance = the heaviest of the negated weights.
        return [
          for (final m in computeRepMaxes([
            for (final s in sets)
              (weight: recordWeight(type, s.weight), reps: s.reps, date: s.date),
          ]))
            RepMax(reps: m.reps, weightKg: -m.weightKg, date: m.date),
        ];
    }
  }

  // Get personal records for an exercise
  Future<Map<String, dynamic>?> getPersonalRecords(
    int exerciseId, {
    LoadType type = LoadType.external,
  }) async {
    try {
      return await _workoutRepository.getExercisePersonalRecords(
        exerciseId,
        type: type,
      );
    } catch (e) {
      debugPrint('Error loading personal records: $e');
      return null;
    }
  }

  // Calculate trends
  Map<String, dynamic> calculateWeightTrend() {
    if (_weightProgressData.length < 2) {
      return {'trend': 'insufficient_data'};
    }

    final first = _weightProgressData.first;
    final last = _weightProgressData.last;
    
    // Of the trend: the first and the last weigh-in alone can be a kilo off
    // each.
    final startWeight = first['trend'] as double;
    final endWeight = last['trend'] as double;
    final change = endWeight - startWeight;
    final changePercent = startWeight > 0 ? (change / startWeight) * 100 : 0.0;
    
    String trend;
    if (change > 0.5) {
      trend = 'increasing';
    } else if (change < -0.5) {
      trend = 'decreasing';
    } else {
      trend = 'stable';
    }

    return {
      'trend': trend,
      'change': change,
      'changePercent': changePercent,
      'startWeight': startWeight,
      'endWeight': endWeight,
      'startDate': first['date'],
      'endDate': last['date'],
    };
  }

  /// One workout by id, for opening a chart point's session.
  Future<WorkoutSession?> getWorkoutById(int id) async {
    try {
      return await _workoutRepository.getWorkoutById(id);
    } catch (e) {
      debugPrint('Error loading workout $id: $e');
      return null;
    }
  }

  /// The exercise the user most recently logged a set for, for defaulting the
  /// Progress tab's selector. Null when nothing has been logged.
  Future<int?> getMostRecentlyTrainedExerciseId() async {
    try {
      return await _workoutRepository.getMostRecentlyTrainedExerciseId();
    } catch (e) {
      debugPrint('Error finding most recently trained exercise: $e');
      return null;
    }
  }

  // Predefined date ranges
  void setLast30Days() {
    setDateRange(addDays(DateTime.now(), -30), null);
  }

  void setLast90Days() {
    setDateRange(addDays(DateTime.now(), -90), null);
  }

  void setLast6Months() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month - 6, now.day);
    setDateRange(start, null);
  }

  void setLastYear() {
    final now = DateTime.now();
    final start = DateTime(now.year - 1, now.month, now.day);
    setDateRange(start, null);
  }

  void clearDateRange() {
    _startDate = null;
    _endDate = null;
    notifyListeners();
  }

  // Load all progress data
  Future<void> loadAllProgressData({int? exerciseId}) async {
    await Future.wait([
      if (exerciseId != null) loadExerciseProgress(exerciseId),
      loadWeightProgress(),
      // The heatmap data used to be loaded only from the two widgets that
      // display it, and refreshed only because switching nav tabs happens to
      // remount the dashboard. Loading it here means it is correct on first
      // paint and can be refreshed explicitly after a workout completes.
      loadHeatmapData(),
    ]);
  }

  /// After finished workouts were edited, moved or deleted: the figures again,
  /// of the same exercise.
  Future<void> reload() => loadAllProgressData(exerciseId: _selectedExerciseId);

  /// After a weigh-in changed: the body weight is also part of what is lifted
  /// on a bodyweight or assisted exercise.
  Future<void> reloadBodyWeight() => Future.wait([
        loadWeightProgress(),
        if (_selectedExerciseId case final id?
            when _exerciseLoadType != LoadType.external)
          loadExerciseProgress(id),
      ]);

  /// Everything the heatmap card shows: the day grid, this week's progress
  /// toward the goal, and the achievements feed. Always a fixed trailing
  /// window, deliberately independent of the Progress tabs' date filter.
  Future<void> loadHeatmapData() => _loadHeatmap(null);

  /// [loadHeatmapData] for a widget that has just come up: nothing to do when
  /// neither the finished workouts ([history]) nor the exercises ([library],
  /// for their names) nor the day changed since the last time.
  Future<void> ensureHeatmapData({
    required int history,
    required Object library,
  }) async {
    final of = (epochDay(DateTime.now()), history, library);
    if (of != _heatmapOf) await _loadHeatmap(of);
  }

  /// What was loaded last was loaded for these ([ensureHeatmapData]).
  void heatmapIsOf({required int history, required Object library}) {
    if (_heatmapWhole) {
      _heatmapOf = (epochDay(DateTime.now()), history, library);
    }
  }

  (int, int, Object)? _heatmapOf;

  /// Whether the last load found everything it looked for.
  bool _heatmapWhole = false;
  int _heatmapLoad = 0;
  Future<void>? _heatmapLoading;

  Future<void> _loadHeatmap((int, int, Object)? of) =>
      _heatmapLoading = _readHeatmap(of, ++_heatmapLoad);

  Future<void> _readHeatmap((int, int, Object)? of, int load) async {
    _heatmapOf = null;
    var whole = true;
    Future<T?> read<T>(String what, Future<T> Function() from) async {
      try {
        return await from();
      } catch (e) {
        debugPrint('Error loading $what: $e');
        whole = false;
        return null;
      }
    }

    final (dates, thisWeek, achievements) = await (
      read(
        'the workout dates',
        () => _workoutRepository.getWorkoutDates(
          start: addDays(DateTime.now(), -365),
        ),
      ),
      read("this week's workouts", _readThisWeekWorkoutCount),
      read('the achievements', _readAchievements),
    ).wait;
    // Whoever waits for this one wants the figures of now.
    if (load != _heatmapLoad) return _heatmapLoading;
    // Together: one by one they built the card three times.
    _workoutDates = dates ?? _workoutDates;
    _workoutsThisWeek = thisWeek ?? _workoutsThisWeek;
    _achievements = achievements ?? _achievements;
    _heatmapWhole = whole;
    if (whole) _heatmapOf = of;
    notifyListeners();
  }

  /// [savedDateRange] is the [ProgressDateRange] name the user last chose, or
  /// null on a first run. Applied before anything loads so the first paint
  /// already shows the right window.
  Future<void> initialize({String? savedDateRange}) async {
    // After a restore the id may name another exercise; the tab picks again.
    _exerciseLoad++;
    _isExerciseLoading = false;
    _selectedExerciseId = null;
    _loadedExerciseId = null;
    _exerciseProgressData = [];
    final range = ProgressDateRange.fromName(savedDateRange);
    range.applyTo(this);
    await loadAllProgressData();
  }
}