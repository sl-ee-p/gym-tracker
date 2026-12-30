import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../models/habit_definition.dart';
import '../../providers/body_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/body/body_state.dart';
import '../../widgets/body/habit_icon.dart';
import '../../widgets/body/habit_tile.dart';
import 'body_labels.dart';
import 'day_nav.dart';
import 'habit_editor.dart';
import 'panel_parts.dart';

/// A habit on [day] (today if left out), any day before it, and how steadily
/// it is kept.
Future<void> showHabitSheet(
  BuildContext context,
  HabitDefinition habit, {
  DateTime? day,
}) => showAppSheet<void>(
  context: context,
  builder: (_) => _HabitSheet(habit: habit, day: day),
);

class _HabitSheet extends StatefulWidget {
  const _HabitSheet({required this.habit, required this.day});

  final HabitDefinition habit;
  final DateTime? day;

  @override
  State<_HabitSheet> createState() => _HabitSheetState();
}

class _HabitSheetState extends State<_HabitSheet> {
  /// Null is today, also past midnight.
  late DateTime? _day = widget.day;
  final _text = TextEditingController();
  final _focus = FocusNode();

  /// The number the field was last filled with: one typed isn't overwritten
  /// by its own saving.
  double? _filled;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _fill(double shown) {
    if (_filled == shown) return;
    _filled = shown;
    _text.text = shown == 0 ? '' : formatDecimal(shown);
  }

  void _typed(HabitDefinition habit, HabitFormat format) {
    final shown = _text.text.trim().isEmpty
        ? 0.0
        : double.tryParse(_text.text.replaceAll(',', '.'));
    if (shown == null) return;
    final asked = format.stored(habit, shown);
    final stored = habit.clean(asked);
    // Cut off at the most there can be: the field says so.
    _filled = (stored - asked).abs() < .01 ? format.shown(habit, stored) : null;
    context.read<BodyProvider>().setHabit(habit, stored, day: _day);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final state = BodyState.of(context);
    // As it is now: it may just have been edited, or taken off the list.
    final habit =
        state.habitList.where((h) => h.isSameAs(widget.habit)).firstOrNull ??
        widget.habit;
    final format = HabitFormat(context, state.settings);
    final day = _day ?? state.now;
    final value = state.habitValue(habit, day);
    _fill(format.shown(habit, value));
    final step = state.habitStep(habit);
    final (:done, :days) = state.habitRecently(habit);
    final body = context.read<BodyProvider>();
    if (_day != null && !body.hasDiaryOf(_day!)) {
      unawaited(body.reachBack(_day!));
    }

    void show(DateTime to) => setState(() {
      _day = isSameDay(to, state.now) ? null : to;
      _filled = null;
    });

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.xl +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HabitIcon(
                habit: habit,
                progress: state.habitProgress(habit, day),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  habit.label(l10n),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: () => editHabit(context, habit),
                icon: const Icon(Icons.tune),
                tooltip: l10n.habitSettings,
              ),
            ],
          ),
          if (habit.cue case final cue? when cue.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                cue,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          DayNav(day: day, onDay: show),
          const SizedBox(height: AppSpacing.xs),
          if (habit.isCheck)
            _CheckButton(
              isDone: value > 0,
              onPressed: habit.isAutomatic && _day != null
                  ? null
                  : () => toggleHabit(context, state, habit, day: _day),
            )
          else
            Row(
              children: [
                IconButton.filledTonal(
                  onPressed: value <= 0
                      ? null
                      : () => body.changeHabit(habit, -step, day: _day),
                  icon: const Icon(Icons.remove),
                  tooltip: l10n.bodyHabitLess(habit.label(l10n)),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      LengthLimitingTextInputFormatter(7),
                    ],
                    decoration: InputDecoration(
                      hintText: '0',
                      labelText: l10n.habitTargetOf(
                        format.full(habit, state.habitTarget(habit, day)),
                      ),
                      suffixText: format.unit(habit, value),
                    ),
                    onChanged: (_) => _typed(habit, format),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                IconButton.filledTonal(
                  onPressed: value >= habit.most
                      ? null
                      : () => body.changeHabit(habit, step, day: _day),
                  icon: const Icon(Icons.add),
                  tooltip: l10n.bodyHabitMore(habit.label(l10n)),
                ),
              ],
            ),
          if (habit.hint(l10n) case final hint?) ...[
            const SizedBox(height: AppSpacing.sm),
            PanelNote(hint),
          ],
          const SizedBox(height: AppSpacing.lg),
          _FiveWeeksOf(habit: habit, state: state, picked: day, onPick: show),
          const SizedBox(height: AppSpacing.md),
          Text(
            l10n.habitThisWeek(state.habitThisWeek(habit), habit.weeklyTarget),
            style: theme.textTheme.titleSmall,
          ),
          if (days > 0) ...[
            const SizedBox(height: 2),
            Text(
              l10n.habitLastDays(done, days, (done / days * 100).round()),
              style: theme.textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.habitNoStreak,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckButton extends StatelessWidget {
  const _CheckButton({required this.isDone, required this.onPressed});

  final bool isDone;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return isDone
        ? FilledButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.check),
            label: Text(l10n.habitDone),
          )
        : OutlinedButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.radio_button_unchecked),
            label: Text(l10n.habitMarkDone),
          );
  }
}

/// Five weeks of days, today last, each as bright as it was full. A tap goes
/// to that day.
class _FiveWeeksOf extends StatelessWidget {
  const _FiveWeeksOf({
    required this.habit,
    required this.state,
    required this.picked,
    required this.onPick,
  });

  final HabitDefinition habit;
  final BodyState state;
  final DateTime picked;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final format = HabitFormat(context, state.settings);
    final today = startOfDay(state.now);
    Widget cell(DateTime day) {
      final progress = state.habitProgress(habit, day);
      return Semantics(
        button: true,
        selected: isSameDay(day, picked),
        label:
            '${dayLabel(l10n, day)}: '
            '${format.full(habit, state.habitValue(habit, day))}',
        excludeSemantics: true,
        onTap: () => onPick(day),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => onPick(day),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Container(
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Color.lerp(
                  scheme.surfaceContainerHighest,
                  progress >= 1 ? scheme.secondary : scheme.primary,
                  progress == 0 ? 0 : .2 + .8 * progress,
                ),
                borderRadius: BorderRadius.circular(6),
                border: isSameDay(day, picked)
                    ? Border.all(color: scheme.onSurface, width: 2)
                    : null,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (var i = 6; i >= 0; i--) ...[
              if (i < 6) const SizedBox(width: 6),
              Expanded(
                child: ExcludeSemantics(
                  child: Text(
                    L10nFormat.weekdayNarrow(addDays(today, -i).weekday),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            ],
          ],
        ),
        for (var week = 4; week >= 0; week--)
          Row(
            children: [
              for (var i = 6; i >= 0; i--) ...[
                if (i < 6) const SizedBox(width: 6),
                Expanded(child: cell(addDays(today, -(week * 7 + i)))),
              ],
            ],
          ),
      ],
    );
  }
}
