import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../coach/coach_models.dart' show DeloadWindow;
import '../providers/coach_provider.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../services/analytics_service.dart';
import '../services/key_lifts_store.dart';
import '../utils/app_date.dart';
import '../utils/app_spacing.dart';
import 'analytics/analytics_common.dart';
import 'analytics/key_lifts_card.dart';
import 'analytics/week_over_week_card.dart';
import 'analytics/training_trend_card.dart';
import 'analytics/consistency_card.dart';
import 'analytics/muscle_group_volume_card.dart';
import 'analytics/muscle_group_balance_card.dart';
import 'analytics/rep_range_card.dart';
import 'analytics/category_breakdown_card.dart';
import 'analytics/personal_records_card.dart';
import 'progress_screen.dart';
import '../widgets/loading_indicator.dart';

/// The Progress screen's fourth tab: figures that need more than one exercise
/// to be meaningful — key lifts over months, week-over-week, volume by muscle
/// group, and the full personal-record history.
class AnalyticsTab extends StatefulWidget {
  const AnalyticsTab({super.key, this.onOpenExercise});

  /// Called when the lifter taps an exercise row (e.g. inside [KeyLiftsCard]).
  /// Provided by [ProgressScreen] to switch straight to the Exercise tab; falls
  /// back to pushing [ProgressScreen] when mounted standalone.
  final void Function(int exerciseId)? onOpenExercise;

  @override
  State<AnalyticsTab> createState() => _AnalyticsTabState();
}

