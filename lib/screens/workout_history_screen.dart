import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../l10n/data_labels.dart';
import '../l10n/enum_labels.dart';
import '../models/exercise.dart';
import '../models/exercise_set.dart';
import '../models/progress_date_range.dart';
import '../models/workout_session.dart';
import '../providers/exercise_provider.dart';
import '../services/workout_repository.dart';
import '../utils/workout_naming.dart';
import '../widgets/exercise_picker_sheet.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../utils/weight_format.dart';
import 'workout_detail_screen.dart';
import 'workout_screen.dart';
import '../utils/app_date.dart';
import '../utils/app_spacing.dart';
import '../widgets/system_nav_bar_spacer.dart';
import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';
import '../l10n/workout_title.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/start_workout.dart';

/// The History tab of the Progress screen, which has the app bar.
class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {

  /// The display unit for every weight this screen renders. Stored weights
  /// are always kg; formatWeight converts before formatting.
  String get weightUnit => context.watch<UserProvider>().weightUnit;

  static const _pageSize = 50;

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;

  // Filters (plan 3, H4).
  Exercise? _exercise;
  int? _categoryId;
  ProgressDateRange _range = ProgressDateRange.all;
  bool _recordsOnly = false;

  // Results: a page at a time, newest first.
  final List<WorkoutSession> _workouts = [];
  final Map<int, List<ExerciseSet>> _sets = {};
  Map<String, int> _monthCounts = {};
  bool _loading = true;
  bool _hasMore = false;
  int _generation = 0;

  /// The last read failed. What was there stays, with a way to try again.
  bool _failed = false;

