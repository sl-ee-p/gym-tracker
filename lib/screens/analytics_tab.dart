import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../services/analytics_service.dart';
import '../utils/app_spacing.dart';
import 'analytics/analytics_common.dart';
import 'analytics/week_over_week_card.dart';
import 'analytics/training_trend_card.dart';
import 'analytics/consistency_card.dart';
import 'analytics/muscle_group_volume_card.dart';
import 'analytics/muscle_group_balance_card.dart';
import 'analytics/rep_range_card.dart';
import 'analytics/category_breakdown_card.dart';
import 'analytics/personal_records_card.dart';

/// The Progress screen's fourth tab: figures that need more than one exercise
/// to be meaningful — week-over-week, volume by muscle group, and the full
/// personal-record history.
class AnalyticsTab extends StatefulWidget {
  const AnalyticsTab({super.key});

  @override
  State<AnalyticsTab> createState() => _AnalyticsTabState();
}

class _AnalyticsTabState extends State<AnalyticsTab> {
  final _service = AnalyticsService();
  late final ProgressProvider _progressProvider;
  late final UserProvider _userProvider;
  Future<AnalyticsSnapshot>? _snapshot;

  /// The range the current snapshot was built for. The app-bar date filter
  /// lives on ProgressProvider, and this tab has no other way to notice it
  /// moved, so an explicit listener compares against these.
  DateTime? _loadedStart;
  DateTime? _loadedEnd;

  /// The weekly goal the current snapshot's consistency card was built
  /// against. The user can edit this in Settings while this tab is open, so
  /// it needs the same explicit-listener treatment as the date range.
  int? _loadedGoal;

  @override
  void initState() {
    super.initState();
    _progressProvider = context.read<ProgressProvider>();
    _userProvider = context.read<UserProvider>();
    _progressProvider.addListener(_onProgressChanged);
    _userProvider.addListener(_onUserChanged);
    _loadedStart = _progressProvider.startDate;
    _loadedEnd = _progressProvider.endDate;
    _loadedGoal = _userProvider.weeklyWorkoutGoal;
    _snapshot = _load();
  }

  @override
  void dispose() {
    _progressProvider.removeListener(_onProgressChanged);
    _userProvider.removeListener(_onUserChanged);
    super.dispose();
  }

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
    setState(() => _snapshot = _load());
  }

  /// UserProvider notifies for every profile field, so reload only when the
  /// weekly goal the consistency card depends on has actually changed.
  void _onUserChanged() {
    if (!mounted) return;
    if (_userProvider.weeklyWorkoutGoal == _loadedGoal) return;
    _loadedGoal = _userProvider.weeklyWorkoutGoal;
    setState(() => _snapshot = _load());
  }

  Future<AnalyticsSnapshot> _load() => AnalyticsSnapshot.load(
        _service,
        startDate: _loadedStart,
        endDate: _loadedEnd,
        weeklyGoal: _loadedGoal!,
      );

  Future<void> _refresh() {
    final future = _load();
    setState(() => _snapshot = future);
    return future.then((_) {}, onError: (_) {});
  }

  void _reload() => setState(() => _snapshot = _load());

  @override
  Widget build(BuildContext context) {
    final weightUnit = context.watch<UserProvider>().weightUnit;

    return FutureBuilder<AnalyticsSnapshot>(
      future: _snapshot,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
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
              WeekOverWeekCard(
                comparison: data.weekComparison,
                weightUnit: weightUnit,
              ),
              const SizedBox(height: AppSpacing.lg),
              TrainingTrendCard(
                totals: data.workoutTotals,
                weightUnit: weightUnit,
              ),
              const SizedBox(height: AppSpacing.lg),
              ConsistencyCard(weeks: data.weeklyAdherence),
              const SizedBox(height: AppSpacing.lg),
              MuscleGroupVolumeCard(
                weeks: data.muscleGroupWeeks,
                weightUnit: weightUnit,
              ),
              const SizedBox(height: AppSpacing.lg),
              MuscleGroupBalanceCard(balances: data.muscleGroupBalance),
              const SizedBox(height: AppSpacing.lg),
              RepRangeBreakdownCard(
                breakdown: data.repRangeBreakdown,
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
              ),
            ],
          ),
        );
      },
    );
  }
}