class _AnalyticsTabState extends State<AnalyticsTab>
    with WidgetsBindingObserver {
  final _service = AnalyticsService();
  final _keyLiftsStore = KeyLiftsStore();
  List<int> _pinnedKeyLiftIds = const [];
  late final ProgressProvider _progressProvider;
  late final UserProvider _userProvider;
  late final CoachProvider _coachProvider;
  late final WorkoutProvider _workoutProvider;
  late final ExerciseProvider _exerciseProvider;
  Future<AnalyticsSnapshot>? _snapshot;

  /// The finished workouts and the library the snapshot was built from: a set
  /// corrected, or a lift given another muscle group, changes the figures.
  int? _loadedHistory;
  String? _loadedLibrary;

  /// The range the current snapshot was built for. The app-bar date filter
  /// lives on ProgressProvider, and this tab has no other way to notice it
  /// moved, so an explicit listener compares against these.
  DateTime? _loadedStart;
  DateTime? _loadedEnd;

  /// The weekly goal the current snapshot's consistency card was built
  /// against. The user can edit this in Settings while this tab is open, so
  /// it needs the same explicit-listener treatment as the date range.
  int? _loadedGoal;

  /// The deload weeks the current snapshot was built with; null while they
  /// load.
  List<DeloadWindow>? _loadedDeloadWeeks;
  late int _loadedDay;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadedDay = epochDay(DateTime.now());
    _progressProvider = context.read<ProgressProvider>();
    _userProvider = context.read<UserProvider>();
    _coachProvider = context.read<CoachProvider>();
    _workoutProvider = context.read<WorkoutProvider>();
    _exerciseProvider = context.read<ExerciseProvider>();
    _workoutProvider.addListener(_onDataChanged);
    _exerciseProvider.addListener(_onDataChanged);
    _progressProvider.addListener(_onProgressChanged);
    _userProvider.addListener(_onUserChanged);
    _coachProvider.addListener(_onCoachChanged);
    _loadedStart = _progressProvider.startDate;
    _loadedEnd = _progressProvider.endDate;
    _loadedGoal = _userProvider.weeklyWorkoutGoal;
    _loadedHistory = _workoutProvider.historyVersion;
    _loadedLibrary = _library();
    _snapshot = _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _workoutProvider.removeListener(_onDataChanged);
    _exerciseProvider.removeListener(_onDataChanged);
    _progressProvider.removeListener(_onProgressChanged);
    _userProvider.removeListener(_onUserChanged);
    _coachProvider.removeListener(_onCoachChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final today = epochDay(DateTime.now());
    if (today == _loadedDay) return;
    _loadedDay = today;
    _reload();
  }

  void _onDataChanged() {
    if (!mounted) return;
    final history = _workoutProvider.historyVersion;
    final library = _library();
    if (history == _loadedHistory && library == _loadedLibrary) return;
    _loadedHistory = history;
    _loadedLibrary = library;
    _reload();
  }

  /// All that the figures take from the library: a star or a note changes
  /// none of them.
  String _library() => [
    for (final e in _exerciseProvider.exercises)
      '${e.id}|${e.name}|${e.categoryId}|${e.muscleGroups.join(',')}'
          '|${e.loadType.name}|${e.repsBothSides}',
    for (final c in _exerciseProvider.categories) '${c.id}|${c.name}',
  ].join('\n');

  /// ProgressProvider notifies for every domain it owns, so reload only when
  /// the date range this tab actually depends on has changed.
  void _onProgressChanged() {
    if (!mounted) return;
    if (_progressProvider.startDate == _loadedStart &&
        _progressProvider.endDate == _loadedEnd) {
      return;
    }
    _loadedStart = _progressProvider.startDate;
    _loadedEnd = _progressProvider.endDate;
    _reload();
  }

  /// UserProvider notifies for every profile field, so reload only when the
  /// weekly goal the consistency card depends on has actually changed.
  void _onUserChanged() {
    if (!mounted) return;
    if (_userProvider.weeklyWorkoutGoal == _loadedGoal) return;
    _loadedGoal = _userProvider.weeklyWorkoutGoal;
    _reload();
  }

  /// CoachProvider notifies for every report it finishes, so reload only
  /// when the deload weeks themselves have changed.
  void _onCoachChanged() {
    if (!mounted) return;
    final weeks = _coachProvider.enabled
        ? _coachProvider.deloadWeeks()
        : const <DeloadWindow>[];
    final loaded = _loadedDeloadWeeks;
    if (weeks == null || loaded == null || listEquals(weeks, loaded)) return;
    _reload();
  }

  Future<AnalyticsSnapshot> _load() async {
    _loadedDeloadWeeks = null;
    final (weeks, pinned) = await (
      _coachProvider.loadDeloadWeeks(),
      _keyLiftsStore.pinnedIds(),
    ).wait;
    _loadedDeloadWeeks = weeks;
    _pinnedKeyLiftIds = pinned;
    return AnalyticsSnapshot.load(
      _service,
      startDate: _loadedStart,
      endDate: _loadedEnd,
      weeklyGoal: _loadedGoal!,
      deloadWeeks: weeks,
      pinnedKeyLiftIds: pinned,
      bodyWeightKg: _userProvider.currentWeight,
    );
  }

  Future<void> _savePinnedKeyLifts(List<int> ids) async {
    await _keyLiftsStore.savePinnedIds(ids);
    if (!mounted) return;
    _reload();
  }

  void _openExercise(int exerciseId) {
    final handler = widget.onOpenExercise;
    if (handler != null) {
      handler(exerciseId);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProgressScreen(initialExerciseId: exerciseId),
      ),
    );
  }

  Future<void> _refresh() {
    final future = _load();
    setState(() {
      _snapshot = future;
    });
    return future.then((_) {}, onError: (_) {});
  }

  // A block, not an arrow: setState refuses a callback that returns a Future.
  void _reload() {
    setState(() {
      _snapshot = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final weightUnit = context.watch<UserProvider>().weightUnit;

    return FutureBuilder<AnalyticsSnapshot>(
      future: _snapshot,
      builder: (context, snapshot) {
        // The last figures stay up while new ones load.
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const LoadingIndicator();
        }
        if (snapshot.hasError) {
          return AnalyticsError(onRetry: _reload);
        }
        final data = snapshot.data;
        if (data == null) return const SizedBox.shrink();

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              KeyLiftsCard(
                report: data.keyLifts,
                weightUnit: weightUnit,
                pinnedIds: _pinnedKeyLiftIds,
                onOpenExercise: _openExercise,
                onSavePins: _savePinnedKeyLifts,
              ),
              const SizedBox(height: AppSpacing.lg),
              WeekOverWeekCard(
                comparison: data.weekComparison,
                weightUnit: weightUnit,
              ),
              const SizedBox(height: AppSpacing.lg),
              TrainingTrendCard(
                totals: data.workoutTotals,
                weightUnit: weightUnit,
                deloadWeeks: data.deloadWeeks,
              ),
              const SizedBox(height: AppSpacing.lg),
              ConsistencyCard(weeks: data.weeklyAdherence),
              const SizedBox(height: AppSpacing.lg),
              MuscleGroupVolumeCard(
                weeks: data.muscleGroupWeeks,
                weightUnit: weightUnit,
              ),
              const SizedBox(height: AppSpacing.lg),
              MuscleGroupBalanceCard(
                balances: data.muscleGroupBalance,
                deloadShare: data.deloadShare,
              ),
              const SizedBox(height: AppSpacing.lg),
              RepRangeBreakdownCard(
                breakdown: data.repRangeBreakdown,
                deloadShare: data.deloadShare,
              ),
              const SizedBox(height: AppSpacing.lg),
              CategoryBreakdownCard(
                volumeByCategory: data.categoryVolume,
                weightUnit: weightUnit,
              ),
              const SizedBox(height: AppSpacing.lg),
              PersonalRecordsCard(
                records: data.personalRecords,
                weightUnit: weightUnit,
                onOpenExercise: _openExercise,
              ),
            ],
          ),
        );
      },
    );
  }
}
