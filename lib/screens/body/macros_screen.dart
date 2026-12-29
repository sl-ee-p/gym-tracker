import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../food/macros.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../models/food.dart';
import '../../providers/body_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../widgets/body/body_state.dart';
import '../../widgets/body/macro_ring.dart';
import '../../widgets/system_nav_bar_spacer.dart';
import 'body_labels.dart';
import 'food_screen.dart';
import 'food_sheets.dart';
import 'panel_parts.dart';

/// The macro tracker: a week to pick a day from, the day against its
/// targets, and what was eaten. Opened from the Body screen's fourth square.
class MacrosScreen extends StatefulWidget {
  const MacrosScreen({super.key});

  @override
  State<MacrosScreen> createState() => _MacrosScreenState();
}

class _MacrosScreenState extends State<MacrosScreen> {
  /// Null is today, also past midnight.
  DateTime? _picked;

  /// The day on show. A picked one can end up too far back to be loaded once
  /// midnight has passed.
  DateTime _day(DateTime now) {
    final today = startOfDay(now);
    final first = addDays(today, 1 - BodyProvider.diaryDays);
    return switch (_picked) {
      final day? when day.isBefore(first) => first,
      final day? when !day.isAfter(today) => day,
      _ => today,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = BodyState.of(context);
    final body = context.watch<BodyProvider>();
    final day = _day(state.now);
    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(
        title: Text(l10n.macroTitle),
        actions: [
          IconButton(
            onPressed: () => editMacroTargets(context, state),
            icon: const Icon(Icons.tune),
            tooltip: l10n.macroTargets,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DayCard(state: state, day: day, eaten: body.macrosOn(day)),
                  const SizedBox(height: AppSpacing.lg),
                  _EatenCard(day: day, entries: body.eatenOn(day)),
                  const SizedBox(height: AppSpacing.lg),
                  _WeekCard(
                    state: state,
                    body: body,
                    day: day,
                    onPick: (day) => setState(
                      () => _picked = isSameDay(day, state.now) ? null : day,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  MacroNote(state: state),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Where the targets come from.
class MacroNote extends StatelessWidget {
  const MacroNote({super.key, required this.state});

  final BodyState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PanelNote(
      state.settings.macroTargets != null
          ? l10n.macroTargetsOwn
          : state.macroTargets == null
          ? l10n.macroTargetsMissing
          : l10n.bodyEatNote,
    );
  }
}

/// The day's energy in the ring, each macro beside it.
class _DayCard extends StatelessWidget {
  const _DayCard({required this.state, required this.day, required this.eaten});

  final BodyState state;
  final DateTime day;
  final Macros eaten;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final targets = state.macroTargets;
    final left = targets == null ? null : targets.kcal - eaten.kcal.round();
    return PanelCard(
      title: dayLabel(l10n, day),
      trailing: left == null
          ? null
          : Text(
              left >= 0
                  ? l10n.macroLeft(formatWhole(context, left))
                  : l10n.macroOver(formatWhole(context, -left)),
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
      children: [
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            MacroRing(
              progress: state.macroProgress(eaten),
              size: 116,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    children: [
                      Text(
                        formatWhole(context, eaten.kcal),
                        style: theme.textTheme.headlineSmall,
                      ),
                      Text(
                        'kcal',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                children: [
                  for (final macro in Macro.values) ...[
                    if (macro.index > 0) const SizedBox(height: AppSpacing.md),
                    _MacroBar(
                      macro: macro,
                      grams: eaten[macro],
                      target:
                          targets?[macro] ??
                          (macro == Macro.protein ? state.proteinTarget : null),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar({
    required this.macro,
    required this.grams,
    required this.target,
  });

  final Macro macro;
  final double grams;
  final int? target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final eaten = formatWhole(context, grams);
    final target = this.target;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(macro.label(l10n), style: theme.textTheme.titleSmall),
          Text(
            target == null
                ? l10n.foodGrams(eaten)
                : l10n.macroOf(eaten, formatWhole(context, target)),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (target != null) ...[
            const SizedBox(height: 4),
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: target == 0 ? 0 : (grams / target).clamp(0, 1),
                  minHeight: 6,
                  color: macro.of(scheme),
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EatenCard extends StatelessWidget {
  const _EatenCard({required this.day, required this.entries});

  final DateTime day;
  final List<FoodEntry> entries;

  /// The amount, then a dot in each macro's colour with its grams: the bars
  /// above say which is which, and the words don't fit one line.
  static Widget? _subtitle(BuildContext context, FoodEntry entry) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final amount = entry.amountText(l10n);
    final grams = {
      for (final macro in Macro.values)
        macro: l10n.foodGrams(formatWhole(context, entry.macros[macro])),
    };
    final hasGrams = Macro.values.any((macro) => entry.macros[macro] > 0);
    if (amount == null && !hasGrams) return null;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: amount),
          if (hasGrams)
            for (final macro in Macro.values) ...[
              TextSpan(
                text: amount == null && macro.index == 0 ? '●' : '   ●',
                style: TextStyle(color: macro.of(scheme), fontSize: 10),
              ),
              TextSpan(text: ' ${grams[macro]}'),
            ],
        ],
      ),
      semanticsLabel: [
        ?amount,
        if (hasGrams)
          for (final macro in Macro.values)
            '${macro.label(l10n)} ${grams[macro]}',
      ].join(', '),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return PanelCard(
      title: l10n.macroEaten,
      children: [
        if (entries.isEmpty) PanelNote(l10n.macroEmpty),
        for (final entry in entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(entry.label(l10n)),
            subtitle: _subtitle(context, entry),
            trailing: Text(
              '${formatWhole(context, entry.macros.kcal)} kcal',
              style: theme.textTheme.titleSmall,
            ),
            onTap: () => editEntry(context, entry),
          ),
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => FoodScreen(day: day))),
          icon: const Icon(Icons.add),
          label: Text(l10n.macroAdd),
        ),
      ],
    );
  }
}

/// Monday to Sunday, a bar a day: full is the day's target.
class _WeekCard extends StatelessWidget {
  const _WeekCard({
    required this.state,
    required this.body,
    required this.day,
    required this.onPick,
  });

  final BodyState state;
  final BodyProvider body;
  final DateTime day;
  final ValueChanged<DateTime> onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final today = startOfDay(state.now);
    final first = addDays(today, 1 - BodyProvider.diaryDays);
    final monday = startOfWeek(day);
    final days = [for (var i = 0; i < 7; i++) addDays(monday, i)];
    bool canPick(DateTime day) => !day.isBefore(first) && !day.isAfter(today);

    final eaten = {
      for (final day in days)
        if (body.eatenOn(day).isNotEmpty) day: body.macrosOn(day),
    };
    final most = eaten.values.fold(
      1.0,
      (most, day) => day.kcal > most ? day.kcal : most,
    );
    final full = state.macroTargets?.kcal.toDouble() ?? most;
    final average =
        eaten.values.fold(Macros.zero, (sum, day) => sum + day) *
        (1 / (eaten.isEmpty ? 1 : eaten.length));

    // Into the week before or after, on a day that can be picked.
    VoidCallback? go(int weeks) {
      final from = addDays(monday, 7 * weeks);
      final to = addDays(from, 6);
      if (to.isBefore(first) || from.isAfter(today)) return null;
      return () => onPick(
        weeks < 0
            ? (to.isAfter(today) ? today : to)
            : (to.isAfter(today) ? today : from),
      );
    }

    return PanelCard(
      title:
          '${L10nFormat.monthDay(days.first)} – ${L10nFormat.monthDay(days.last)}',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: go(-1),
            icon: const Icon(Icons.chevron_left),
            tooltip: l10n.macroWeekBefore,
          ),
          IconButton(
            onPressed: go(1),
            icon: const Icon(Icons.chevron_right),
            tooltip: l10n.macroWeekAfter,
          ),
        ],
      ),
      children: [
        Row(
          children: [
            for (final each in days)
              Expanded(
                child: _DayBar(
                  day: each,
                  kcal: eaten[each]?.kcal ?? 0,
                  full: full,
                  isPicked: isSameDay(each, day),
                  onTap: canPick(each) ? () => onPick(each) : null,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          eaten.isEmpty
              ? l10n.macroWeekEmpty
              : l10n.macroWeekAverage(
                  eaten.length,
                  formatWhole(context, average.kcal),
                  formatWhole(context, average.protein),
                ),
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.day,
    required this.kcal,
    required this.full,
    required this.isPicked,
    required this.onTap,
  });

  final DateTime day;
  final double kcal;
  final double full;
  final bool isPicked;

  /// Null for a day to come, or too long ago.
  final VoidCallback? onTap;

  static const _height = 64.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final color = isPicked ? scheme.secondary : scheme.primary;
    return Semantics(
      button: true,
      selected: isPicked,
      enabled: onTap != null,
      label: l10n.macroDayValue(
        dayLabel(l10n, day),
        formatWhole(context, kcal),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Opacity(
              opacity: onTap == null ? .4 : 1,
              child: Column(
                children: [
                  Container(
                    height: _height,
                    alignment: Alignment.bottomCenter,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      height: _height * (kcal / full).clamp(0, 1),
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    L10nFormat.weekdayNarrow(day.weekday),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: isPicked
                          ? scheme.secondary
                          : scheme.onSurfaceVariant,
                      fontWeight: isPicked ? FontWeight.w700 : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
