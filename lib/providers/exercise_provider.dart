import 'package:material_ui/material_ui.dart';
import '../l10n/app_locale.dart';
import '../l10n/data_labels.dart';
import '../models/exercise.dart';
import '../models/exercise_category.dart';
import '../services/backup_service.dart';
import '../services/exercise_repository.dart';
import '../utils/exercise_search.dart';

class ExerciseProvider extends ChangeNotifier {
  final ExerciseRepository _repository = ExerciseRepository();
  
  /// Replaced whole on every change, never edited in place: what is built
  /// from it ([_index], the coach) can tell a change by identity.
  List<Exercise> _exercises = const [];
  List<Exercise>? _indexed;
  List<Exercise> _active = const [];
  List<Exercise> _archived = const [];
  Map<int, Exercise> _byId = const {};
  List<ExerciseCategory> _categories = [];
  List<Exercise> _filteredExercises = [];
  
  int? _selectedCategoryId;
  String _searchQuery = '';
  int _loadsRunning = 0;
  bool _showArchived = false;
  
  // Getters
  /// Every exercise, archived ones included, so a name in the history, a
  /// chart or a record still resolves. Lists to pick from use
  /// [activeExercises].
  List<Exercise> get exercises => _exercises;

  /// The library without archived exercises: pickers, the Coach board.
  List<Exercise> get activeExercises {
    _index();
    return _active;
  }

  List<Exercise> get archivedExercises {
    _index();
    return _archived;
  }

  /// The Exercises screen shows the archived ones instead of the library.
  bool get showArchived => _showArchived;
  List<ExerciseCategory> get categories => _categories;
  List<Exercise> get filteredExercises => _filteredExercises;
  int? get selectedCategoryId => _selectedCategoryId;
  String get searchQuery => _searchQuery;
  bool get isLoading => _loadsRunning > 0;

  /// Sorts out [exercises] once, not on every look-up.
  void _index() {
    final all = exercises;
    if (identical(all, _indexed)) return;
    _indexed = all;
    _active = List.unmodifiable(all.where((e) => !e.isArchived));
    _archived = List.unmodifiable(all.where((e) => e.isArchived));
    _byId = {for (final e in all) ?e.id: e};
  }

  // Load data
  Future<void> loadCategories() async {
    _loadsRunning++;
    notifyListeners();
    
    try {
      _categories = await _repository.getAllCategories();
    } catch (e) {
      debugPrint('Error loading categories: $e');
    } finally {
      _loadsRunning--;
      notifyListeners();
    }
  }

  Future<void> loadExercises({int? categoryId}) async {
    _loadsRunning++;
    notifyListeners();
    
    try {
      _exercises = List.unmodifiable(
        await _repository.getAllExercises(categoryId: categoryId),
      );
      _applyFilters();
    } catch (e) {
      debugPrint('Error loading exercises: $e');
    } finally {
      _loadsRunning--;
      notifyListeners();
    }
  }

  Future<void> loadAllData() async {
    await Future.wait([
      loadCategories(),
      loadExercises(),
    ]);
  }

