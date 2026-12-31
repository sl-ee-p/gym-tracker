import '../../l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';
import '../../models/analytics.dart';
import '../../models/exercise.dart';
import '../../providers/coach_provider.dart';
import '../../providers/progress_provider.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/numeric_text_styles.dart';
import '../../utils/app_spacing.dart';
import '../../utils/personal_records.dart';
import '../../utils/weight_format.dart';
import '../../widgets/chart_axis.dart';
import '../../widgets/exercise_picker_sheet.dart';
import '../workout_detail_screen.dart';
import '../../l10n/l10n_format.dart';
import '../../l10n/load_format.dart';
import '../../l10n/enum_labels.dart';
import '../../l10n/app_locale.dart';
import '../analytics/analytics_common.dart' show LegendChip;
import '../progress_screen.dart';
import 'progress_charts.dart';
import '../../widgets/loading_indicator.dart';

/// Best weight at each rep count — the numbers the rep-PR rule compares
/// against, so "New best" on a 100 kg × 8 is explained by the 8-rep row.
class RepMaxCard extends StatelessWidget {
  const RepMaxCard({
    super.key,
    required this.repMaxes,
    required this.weightUnit,
    this.loadType = LoadType.external,
  });

  final List<RepMax> repMaxes;
  final String weightUnit;

