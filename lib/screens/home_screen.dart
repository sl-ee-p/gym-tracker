import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/home_block.dart';
import '../providers/body_provider.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../services/app_links.dart';
import 'body/body_screen.dart';
import 'body/food_screen.dart';
import 'customize_home_screen.dart';
import 'workout_heatmap_screen.dart';
import 'workout_screen.dart';
import 'exercises_screen.dart';
import 'progress_screen.dart';
import 'weight_tracking_screen.dart';
import '../l10n/app_localizations.dart';
import '../widgets/back_handler.dart';
import '../widgets/coach/coach_tab.dart';
import '../widgets/start_workout.dart';
import 'settings_screen.dart';
import 'workout_detail_screen.dart';
import 'templates_screen.dart';
import '../widgets/workout_elapsed_clock.dart';
import '../widgets/workout_heatmap_card.dart';
import '../widgets/weight_goal_card.dart';
import '../widgets/body/body_home_card.dart';
import '../utils/app_date.dart';
import '../l10n/app_locale.dart';
import '../l10n/l10n_format.dart';
import '../l10n/workout_title.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _workoutTab = 1;

  int _selectedIndex = 0;

  final List<Widget> _screens = [
    const DashboardTab(),
    const WorkoutScreen(),
    const ExercisesScreen(),
    const ProgressScreen(),
    // Coach replaced Weight (docs/COACH_V2.md B0): body weight is logged
    // from Progress → Body Weight and Home's quick actions.
    const CoachTab(),
  ];

  @override
  void initState() {
    super.initState();
    AppLinks.listen(_openLink);
    // The one the app was started with, once Home has a navigator over it.
    WidgetsBinding.instance.addPostFrameCallback((_) => _openLink());
  }

  @override
  void dispose() {
    AppLinks.listen(null);
    super.dispose();
  }

  /// Opens what a shortcut or a home-screen widget asked for over whatever is
  /// there: a page or a dialog the lifter was in the middle of stays under it.
  Future<void> _openLink() async {
    var link = await AppLinks.take();
    if (link == null || !mounted) return;
    // The macro tracker is for adults: a shortcut kept from before opens the
    // Body screen instead.
    if (link == AppLink.food &&
        context.read<UserProvider>().body.isMinorIn(DateTime.now().year)) {
      link = AppLink.body;
    }
    final top = OpenPages.instance.top;
    if (top?.settings.name == link.route.name) return;
    if (link == AppLink.workout && (top?.isFirst ?? true)) {
      // Its tab, or the same workout would be on two pages.
      setState(() => _selectedIndex = _workoutTab);
      return;
    }
    if (link == AppLink.workout) {
      await Navigator.of(context).push(workoutPage());
      return;
    }
    final page = switch (link) {
      AppLink.weight => const WeightTrackingScreen(),
      AppLink.food => FoodScreen(day: BodyProvider.now()),
      AppLink.heatmap => const WorkoutHeatmapScreen(),
      AppLink.body || AppLink.workout => const BodyScreen(),
    };
    if (link == AppLink.food) {
      // Which foods are frequent, and what the day holds already.
      await context.read<BodyProvider>().ensureLoaded();
      if (!mounted) return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(settings: link.route, builder: (_) => page),
    );
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  /// Android's back button used to close the app from any tab, because
  /// switching tabs pushes nothing onto the Navigator — there was never
  /// anything for the system pop to consume. Back now steps to Home first, and
  /// only leaves the app from Home, which is what every other Android app with
  /// a bottom nav does.
  ///
  /// [BackHandler] leaves it to the tab first, if that has somewhere to go
  /// back to itself (Progress's own tabs, the open rest timer).
  /// Pushed routes (Settings, Templates, workout detail) sit above this and
  /// still pop normally.
  void _handleSystemBack() => setState(() => _selectedIndex = 0);

  @override
  Widget build(BuildContext context) {
    return BackHandler(
      enabled: _selectedIndex != 0,
      onBack: _handleSystemBack,
      child: Scaffold(
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: KeyedSubtree(
            key: ValueKey(_selectedIndex),
            child: _screens[_selectedIndex],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _onItemTapped,
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: AppLocalizations.of(context).navHome,
            ),
            NavigationDestination(
              icon: Icon(Icons.fitness_center_outlined),
              selectedIcon: Icon(Icons.fitness_center),
              label: AppLocalizations.of(context).navWorkout,
            ),
            NavigationDestination(
              icon: Icon(Icons.list_outlined),
              selectedIcon: Icon(Icons.list),
              label: AppLocalizations.of(context).navExercises,
            ),
            NavigationDestination(
              icon: Icon(Icons.trending_up_outlined),
              selectedIcon: Icon(Icons.trending_up),
              label: AppLocalizations.of(context).navProgress,
            ),
            NavigationDestination(
              icon: const Icon(Icons.auto_graph_outlined),
              selectedIcon: const Icon(Icons.auto_graph),
              label: AppLocalizations.of(context).coachTitle,
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardTab extends StatelessWidget {
  const DashboardTab({super.key});

  @override
  Widget build(BuildContext context) {
    // Listened to, not read: reordering or hiding a block in the customise
    // screen has to repaint this immediately. Only these two: the profile
    // also changes for every rest timer and backup.
    final layout = HomeLayoutCodec.parse(
        context.select<UserProvider, String?>((user) => user.homeLayout));
    final hasTarget = context
        .select<UserProvider, bool>((user) => user.targetWeight != null);
    final blocks = layout
        .visible
        // No goal, no card — dropped here rather than rendered empty, so it
        // doesn't leave a gap between its neighbours.
        .where((block) =>
            block != HomeBlock.weightGoal || hasTarget)
        // Some screens' tests run without the body data.
        .where((block) =>
            block != HomeBlock.body ||
            Provider.of<BodyProvider?>(context, listen: false) != null)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('PlateLog'),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: AppLocalizations.of(context).homeCustomise,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CustomizeHomeScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: AppLocalizations.of(context).commonSettings,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: blocks.isEmpty
          ? const _AllBlocksHidden()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final block in blocks) ...[
                    _blockFor(context, block, layout.hidden),
                    const SizedBox(height: 24),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _blockFor(
    BuildContext context,
    HomeBlock block,
    Set<HomeBlock> hiddenBlocks,
  ) {
    switch (block) {
      case HomeBlock.welcome:
        return _welcomeBlock(context);
      case HomeBlock.workout:
        return _workoutBlock(context);
      case HomeBlock.body:
        return const BodyHomeCard();
      case HomeBlock.quickActions:
        return _quickActionsBlock(
          context,
          // Without its card there would be no other way to the Body screen.
          body: hiddenBlocks.contains(HomeBlock.body) &&
              Provider.of<BodyProvider?>(context, listen: false) != null,
        );
      case HomeBlock.heatmap:
        return _heatmapBlock(context);
      case HomeBlock.recent:
        return _recentBlock(context);
      case HomeBlock.weightGoal:
        return const WeightGoalCard(showWhenEmpty: false);
    }
  }

  Widget _welcomeBlock(BuildContext context) {
    return Consumer<UserProvider>(
      builder: (context, userProvider, child) {
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(
                    Icons.person,
                    size: 30,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userProvider.hasName
                            ? AppLocalizations.of(context).homeWelcome(userProvider.userName)
                            : AppLocalizations.of(context).homeWelcomeUnnamed,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      if (userProvider.currentWeight != null)
                        Text(
                          AppLocalizations.of(context).homeCurrentWeight(userProvider.formatWeight(userProvider.currentWeight!)),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _workoutBlock(BuildContext context) {
    return Builder(
      builder: (context) {
        // All it shows of the running workout: not its sets.
        context.select<WorkoutProvider, Object>(
          (w) => (w.activeWorkout, w.backfillStart, w.workoutStartTime),
        );
        final workoutProvider = context.read<WorkoutProvider>();
        if (workoutProvider.hasActiveWorkout) {
          return Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.play_circle,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppLocalizations.of(context).homeActiveWorkout,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    workoutProvider.activeWorkout?.name ?? AppLocalizations.of(context).homeWorkoutInProgress,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // A past workout has no clock running, as in its own screen.
                  if (workoutProvider.backfillStart case final start?)
                    Text(
                      AppLocalizations.of(context).workoutBackfillHeader(
                        L10nFormat.date(start),
                        L10nFormat.clock(start),
                      ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                    )
                  else if (workoutProvider.workoutStartTime != null)
                    ElapsedTime(
                      startTime: workoutProvider.workoutStartTime,
                      builder: (context, elapsed) => Text(
                        AppLocalizations.of(context).homeDuration(_formatDuration(elapsed)),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        Navigator.of(context).push(workoutPage());
                      },
                      child: Text(AppLocalizations.of(context).commonContinueWorkout),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).homeReady,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  AppLocalizations.of(context).homeReadyBody,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => startWorkoutWith(
                      context,
                      (workouts) => workouts.startWorkout(),
                    ),
                    icon: const Icon(Icons.add),
                    label: Text(AppLocalizations.of(context).commonStartWorkout),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _quickActionsBlock(BuildContext context, {required bool body}) {
    // Two lines of the label always fit, however large the phone's text.
    final tileHeight = math.max(
      (MediaQuery.sizeOf(context).width - 44) / 3,
      80 + MediaQuery.textScalerOf(context).scale(20) * 2,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context).homeQuickActions,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: tileHeight,
          ),
          children: [
            _QuickActionCard(
              title: AppLocalizations.of(context).homeLogWeight,
              icon: Icons.monitor_weight,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const WeightTrackingScreen()),
                );
              },
            ),
            _QuickActionCard(
              title: AppLocalizations.of(context).homeViewProgress,
              icon: Icons.trending_up,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ProgressScreen()),
                );
              },
            ),
            _QuickActionCard(
              title: AppLocalizations.of(context).homeBrowseExercises,
              icon: Icons.list,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ExercisesScreen()),
                );
              },
            ),
            _QuickActionCard(
              title: AppLocalizations.of(context).commonSettings,
              icon: Icons.settings,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              },
            ),
            _QuickActionCard(
              title: AppLocalizations.of(context).commonTemplates,
              icon: Icons.playlist_add_check,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TemplatesScreen()),
                );
              },
            ),
            if (body)
              _QuickActionCard(
                title: AppLocalizations.of(context).bodyTitle,
                icon: Icons.accessibility_new,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BodyScreen()),
                  );
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _heatmapBlock(BuildContext context) {
    return const WorkoutHeatmapCard();
  }

  Widget _recentBlock(BuildContext context) {
    return Builder(
      builder: (context) {
        // Finished workouts only: this stays mounted under the workout screen
        // and needn't be built with every set. The names listen for the rest.
        context.select<WorkoutProvider, int>((w) => w.historyVersion);
        final workoutProvider = context.read<WorkoutProvider>();
        final recentWorkouts = workoutProvider.workoutHistory
            .where((workout) => workout.isCompleted)
            .take(3)
            .toList();
        if (recentWorkouts.isEmpty) {
          return const SizedBox.shrink();
        }
        final namer = workoutNamerOf(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).homeRecentWorkouts,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            ...recentWorkouts.map((workout) => Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: const Icon(Icons.fitness_center),
                ),
                title: Text(workoutDisplayName(
                  AppLocalizations.of(context),
                  namer,
                  workout,
                  workoutProvider.cachedSetsFor(workout.id!),
                )),
                subtitle: Text(_formatDate(workout.date)),
                trailing: workout.duration != null 
                    ? Text(_formatDuration(workout.duration!))
                    : null,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => WorkoutDetailScreen(workout: workout),
                  ),
                ),
              ),
            )),
          ],
        );
      },
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    
    if (hours > 0) {
      return AppLocale.l10n.durationHoursMinutes(hours, minutes);
    } else {
      return AppLocale.l10n.durationMinutes(minutes);
    }
  }
  
  String _formatDate(DateTime date) {
    // daysBetween, not today.difference(entryDate).inDays: two local
    // midnights are 23 or 25 hours apart across a DST transition, so the
    // truncating division silently reported "Yesterday" for today.
    final difference = daysBetween(date, DateTime.now());

    if (difference == 0) {
      return AppLocale.l10n.commonToday;
    } else if (difference == 1) {
      return AppLocale.l10n.commonYesterday;
    } else if (difference > 1 && difference < 7) {
      return AppLocale.l10n.commonDaysAgo(difference);
    } else {
      return L10nFormat.date(date);
    }
  }
}

class _QuickActionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 32,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
/// Shown when every dashboard block has been hidden. The customise screen
/// warns about this, but there still has to be a way back from it.
class _AllBlocksHidden extends StatelessWidget {
  const _AllBlocksHidden();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.dashboard_customize_outlined,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context).homeEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).homeEmptyBody,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CustomizeHomeScreen()),
              ),
              icon: const Icon(Icons.tune),
              label: Text(AppLocalizations.of(context).homeCustomise),
            ),
          ],
        ),
      ),
    );
  }
}
