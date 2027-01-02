import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/workout_session.dart';
import '../models/exercise_set.dart';
import '../models/workout_exercise_group.dart';
import '../models/workout_template.dart';
import '../services/active_outline_store.dart';
import '../services/workout_repository.dart';
import '../services/exercise_repository.dart';
import '../services/workout_template_repository.dart';
import '../utils/template_from_workout.dart';

/// Snapshot returned by [WorkoutProvider.swapExercise] so Undo can restore
/// the replaced exercise, its superset position/anchor, selection, and
/// template-origin mapping (plan 13, A1).
class SwappedExercise {
  const SwappedExercise({
    required this.workoutId,
    required this.oldExerciseId,
    required this.newExerciseId,
    required this.previousSwappedFrom,
    required this.previousSelectedExerciseId,
  });

  final int workoutId;
  final int oldExerciseId;
  final int newExerciseId;
  final int? previousSwappedFrom;
  final int? previousSelectedExerciseId;
}

class WorkoutProvider extends ChangeNotifier {
  WorkoutProvider({ActiveOutlineStore? outlineStore})
      : _outlineStore = outlineStore ?? ActiveOutlineStore();

  final WorkoutRepository _repository = WorkoutRepository();
  final ExerciseRepository _exerciseRepository = ExerciseRepository();
  final WorkoutTemplateRepository _templateRepository = WorkoutTemplateRepository();
  final ActiveOutlineStore _outlineStore;

  // Active workout state
  WorkoutSession? _activeWorkout;
  List<ExerciseSet> _currentSets = [];
  List<int> _currentWorkoutExercises = []; // Track exercises in current workout
  DateTime? _workoutStartTime;

  /// exerciseId -> groupId (the anchor exerciseId of that superset/circuit).
  /// An exercise absent from this map is standalone. Mirrors this workout's
  /// `workout_exercise_groups` rows.
  final Map<int, int> _exerciseGroupIds = {};

  /// exerciseId -> groupOrder: this exercise's 0-based position within its
  /// group. Only meaningful for exercises present in [_exerciseGroupIds].
  final Map<int, int> _exerciseGroupOrders = {};

  /// currentExerciseId -> original template exerciseId replaced via
  /// [swapExercise] (plan 13, A1). Persisted inside [ActiveOutline].
  final Map<int, int> _swappedFrom = {};

  // Which exercise the set-input form targets. Lives here rather than in
  // WorkoutScreen's State so it survives the AnimatedSwitcher unmounting the
  // Workout tab on every nav-bar switch — see selectExercise().
  int? _selectedExerciseId;
  
  // Workout history: the newest few, for the home screen. The History screen
  // pages through all of it with [searchHistory].
  static const _historyLimit = 20;
  List<WorkoutSession> _workoutHistory = [];
  final Map<int, List<ExerciseSet>> _workoutSets = {};
  int _historyVersion = 0;

  // Workout templates
  List<WorkoutTemplate> _templates = [];

  bool _isLoading = false;

  // Getters
  WorkoutSession? get activeWorkout => _activeWorkout;

  /// The active workout is being logged after the fact (plan 3, H3): no
  /// rest timer or check-in, sets stamped from [backfillStart], and the
  /// coach plans as of that date.
  bool get isBackfill => _backfillStart != null;
  DateTime? get backfillStart => _backfillStart;
  DateTime? _backfillStart;

  /// Remembers which active workout is a backfill across restarts (there is
  /// no column for it, and a workout dated in the past is not enough).
  static const backfillKey = 'backfill_workout_id';
  List<ExerciseSet> get currentSets => _currentSets;

  /// The set logged last, while it can still be taken back ([undoLastSet]);
  /// null once it is gone or its workout is over. Not stored: after a
  /// restart there is only the normal delete.
  ExerciseSet? get undoableSet => _lastLoggedSetId == null
      ? null
      : _currentSets.where((set) => set.id == _lastLoggedSetId).firstOrNull;
  int? _lastLoggedSetId;
  DateTime? get workoutStartTime => _workoutStartTime;
  List<WorkoutSession> get workoutHistory => _workoutHistory;

  /// Goes up with every change to a finished workout, including one older
  /// than [workoutHistory] reaches. Logging into the active workout leaves
  /// it alone, so listeners can tell the two apart.
  int get historyVersion => _historyVersion;
  /// Replaced, never edited in place, so a widget can listen for it alone.
  List<WorkoutTemplate> get templates => _templates;
  bool get isLoading => _isLoading;
  bool get hasActiveWorkout => _activeWorkout != null;
  int? get selectedExerciseId => _selectedExerciseId;
  Map<int, int> get swappedFrom => Map<int, int>.unmodifiable(_swappedFrom);
  
  Duration? get currentWorkoutDuration {
    if (_workoutStartTime == null) return null;
    return _sinceStart();
  }

