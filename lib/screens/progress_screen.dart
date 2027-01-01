import '../l10n/app_localizations.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/progress_date_range.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../utils/app_spacing.dart';
import '../widgets/app_overflow_menu.dart';
import '../widgets/back_handler.dart';
import 'analytics_tab.dart';
import 'workout_history_screen.dart';
import '../l10n/enum_labels.dart';
import '../widgets/system_nav_bar_spacer.dart';
import 'progress/exercise_progress_tab.dart';
import 'progress/body_weight_tab.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, this.initialExerciseId});

  /// Preselects the Exercise tab's dropdown, e.g. when arriving here from a
  /// workout's "See stats" action. Ignored once the user picks a different
  /// exercise — that pick becomes the new remembered default as usual.
  final int? initialExerciseId;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> with TickerProviderStateMixin {
  late TabController _tabController;

  /// Read from the profile rather than held here. This screen is rebuilt from
  /// scratch every time you switch nav tabs (the shell uses an
  /// AnimatedSwitcher), so a local field reset to the default on every visit
  /// while the provider kept the range you'd actually picked — the chip and
  /// the data disagreed. Persisting it also carries the choice across
  /// restarts.
  ProgressDateRange get _selectedRange =>
      ProgressDateRange.fromName(context.watch<UserProvider>().progressDateRange);

  /// Tracked separately from `_tabController.index` so `canPop` below is
  /// recomputed when it changes. A TabBar rebuilds itself on a swipe, but this
  /// State does not, so reading the controller directly in build would leave
  /// the back-button behaviour stuck at whatever tab was active last build.
  int _tabIndex = 0;
  int? _requestedExerciseId;
  int _exerciseRequestId = 0;

  /// History has date filters of its own: the range above the charts doesn't
  /// touch it, so it isn't shown there.
  static const _historyTab = 3;

  @override
  void initState() {
    super.initState();
    _requestedExerciseId = widget.initialExerciseId;
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_onTabChanged);
  }

  void _openExerciseProgress(int exerciseId) {
    setState(() {
      _requestedExerciseId = exerciseId;
      _exerciseRequestId++;
    });
    _tabController.animateTo(0);
  }

  void _onTabChanged() {
    if (_tabController.index == _tabIndex) return;
    setState(() => _tabIndex = _tabController.index);
  }

  Future<void> _applyDateRange(ProgressDateRange range) async {
    final progressProvider = context.read<ProgressProvider>();
    await context.read<UserProvider>().updateProgressDateRange(range.name);
    if (!mounted) return;
    range.applyTo(progressProvider);

    final futures = <Future<void>>[
      progressProvider.loadWeightProgress(),
    ];
    if (progressProvider.selectedExerciseId != null) {
      futures.insert(
        0,
        progressProvider
            .loadExerciseProgress(progressProvider.selectedExerciseId!),
      );
    }
    await Future.wait(futures);
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  /// Back steps to the first tab before leaving the screen, mirroring how the
  /// bottom nav behaves in HomeScreen — a tab switch isn't a route, so without
  /// this the gesture skips straight past three tabs of context.
  void _handleSystemBack() => _tabController.animateTo(0);

  @override
  Widget build(BuildContext context) {
    return BackHandler(
      enabled: _tabIndex != 0,
      onBack: _handleSystemBack,
      child: Scaffold(
        // Zero as a tab, where the shell's bar has taken the inset.
        bottomNavigationBar: const SystemNavBarSpacer(),
        appBar: AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(AppLocalizations.of(context).navProgress),
              // The active range has to be visible on the screen itself: a
              // filter you can't see is indistinguishable from missing data.
              if (_tabIndex != _historyTab) ...[
                const SizedBox(width: AppSpacing.sm),
                Chip(
                  label: Text(
                    _selectedRange.localizedShortLabel(AppLocalizations.of(context)),
                    // "90g" in Italian is ninety grams.
                    semanticsLabel: _selectedRange.localizedLabel(AppLocalizations.of(context)),
                  ),
                  labelStyle: Theme.of(context).textTheme.labelSmall,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: EdgeInsets.zero,
                ),
              ],
            ],
          ),
          bottom: TabBar(
            controller: _tabController,
            // Scrollable now that there are four: fixed tabs squeeze the
            // labels to the point of truncation on a narrow phone.
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: AppLocalizations.of(context).progressTabExercise),
              Tab(text: AppLocalizations.of(context).progressTabAnalytics),
              Tab(text: AppLocalizations.of(context).progressTabBodyWeight),
              Tab(text: AppLocalizations.of(context).progressTabHistory),
            ],
          ),
          actions: [
            if (_tabIndex != _historyTab)
              AppOverflowMenu(
                icon: Icons.date_range,
                tooltip: AppLocalizations.of(context).progressDateRange,
                items: [
                  for (final range in ProgressDateRange.values)
                    AppMenuItem(
                      label: range.localizedLabel(AppLocalizations.of(context)),
                      icon: range.icon,
                      isSelected: range == _selectedRange,
                      onSelected: () => _applyDateRange(range),
                    ),
                ],
              ),
          ],
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            ExerciseProgressTab(
              initialExerciseId: _requestedExerciseId,
              selectionRequestId: _exerciseRequestId,
            ),
            AnalyticsTab(onOpenExercise: _openExerciseProgress),
            const WeightProgressTab(),
            const WorkoutHistoryScreen(),
          ],
        ),
      ),
    );
  }
}
