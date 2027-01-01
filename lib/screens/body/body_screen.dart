import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/body_light.dart';
import '../../body/body_math.dart';
import '../../body/body_region.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_spacing.dart';
import '../../utils/body_regions.dart';
import '../../utils/length_format.dart';
import '../../widgets/app_overflow_menu.dart';
import '../../widgets/body/body_scene.dart';
import '../../widgets/body/body_state.dart';
import '../../widgets/body/girth_callouts.dart';
import '../../widgets/body/habit_tile.dart';
import '../../widgets/body/macro_tile.dart';
import '../../widgets/body/stage_pills.dart';
import '../../widgets/system_nav_bar_spacer.dart';
import 'body_labels.dart';
import 'muscle_sheet.dart';
import 'photos_panel.dart';
import 'plan_panel.dart';
import 'progress_panel.dart';
import 'shape_edit.dart';
import 'shape_panel.dart';
import 'today_panel.dart';

enum BodyTab { today, shape, photos, plan, progress }

/// The 3D body with everything around it: today's sets and habits, the
/// lifter's shape, their plan and their progress (docs/plans/09-body.md).
class BodyScreen extends StatefulWidget {
  const BodyScreen({super.key, this.initialTab = BodyTab.today});

  final BodyTab initialTab;

  @override
  State<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends State<BodyScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(
    length: BodyTab.values.length,
    initialIndex: widget.initialTab.index,
    vsync: this,
  )..addListener(_onTab);
  late BodyTab _tab = widget.initialTab;
  final _scene = BodySceneController();
  final _scroll = ScrollController();
  final _tapes = ValueNotifier<TapeEnds>(const {});

  /// What the figure glows with; null is how recovered it is.
  GlowPeriod? _period = GlowPeriod.today;
  bool _forecast = false;
  Map<BodyRegion, SetCount>? _setsBefore;

  @override
  void initState() {
    super.initState();
    unawaited(context.read<BodyProvider>().refresh());
  }

  @override
  void dispose() {
    _tabs.dispose();
    _scene.dispose();
    _scroll.dispose();
    _tapes.dispose();
    super.dispose();
  }

