import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';
import '../providers/body_provider.dart';
import '../providers/user_provider.dart';
import '../screens/body/body_labels.dart';
import '../services/home_widget_service.dart';
import 'body/body_state.dart';
import 'body/macro_tile.dart';
import 'home_widget_habits_canvas.dart';

/// Keeps the habits widget on the home screen in step with the day: after a
/// habit, a food or a finished workout, a change of settings, and as the app
/// comes and goes. Sets of a running workout wait until one of these.
///
/// The Body screen's data is read for it only when such a widget is there. If
/// Home shows its card anyway, the picture is ready before the widget is.
class HabitsWidgetSync extends StatefulWidget {
  const HabitsWidgetSync({super.key, required this.child});

  final Widget child;

  /// Taps on a habit come in rows: one picture for all of them.
  static const pause = Duration(seconds: 1);

  @override
  State<HabitsWidgetSync> createState() => _HabitsWidgetSyncState();
}

class _HabitsWidgetSyncState extends State<HabitsWidgetSync>
    with WidgetsBindingObserver {
  late final BodyProvider _body = context.read<BodyProvider>();
  late final UserProvider _user = context.read<UserProvider>();
  Timer? _soon;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _body.addListener(_onChange);
    _user.addListener(_onChange);
    unawaited(_openForWidget());
  }

  @override
  void dispose() {
    _soon?.cancel();
    _body.removeListener(_onChange);
    _user.removeListener(_onChange);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_openForWidget());
    // On the way to the home screen, where the widget is looked at.
    if (state == AppLifecycleState.inactive) _draw();
  }

  Future<void> _openForWidget() async {
    if (!_body.isLoaded && await HomeWidgetService.hasHabitsWidget()) {
      await _body.ensureLoaded();
    }
    if (mounted) _onChange();
  }

  void _onChange() {
    _soon?.cancel();
    _soon = Timer(HabitsWidgetSync.pause, _draw);
  }

  void _draw() {
    _soon?.cancel();
    if (!mounted || !_body.isLoaded) return;
    unawaited(
      HomeWidgetService.refreshHabits(habitsGlanceOf(context), (
        mode: _user.themeMode,
        accentLight: _user.accentColorLight,
        accentDark: _user.accentColorDark,
        highlightLight: _user.highlightColorLight,
        highlightDark: _user.highlightColorDark,
      )),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The day as Home's Body card shows it: the pinned habits, the macros for
/// adults, and the score unless it is hidden.
@visibleForTesting
HabitsGlance habitsGlanceOf(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final state = BodyState.read(context);
  final settings = state.settings;
  final format = HabitFormat(context, settings);
  final day =
      '${L10nFormat.weekdayShort(state.now.weekday)} '
      '${L10nFormat.monthDay(state.now)}';
  final score = settings.hideDayScore ? null : state.score.points;
  final habits = state.pinnedHabits;
  return HabitsGlance(
    day: day,
    score: score == null ? null : '$score',
    scoreOf: l10n.bodyScoreOf,
    habits: [
      for (final habit in habits)
        (
          habit: habit,
          progress: state.habitProgress(habit),
          amount: format.full(habit, state.habitValue(habit)),
        ),
    ],
    macros: state.isMinor
        ? null
        : (
            progress: state.macroProgress(state.eaten, state.now),
            isProteinOnly: settings.hideCalories,
            amount: settings.hideCalories
                ? '${formatWhole(context, state.eaten.protein)} g'
                : '${formatWhole(context, state.eaten.kcal)} kcal',
          ),
    spoken: [
      day,
      if (score != null) '$score ${l10n.bodyScoreOf}',
      for (final habit in habits)
        '${habit.label(l10n)}: '
            '${format.full(habit, state.habitValue(habit))}',
      if (!state.isMinor) '${l10n.macroTitle}: ${macroSummary(context, state)}',
    ].join('. '),
  );
}