  /// Time since the active workout began; zero, never negative, when the
  /// phone's clock has been set back meanwhile.
  Duration _sinceStart() {
    final elapsed = DateTime.now().difference(_workoutStartTime!);
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  // Load data
  Future<void> loadWorkoutHistory() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      _workoutHistory = await _repository.getAllWorkouts(limit: _historyLimit);

      // Load sets for all workouts in one query instead of one per workout.
      final workoutIds =
          _workoutHistory.map((workout) => workout.id).whereType<int>().toList();
      final sets = await _repository.getSetsByWorkouts(workoutIds);
      final setsByWorkout = <int, List<ExerciseSet>>{};
      for (final set in sets) {
        setsByWorkout.putIfAbsent(set.workoutSessionId, () => []).add(set);
      }
      _workoutSets.clear();
      for (final workoutId in workoutIds) {
        _workoutSets[workoutId] = setsByWorkout[workoutId] ?? [];
      }
    } catch (e) {
      debugPrint('Error loading workout history: $e');
    } finally {
      _historyVersion++;
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Drops the in-memory active workout before a wholesale reload (restore,
  /// clear or undo) so [loadActiveWorkout] rebuilds from the new database
  /// rather than keeping pre-restore exercises when id and date coincide.
  void forgetInMemoryActive() {
    _activeWorkout = null;
    _currentWorkoutExercises = [];
    _swappedFrom.clear();
  }

  Future<void> loadActiveWorkout() async {
    try {
      final running = _activeWorkout;
      final runningExercises = _currentWorkoutExercises;
      final runningSwappedFrom = Map<int, int>.of(_swappedFrom);
      _activeWorkout = await _repository.getActiveWorkout();
      _exerciseGroupIds.clear();
      _exerciseGroupOrders.clear();
      _swappedFrom.clear();

      _backfillStart = null;
      // The database may be another one now, with another set by that id.
      _lastLoggedSetId = null;
      final storedOutline = await _outlineStore.read();
      if (_activeWorkout != null) {
        if (await _storedBackfillId() == _activeWorkout!.id) {
          _backfillStart = _activeWorkout!.date;
        }
        _currentSets = await _repository.getSetsByWorkout(_activeWorkout!.id!);
        _workoutStartTime = _activeWorkout!.date;

        Set<int>? cachedActiveLibrary;
        Future<Set<int>> activeLibrary() async => cachedActiveLibrary ??= {
              for (final e in await _exerciseRepository.getAllExercises())
                if (e.id != null && !e.isArchived) e.id!,
            };

        final hasFittingOutline =
            storedOutline != null && storedOutline.fits(_activeWorkout!);
        if (hasFittingOutline) {
          await _restoreFromOutline(storedOutline, activeLibrary);
        } else {
          if (storedOutline != null) {
            await _outlineStore.clear();
          }
          // The date too: a restored database can reuse the id.
          if (running != null &&
              running.id == _activeWorkout!.id &&
              running.date == _activeWorkout!.date) {
            await _keepExercises(runningExercises, await activeLibrary());
            final keptSet = _currentWorkoutExercises.toSet();
            _swappedFrom.addEntries(
              runningSwappedFrom.entries
                  .where((e) => keptSet.contains(e.key) && e.key != e.value),
            );
          } else {
            // Rebuild exercise list from sets, in the order each exercise was
            // first added to this workout — not getSetsByWorkout's storage order.
            _currentWorkoutExercises = _orderedExerciseIds(_currentSets);
            await _restoreTemplateExercises(activeLibrary);
          }
        }

        final groups =
            await _repository.getWorkoutExerciseGroups(_activeWorkout!.id!);
        // A member deleted or archived meanwhile goes, unless it has sets, and
        // a superset of one is none.
        final activeIds = groups.isNotEmpty ? await activeLibrary() : const <int>{};
        final loggedIds = _orderedExerciseIds(_currentSets).toSet();
        final byGroup = <int, List<WorkoutExerciseGroup>>{};
        final staleGroupExercises = <int>[];
        for (final group in groups) {
          if (loggedIds.contains(group.exerciseId) ||
              activeIds.contains(group.exerciseId)) {
            byGroup.putIfAbsent(group.groupId, () => []).add(group);
          } else {
            staleGroupExercises.add(group.exerciseId);
          }
        }
        for (final entry in byGroup.entries) {
          if (entry.value.length < 2) {
            for (final single in entry.value) {
              staleGroupExercises.add(single.exerciseId);
            }
            continue;
          }
          for (final group in entry.value) {
            _exerciseGroupIds[group.exerciseId] = group.groupId;
            _exerciseGroupOrders[group.exerciseId] = group.groupOrder;
          }
        }
        for (final staleId in staleGroupExercises) {
          await _repository.deleteWorkoutExerciseGroup(
            _activeWorkout!.id!,
            staleId,
          );
        }

        // Ensure every surviving group has all members present and contiguous
        // in groupOrder (recovering a zero-set grouped exercise when there was
        // no outline or the outline missed a group edit before a kill).
        for (final groupId in _exerciseGroupIds.values.toSet()) {
          if (!_isGroupContiguous(_membersOfGroup(groupId))) {
            _makeGroupContiguous(groupId);
          }
        }

        if (_selectedExerciseId != null &&
            !_currentWorkoutExercises.contains(_selectedExerciseId)) {
          _selectedExerciseId = null;
        }

        if (hasFittingOutline &&
            (!listEquals(_currentWorkoutExercises, storedOutline.exerciseIds) ||
                !mapEquals(_swappedFrom, storedOutline.swappedFrom))) {
          await _saveOutline();
        }
      } else {
        // A restore or a clear can take the active workout away: nothing
        // of it may linger for code that doesn't check hasActiveWorkout.
        _currentSets = [];
        _currentWorkoutExercises = [];
        _swappedFrom.clear();
        _workoutStartTime = null;
        _selectedExerciseId = null;
        if (storedOutline != null) {
          await _outlineStore.clear();
        }
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error loading active workout: $e');
    }
  }

  /// Restores [_currentWorkoutExercises] from a fitting [outline] (plan 13,
  /// A0): keeps its exact order, drops archived or deleted exercises that have
  /// no sets, and inserts any logged exercise the outline missed at its
  /// chronological place by earliest set timestamp.
  Future<void> _restoreFromOutline(
    ActiveOutline outline,
    Future<Set<int>> Function() activeLibrary,
  ) async {
    final earliestSet = <int, ExerciseSet>{};
    final sortedSets = [..._currentSets]..sort(ExerciseSet.byTimeLogged);
    for (final set in sortedSets) {
      earliestSet.putIfAbsent(set.exerciseId, () => set);
    }

    final library = outline.exerciseIds.isEmpty
        ? const <int>{}
        : await activeLibrary();
    final restored = <int>[
      for (final id in outline.exerciseIds)
        if (earliestSet.containsKey(id) || library.contains(id)) id,
    ];

    for (final entry in earliestSet.entries) {
      final id = entry.key;
      if (restored.contains(id)) continue;
      final set = entry.value;
      final insertAt = restored.indexWhere((existingId) {
        final existingSet = earliestSet[existingId];
        return existingSet != null &&
            ExerciseSet.byTimeLogged(set, existingSet) < 0;
      });
      if (insertAt == -1) {
        restored.add(id);
      } else {
        restored.insert(insertAt, id);
      }
    }

    _currentWorkoutExercises = restored;
    final restoredSet = restored.toSet();
    _swappedFrom
      ..clear()
      ..addEntries(
        outline.swappedFrom.entries
            .where((e) => restoredSet.contains(e.key) && e.key != e.value),
      );
  }

  /// The same workout is still running: its list holds, with the exercises
  /// that have no set yet, which the database knows nothing about. Those
  /// deleted or archived meanwhile go; one that gained sets (a merge) joins.
  Future<void> _keepExercises(List<int> exerciseIds, Set<int> library) async {
    final logged = _orderedExerciseIds(_currentSets);
    _currentWorkoutExercises = [
      for (final id in exerciseIds)
        if (logged.contains(id) || library.contains(id)) id,
      for (final id in logged)
        if (!exerciseIds.contains(id)) id,
    ];
  }

  /// A workout started from a template (plan 4) gets back, on reload, the
  /// template's exercises that have no set yet: they have no footprint in
  /// the sets the list is rebuilt from. Each goes after the template
  /// exercise before it, so the template's order holds; exercises added on
  /// the day stay where they were. Deleted exercises are left out.
  Future<void> _restoreTemplateExercises(
    Future<Set<int>> Function() activeLibrary,
  ) async {
    final templateId = _activeWorkout?.templateId;
    if (templateId == null) return;
    final template = await _templateRepository.getTemplateById(templateId);
    if (template == null) return;
    final library = await activeLibrary();
    var insertAt = 0;
    for (final id in template.exerciseIds) {
      final index = _currentWorkoutExercises.indexOf(id);
      if (index >= 0) {
        insertAt = index + 1;
      } else if (library.contains(id)) {
        _currentWorkoutExercises.insert(insertAt++, id);
      }
    }
  }

  static Future<int?> _storedBackfillId() async {
    try {
      return (await SharedPreferences.getInstance()).getInt(backfillKey);
    } catch (_) {
      return null; // No preferences (some tests): never a backfill.
    }
  }

  static Future<void> _storeBackfillId(int? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(backfillKey);
    } else {
      await prefs.setInt(backfillKey, id);
    }
  }

  /// Starts logging a workout that happened at [start] (plan 3, H3).
  Future<void> startBackfill(DateTime start) =>
      _starting(() => _startWorkout(at: start, backfill: true));

  /// When a set logged now is stamped: now, or in a backfill two minutes
  /// after the latest set so far (one minute after the start for the
  /// first), so the sets keep their order and land on the chosen day.
  /// Never after now: a backfill that started recently runs out of
  /// minutes, and its last sets then sit a millisecond apart, still in order.
  DateTime _setTimestamp() {
    final now = DateTime.now();
    final start = _backfillStart;
    if (start == null) return now;
    var latest = start.subtract(const Duration(minutes: 1));
    for (final set in _currentSets) {
      if (set.timestamp.isAfter(latest)) latest = set.timestamp;
    }
    final next = latest.add(const Duration(minutes: 2));
    if (!next.isAfter(now)) return next;
    return latest.isBefore(now) ? now : latest.add(const Duration(milliseconds: 1));
  }

  // Workout management

  /// A workout is being started: from the tap until it is there with its
  /// exercises.
  bool get isStarting => _isStarting;
  bool _isStarting = false;

  /// Every way to start one goes through here. Until the first is written
  /// there is no active workout to see, so a second tap would add another.
  Future<void> _starting(Future<void> Function() start) async {
    if (_activeWorkout != null || _isStarting) {
      throw Exception('A workout is already active');
    }
    _isStarting = true;
    try {
      await _batch(start);
    } finally {
      _isStarting = false;
    }
  }

  int _batches = 0;
  bool _changedInBatch = false;
  bool _outlineDirty = false;

  /// Tells the listeners once, at the end, of everything [work] changes: a
  /// template of six lifts would otherwise rebuild every screen 17 times.
  Future<T> _batch<T>(Future<T> Function() work) async {
    _batches++;
    try {
      return await work();
    } finally {
      _batches--;
      if (_batches == 0) {
        final shouldSave = _outlineDirty;
        _outlineDirty = false;
        if (_changedInBatch) {
          _changedInBatch = false;
          notifyListeners();
        }
        if (shouldSave) {
          await _saveOutline();
        }
      }
    }
  }

  Future<void> _saveOutline() {
    if (_batches > 0) {
      _outlineDirty = true;
      return Future<void>.value();
    }
    final workout = _activeWorkout;
    final id = workout?.id;
    if (workout == null || id == null) return Future<void>.value();
    return _outlineStore.write(ActiveOutline(
      workoutId: id,
      workoutDate: workout.date,
      exerciseIds: List<int>.of(_currentWorkoutExercises),
      swappedFrom: Map<int, int>.of(_swappedFrom),
    ));
  }

  @override
  void notifyListeners() {
    if (_batches > 0) {
      _changedInBatch = true;
      return;
    }
    super.notifyListeners();
  }

  Future<void> startWorkout({
    String? workoutName,
    int? categoryId,
    int? templateId,
  }) =>
      _starting(() => _startWorkout(
            workoutName: workoutName,
            categoryId: categoryId,
            templateId: templateId,
            at: DateTime.now(),
          ));

  Future<void> _startWorkout({
    String? workoutName,
    int? categoryId,
    int? templateId,
    required DateTime at,
    bool backfill = false,
  }) async {
    try {
      final workout = WorkoutSession(
        date: at,
        name: workoutName,
        categoryId: categoryId,
        isCompleted: false,
        templateId: templateId,
      );

      final id = await _repository.insertWorkout(workout);
      // Marked before anything sees the workout: without the marker it would
      // run a live clock from the day it is dated.
      if (backfill) {
        try {
          await _storeBackfillId(id);
        } catch (_) {
          await _repository.deleteWorkout(id);
          rethrow;
        }
      }
      _backfillStart = backfill ? at : null;
      _activeWorkout = workout.copyWith(id: id);
      _workoutStartTime = at;
      _currentSets = [];
      _currentWorkoutExercises = [];
      _exerciseGroupIds.clear();
      _exerciseGroupOrders.clear();
      _swappedFrom.clear();
      _selectedExerciseId = null;

      notifyListeners();
      await _saveOutline();
    } catch (e) {
      debugPrint('Error starting workout: $e');
      rethrow;
    }
  }

  /// Starts a new workout pre-populated with the same name/category and the
  /// same distinct exercises — in first-appearance order, not arbitrary set
  /// order — as a previously logged workout. No sets are copied; only the
  /// exercise list is seeded, and the user logs fresh sets against it.
  ///
  /// Exercises that were deleted from the exercise library since the source
  /// workout was logged are silently skipped, so the new workout never
  /// contains an exercise id that can't be resolved.
  ///
  /// Its supersets/circuits come along (a group left with one member goes
  /// standalone), and so does the template it was started from, if that
  /// still exists: rotation and planned set counts follow the repeat
  /// (audit I1).
  ///
  /// Throws if a workout is already active or [sourceWorkoutSessionId]
  /// can't be found.
  Future<void> duplicateWorkout(int sourceWorkoutSessionId) =>
      _starting(() => _duplicateWorkout(sourceWorkoutSessionId));

  Future<void> _duplicateWorkout(int sourceWorkoutSessionId) async {
    final sourceWorkout = await _repository.getWorkoutById(sourceWorkoutSessionId);
    if (sourceWorkout == null) {
      throw Exception('Source workout not found');
    }

    final sourceSets = await _repository.getSetsByWorkout(sourceWorkoutSessionId);
    final orderedExerciseIds = _orderedExerciseIds(sourceSets);

    // Drop exercises no longer in the library: archived ones (deleted after
    // they got sets), and ids whose row is gone in data from before v16.
    final existingExercises = await _exerciseRepository.getAllExercises();
    final existingIds = existingExercises
        .where((e) => !e.isArchived)
        .map((e) => e.id)
        .whereType<int>()
        .toSet();
    final validExerciseIds = orderedExerciseIds.where(existingIds.contains).toList();

    final sourceTemplateId = sourceWorkout.templateId;
    final templateId = sourceTemplateId != null &&
            await _templateRepository.getTemplateById(sourceTemplateId) != null
        ? sourceTemplateId
        : null;

    await _startWorkout(
      workoutName: sourceWorkout.name,
      categoryId: sourceWorkout.categoryId,
      templateId: templateId,
      at: DateTime.now(),
    );

    for (final exerciseId in validExerciseIds) {
      await addExerciseToWorkout(exerciseId);
    }

    final members = <int, List<WorkoutExerciseGroup>>{};
    for (final g in await _repository.getWorkoutExerciseGroups(sourceWorkoutSessionId)) {
      members.putIfAbsent(g.groupId, () => []).add(g);
    }
    for (final group in members.values) {
      group.sort((a, b) => a.groupOrder.compareTo(b.groupOrder));
      final valid = [
        for (final g in group)
          if (validExerciseIds.contains(g.exerciseId)) g.exerciseId,
      ];
      if (valid.length < 2) continue;
      await groupExercises(valid);
    }
  }

  /// [duration] is how long a backfilled workout took; a live one is timed.
  Future<void> completeWorkout({String? notes, Duration? duration}) async {
    try {
      if (_activeWorkout == null) return;

      duration ??= _workoutStartTime != null && _backfillStart == null
          ? _sinceStart()
          : null;

      // Update workout with completion status
      final completedWorkout = _activeWorkout!.copyWith(
        isCompleted: true,
        duration: duration,
        notes: notes,
      );

      await _repository.updateWorkout(completedWorkout);

      // The automatic backup used to run here, awaited, on the critical path:
      // a slow MediaStore write stalled finishing a workout, and its failures
      // were invisible. It now runs from WorkoutScreen after this returns,
      // where the user's autoBackupEnabled setting can be honoured and the
      // result recorded — see BackupService.

      await _forgetActiveWorkout();

      // Reload workout history to include the completed workout
      await loadWorkoutHistory();

      notifyListeners();
    } catch (e) {
      debugPrint('Error completing workout: $e');
      rethrow;
    }
  }

  Future<void> cancelWorkout() async {
    try {
      if (_activeWorkout == null) return;

      // Delete the workout and all its sets
      await _repository.deleteWorkout(_activeWorkout!.id!);
      final wasBackfill = isBackfill;
      await _forgetActiveWorkout();
      // Its sets sat before later workouts and could have taken their
      // records; those are theirs again now.
      if (wasBackfill) await loadWorkoutHistory();

      notifyListeners();
    } catch (e) {
      debugPrint('Error canceling workout: $e');
    }
  }

  /// Clears the active workout once the database has let go of it, and only
  /// then: if that write fails, a backfill must still be a backfill.
  Future<void> _forgetActiveWorkout() async {
    final wasBackfill = isBackfill;
    _activeWorkout = null;
    _backfillStart = null;
    _workoutStartTime = null;
    _currentSets = [];
    _currentWorkoutExercises = [];
    _exerciseGroupIds.clear();
    _exerciseGroupOrders.clear();
    _swappedFrom.clear();
    _selectedExerciseId = null;
    await _outlineStore.clear();
    if (!wasBackfill) return;
    try {
      await _storeBackfillId(null);
    } catch (e) {
      // Left behind it names a workout that is no longer active.
      debugPrint('Error clearing the backfill marker: $e');
    }
  }

  Future<void> updateWorkout(WorkoutSession workout) async {
    try {
      await _repository.updateWorkout(workout);
      
      final dateChanged = _activeWorkout?.id == workout.id &&
          _activeWorkout!.date != workout.date;
      if (_activeWorkout?.id == workout.id) {
        _activeWorkout = workout;
      } else {
        _historyVersion++;
      }
      
      // Update in history as well
      final index = _workoutHistory.indexWhere((w) => w.id == workout.id);
      if (index != -1) {
        _workoutHistory[index] = workout;
      }
      
      notifyListeners();
      if (dateChanged) await _saveOutline();
    } catch (e) {
      debugPrint('Error updating workout: $e');
      rethrow;
    }
  }

  /// Deletes a finished workout from history and returns its rows, so the
  /// caller can offer Undo with [restoreDeletedWorkout] (plan 3, H1).
  Future<WorkoutRows> deleteFromHistory(int workoutId) async {
    final rows = await _repository.deleteWorkoutKeepingRows(workoutId);
    await loadWorkoutHistory();
    return rows;
  }

  Future<void> restoreDeletedWorkout(WorkoutRows rows) async {
    await _repository.restoreWorkoutRows(rows);
    await loadWorkoutHistory();
  }

  /// Deletes a set from a finished workout in one transaction and returns its
  /// removed/changed rows so Undo can restore them with [restoreDeletedPastSet]
  /// (plan 13, A3).
  Future<DeletedPastSet> deleteSetFromHistory(int setId) async {
    final deleted = await _repository.deleteSetFromHistory(setId);
    await loadWorkoutHistory();
    return deleted;
  }

  /// Restores a past set deleted by [deleteSetFromHistory] with its original
  /// ids, set numbers, rating and superset rows, recalculating PRs and bumping
  /// [historyVersion].
  Future<void> restoreDeletedPastSet(DeletedPastSet deleted) async {
    await _repository.restoreDeletedPastSet(deleted);
    await loadWorkoutHistory();
  }

  /// What deleting [workoutId] would remove, for the confirmation.
  Future<WorkoutRows> workoutRows(int workoutId) =>
      _repository.captureWorkout(workoutId);

  /// Moves a finished workout to [date] (its sets keep their spacing) and
  /// returns it as stored now.
  Future<WorkoutSession> moveWorkout(WorkoutSession workout, DateTime date) async {
    await _repository.moveWorkout(workout.id!, date);
    await loadWorkoutHistory();
    return workout.copyWith(date: date);
  }

  // Exercise set management
  /// Logs a set and returns it, including the id and the resolved
  /// `isPersonalRecord` flag assigned at insert time.
  Future<ExerciseSet> addSet({
    required int exerciseId,
    double? weight,
    int? reps,
    Duration? duration,
    String? notes,
    bool isWarmup = false,
    int? partialReps,
    double? rpe,
    bool continuesSet = false,
  }) async {
    try {
      if (_activeWorkout == null) {
        throw Exception('No active workout');
      }

      // Checked *before* inserting — against history only, never against the
      // set being added right now. isRepPersonalRecord excludes warm-ups for
      // us, and deliberately includes the workout in progress: the second
      // heavy set of a session must beat the first, not just the last
      // completed workout.
      //
      // A warm-up set is never itself flagged as a PR, even if it happens to
      // beat everything before it — it's not a true effort max.
      //
      // Persisted on the row rather than held in screen state: the "New best"
      // marker has to survive leaving the workout, and it doubles as the
      // source for PR history and the achievements feed.
      // A backfilled set may land before sets already logged, so its
      // records are recomputed in date order after the insert instead.
      final isRecord = _backfillStart == null &&
          weight != null &&
          reps != null &&
          !isWarmup &&
          await _repository.isRepPersonalRecord(
            exerciseId,
            weight: weight,
            reps: reps,
          );

      // Calculate set number
      final existingSets = _currentSets
          .where((set) => set.exerciseId == exerciseId)
          .toList();
      final setNumber = existingSets.length + 1;

      final set = ExerciseSet(
        workoutSessionId: _activeWorkout!.id!,
        exerciseId: exerciseId,
        setNumber: setNumber,
        weight: weight,
        reps: reps,
        duration: duration,
        notes: notes,
        isWarmup: isWarmup,
        isPersonalRecord: isRecord,
        timestamp: _setTimestamp(),
        // 0 partials is "none", stored as null like every other absent value.
        partialReps: partialReps != null && partialReps > 0 ? partialReps : null,
        rpe: rpe,
        // Nothing to complete without a working set before it.
        continuesSet: continuesSet &&
            !isWarmup &&
            existingSets.any((set) => !set.isWarmup),
      );

      final id = await _repository.insertSet(set);
      var newSet = set.copyWith(id: id);
      if (_backfillStart != null) {
        final records = await _repository.recalculatePersonalRecords(exerciseId);
        newSet = newSet.copyWith(isPersonalRecord: records.contains(id));
        _applyRecordFlags(exerciseId, records);
      }
      _currentSets.add(newSet);
      _lastLoggedSetId = id;

      // Ensure exercise is in the workout exercises list
      final addedToOutline = !_currentWorkoutExercises.contains(exerciseId);
      if (addedToOutline) {
        _currentWorkoutExercises.add(exerciseId);
      }

      notifyListeners();
      if (addedToOutline) await _saveOutline();
      return newSet;
    } catch (e) {
      debugPrint('Error adding set: $e');
      rethrow;
    }
  }

  /// Logs the warm-up [sets] of [exerciseId], shown together.
  Future<void> addWarmups(
    int exerciseId,
    Iterable<({double weightKg, int reps})> sets,
  ) =>
      _batch(() async {
        for (final set in sets) {
          await addSet(
            exerciseId: exerciseId,
            weight: set.weightKg,
            reps: set.reps,
            isWarmup: true,
          );
        }
      });

  /// Saves an edited set — in the active workout or any past one — and
  /// returns it with its re-resolved `isPersonalRecord` flag.
  ///
  /// Records are recomputed for the whole exercise, not just this set:
  /// raising a set's weight can make it a record *and* demote every later
  /// set it now matches, and lowering one can do the reverse.
  Future<ExerciseSet> updateSet(ExerciseSet set) async {
    try {
      final promotedId = await _repository.saveEditedSet(set);
      _applyPromotion(promotedId);
      final recordIds =
          await _repository.recalculatePersonalRecords(set.exerciseId);
      final updated = set.copyWith(
        isPersonalRecord: set.id != null && recordIds.contains(set.id),
      );

      final index = _currentSets.indexWhere((s) => s.id == set.id);
      if (index != -1) _currentSets[index] = updated;
      _applyRecordFlags(set.exerciseId, recordIds);

      // A past workout's cached sets feed the history list's volume and set
      // counts, so they go stale too.
      final cached = _workoutSets[set.workoutSessionId];
      if (cached != null) {
        final cachedIndex = cached.indexWhere((s) => s.id == set.id);
        if (cachedIndex != -1) cached[cachedIndex] = updated;
      }
      if (set.workoutSessionId != _activeWorkout?.id) _historyVersion++;

      notifyListeners();
      return updated;
    } catch (e) {
      debugPrint('Error updating set: $e');
      rethrow;
    }
  }

  /// The set [id] completed one that is gone: it is a set of its own now, in
  /// the database already.
  void _applyPromotion(int? id) {
    if (id == null) return;
    for (final sets in [_currentSets, ..._workoutSets.values]) {
      final at = sets.indexWhere((set) => set.id == id);
      if (at != -1) sets[at] = sets[at].copyWith(continuesSet: false);
    }
  }

  /// Brings every in-memory copy of [exerciseId]'s sets in line with the
  /// freshly recalculated [recordIds], so badges repaint without a reload.
  void _applyRecordFlags(int exerciseId, Set<int> recordIds) {
    for (var i = 0; i < _currentSets.length; i++) {
      final set = _currentSets[i];
      if (set.exerciseId != exerciseId) continue;
      final isRecord = set.id != null && recordIds.contains(set.id);
      if (set.isPersonalRecord != isRecord) {
        _currentSets[i] = set.copyWith(isPersonalRecord: isRecord);
      }
    }
    for (final sets in _workoutSets.values) {
      for (var i = 0; i < sets.length; i++) {
        final set = sets[i];
        if (set.exerciseId != exerciseId) continue;
        final isRecord = set.id != null && recordIds.contains(set.id);
        if (set.isPersonalRecord != isRecord) {
          sets[i] = set.copyWith(isPersonalRecord: isRecord);
        }
      }
    }
  }

  /// Deletes a set of the running workout.
  Future<void> deleteSet(int setId) async {
    try {
      final deleted = _currentSets.where((set) => set.id == setId).firstOrNull;
      final promotedId = await _repository.deleteSet(setId);
      _currentSets.removeWhere((set) => set.id == setId);
      _applyPromotion(promotedId);

      // Personal records depend on everything logged earlier, so removing a
      // set can promote or demote every later set of that exercise —
      // including un-marking one that is no longer a record because the set
      // that beat it is gone. Recompute rather than leaving stale flags.
      if (deleted != null) {
        final recordIds =
            await _repository.recalculatePersonalRecords(deleted.exerciseId);
        _applyRecordFlags(deleted.exerciseId, recordIds);
      }
      
      // Renumber the exercise's remaining sets
      if (deleted != null) {
        final sets = _currentSets
            .where((set) => set.exerciseId == deleted.exerciseId)
            .toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

        for (int i = 0; i < sets.length; i++) {
          if (sets[i].setNumber != i + 1) {
            final updatedSet = sets[i].copyWith(setNumber: i + 1);
            await _repository.updateSet(updatedSet);
            // The workout may have been finished meanwhile.
            final at = _currentSets.indexWhere((s) => s.id == updatedSet.id);
            if (at != -1) _currentSets[at] = updatedSet;
          }
        }
      }
      
      notifyListeners();
    } catch (e) {
      debugPrint('Error deleting set: $e');
      rethrow;
    }
  }

  /// Takes back the set [setId], if it is still the one logged last
  /// ([undoableSet]); returns whether it did. The set form goes back to its
  /// exercise: in a superset the lifter may have gone on to the next one.
  Future<bool> undoLastSet(int setId) async {
    final set = undoableSet;
    if (set == null || set.id != setId) return false;
    // Before the first await, or a second tap would undo it again.
    _lastLoggedSetId = null;
    try {
      await _batch(() async {
        await deleteSet(setId);
        selectExercise(set.exerciseId);
      });
    } catch (_) {
      _lastLoggedSetId ??= setId;
      rethrow;
    }
    return true;
  }

  // Get sets for specific exercise in current workout
  List<ExerciseSet> getSetsForExercise(int exerciseId) {
    return _currentSets
        .where((set) => set.exerciseId == exerciseId)
        .toList()
      ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
  }

  // Get unique exercises in current workout
  List<int> getCurrentWorkoutExercises() {
    return List.from(_currentWorkoutExercises);
  }

  /// Distinct exercise ids from [sets], in first-appearance order (by
  /// timestamp, then id as a tiebreaker) — getSetsByWorkout orders by
  /// "exerciseId, setNumber", which is not appearance order, so this needs
  /// its own sort.
  List<int> _orderedExerciseIds(List<ExerciseSet> sets) {
    final orderedSets = [...sets]..sort(ExerciseSet.byTimeLogged);

    final seen = <int>{};
    return [
      for (final set in orderedSets)
        if (seen.add(set.exerciseId)) set.exerciseId,
    ];
  }

  // Add exercise to current workout
  /// Adds [exerciseId] to the current workout's exercise list.
  ///
  /// When [groupId] and [groupOrder] are both given, this also records that
  /// [exerciseId] belongs to that superset/circuit group — persisted via
  /// [WorkoutRepository.upsertWorkoutExerciseGroup] — and updates the
  /// in-memory group maps. Every existing call site passes neither, which
  /// keeps this exactly the in-memory-only, no-DB-write operation it always
  /// was for a standalone exercise.
  Future<void> addExerciseToWorkout(
    int exerciseId, {
    int? groupId,
    int? groupOrder,
  }) async {
    final added = !_currentWorkoutExercises.contains(exerciseId);
    if (added) {
      _currentWorkoutExercises.add(exerciseId);
    }

    if (groupId != null && groupOrder != null) {
      final workoutId = _activeWorkout?.id;
      if (workoutId != null) {
        await _repository.upsertWorkoutExerciseGroup(
          workoutSessionId: workoutId,
          exerciseId: exerciseId,
          groupId: groupId,
          groupOrder: groupOrder,
        );
      }
      _exerciseGroupIds[exerciseId] = groupId;
      _exerciseGroupOrders[exerciseId] = groupOrder;
      notifyListeners();
      if (added) await _saveOutline();
    } else if (added) {
      notifyListeners();
      await _saveOutline();
    }
  }

  // Which exercise the set-input form currently targets.
  void selectExercise(int exerciseId) {
    if (_selectedExerciseId == exerciseId) return;
    _selectedExerciseId = exerciseId;
    notifyListeners();
  }

  // Remove exercise from current workout (if no sets exist)
  /// Removes [exerciseId] from the current workout, if it has no sets yet
  /// (mirrors the previous no-op guard exactly). If it was grouped, its
  /// group membership is dissolved first via [ungroupExercise], so no stale
  /// `workout_exercise_groups` row outlives the exercise it referenced.
  Future<void> removeExerciseFromWorkout(int exerciseId) =>
      _batch(() => _removeExerciseFromWorkout(exerciseId));

  Future<void> _removeExerciseFromWorkout(int exerciseId) async {
    final hasSets = _currentSets.any((set) => set.exerciseId == exerciseId);
    if (hasSets) return;

    final removed = _currentWorkoutExercises.contains(exerciseId);
    if (_exerciseGroupIds.containsKey(exerciseId)) {
      await ungroupExercise(exerciseId);
    }
    _currentWorkoutExercises.remove(exerciseId);
    _swappedFrom.remove(exerciseId);
    if (_selectedExerciseId == exerciseId) _selectedExerciseId = null;
    if (removed) {
      notifyListeners();
      await _saveOutline();
    }
  }

  /// Replaces [oldId] with [newId] at the same outline index and the same
  /// place in its superset (re-anchoring the group in SQLite when [oldId] was
  /// the anchor), moves selection to [newId], records the original template
  /// exercise in [_swappedFrom], and persists the outline — all in one
  /// [_batch] (plan 13, A1).
  ///
  /// Refused (returns `null`) when there is no active workout, [oldId] has
  /// logged sets, [oldId] is absent, [newId] is already in the workout, or
  /// the ids are identical. Does not modify any template.
  Future<SwappedExercise?> swapExercise(int oldId, int newId) =>
      _batch(() => _swapExercise(oldId, newId));

  Future<SwappedExercise?> _swapExercise(int oldId, int newId) async {
    final workoutId = _activeWorkout?.id;
    if (workoutId == null || oldId == newId) return null;
    final index = _currentWorkoutExercises.indexOf(oldId);
    if (index == -1 || _currentWorkoutExercises.contains(newId)) return null;
    if (_currentSets.any((set) => set.exerciseId == oldId)) return null;

    final previousSwappedFrom = _swappedFrom[oldId];
    final previousSelected = _selectedExerciseId;

    await _replaceInGroup(
      workoutId: workoutId,
      fromId: oldId,
      toId: newId,
    );

    _currentWorkoutExercises[index] = newId;
    final origin = _swappedFrom.remove(oldId) ?? oldId;
    if (origin != newId) {
      _swappedFrom[newId] = origin;
    }
    _selectedExerciseId = newId;

    notifyListeners();
    await _saveOutline();
    return SwappedExercise(
      workoutId: workoutId,
      oldExerciseId: oldId,
      newExerciseId: newId,
      previousSwappedFrom: previousSwappedFrom,
      previousSelectedExerciseId: previousSelected,
    );
  }

  /// Reverses a [swap] returned by [swapExercise] in one [_batch], restoring
  /// the replaced exercise, its superset membership/anchor, selection,
  /// [_swappedFrom], and stored outline. Returns `false` if the active
  /// workout changed, sets have since been logged on the replacement, or the
  /// outline no longer matches.
  Future<bool> undoSwapExercise(SwappedExercise swap) =>
      _batch(() => _undoSwapExercise(swap));

  Future<bool> _undoSwapExercise(SwappedExercise swap) async {
    final workoutId = _activeWorkout?.id;
    if (workoutId == null || workoutId != swap.workoutId) return false;
    final index = _currentWorkoutExercises.indexOf(swap.newExerciseId);
    if (index == -1 || _currentWorkoutExercises.contains(swap.oldExerciseId)) {
      return false;
    }
    if (_currentSets.any((set) => set.exerciseId == swap.newExerciseId)) {
      return false;
    }

    await _replaceInGroup(
      workoutId: workoutId,
      fromId: swap.newExerciseId,
      toId: swap.oldExerciseId,
    );

    _currentWorkoutExercises[index] = swap.oldExerciseId;
    _swappedFrom.remove(swap.newExerciseId);
    if (swap.previousSwappedFrom != null) {
      _swappedFrom[swap.oldExerciseId] = swap.previousSwappedFrom!;
    }
    final priorSelection = swap.previousSelectedExerciseId;
    _selectedExerciseId = priorSelection == null ||
            _currentWorkoutExercises.contains(priorSelection)
        ? priorSelection
        : swap.oldExerciseId;

    notifyListeners();
    await _saveOutline();
    return true;
  }

  Future<void> _replaceInGroup({
    required int workoutId,
    required int fromId,
    required int toId,
  }) async {
    final oldGroupId = _exerciseGroupIds[fromId];
    if (oldGroupId == null) return;
    final members = _membersOfGroup(oldGroupId);
    final updatedMembers = [
      for (final id in members) id == fromId ? toId : id,
    ];
    final newGroupId =
        fromId == oldGroupId ? updatedMembers.first : oldGroupId;

    await _repository.replaceWorkoutExerciseGroupMember(
      workoutSessionId: workoutId,
      oldExerciseId: fromId,
      newExerciseId: toId,
      newGroupId: newGroupId,
      orderedMembers: updatedMembers,
    );

    _exerciseGroupIds.remove(fromId);
    _exerciseGroupOrders.remove(fromId);
    for (var i = 0; i < updatedMembers.length; i++) {
      _exerciseGroupIds[updatedMembers[i]] = newGroupId;
      _exerciseGroupOrders[updatedMembers[i]] = i;
    }
  }

  /// Groups [exerciseIds] (2 or more) into one superset/circuit, in the
  /// given order. The first id becomes the group's anchor — its own
  /// exerciseId doubles as the group's id, per this feature's design.
  ///
  /// Re-splices [_currentWorkoutExercises] so the group's members become
  /// contiguous, so grouping doesn't visually jump a card to the end of the
  /// list — see [_makeGroupContiguous]. A member of another group leaves it
  /// first, so what remains there is still a proper group.
  Future<void> groupExercises(List<int> exerciseIds) =>
      _batch(() => _groupExercises(exerciseIds));

  Future<void> _groupExercises(List<int> exerciseIds) async {
    final members = exerciseIds.toSet().toList();
    if (members.length < 2) {
      throw ArgumentError('A group needs at least 2 exercises');
    }

    final anchor = members.first;
    for (final id in members) {
      if (_exerciseGroupIds[id] != anchor) await ungroupExercise(id);
    }
    for (var i = 0; i < members.length; i++) {
      await addExerciseToWorkout(members[i], groupId: anchor, groupOrder: i);
    }

    _makeGroupContiguous(anchor);
    notifyListeners();
    await _saveOutline();
  }

  /// Removes [exerciseId] from its superset/circuit group, if it is in one.
  /// A group left with exactly one remaining member is not meaningful as a
  /// group, so that last member is recursively ungrouped too. A group whose
  /// anchor leaves is named after its next member: the anchor may start a
  /// new group, which would otherwise carry the same id.
  Future<void> ungroupExercise(int exerciseId) =>
      _batch(() => _ungroupExercise(exerciseId));

  Future<void> _ungroupExercise(int exerciseId) async {
    final groupId = _exerciseGroupIds[exerciseId];
    if (groupId == null) return;

    _exerciseGroupIds.remove(exerciseId);
    _exerciseGroupOrders.remove(exerciseId);

    final workoutId = _activeWorkout?.id;
    if (workoutId != null) {
      await _repository.deleteWorkoutExerciseGroup(workoutId, exerciseId);
    }

    final remainingMembers = _membersOfGroup(groupId);
    if (remainingMembers.length == 1) {
      await ungroupExercise(remainingMembers.single);
    } else if (exerciseId == groupId) {
      for (var i = 0; i < remainingMembers.length; i++) {
        await addExerciseToWorkout(
          remainingMembers[i],
          groupId: remainingMembers.first,
          groupOrder: i,
        );
      }
    }

    notifyListeners();
    await _saveOutline();
  }

  /// The group id (anchor) of [exerciseId]'s superset/circuit, or `null` if
  /// it is standalone.
  int? groupIdFor(int exerciseId) => _exerciseGroupIds[exerciseId];

  /// The sorted-by-groupOrder member list of [exerciseId]'s superset/circuit
  /// group, or `null` if it is standalone.
  List<int>? groupMembersFor(int exerciseId) {
    final groupId = _exerciseGroupIds[exerciseId];
    if (groupId == null) return null;
    return _membersOfGroup(groupId);
  }

  List<int> _membersOfGroup(int groupId) => _exerciseGroupIds.entries
      .where((entry) => entry.value == groupId)
      .map((entry) => entry.key)
      .toList()
    ..sort((a, b) =>
        (_exerciseGroupOrders[a] ?? 0).compareTo(_exerciseGroupOrders[b] ?? 0));

  /// `true` for a standalone exercise, or for the last member (by
  /// groupOrder) of its group. This is the static rule the rest-timer
  /// auto-adjust is built on: only an exercise for which this is `false`
  /// offers the shortened "Quick Rest" instead of the normal timer.
  bool isLastInGroup(int exerciseId) {
    final members = groupMembersFor(exerciseId);
    if (members == null) return true;
    return members.isNotEmpty && members.last == exerciseId;
  }

  /// The exercise after [exerciseId] in its superset, round to the first
  /// again after the last; `null` for a standalone one.
  int? nextInGroup(int exerciseId) {
    final members = groupMembersFor(exerciseId);
    if (members == null || members.length < 2) return null;
    return members[(members.indexOf(exerciseId) + 1) % members.length];
  }

  /// The exercise of the set logged last in this workout, warm-ups included.
  int? get lastLoggedExerciseId => _currentSets.isEmpty
      ? null
      : _currentSets
          .reduce((a, b) => (b.id ?? 0) > (a.id ?? 0) ? b : a)
          .exerciseId;

  /// Partitions the current workout's exercises into display rows:
  /// `[exerciseId]` for a standalone exercise, or the group's full ordered
  /// member list the first time one of its members is reached while
  /// scanning [_currentWorkoutExercises] — so a group is never emitted as
  /// more than one row.
  List<List<int>> groupedWorkoutRows() {
    final rows = <List<int>>[];
    final emittedGroups = <int>{};

    for (final exerciseId in _currentWorkoutExercises) {
      final groupId = _exerciseGroupIds[exerciseId];
      if (groupId == null) {
        rows.add([exerciseId]);
        continue;
      }
      if (!emittedGroups.add(groupId)) continue;
      rows.add(groupMembersFor(exerciseId) ?? [exerciseId]);
    }

    return rows;
  }

  /// Reorders the active workout's display rows ([groupedWorkoutRows]),
  /// moving the row at [from] to final index [to] (`ReorderableListView`
  /// `onReorderItem` convention). Supersets move whole and keep their members
  /// contiguous; persists via [_saveOutline] in one [_batch] (plan 13, A2).
  Future<void> reorderRows(int from, int to) =>
      _batch(() => _reorderRows(from, to));

  Future<void> _reorderRows(int from, int to) async {
    if (_activeWorkout == null) return;
    final rows = groupedWorkoutRows();
    if (from < 0 || from >= rows.length || to < 0 || to >= rows.length) return;
    if (from == to) return;

    final moved = rows.removeAt(from);
    rows.insert(to, moved);
    _currentWorkoutExercises = [
      for (final row in rows) ...row,
    ];
    notifyListeners();
    await _saveOutline();
  }

  /// Reorders members inside the superset containing [exerciseId], moving the
  /// member at [from] to final index [to] (`ReorderableListView.onReorderItem`
  /// convention). Rewrites `groupOrder` in one SQLite transaction, then saves
  /// the outline (plan 13, A2).
  ///
  /// The new order shows before it is stored, or a dropped row would jump back
  /// until the database is done. If storing fails, the old one comes back.
  Future<void> reorderGroupMembers(int exerciseId, int from, int to) async {
    final workoutId = _activeWorkout?.id;
    if (workoutId == null) return;
    final groupId = _exerciseGroupIds[exerciseId];
    if (groupId == null) return;
    final members = _membersOfGroup(groupId);
    if (from < 0 || from >= members.length || to < 0 || to >= members.length) {
      return;
    }
    if (from == to) return;

    final reordered = [...members];
    reordered.insert(to, reordered.removeAt(from));
    _showGroupOrder(reordered);
    try {
      await _repository.reorderWorkoutExerciseGroup(
        workoutSessionId: workoutId,
        groupId: groupId,
        orderedMembers: reordered,
      );
    } catch (_) {
      // Unless another drop has changed it since.
      if (_activeWorkout?.id == workoutId &&
          listEquals(_membersOfGroup(groupId), reordered)) {
        _showGroupOrder(members);
      }
      rethrow;
    }
    await _saveOutline();
  }

  void _showGroupOrder(List<int> members) {
    for (var i = 0; i < members.length; i++) {
      _exerciseGroupOrders[members[i]] = i;
    }
    _currentWorkoutExercises = [
      for (final row in groupedWorkoutRows()) ...row,
    ];
    notifyListeners();
  }

  bool _isGroupContiguous(List<int> members) {
    if (members.length < 2) return true;
    final first = _currentWorkoutExercises.indexOf(members.first);
    if (first == -1 || first + members.length > _currentWorkoutExercises.length) {
      return false;
    }
    for (var i = 1; i < members.length; i++) {
      if (_currentWorkoutExercises[first + i] != members[i]) return false;
    }
    return true;
  }

  /// Makes every member of [groupId] contiguous within
  /// [_currentWorkoutExercises], in stored groupOrder, at the position of
  /// whichever member is currently placed earliest (or appended at the end
  /// if none are placed yet). A member not yet present at all is inserted
  /// too — this is what lets a zero-set grouped exercise be recovered on
  /// [loadActiveWorkout] instead of vanishing.
  void _makeGroupContiguous(int groupId) {
    final members = _membersOfGroup(groupId);
    if (members.length < 2) return;

    final placedIndexes = members
        .map(_currentWorkoutExercises.indexOf)
        .where((index) => index != -1)
        .toList();
    final insertAt = placedIndexes.isEmpty
        ? _currentWorkoutExercises.length
        : placedIndexes.reduce((a, b) => a < b ? a : b);

    _currentWorkoutExercises.removeWhere(members.contains);
    final safeInsertAt = insertAt > _currentWorkoutExercises.length
        ? _currentWorkoutExercises.length
        : insertAt;
    _currentWorkoutExercises.insertAll(safeInsertAt, members);
  }

  /// A page of finished workouts matching [query] (History's search).
  Future<List<WorkoutSession>> searchHistory(
    HistoryQuery query, {
    int limit = 50,
    int offset = 0,
  }) =>
      _repository.searchWorkouts(query, limit: limit, offset: offset);

  Future<Map<String, int>> historyMonthCounts(HistoryQuery query) =>
      _repository.countWorkoutsByMonth(query);

  Future<List<ExerciseSet>> setsForWorkouts(List<int> workoutIds) =>
      _repository.getSetsByWorkouts(workoutIds);

  /// What was done of [exerciseId] the last few times, newest first. For a
  /// workout logged after the fact, the last times before it.
  Future<List<PastSession>> lastSessions(int exerciseId) =>
      _repository.getLastSessions(exerciseId, before: backfillStart);

  /// The most weight and the most reps ever logged of [exerciseId] in a
  /// working set, without the set [except].
  Future<({double? weight, int? reps})> mostLoggedOf(
    int exerciseId, {
    int? except,
  }) =>
      _repository.getMostLogged(exerciseId, except: except);

  /// The sets of a workout in the loaded history (empty if not loaded).
  List<ExerciseSet> cachedSetsFor(int workoutId) =>
      _workoutSets[workoutId] ?? const [];

  // Statistics
  int getTotalSetsForWorkout(int workoutId) {
    return _workoutSets[workoutId]?.length ?? 0;
  }

  int getUniqueExerciseCountForWorkout(int workoutId) {
    final sets = _workoutSets[workoutId] ?? [];
    return sets.map((set) => set.exerciseId).toSet().length;
  }

  // Get last set for an exercise (for reference in next set)
  ExerciseSet? getLastSetForExercise(int exerciseId) {
    final exerciseSets = getSetsForExercise(exerciseId);
    return exerciseSets.isEmpty ? null : exerciseSets.last;
  }

  // Get all sets for a specific workout (for workout detail screen)
  Future<List<ExerciseSet>> getWorkoutSets(int workoutId) async {
    try {
      return await _repository.getSetsByWorkout(workoutId);
    } catch (e) {
      debugPrint('Error getting workout sets: $e');
      return [];
    }
  }

  /// Superset/circuit groupings for [workoutId] (for Workout Details).
  Future<List<WorkoutExerciseGroup>> getWorkoutExerciseGroups(
    int workoutId,
  ) async {
    try {
      return await _repository.getWorkoutExerciseGroups(workoutId);
    } catch (e) {
      debugPrint('Error getting workout exercise groups: $e');
      return [];
    }
  }

  Future<void> initialize() async {
    await Future.wait([
      loadActiveWorkout(),
      loadWorkoutHistory(),
      loadTemplates(),
    ]);
  }

  // Workout templates
  Future<void> loadTemplates() async {
    try {
      _templates = await _templateRepository.getAllTemplates();
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading templates: $e');
    }
  }

  Future<void> createTemplate({
    required String name,
    int? categoryId,
    String? notes,
    required List<int> exerciseIds,
    List<int?>? exerciseGroupIds,
    List<int?>? setCounts,
  }) async {
    try {
      final template = WorkoutTemplate(
        name: name,
        categoryId: categoryId,
        notes: notes,
        exerciseIds: exerciseIds,
        // WorkoutTemplate itself defaults to an all-null list the same
        // length as exerciseIds when this is omitted.
        exerciseGroupIds: exerciseGroupIds,
        setCounts: setCounts,
        createdDate: DateTime.now(),
      );
      await _insertNewTemplate(template);
    } catch (e) {
      debugPrint('Error creating template: $e');
      rethrow;
    }
  }

  /// The working sets the active workout's template plans for
  /// [exerciseId] (plan 4 T3), or null: no template, a deleted one, an
  /// exercise added on the day, or no count set. For an exercise swapped in
  /// via [swapExercise], uses the original template exercise via
  /// [_swappedFrom] (plan 13, A1).
  int? plannedSetsFor(int exerciseId) {
    final templateId = _activeWorkout?.templateId;
    if (templateId == null) return null;
    final sourceId = _swappedFrom[exerciseId] ?? exerciseId;
    for (final template in _templates) {
      if (template.id == templateId) return template.setCountFor(sourceId);
    }
    return null;
  }

  /// What "Save as template" would take from [workoutId] (plan 4 T2).
  Future<TemplateDraft> templateDraftFor(int workoutId) async {
    final sets = await _repository.getSetsByWorkout(workoutId);
    final groups = await _repository.getWorkoutExerciseGroups(workoutId);
    final exercises = await _exerciseRepository.getAllExercises();
    return templateDraftFromWorkout(
      sets: sets,
      groups: groups,
      // An archived exercise would be skipped by every start.
      categoryOfExercise: {
        for (final e in exercises)
          if (e.id != null && !e.isArchived) e.id!: e.categoryId,
      },
    );
  }

  /// Saves [workoutId]'s exercises and supersets as a new template.
  Future<WorkoutTemplate> saveWorkoutAsTemplate(
    int workoutId, {
    required String name,
    int? categoryId,
    TemplateDraft? draft,
  }) async {
    final from = draft ?? await templateDraftFor(workoutId);
    final template = WorkoutTemplate(
      name: name,
      categoryId: categoryId ?? from.dominantCategoryId,
      exerciseIds: from.exerciseIds,
      exerciseGroupIds: from.exerciseGroupIds,
      setCounts: from.setCounts,
      createdDate: DateTime.now(),
    );
    return _insertNewTemplate(template);
  }

  /// Saves a new template where the list shows it: first while the list is
  /// newest-first, last once the lifter has put it in their own order.
  Future<WorkoutTemplate> _insertNewTemplate(WorkoutTemplate template) async {
    final orders = _templates.map((t) => t.sortOrder).whereType<int>();
    final ordered = orders.isNotEmpty;
    final toSave = ordered
        ? template.copyWith(sortOrder: orders.reduce((a, b) => a > b ? a : b) + 1)
        : template;
    final id = await _templateRepository.insertTemplate(toSave);
    final saved = toSave.copyWith(id: id);
    _templates = ordered ? [..._templates, saved] : [saved, ..._templates];
    notifyListeners();
    return saved;
  }

  /// Moves the template at [oldIndex] to [newIndex] (already adjusted for
  /// the removal, as ReorderableListView.onReorderItem gives it) and stores
  /// the whole list's order.
  Future<void> reorderTemplates(int oldIndex, int newIndex) async {
    final reordered = [..._templates];
    reordered.insert(newIndex, reordered.removeAt(oldIndex));
    _templates = reordered;
    for (var i = 0; i < _templates.length; i++) {
      _templates[i].sortOrder = i;
    }
    notifyListeners();
    try {
      await _templateRepository.updateSortOrders([
        for (final t in _templates) t.id!,
      ]);
    } catch (e) {
      debugPrint('Error reordering templates: $e');
      await loadTemplates();
    }
  }

  Future<void> updateTemplate(WorkoutTemplate template) async {
    try {
      await _templateRepository.updateTemplate(template);
      _templates = [
        for (final t in _templates) t.id == template.id ? template : t,
      ];
      notifyListeners();
    } catch (e) {
      debugPrint('Error updating template: $e');
      rethrow;
    }
  }

  /// Saves a copy of [template] named [name], placed like a new one.
  Future<WorkoutTemplate> duplicateTemplate(WorkoutTemplate template, {required String name}) async {
    final copy = WorkoutTemplate(
      name: name,
      categoryId: template.categoryId,
      notes: template.notes,
      exerciseIds: List.of(template.exerciseIds),
      exerciseGroupIds: List.of(template.exerciseGroupIds),
      setCounts: List.of(template.setCounts),
      createdDate: DateTime.now(),
    );
    return _insertNewTemplate(copy);
  }

  Future<void> deleteTemplate(int templateId) async {
    try {
      await _templateRepository.deleteTemplate(templateId);
      _templates = [
        for (final t in _templates)
          if (t.id != templateId) t,
      ];
      notifyListeners();
    } catch (e) {
      debugPrint('Error deleting template: $e');
      rethrow;
    }
  }

  /// Modeled directly on [duplicateWorkout], seeding from a [WorkoutTemplate]
  /// instead of a past logged [WorkoutSession]. Same dangling-exercise-id
  /// defense: filters out ids no longer in the exercise library.
  Future<void> startWorkoutFromTemplate(int templateId) =>
      _starting(() => _startWorkoutFromTemplate(templateId));

  Future<void> _startWorkoutFromTemplate(int templateId) async {
    final template = await _templateRepository.getTemplateById(templateId);
    if (template == null) {
      throw Exception('Template not found');
    }
    // Archived exercises stay in the template, but not in a new workout.
    final existingExercises = await _exerciseRepository.getAllExercises();
    final existingIds = existingExercises
        .where((e) => !e.isArchived)
        .map((e) => e.id)
        .whereType<int>()
        .toSet();
    final validExerciseIds = template.exerciseIds.where(existingIds.contains).toList();

    await _startWorkout(
      workoutName: template.name,
      categoryId: template.categoryId,
      templateId: template.id,
      at: DateTime.now(),
    );
    for (final exerciseId in validExerciseIds) {
      await addExerciseToWorkout(exerciseId);
    }

    // Carry the template's supersets/circuits over, dropping any member
    // that didn't survive the same "still in the exercise library" filter
    // above — a group left with fewer than 2 valid members goes standalone.
    for (final group in template.exerciseGroups) {
      final validGroup = group.where(existingIds.contains).toList();
      if (validGroup.length < 2) continue;
      await groupExercises(validGroup);
    }
  }
}