  void _onTab() {
    final tab = BodyTab.values[_tabs.index];
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _forecast = false;
      _period = tab == BodyTab.today ? GlowPeriod.today : GlowPeriod.week;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// New sets since the last look flare up, each on its muscle.
  void _flashNew(BodyState state) {
    final sets = state.setsIn(GlowPeriod.today);
    final before = _setsBefore;
    _setsBefore = sets;
    if (before == null) return;
    BodyRegion? most;
    for (final region in BodyRegion.values) {
      final added = (sets[region]?.total ?? 0) - (before[region]?.total ?? 0);
      if (added <= 0) continue;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scene.flash(region);
      });
      most ??= region;
    }
    if (most case final region?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scene.show(region);
      });
    }
  }

  /// Up to the figure, turned to [region].
  void _showMuscle(BodyRegion region) {
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
    _scene
      ..show(region)
      ..flash(region);
  }

  Future<void> _openMuscle(BodyRegion region) async {
    _scene
      ..show(region)
      ..flash(region);
    await showMuscleSheet(context, region);
  }

  /// What was built last. Under another page it is kept as it is: saving a
  /// food there would otherwise build this one, and the figure, each time.
  Widget? _page;

  @override
  Widget build(BuildContext context) {
    final page = _page;
    if (page != null && !TickerMode.valuesOf(context).enabled) return page;
    return _page = _build(context);
  }

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = BodyState.of(context);
    if (context.select<BodyProvider, bool>((body) => body.isLoaded)) {
      _flashNew(state);
    }
    return PopScope(
      canPop: _tab == BodyTab.today,
      // Back steps to the first tab before leaving, as in Progress.
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _tabs.animateTo(0);
      },
      child: Scaffold(
        // Only the sheets over it have fields: the stage stays as tall as it
        // is, or every step of the keyboard would paint it again.
        resizeToAvoidBottomInset: false,
        bottomNavigationBar: const SystemNavBarSpacer(),
        appBar: AppBar(
          title: Text(l10n.bodyTitle),
          actions: [_LightMenu(chosen: state.settings.light)],
          bottom: TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final tab in BodyTab.values)
                Tab(
                  text: switch (tab) {
                    BodyTab.today => l10n.bodyTabToday,
                    BodyTab.shape => l10n.bodyTabShape,
                    BodyTab.photos => l10n.bodyTabPhotos,
                    BodyTab.plan => l10n.bodyTabPlan,
                    BodyTab.progress => l10n.bodyTabProgress,
                  },
                ),
            ],
          ),
        ),
        body: LayoutBuilder(
          builder: (context, constraints) => ListView(
            controller: _scroll,
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            children: [
              SizedBox(
                height: _stageHeight(constraints.biggest),
                child: _stage(context, state),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: KeyedSubtree(
                      key: ValueKey(_tab),
                      child: _panel(state),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Most of the screen on Today, where the figure is the page; enough to
  /// see it change on the others. Never less than the tiles need.
  double _stageHeight(Size room) => switch (_tab) {
    BodyTab.today => (room.height - 72).clamp(540.0, 760.0),
    BodyTab.shape => (room.height * .74).clamp(480.0, 640.0),
    _ => (room.height * .58).clamp(380.0, 560.0),
  };

  Widget _panel(BodyState state) => switch (_tab) {
    BodyTab.today => TodayPanel(state: state),
    BodyTab.shape => ShapePanel(
      state: state,
      forecast: _forecast,
      onForecast: (on) => setState(() => _forecast = on),
    ),
    BodyTab.photos => PhotosPanel(
      state: state,
      onShaped: () => _tabs.animateTo(BodyTab.shape.index),
    ),
    BodyTab.plan => PlanPanel(state: state),
    BodyTab.progress => ProgressPanel(
      state: state,
      onMuscle: _openMuscle,
      onShow: _showMuscle,
    ),
  };

  Widget _stage(BuildContext context, BodyState state) {
    final l10n = AppLocalizations.of(context);
    final shape = _tab == BodyTab.shape && _forecast && !state.isMinor
        ? state.inTwelveWeeks
        : state.shape;
    final header = _tab == BodyTab.today;
    final pinned = state.pinnedHabits;
    return Stack(
      children: [
        Positioned.fill(
          child: BodyScene(
            shape: shape,
            controller: _scene,
            light: state.settings.light ?? BodyLight.at(state.now),
            heat: switch (_tab) {
              BodyTab.shape ||
              BodyTab.photos => List.filled(BodyRegion.values.length, 0),
              BodyTab.plan => PlanPanel.heatOf(state),
              _ => state.heat(_period),
            },
            score: state.settings.hideDayScore
                ? null
                : state.score.points / 100,
            showTapes: _tab == BodyTab.shape || _tab == BodyTab.photos,
            onTapes: _tab == BodyTab.shape ? _onTapes : null,
            lively: true,
            onTapRegion: _openMuscle,
            semanticLabel: l10n.bodyFigureLabel,
            padding: EdgeInsets.only(top: header ? 58 : 4, bottom: 50),
          ),
        ),
        if (header) ...[
          Positioned(
            top: AppSpacing.md,
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            child: TodayHeader(state: state),
          ),
          Positioned(
            top: 74,
            bottom: 122,
            left: AppSpacing.md,
            child: _tiles([
              if (pinned.isNotEmpty)
                HabitTile(habit: pinned.first, state: state),
              if (!state.isMinor) MacroTile(state: state),
            ]),
          ),
          Positioned(
            top: 74,
            bottom: 122,
            right: AppSpacing.md,
            child: _tiles([
              for (final habit in pinned.skip(1))
                HabitTile(habit: habit, state: state),
            ]),
          ),
        ],
        if (_tab == BodyTab.shape)
          Positioned.fill(
            bottom: 60,
            child: GirthCallouts(
              tapes: _tapes,
              shape: shape,
              before: _forecast ? state.shape : null,
              lengthUnit: lengthUnitFor(
                context.select<UserProvider, String>((u) => u.weightUnit),
              ),
              onEdit: (girth) => editGirth(context, state, girth),
            ),
          ),
        if (_period == null &&
            (_tab == BodyTab.today || _tab == BodyTab.progress))
          Positioned(
            left: AppSpacing.md,
            right: AppSpacing.md,
            bottom: 54,
            child: Center(child: _StageNote(l10n.recoveryLegend)),
          ),
        Positioned(
          left: AppSpacing.md,
          right: AppSpacing.md,
          bottom: AppSpacing.xs,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_tab == BodyTab.today || _tab == BodyTab.progress) ...[
                  StagePills<GlowPeriod?>(
                    choices: {
                      for (final period in GlowPeriod.values)
                        period: period.label(l10n),
                      null: l10n.recoveryTitle,
                    },
                    icons: const {null: Icons.battery_charging_full},
                    spoken: {
                      for (final period in GlowPeriod.values)
                        if (period != GlowPeriod.today)
                          period: l10n.bodyPhotoDays(period.days),
                    },
                    selected: _period,
                    onSelected: (period) => setState(() => _period = period),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                ValueListenableBuilder(
                  valueListenable: _scene.facing,
                  builder: (context, facing, _) => StagePills(
                    choices: {
                      BodySceneController.front: l10n.bodyViewFront,
                      BodySceneController.side: l10n.bodyViewSide,
                      BodySceneController.back: l10n.bodyViewBack,
                    },
                    selected: facing,
                    onSelected: _scene.turnTo,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Beside the head and beside the legs, where the figure is narrow.
  Widget _tiles(List<Widget> tiles) => LayoutBuilder(
    builder: (context, constraints) => FittedBox(
      fit: BoxFit.scaleDown,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: tiles,
        ),
      ),
    ),
  );

  void _onTapes(TapeEnds ends) {
    if (!mounted || mapEquals(ends, _tapes.value)) return;
    _tapes.value = ends;
  }
}

/// A word over the stage about what it shows.
class _StageNote extends StatelessWidget {
  const _StageNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerLow.withValues(alpha: .86),
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          text,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Picks the studio's light, or lets the clock do it.
class _LightMenu extends StatelessWidget {
  const _LightMenu({required this.chosen});

  final BodyLight? chosen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final user = context.read<UserProvider>();
    AppMenuItem item(BodyLight? light, String label, IconData icon) =>
        AppMenuItem(
          label: label,
          icon: icon,
          isSelected: light == chosen,
          onSelected: () =>
              user.updateBody((b) => b.copyWith(light: () => light)),
        );
    return AppOverflowMenu(
      icon: chosen?.icon ?? Icons.brightness_auto_outlined,
      tooltip: l10n.bodyLight,
      items: [
        item(null, l10n.bodyLightAuto, Icons.schedule),
        for (final light in BodyLight.values)
          item(light, light.label(l10n), light.icon),
      ],
    );
  }
}