  WorkoutProvider? _provider;
  int? _historyVersion;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _provider = context.read<WorkoutProvider>()..addListener(_onHistoryChanged);
      _historyVersion = _provider!.historyVersion;
      _reload();
    });
  }

  @override
  void dispose() {
    _provider?.removeListener(_onHistoryChanged);
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Reloads when a workout is finished, edited, deleted or moved: the
  /// provider also notifies on every set of a running workout, which must
  /// not reload the list.
  void _onHistoryChanged() {
    final version = _provider!.historyVersion;
    if (version == _historyVersion) return;
    _historyVersion = version;
    _refresh();
  }

  /// Rereads the pages already loaded in place, so an edit made from deep in
  /// the list comes back to the same spot.
  Future<void> _refresh() async {
    final loaded = _workouts.length;
    if (loaded == 0) return _reload();
    final generation = ++_generation;
    await _guard(generation, () => _rereadPages(generation, loaded));
  }

  /// Runs a read of the list: if it throws, says so instead of loading
  /// forever.
  Future<void> _guard(int generation, Future<void> Function() read) async {
    try {
      await read();
    } catch (e) {
      debugPrint('Could not read the history: $e');
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _rereadPages(int generation, int loaded) async {
    final provider = context.read<WorkoutProvider>();
    final counts = await provider.historyMonthCounts(_query());
    if (!mounted || generation != _generation) return;
    final limit = math.max(loaded, _pageSize);
    final page = await provider.searchHistory(_query(), limit: limit);
    final sets = await provider.setsForWorkouts([for (final w in page) w.id!]);
    if (!mounted || generation != _generation) return;
    setState(() {
      _monthCounts = counts;
      _workouts.clear();
      _sets.clear();
      _addPage(page, sets);
      _hasMore = page.length == limit;
      _loading = false;
      _failed = false;
    });
  }

  void _addPage(List<WorkoutSession> page, List<ExerciseSet> sets) {
    _workouts.addAll(page);
    for (final set in sets) {
      _sets.putIfAbsent(set.workoutSessionId, () => []).add(set);
    }
  }

  void _onScroll() {
    if (_hasMore &&
        !_loading &&
        !_failed &&
        _scrollController.position.extentAfter < 600) {
      _nextPage();
    }
  }

  HistoryQuery _query() {
    final text = _searchController.text;
    return HistoryQuery(
      text: text,
      extraTerms: storedNamesMatching(AppLocalizations.of(context), text),
      exerciseId: _exercise?.id,
      categoryId: _categoryId,
      from: _rangeStart(_range, DateTime.now()),
      recordsOnly: _recordsOnly,
    );
  }

  static DateTime? _rangeStart(ProgressDateRange range, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return switch (range) {
      ProgressDateRange.last30 => addDays(today, -30),
      ProgressDateRange.last90 => addDays(today, -90),
      ProgressDateRange.last6months => DateTime(now.year, now.month - 6, now.day),
      ProgressDateRange.lastyear => DateTime(now.year - 1, now.month, now.day),
      ProgressDateRange.all => null,
    };
  }

  Future<void> _reload() async {
    final generation = ++_generation;
    // The old results stay up until the new ones are here.
    setState(() => _loading = true);
    await _guard(generation, () async {
      final provider = context.read<WorkoutProvider>();
      final counts = await provider.historyMonthCounts(_query());
      if (!mounted || generation != _generation) return;
      await _loadPage(generation, counts: counts);
    });
  }

  Future<void> _nextPage() async {
    final generation = _generation;
    setState(() => _loading = true);
    await _guard(generation, () => _loadPage(generation));
  }

  /// The next page, or with [counts] the first one of a new search.
  Future<void> _loadPage(int generation, {Map<String, int>? counts}) async {
    final provider = context.read<WorkoutProvider>();
    final page = await provider.searchHistory(
      _query(),
      limit: _pageSize,
      offset: counts == null ? _workouts.length : 0,
    );
    final sets = await provider.setsForWorkouts([for (final w in page) w.id!]);
    if (!mounted || generation != _generation) return;
    setState(() {
      if (counts != null) {
        _monthCounts = counts;
        _workouts.clear();
        _sets.clear();
        if (_scrollController.hasClients) _scrollController.jumpTo(0);
      }
      _addPage(page, sets);
      _hasMore = page.length == _pageSize;
      _loading = false;
      _failed = false;
    });
  }

  void _clearSearch() {
    // Or it reads once more what is being read now.
    _debounce?.cancel();
    _searchController.clear();
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _reload);
  }

  bool get _filtered =>
      _searchController.text.trim().isNotEmpty ||
      _exercise != null ||
      _categoryId != null ||
      _range != ProgressDateRange.all ||
      _recordsOnly;

  void _clearFilters() {
    _clearSearch();
    _exercise = null;
    _categoryId = null;
    _range = ProgressDateRange.all;
    _recordsOnly = false;
    _reload();
  }

  /// Plan 3, H3: a date, a time, then the workout screen in backfill mode.
  Future<void> _logPastWorkout() async {
    final l10n = AppLocalizations.of(context);
    final workouts = context.read<WorkoutProvider>();
    if (workouts.hasActiveWorkout) {
      final navigator = Navigator.of(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(l10n.historyLogPastBusy),
        // With an action, Flutter keeps a SnackBar up until dismissed.
        persist: false,
        action: SnackBarAction(
          label: l10n.detailGoToActive,
          onPressed: () => navigator.push(
            MaterialPageRoute(builder: (_) => const WorkoutScreen()),
          ),
        ),
      ));
      return;
    }
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: now.subtract(const Duration(days: 1)),
      firstDate: DateTime(2000),
      lastDate: now,
      helpText: l10n.historyLogPast,
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 18, minute: 0),
    );
    if (time == null || !mounted) return;
    final start = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    // Not [now]: the clock went on while the pickers were open.
    if (start.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.detailDateInFuture)),
      );
      return;
    }
    await startWorkoutWith(context, (workouts) => workouts.startBackfill(start));
  }

  Future<void> _pickExercise() async {
    final picked = await showExercisePickerSheet(context);
    if (picked == null || !mounted) return;
    _exercise = picked;
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _logPastWorkout,
        icon: const Icon(Icons.edit_calendar_outlined),
        label: Text(l10n.historyLogPast),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            // Only the field follows each letter: the list waits for the
            // search.
            child: ValueListenableBuilder(
              valueListenable: _searchController,
              builder: (context, typed, _) => TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText: l10n.historySearchHint,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: typed.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          tooltip: l10n.historyClearSearch,
                          onPressed: () {
                            _clearSearch();
                            _reload();
                          },
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  isDense: true,
                ),
              ),
            ),
          ),
          _buildFilterRow(l10n),
          Expanded(child: _buildResults(l10n)),
        ],
      ),
    );
  }

  Widget _buildFilterRow(AppLocalizations l10n) {
    final categories = context.watch<ExerciseProvider>().categories;
    final category = categories.where((c) => c.id == _categoryId).firstOrNull;
    return SizedBox(
      height: 32 + MediaQuery.textScalerOf(context).scale(20),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          InputChip(
            avatar: const Icon(Icons.fitness_center, size: 18),
            label: Text(_exercise?.name ?? l10n.historyFilterExercise),
            selected: _exercise != null,
            onPressed: _pickExercise,
            onDeleted: _exercise == null
                ? null
                : () {
                    _exercise = null;
                    _reload();
                  },
          ),
          const SizedBox(width: 8),
          FilterChip(
            avatar: _recordsOnly ? null : const Icon(Icons.emoji_events_outlined, size: 18),
            label: Text(l10n.historyFilterRecords),
            selected: _recordsOnly,
            onSelected: (value) {
              _recordsOnly = value;
              _reload();
            },
          ),
          const SizedBox(width: 8),
          MenuAnchor(
            consumeOutsideTap: false,
            style: MenuStyle(
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
            ),
            menuChildren: [
              MenuItemButton(
                onPressed: () {
                  _categoryId = null;
                  _reload();
                },
                trailingIcon: _categoryId == null
                    ? Icon(Icons.check,
                        size: 18, color: Theme.of(context).colorScheme.primary)
                    : null,
                child: Text(l10n.exercisesFilterAll),
              ),
              for (final c in categories)
                MenuItemButton(
                  onPressed: () {
                    _categoryId = c.id;
                    _reload();
                  },
                  trailingIcon: _categoryId == c.id
                      ? Icon(Icons.check,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary)
                      : null,
                  child: Text(categoryLabel(l10n, c.name)),
                ),
            ],
            builder: (context, controller, _) => ActionChip(
              tooltip: l10n.historyFilterCategory,
              avatar: const Icon(Icons.category_outlined, size: 18),
              label: Text(category == null
                  ? l10n.historyFilterCategory
                  : categoryLabel(l10n, category.name)),
              backgroundColor: category == null
                  ? null
                  : Theme.of(context).colorScheme.secondaryContainer,
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
            ),
          ),
          const SizedBox(width: 8),
          MenuAnchor(
            consumeOutsideTap: false,
            style: MenuStyle(
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
            ),
            menuChildren: [
              for (final range in ProgressDateRange.values)
                MenuItemButton(
                  onPressed: () {
                    _range = range;
                    _reload();
                  },
                  trailingIcon: _range == range
                      ? Icon(Icons.check,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary)
                      : null,
                  child: Text(range.localizedLabel(l10n)),
                ),
            ],
            builder: (context, controller, _) => ActionChip(
              tooltip: l10n.historyFilterDates,
              avatar: Icon(_range.icon, size: 18),
              label: Text(_range.localizedLabel(l10n)),
              backgroundColor: _range == ProgressDateRange.all
                  ? null
                  : Theme.of(context).colorScheme.secondaryContainer,
              onPressed: () =>
                  controller.isOpen ? controller.close() : controller.open(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFailed(AppLocalizations l10n, VoidCallback retry) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(l10n.historyLoadError, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: retry,
              child: Text(l10n.commonRetry),
            ),
          ],
        ),
      );

  Widget _buildResults(AppLocalizations l10n) {
    if (_loading && _workouts.isEmpty) {
      return const LoadingIndicator();
    }
    if (_workouts.isEmpty) {
      if (_failed) return _buildFailed(l10n, _reload);
      return _filtered ? _buildNoMatches(l10n) : _buildEmpty(l10n);
    }
    final namer = workoutNamerOf(context);
    final rows = <Object>[];
    String? month;
    for (final workout in _workouts) {
      final key = workout.date.toIso8601String().substring(0, 7);
      if (key != month) {
        month = key;
        rows.add(workout.date);
      }
      rows.add(workout);
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        // The bottom clears the "Log a past workout" button.
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        itemCount: rows.length + (_hasMore || _failed ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == rows.length && _failed) {
            return _buildFailed(l10n, _refresh);
          }
          if (index == rows.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: LoadingIndicator(),
            );
          }
          final row = rows[index];
          if (row is DateTime) return _buildMonthHeader(l10n, row);
          return _buildWorkoutCard(context, row as WorkoutSession, namer);
        },
      ),
    );
  }

  Widget _buildMonthHeader(AppLocalizations l10n, DateTime month) {
    final key = month.toIso8601String().substring(0, 7);
    final count = _monthCounts[key] ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Text(
        l10n.historyMonthHeader(L10nFormat.monthYear(month), count),
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }

  Widget _buildNoMatches(AppLocalizations l10n) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 64,
              color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 16),
          Text(l10n.historyNoMatches,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _clearFilters,
            child: Text(l10n.exercisesClearFilters),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(AppLocalizations l10n) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.history,
            size: 64,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.historyNone,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.historyNoneBody,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildWorkoutCard(BuildContext context, WorkoutSession workout, WorkoutNamer namer) {
    final sets = _sets[workout.id] ?? const <ExerciseSet>[];
    final stats = _getWorkoutStats(sets);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        title: Text(
          workoutDisplayName(AppLocalizations.of(context), namer, workout, sets),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            
            // Date
            Row(
              children: [
                Icon(
                  Icons.calendar_today,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  _formatDate(workout.date),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
            
            const SizedBox(height: 4),
            
            // Stats Row: wraps, so a long language fits a 360 dp phone
            // (P1-M7).
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                if (workout.duration != null)
                  _stat(context, Icons.timer, _formatDuration(workout.duration!)),
                _stat(
                  context,
                  Icons.fitness_center,
                  AppLocalizations.of(context).workoutExerciseCount(stats['exercises'] as int),
                ),
                _stat(
                  context,
                  Icons.repeat,
                  AppLocalizations.of(context).workoutSetCount(stats['sets'] as int),
                ),
              ],
            ),
            
            // Volume (if available)
            if (stats['volume'] > 0) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    Icons.scale,
                    size: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    AppLocalizations.of(context).historyVolumeTotal(formatWeight(stats['volume'] as double, unit: weightUnit)),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.replay),
              tooltip: (stats['exercises'] as int) > 0
                  ? AppLocalizations.of(context).detailRepeat
                  : AppLocalizations.of(context).detailNothingToRepeat,
              onPressed: (stats['exercises'] as int) > 0
                  ? () => repeatPastWorkout(context, workout)
                  : null,
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: () => _navigateToWorkoutDetail(workout),
      ),
    );
  }

  Map<String, dynamic> _getWorkoutStats(List<ExerciseSet> sets) {
    final exercises = context.read<ExerciseProvider>();
    return {
      'exercises': sets.map((set) => set.exerciseId).toSet().length,
      // Working sets, as Analytics counts them (P2-M3, D2).
      'sets': sets.where((set) => !set.isWarmup).length,
      'volume': sets.where((set) => !set.isWarmup).fold(
            0.0,
            (total, set) => total +
                set.volumeFor(
                    exercises.getExerciseById(set.exerciseId)?.loadType ??
                        LoadType.external),
          ),
    };
  }
  
  void _navigateToWorkoutDetail(WorkoutSession workout) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WorkoutDetailScreen(workout: workout),
      ),
    );
  }

  String _formatDate(DateTime date) {
    // daysBetween, not today.difference(entryDate).inDays: two local
    // midnights are 23 or 25 hours apart across a DST transition, so the
    // truncating division silently reported "Yesterday" for today.
    final difference = daysBetween(date, DateTime.now());

    if (difference == 0) {
      return AppLocalizations.of(context).dateTodayAt(_formatTime(date));
    } else if (difference == 1) {
      return AppLocalizations.of(context).dateYesterdayAt(_formatTime(date));
    } else if (difference > 1 && difference < 7) {
      return AppLocalizations.of(context).dateAt(L10nFormat.weekdayShort(date.weekday), _formatTime(date));
    } else {
      return AppLocalizations.of(context).dateAt(L10nFormat.date(date), _formatTime(date));
    }
  }
  
  String _formatTime(DateTime date) {
    return L10nFormat.clock(date);
  }

  /// An icon and its value, kept together when the stats row wraps.
  Widget _stat(BuildContext context, IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 16,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 4),
        Text(text, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    
    if (hours > 0) {
      return AppLocalizations.of(context).durationHoursMinutes(hours, minutes);
    } else {
      return AppLocalizations.of(context).durationMinutes(minutes);
    }
  }
}