  /// Bodyweight: most added; assisted: least assistance (plan 5).
  final LoadType loadType;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(context).progressRepMaxes, style: theme.textTheme.titleMedium),
            Text(
                switch (loadType) {
                  LoadType.external =>
                    AppLocalizations.of(context).progressRepMaxesBody,
                  LoadType.bodyweight =>
                    AppLocalizations.of(context).progressRepMaxesAddedBody,
                  LoadType.assisted =>
                    AppLocalizations.of(context).progressRepMaxesAssistedBody,
                },
                style: muted),
            const SizedBox(height: 8),
            for (final repMax in repMaxes)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 72,
                      child: Text(
                        AppLocalizations.of(context).commonRepCount(repMax.reps),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        formatLoad(repMax.weightKg,
                            unit: weightUnit, type: loadType),
                        style: NumericTextStyles.body(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    Text(
                      L10nFormat.date(repMax.date),
                      style: muted,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ExerciseProgressTab extends StatefulWidget {
  const ExerciseProgressTab({
    super.key,
    this.initialExerciseId,
    this.selectionRequestId = 0,
  });

  final int? initialExerciseId;

  /// Incremented by [ProgressScreen] when jumping here from another tab
  /// (e.g. tapping a lift in Analytics → Key lifts).
  final int selectionRequestId;

  @override
  State<ExerciseProgressTab> createState() => _ExerciseProgressTabState();
}

class _ExerciseProgressTabState extends State<ExerciseProgressTab> {

  /// The display unit for every weight this screen renders. Stored weights
  /// are always kg; formatWeight converts before formatting.
  String get weightUnit => context.watch<UserProvider>().weightUnit;

  int? _selectedExerciseId;

  /// Whether an exercise to open on has been looked for. Until then nothing
  /// asks the lifter to choose one.
  bool _looked = false;

  /// Choosing one right now: its figures are on their way.
  bool _choosing = false;

  /// What the chart plots and how it draws it. Local rather than persisted:
  /// this is a "how do I want to look at it right now" choice, not a setting.
  ExerciseMetric _metric = ExerciseMetric.maxWeight;
  ChartStyle _chartStyle = ChartStyle.line;

  WorkoutProvider? _workoutProvider;
  int? _historyVersion;

  @override
  void initState() {
    super.initState();
    _workoutProvider = context.read<WorkoutProvider?>();
    _historyVersion = _workoutProvider?.historyVersion;
    _workoutProvider?.addListener(_onHistoryChanged);
    // The likely pick is in from the first frame; _selectInitialExercise
    // settles it, and loads.
    final exercises = context.read<ExerciseProvider>();
    for (final id in [
      widget.initialExerciseId,
      context.read<UserProvider>().lastProgressExerciseId,
    ]) {
      if (id != null && exercises.exercises.any((e) => e.id == id)) {
        _selectedExerciseId = id;
        break;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _selectInitialExercise();
      if (mounted) setState(() => _looked = true);
    });
  }

  @override
  void dispose() {
    _workoutProvider?.removeListener(_onHistoryChanged);
    super.dispose();
  }

  void _onHistoryChanged() {
    if (!mounted) return;
    final version = _workoutProvider!.historyVersion;
    if (version == _historyVersion) return;
    _historyVersion = version;
    final id = _selectedExerciseId;
    if (id != null && !_choosing) {
      _loadFigures(id);
    }
  }

  @override
  void didUpdateWidget(ExerciseProgressTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final requestedId = widget.initialExerciseId;
    if (requestedId != null &&
        (widget.selectionRequestId != oldWidget.selectionRequestId ||
            requestedId != oldWidget.initialExerciseId)) {
      _selectRequestedExercise(requestedId);
    }
  }

  Future<void> _selectRequestedExercise(int id) async {
    final exercises = context.read<ExerciseProvider>();
    if (!exercises.exercises.any((e) => e.id == id)) return;
    setState(() => _selectedExerciseId = id);
    _choosing = true;
    try {
      await context.read<UserProvider>().updateLastProgressExercise(id);
      if (!mounted) return;
      await _loadFigures(id);
    } finally {
      _choosing = false;
    }
  }

  /// The figures went away under the tab (a restore, a clear): its exercise
  /// may be another one now, or gone, so it is looked for again.
  void _lookAgain() {
    if (!_looked || _choosing) return;
    _choosing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _choosing = false;
      setState(() => _selectedExerciseId = null);
      await _selectInitialExercise();
    });
  }

  /// Opens on the exercise passed in via [ProgressScreen.initialExerciseId]
  /// (e.g. a workout's "See stats" action), then the one the user last chose,
  /// then the one they most recently trained, then the first in the library.
  ///
  /// The saved choice comes before "most recently trained" because this
  /// screen is rebuilt from scratch on every nav-tab switch (the shell uses an
  /// AnimatedSwitcher), so without it the tab silently snapped back to "most
  /// recently trained" every visit — the same complaint the persisted date
  /// range fixed.
  ///
  /// Every step is guarded against the id belonging to a since-deleted
  /// exercise: an exercise with no sets is really deleted, so a saved id can
  /// outlive it (one with sets is archived since v16 and still resolves).
  Future<void> _selectInitialExercise() async {
    if (!mounted || _choosing) return;
    _choosing = true;
    try {
      await _chooseInitialExercise();
    } finally {
      _choosing = false;
    }
  }

  Future<void> _chooseInitialExercise() async {
    final exerciseProvider = context.read<ExerciseProvider>();
    final progressProvider = context.read<ProgressProvider>();
    final userProvider = context.read<UserProvider>();

    bool exists(int? id) =>
        id != null && exerciseProvider.exercises.any((e) => e.id == id);

    final requestedId = widget.initialExerciseId;
    final savedId = userProvider.lastProgressExerciseId;
    int? id;

    if (exists(requestedId)) {
      id = requestedId;
      // Treated like an explicit pick, so it also becomes the default the
      // next time this tab opens without a requested exercise.
      await userProvider.updateLastProgressExercise(id);
      if (!mounted) return;
    } else if (exists(savedId)) {
      id = savedId;
    } else {
      // Forget an id that no longer resolves — but only once the library has
      // actually loaded, so a mount that races ExerciseProvider doesn't wipe a
      // still-valid choice.
      if (savedId != null && exerciseProvider.exercises.isNotEmpty) {
        await userProvider.updateLastProgressExercise(null);
        if (!mounted) return;
      }
      final trainedId = await progressProvider.getMostRecentlyTrainedExerciseId();
      if (!mounted) return;
      id = exists(trainedId)
          ? trainedId
          : (exerciseProvider.exercises.isEmpty
              ? null
              : exerciseProvider.exercises.first.id);
    }
    if (id == null) return;

    setState(() => _selectedExerciseId = id);
    await _loadFigures(id);
  }

  Future<void> _loadFigures(int exerciseId) async {
    await context.read<ProgressProvider>().loadExerciseProgress(exerciseId);
    _fitMetricToLoadType();
  }

  Future<void> _pickExercise() async {
    final selected = await showExercisePickerSheet(context);
    if (selected?.id == null || !mounted) return;

    final id = selected!.id!;
    final userProvider = context.read<UserProvider>();
    setState(() {
      _selectedExerciseId = id;
    });
    _choosing = true;
    try {
      // Only an explicit pick is remembered. The "most recently trained"
      // default keeps working until the user actually chooses something.
      await userProvider.updateLastProgressExercise(id);
      if (!mounted) return;
      await _loadFigures(id);
    } finally {
      _choosing = false;
    }
  }

  /// A bodyweight lift's top set is mostly "nothing added", a flat line at
  /// zero, and crunches have none at all: they open on reps instead (plan 5).
  /// An assisted lift keeps the top set, which plots its assistance.
  void _fitMetricToLoadType() {
    if (!mounted) return;
    final progress = context.read<ProgressProvider>();
    final noTopSet = progress.exerciseLoadType == LoadType.bodyweight ||
        _isRepsOnly(progress.exerciseProgressData);
    if (noTopSet && _metric == ExerciseMetric.maxWeight) {
      setState(() => _metric = ExerciseMetric.totalReps);
    }
  }

  /// Logged by reps alone, never with a weight.
  static bool _isRepsOnly(List<Map<String, dynamic>> data) =>
      data.isNotEmpty && data.every((d) => d['maxWeight'] == null);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Exercise Selector
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(16),
            ),
          ),
          child: Consumer<ExerciseProvider>(
            builder: (context, exerciseProvider, child) {
              final selectedExercise = _selectedExerciseId != null
                  ? exerciseProvider.getExerciseById(_selectedExerciseId!)
                  : null;

              // Recovery path for the startup race: ExerciseProvider may still
              // have been loading when initState ran. Goes through
              // _selectInitialExercise so it picks the same exercise and also
              // refreshes the all-time PR caption — the old inline version
              // loaded progress only, leaving that caption stale.
              if (selectedExercise == null && exerciseProvider.exercises.isNotEmpty) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  final selectionIsValid = exerciseProvider.exercises
                      .any((exercise) => exercise.id == _selectedExerciseId);
                  if (selectionIsValid) return;
                  _selectInitialExercise();
                });
              }

              return InkWell(
                borderRadius: BorderRadius.circular(4),
                onTap: exerciseProvider.exercises.isEmpty ? null : _pickExercise,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(context).pickerSelectExercise,
                    prefixIcon: Icon(Icons.fitness_center),
                    suffixIcon: Icon(Icons.arrow_drop_down),
                    border: OutlineInputBorder(),
                  ),
                  child: Text(
                    selectedExercise?.name ??
                        (exerciseProvider.exercises.isEmpty
                            ? AppLocalizations.of(context).progressNoExercises
                            : AppLocalizations.of(context).progressTapToChoose),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              );
            },
          ),
        ),
        
        // Progress Content
        Expanded(
          child: Consumer<ProgressProvider>(
            builder: (context, progressProvider, child) {
              if (_selectedExerciseId == null) {
                if (!_looked) return const LoadingIndicator();
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.trending_up,
                        size: 64,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppLocalizations.of(context).progressSelectTitle,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppLocalizations.of(context).progressSelectBody,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              }

              if (progressProvider.exerciseError != null) {
                return ChartLoadError(
                  message: progressProvider.exerciseError!,
                  onRetry: () => progressProvider
                      .loadExerciseProgress(_selectedExerciseId!),
                );
              }

              if (progressProvider.loadedExerciseId != _selectedExerciseId) {
                if (!progressProvider.isExerciseLoading) _lookAgain();
                return const LoadingIndicator();
              }

              final progressData = progressProvider.exerciseProgressData;
              
              if (progressData.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.bar_chart_outlined,
                        size: 64,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppLocalizations.of(context).progressNoData,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppLocalizations.of(context).progressNoDataBody,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Statistics Cards
                    Row(
                      children: [
                        Expanded(
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Builder(builder: (context) {
                                final assisted = progressProvider.exerciseLoadType ==
                                    LoadType.assisted;
                                final repsOnly = _isRepsOnly(progressData);
                                final visibleMaxWeight = progressData
                                    .map((d) => d['maxWeight'] as double?)
                                    .nonNulls
                                    .fold<double?>(null, (a, b) =>
                                        a == null || (assisted ? b < a : b > a) ? b : a);
                                final mostReps = progressData
                                    .map((d) => d['totalReps'] as int)
                                    .reduce((a, b) => a > b ? a : b);
                                final allTimeMaxWeight =
                                    (progressProvider.exerciseRecords?['maxWeight'] as num?)
                                        ?.toDouble();
                                final loadType = progressProvider.exerciseLoadType;
                                // The stored all-time max is the heaviest
                                // logged number: most assistance on an
                                // assisted lift, so only external lifts use it.
                                final showAllTimeCaption = allTimeMaxWeight != null &&
                                    visibleMaxWeight != null &&
                                    loadType == LoadType.external &&
                                    allTimeMaxWeight > visibleMaxWeight;

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.trending_up,
                                          size: 18,
                                          color: Theme.of(context).colorScheme.primary,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            switch (loadType) {
                                              _ when repsOnly => ExerciseMetric.totalReps
                                                  .localizedLabel(AppLocalizations.of(context)),
                                              LoadType.external => AppLocalizations.of(context).progressMaxWeight,
                                              LoadType.bodyweight => AppLocalizations.of(context).progressMostAdded,
                                              LoadType.assisted => AppLocalizations.of(context).progressLeastAssistance,
                                            },
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                                  letterSpacing: 0.5,
                                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    _StatValue(visibleMaxWeight == null
                                        ? AppLocalizations.of(context).commonRepCount(mostReps)
                                        : formatLoad(visibleMaxWeight,
                                            unit: weightUnit, type: loadType)),
                                    if (showAllTimeCaption) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        AppLocalizations.of(context).progressAllTime(formatWeight(allTimeMaxWeight, unit: weightUnit)),
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ],
                                );
                              }),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.stacked_bar_chart,
                                        size: 18,
                                        color: Theme.of(context).colorScheme.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          AppLocalizations.of(context).progressTotalVolume,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                                letterSpacing: 0.5,
                                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  _StatValue(
                                    _isRepsOnly(progressData) ||
                                            progressProvider.exerciseLoadType != LoadType.external &&
                                                !progressProvider.exerciseHasBodyWeight
                                        ? '—'
                                        : formatWeight(
                                            progressData.fold(0.0,
                                                (sum, d) => sum + (d['totalVolume'] as double)),
                                            unit: weightUnit,
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // All-time, like the "All-time" caption above — records
                    // don't reset because the date range is narrower.
                    if (progressProvider.exerciseRepMaxes.isNotEmpty) ...[
                      RepMaxCard(
                        repMaxes: progressProvider.exerciseRepMaxes,
                        weightUnit: weightUnit,
                        loadType: progressProvider.exerciseLoadType,
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Progress Chart
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _metric.localizedLabel(AppLocalizations.of(context)),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              _metricDescription(
                                AppLocalizations.of(context),
                                progressProvider,
                              ),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                            const SizedBox(height: 12),
                            ChartControls(
                              metric: _metric,
                              style: _chartStyle,
                              onMetricChanged: (metric) =>
                                  setState(() => _metric = metric),
                              onStyleChanged: (style) =>
                                  setState(() => _chartStyle = style),
                            ),
                            const SizedBox(height: 16),
                            _buildExerciseChart(context, progressData),
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Recent Sessions
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.of(context).progressRecentSessions,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 12),
                            RecentEntriesList(
                              key: ObjectKey(progressData),
                              ascendingData: progressData,
                              itemBuilder: (context, session) {
                                final date = session['date'] as DateTime;
                                final maxWeight = session['maxWeight'] as double?;
                                final totalSets = session['totalSets'] as int;

                                final workoutId =
                                    session['workoutId'] as int?;
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(_formatDate(date)),
                                  subtitle: Text(AppLocalizations.of(context).workoutSetCount(totalSets)),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(maxWeight == null
                                          ? AppLocalizations.of(context)
                                              .commonRepCount(session['totalReps'] as int)
                                          : formatLoad(maxWeight,
                                              unit: weightUnit,
                                              type: progressProvider.exerciseLoadType)),
                                      if (workoutId != null)
                                        const Icon(Icons.chevron_right,
                                            size: 18),
                                    ],
                                  ),
                                  onTap: workoutId == null
                                      ? null
                                      : () => _openWorkout(workoutId),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) => L10nFormat.date(date);

  /// The chart's description, in a bodyweight or assisted lift's terms.
  String _metricDescription(AppLocalizations l, ProgressProvider progress) {
    final type = progress.exerciseLoadType;
    if (type == LoadType.external) return _metric.localizedDescription(l);
    return switch (_metric) {
      ExerciseMetric.maxWeight => type == LoadType.assisted
          ? l.metricAssistanceBody
          : l.metricAddedBody,
      ExerciseMetric.totalReps => _metric.localizedDescription(l),
      _ => '${_metric.localizedDescription(l)}. ${l.metricEffectiveBody}',
    };
  }

  /// The bar rendering of the same series.
  ///
  /// Bars suit volume and rep counts, where each session is a discrete
  /// quantity and the zero baseline is meaningful; the line suits top set and
  /// 1RM, where the trend between sessions is the point. Offering both is
  /// cheaper than guessing which the user wants.
  Widget _buildExerciseBarChart(
    BuildContext context, {
    required List<({int index, double value})> points,
    required List<Map<String, dynamic>> progressData,
    required List<FlSpot> spots,
    required List<bool> deload,
    required ChartAxis axis,
    required int xLabelStep,
    required String unit,
    required LoadType loadType,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    final theme = Theme.of(context);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        // Bars are read against zero, so unlike the line chart this axis
        // always starts there — a padded minY would exaggerate differences.
        minY: 0,
        maxY: axis.maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: axis.interval,
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => theme.colorScheme.inverseSurface,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final point = points[group.x.clamp(0, points.length - 1)];
              final session = progressData[point.index];
              return BarTooltipItem(
                '${_pointHeader(session, deload[group.x])}\n'
                '${_formatMetric(point.value, unit: unit, loadType: loadType)}',
                TextStyle(
                  color: theme.colorScheme.onInverseSurface,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              interval: axis.interval,
              getTitlesWidget: (value, meta) => Text(
                formatChartAxisValue(
                  value,
                  interval: axis.interval,
                  abbreviateThousands: true,
                ),
                style: theme.textTheme.labelSmall,
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (!shouldShowChartXLabel(index, points.length, xLabelStep)) {
                  return const SizedBox.shrink();
                }
                final date =
                    progressData[points[index].index]['date'] as DateTime;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${date.day}/${date.month}',
                    style: theme.textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < spots.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: spots[i].y,
                  color: deload[i] ? primary.withValues(alpha: 0.35) : primary,
                  width: spots.length > 20 ? 6 : 12,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(3)),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// The selected metric's value for one session, or null when that session
  /// has nothing to contribute to it. Weights stay in kg here; conversion to
  /// the display unit happens at the plotting site.
  double? _metricValue(Map<String, dynamic> session, LoadType loadType) {
    switch (_metric) {
      case ExerciseMetric.maxWeight:
        final value = (session['maxWeight'] as num?)?.toDouble();
        if (value == null) return null;
        // For bodyweight (0 kg added) and assisted (0 kg assistance = unassisted
        // milestone), 0 is a valid, meaningful top set — only exclude <= 0 for
        // external lifts.
        return loadType == LoadType.external
            ? (value <= 0 ? null : value)
            : (value < 0 ? null : value);
      case ExerciseMetric.estimatedOneRepMax:
        return (session['estimated1RM'] as num?)?.toDouble();
      case ExerciseMetric.volume:
        final value = (session['totalVolume'] as num?)?.toDouble();
        return (value == null || value <= 0) ? null : value;
      case ExerciseMetric.totalReps:
        final value = (session['totalReps'] as num?)?.toDouble();
        return (value == null || value <= 0) ? null : value;
    }
  }

  /// Formats a metric value for a tooltip, with a unit only where one applies.
  String _formatMetric(
    double value, {
    required String unit,
    required LoadType loadType,
  }) =>
      _metric == ExerciseMetric.maxWeight
          ? formatLoad(value, unit: unit, type: loadType)
          : _metric.isWeight
              ? formatWeight(value, unit: unit)
              : AppLocale.l10n.commonRepCount(value.round());

  /// Opens the workout behind a Recent Sessions row.
  ///
  /// The chart aggregates by day and holds no WorkoutSession, so the row
  /// carries only an id and the session is fetched on tap — cheaper than
  /// hydrating every workout in the list up front for the one you might open.
  Future<void> _openWorkout(int workoutId) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final progressProvider = context.read<ProgressProvider>();
    final workout = await progressProvider.getWorkoutById(workoutId);
    if (!mounted) return;

    if (workout == null) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).progressWorkoutGone)),
      );
      return;
    }
    await navigator.push(
      MaterialPageRoute(builder: (_) => WorkoutDetailScreen(workout: workout)),
    );
    if (!mounted) return;
    final selectedId = _selectedExerciseId;
    if (selectedId != null) {
      await progressProvider.loadExerciseProgress(selectedId);
    }
  }

  /// The note to show alongside a session's value, or null.
  ///
  /// The stored note belongs to that session's *heaviest* set. That is the set
  /// "Top set" plots, so the note describes exactly what you're looking at.
  /// Every other metric is derived from a different set or from all of them —
  /// the best estimated 1RM often comes from a lighter, higher-rep set — so
  /// attaching that note would caption the chart with a remark about a set the
  /// number has nothing to do with.
  String? _noteFor(Map<String, dynamic> session) =>
      _metric == ExerciseMetric.maxWeight ? session['note'] as String? : null;

  /// A tooltip's first line: the date, and that it was a deload week.
  String _pointHeader(Map<String, dynamic> session, bool deload) {
    final date = _formatDate(session['date'] as DateTime);
    return deload
        ? '$date · ${AppLocale.l10n.coachDeloadWeekTitle}'
        : date;
  }

  Widget _buildExerciseChart(
    BuildContext context,
    List<Map<String, dynamic>> progressData,
  ) {
    // Capture once during build() so fl_chart tooltip callbacks never call
    // context.watch() outside build().
    final unit = weightUnit;
    final loadType = context.read<ProgressProvider>().exerciseLoadType;
    // Only the sessions where the selected metric actually has a value. A day
    // with no qualifying set (no 1RM estimable from a 20-rep set, say) is
    // skipped rather than plotted as 0, which would draw a dip to the axis
    // that reads as a real drop in performance.
    final points = <({int index, double value})>[];
    for (var i = 0; i < progressData.length; i++) {
      final value = _metricValue(progressData[i], loadType);
      if (value != null) points.add((index: i, value: value));
    }

    if (points.isEmpty) {
      return SizedBox(
        height: _chartHeight,
        child: Center(
          child: Text(
            AppLocalizations.of(context).progressNoMetricData(_metric.localizedLabel(AppLocalizations.of(context)).toLowerCase()),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
      );
    }

    // Sessions in a deload week stay on the chart, but apart from the trend:
    // they were light on purpose, so no drop is drawn through them.
    final deloadWeeks =
        context.watch<CoachProvider>().deloadWeeks() ?? const [];
    final deload = [
      for (final point in points)
        deloadWeeks.any((d) =>
            d.contains(progressData[point.index]['date'] as DateTime)),
    ];

    // Plot in the display unit, not the stored kg — otherwise a lbs user
    // reads kg numbers off an axis labelled in nothing at all. Rep counts are
    // not weights and pass through unconverted.
    final spots = [
      for (var i = 0; i < points.length; i++)
        FlSpot(
          i.toDouble(),
          _metric.isWeight
              ? kgToUnit(points[i].value, unit)
              : points[i].value,
        ),
    ];

    final axis = computeNiceAxis(
      spots.map((s) => s.y).toList(),
      wholeNumbers: !_metric.isWeight,
    );
    final xBounds = computeXBounds(spots.length);
    final xLabelStep = points.length <= 5 ? 1 : (points.length / 5).ceil();
    final primary = Theme.of(context).colorScheme.primary;

    if (_chartStyle == ChartStyle.bar) {
      return _withDeloadLegend(deload, _buildExerciseBarChart(
        context,
        points: points,
        progressData: progressData,
        spots: spots,
        deload: deload,
        // Bars are read against zero, so the axis is recomputed from zero
        // rather than reusing the line chart's padded one. Keeping that axis
        // and merely forcing minY: 0 left the interval sized for a narrow
        // band — an 80-100 kg range gave a 5 kg step, which over a 0-105 axis
        // is twenty-one labels down the side.
        axis: computeNiceAxis(
          spots.map((s) => s.y).toList(),
          startAtZero: true,
          wholeNumbers: !_metric.isWeight,
        ),
        xLabelStep: xLabelStep,
        unit: unit,
        loadType: loadType,
      ));
    }

    final hasDeload = deload.contains(true);
    final fill = BarAreaData(
      show: true,
      color: primary.withValues(alpha: 0.2),
    );
    return _withDeloadLegend(deload, LineChart(
      LineChartData(
        minX: xBounds.minX,
        maxX: xBounds.maxX,
        minY: axis.minY,
        maxY: axis.maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: axis.interval,
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: buildLineTouchData(
          context,
          // The x axis indexes `points`, not `progressData` — sessions with no
          // value for this metric were filtered out — so the tooltip hops back
          // through the point to find its session.
          tooltipBuilder: (index) {
            final point = points[index.clamp(0, points.length - 1)];
            final session = progressData[point.index];
            return TooltipContent(
              header: _pointHeader(
                  session, deload[index.clamp(0, points.length - 1)]),
              value: _formatMetric(point.value, unit: unit, loadType: loadType),
              note: _noteFor(session),
            );
          },
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              interval: axis.interval,
              getTitlesWidget: (value, meta) => Text(
                formatChartAxisValue(
                  value,
                  interval: axis.interval,
                  abbreviateThousands: true,
                ),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: xLabelStep.toDouble(),
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (!shouldShowChartXLabel(index, points.length, xLabelStep)) {
                  return const SizedBox.shrink();
                }

                final date =
                    progressData[points[index].index]['date'] as DateTime;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${date.day}/${date.month}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          // With deload sessions the trend is a line of its own, from normal
          // session to normal session; the points below then carry no line.
          if (hasDeload)
            LineChartBarData(
              spots: [
                for (var i = 0; i < spots.length; i++)
                  if (!deload[i]) spots[i],
              ],
              isCurved: false,
              color: primary,
              barWidth: 3,
              dotData: const FlDotData(show: false),
              belowBarData: fill,
            ),
          LineChartBarData(
            spots: spots,
            // Straight segments, not a spline. A cubic Bezier through sparse
            // session points overshoots between them, drawing peaks above the
            // heaviest weight actually lifted — the chart inventing a lift
            // that never happened.
            isCurved: false,
            color: hasDeload ? Colors.transparent : primary,
            barWidth: 3,
            // Always show dots so every recorded weight is a visible,
            // tappable target.
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, bar, index) =>
                  FlDotCirclePainter(
                radius: spots.length <= 20 ? 4 : 2.5,
                color: deload[index]
                    ? Theme.of(context).colorScheme.surface
                    : primary,
                strokeWidth: deload[index] ? 2 : 1.5,
                strokeColor: deload[index]
                    ? primary
                    : Theme.of(context).colorScheme.surface,
              ),
            ),
            belowBarData: hasDeload ? null : fill,
          ),
        ],
      ),
    ));
  }

  static const double _chartHeight = 220;

  /// The chart, with a line on what its deload sessions look like if it has
  /// any.
  Widget _withDeloadLegend(List<bool> deload, Widget chart) {
    final primary = Theme.of(context).colorScheme.primary;
    final bars = _chartStyle == ChartStyle.bar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: _chartHeight, child: chart),
        if (deload.contains(true)) ...[
          const SizedBox(height: AppSpacing.sm),
          LegendChip(
            label: AppLocalizations.of(context).coachDeloadWeekTitle,
            color: bars ? primary.withValues(alpha: 0.35) : primary,
            hollow: !bars,
          ),
        ],
      ],
    );
  }
}

/// The exercise chart's metric and chart-type pickers (item 19).
///
/// A dropdown for the metric and a segmented button for the style: four
/// metrics is too many for segments on a phone, while two styles are too few
/// to be worth a dropdown.
class ChartControls extends StatelessWidget {
  const ChartControls({
    super.key,
    required this.metric,
    required this.style,
    required this.onMetricChanged,
    required this.onStyleChanged,
  });

  final ExerciseMetric metric;
  final ChartStyle style;
  final ValueChanged<ExerciseMetric> onMetricChanged;
  final ValueChanged<ChartStyle> onStyleChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<ExerciseMetric>(
            initialValue: metric,
            isDense: true,
            // Italian labels ("Serie migliore") are wider than the space left
            // by the chart-style toggle on a 360 dp phone: ellipsize instead.
            isExpanded: true,
            decoration: InputDecoration(
              labelText: AppLocalizations.of(context).progressMetric,
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: [
              for (final option in ExerciseMetric.values)
                DropdownMenuItem(
                  value: option,
                  child: Text(
                    option.localizedLabel(AppLocalizations.of(context)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) onMetricChanged(value);
            },
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SegmentedButton<ChartStyle>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: ChartStyle.line,
              icon: const Icon(Icons.show_chart, size: 18),
              tooltip: ChartStyle.line.localizedLabel(AppLocalizations.of(context)),
            ),
            ButtonSegment(
              value: ChartStyle.bar,
              icon: const Icon(Icons.bar_chart, size: 18),
              tooltip: ChartStyle.bar.localizedLabel(AppLocalizations.of(context)),
            ),
          ],
          selected: {style},
          onSelectionChanged: (selection) => onStyleChanged(selection.first),
        ),
      ],
    );
  }
}

/// The figure on a statistics card, on one line whatever its length: a second
/// one made its card taller than its neighbour.
class _StatValue extends StatelessWidget {
  const _StatValue(this.value);

  final String value;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          style: NumericTextStyles.title(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      );
}