  // Category operations
  ExerciseCategory? getCategoryById(int id) {
    for (final category in _categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  // The three category mutations below rethrow rather than swallowing.
  // They are driven directly by a user action with a visible outcome — a
  // duplicate name hits the UNIQUE constraint, and deleteCategory refuses
  // outright while exercises still reference the category — and silently
  // logging those left the screen looking like nothing happened.

  Future<void> addCategory(ExerciseCategory category) async {
    try {
      final id = await _repository.insertCategory(category);
      final newCategory = category.copyWith(id: id);
      _categories.add(newCategory);
      _sortCategories();
      notifyListeners();
    } catch (e) {
      debugPrint('Error adding category: $e');
      rethrow;
    }
  }

  Future<void> updateCategory(ExerciseCategory category) async {
    try {
      await _repository.updateCategory(category);
      final index = _categories.indexWhere((cat) => cat.id == category.id);
      if (index != -1) {
        _categories[index] = category;
        _sortCategories();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error updating category: $e');
      rethrow;
    }
  }

  Future<void> deleteCategory(int id) async {
    try {
      await _repository.deleteCategory(id);
      _categories.removeWhere((cat) => cat.id == id);

      // Clear category filter if it was selected
      if (_selectedCategoryId == id) {
        _selectedCategoryId = null;
        _applyFilters();
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error deleting category: $e');
      rethrow;
    }
  }

  /// How many exercises are in [categoryId], for the delete confirmation.
  Future<int> countExercisesInCategory(int categoryId) =>
      _repository.countExercisesInCategory(categoryId);

  /// Moves every exercise out of [fromCategoryId] into [toCategoryId] and
  /// refreshes the in-memory list so filters and the library reflect it.
  Future<void> reassignExercises(int fromCategoryId, int toCategoryId) async {
    try {
      await _repository.reassignExercises(fromCategoryId, toCategoryId);
      await loadExercises();
    } catch (e) {
      debugPrint('Error reassigning exercises: $e');
      rethrow;
    }
  }

  /// Keeps the in-memory list in the same order the repository returns
  /// (by name), so a renamed or newly added category doesn't jump to the end.
  void _sortCategories() {
    _categories.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  // Exercise operations
  Exercise? getExerciseById(int id) {
    _index();
    return _byId[id];
  }

  /// The exercise already using [name], ignoring [excludingId] (the row being
  /// renamed). Null when the name is free.
  ///
  /// Static and list-taking so it is testable without a database, matching
  /// [sortFavoritesFirst] below.
  static Exercise? findDuplicateName(
    List<Exercise> exercises,
    String name, {
    int? excludingId,
  }) {
    final key = Exercise.normalizeName(name);
    for (final exercise in exercises) {
      if (excludingId != null && exercise.id == excludingId) continue;
      if (Exercise.normalizeName(exercise.name) == key) return exercise;
    }
    return null;
  }

  /// [findDuplicateName] against the loaded library, which is always the whole
  /// library: loadExercises is only ever called without a categoryId, since
  /// category filtering happens in [_applyFilters].
  Exercise? findByName(String name, {int? excludingId}) =>
      findDuplicateName(_exercises, name, excludingId: excludingId);

  // Both mutations below rethrow, for the same reason the category mutations
  // above do: they are driven by a user action with a visible outcome. The
  // form dialog used to pop with "Exercise added successfully" while the row
  // silently didn't exist.

  /// Returns it with its id.
  Future<Exercise> addExercise(Exercise exercise) async {
    final clash = findByName(exercise.name);
    if (clash != null) throw DuplicateExerciseNameException(clash.name);

    try {
      final id = await _repository.insertExercise(exercise);
      final newExercise = exercise.copyWith(id: id);
      _exercises = List.unmodifiable([..._exercises, newExercise]);
      _applyFilters();
      notifyListeners();
      return newExercise;
    } catch (e) {
      debugPrint('Error adding exercise: $e');
      rethrow;
    }
  }

  Future<void> updateExercise(Exercise exercise) async {
    final clash = findByName(exercise.name, excludingId: exercise.id);
    if (clash != null) throw DuplicateExerciseNameException(clash.name);

    try {
      await _repository.updateExercise(exercise);
      _replace(exercise.id!, (_) => exercise);
      _applyFilters();
      notifyListeners();
    } catch (e) {
      debugPrint('Error updating exercise: $e');
      rethrow;
    }
  }

  Future<void> deleteExercise(int id) async {
    await _repository.deleteExercise(id);
    _remove(id);
    _applyFilters();
    notifyListeners();
  }

  /// How many sets were logged for [exerciseId], for the delete dialog.
  Future<int> countSets(int exerciseId) => _repository.countSets(exerciseId);

  /// Archives [id] if it has sets, deletes it otherwise (plan 2, S3).
  /// Returns whether it was archived.
  Future<bool> deleteOrArchive(int id) async {
    final archivedAt = DateTime.now();
    final archived = await _repository.deleteOrArchive(id, now: archivedAt);
    if (archived) {
      _replace(id, (e) => e.copyWith(archivedAt: archivedAt));
    } else {
      _remove(id);
    }
    _applyFilters();
    notifyListeners();
    return archived;
  }

  Future<void> unarchive(int id) async {
    await _repository.setArchived(id, null);
    _replace(id, (e) => e.copyWith(clearArchivedAt: true));
    _applyFilters();
    notifyListeners();
  }

  /// What merging [sourceId] would move, for the confirmation.
  Future<MergeCounts> mergeCounts(int sourceId) =>
      _repository.mergeCounts(sourceId);

  /// Moves [sourceId]'s history into [targetId] and deletes it (plan 2,
  /// S4), undoable from Settings → Backups. Workouts, templates and records
  /// change too, so the caller reloads every provider afterwards.
  Future<MergeCounts> merge(int sourceId, int targetId) async {
    final counts = await BackupService.mergeUndoable(sourceId, targetId);
    _remove(sourceId);
    _applyFilters();
    notifyListeners();
    return counts;
  }

  /// See [ExerciseRepository.placeholderWorkingSets].
  Future<int?> placeholderWorkingSets(int exerciseId) =>
      _repository.placeholderWorkingSets(exerciseId);

  /// Marks [exerciseId] bodyweight, optionally rewriting its placeholder
  /// weights to 0 (plan 5, B1). With a rewrite, sets and records changed,
  /// so the caller reloads the workout and progress providers.
  Future<int> markBodyweight(
    int exerciseId, {
    required bool rewritePlaceholders,
  }) async {
    final rewritten = await _repository.markBodyweight(
      exerciseId,
      rewritePlaceholders: rewritePlaceholders,
    );
    _replace(exerciseId, (e) => e.copyWith(loadType: LoadType.bodyweight));
    _applyFilters();
    notifyListeners();
    return rewritten;
  }

  void _replace(int id, Exercise Function(Exercise) change) =>
      _exercises = List.unmodifiable([
        for (final e in _exercises) e.id == id ? change(e) : e,
      ]);

  void _remove(int id) => _exercises = List.unmodifiable([
        for (final e in _exercises)
          if (e.id != id) e,
      ]);

  void setShowArchived(bool value) {
    _showArchived = value;
    _applyFilters();
    notifyListeners();
  }

  Future<void> setFavorite(int exerciseId, bool isFavorite) async {
    try {
      await _repository.setFavorite(exerciseId, isFavorite);
      _replace(exerciseId, (e) => e.copyWith(isFavorite: isFavorite));
      _applyFilters();
      notifyListeners();
    } catch (e) {
      debugPrint('Error setting favorite: $e');
    }
  }

  /// A stable two-bucket partition (favorites first) applied on top of
  /// [ExerciseSearch]'s ranking, exposed as a static helper so both
  /// [_applyFilters] and [ExercisePickerSheet] (which calls
  /// [ExerciseSearch.search] directly, bypassing [filteredExercises]) share
  /// identical behavior.
  static List<Exercise> sortFavoritesFirst(List<Exercise> rankedExercises) {
    final favorites = <Exercise>[];
    final others = <Exercise>[];
    for (final exercise in rankedExercises) {
      (exercise.isFavorite ? favorites : others).add(exercise);
    }
    return [...favorites, ...others];
  }

  // Filtering
  void setSelectedCategory(int? categoryId) {
    _selectedCategoryId = categoryId;
    _applyFilters();
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query.toLowerCase();
    _applyFilters();
    notifyListeners();
  }

  void clearFilters() {
    _selectedCategoryId = null;
    _searchQuery = '';
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    final shown = _exercises
        .where((exercise) => exercise.isArchived == _showArchived)
        .toList();
    final categoryFiltered = _selectedCategoryId == null
        ? shown
        : shown
            .where((exercise) => exercise.categoryId == _selectedCategoryId)
            .toList();

    _filteredExercises = sortFavoritesFirst(ExerciseSearch.search(
      _searchQuery,
      categoryFiltered,
      storedNames: storedNamesMatching(AppLocale.l10n, _searchQuery),
    ));
  }

  // Popular exercises
  Future<List<Exercise>> getPopularExercises({int limit = 10}) async {
    try {
      return await _repository.getPopularExercises(limit: limit);
    } catch (e) {
      debugPrint('Error loading popular exercises: $e');
      return [];
    }
  }

  // Get exercises by category
  List<Exercise> getExercisesByCategory(int categoryId) {
    return _exercises.where((exercise) => exercise.categoryId == categoryId).toList();
  }

  Future<void> initialize() async {
    _selectedCategoryId = null;
    _showArchived = false;
    _searchQuery = '';
    await loadAllData();
  }
}