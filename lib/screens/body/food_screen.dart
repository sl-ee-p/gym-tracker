import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../food/food_catalog.dart';
import '../../food/food_search.dart';
import '../../food/macros.dart';
import '../../l10n/app_localizations.dart';
import '../../models/food.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import '../../widgets/body/stage_pills.dart';
import '../../widgets/system_nav_bar_spacer.dart';
import 'body_labels.dart';
import 'food_sheets.dart';
import 'panel_parts.dart';

/// Picks foods for [day]: a tap asks how much, the plus logs the amount in
/// its row at once. Stays open, so a meal of four things is four taps.
///
/// With [FoodScreen.forMeal], each chosen food is handed to [onPick] instead
/// of being logged to a day, for adding items while editing a saved meal.
class FoodScreen extends StatefulWidget {
  const FoodScreen({super.key, required DateTime this.day, this.slot})
    : onPick = null,
      mealCount = null,
      mealMacros = null;

  const FoodScreen.forMeal({
    super.key,
    required ValueChanged<MealItem> this.onPick,
    this.mealCount,
    this.mealMacros,
  }) : day = null,
       slot = null;

  final DateTime? day;

  /// The meal to log to; left out, the one the hour is for.
  final MealSlot? slot;

  /// When set, picks items for a saved meal instead of logging to [day].
  final ValueChanged<MealItem>? onPick;
  final int Function()? mealCount;
  final Macros Function()? mealMacros;

  @override
  State<FoodScreen> createState() => _FoodScreenState();
}

class _FoodScreenState extends State<FoodScreen> {
  static const _lately = 8;

  final _query = TextEditingController();

  bool get _isPicker => widget.onPick != null;

  late MealSlot _slot =
      widget.slot ?? (_isPicker ? MealSlot.breakfast : _likely);

  /// Today by the clock; on a day before, the first meal still empty.
  MealSlot get _likely {
    final day = widget.day!;
    final now = BodyProvider.now();
    if (isSameDay(day, now)) return MealSlot.at(now.hour);
    final eaten = context.read<BodyProvider>().eatenOn(day);
    return MealSlot.values.firstWhere(
      (slot) => !eaten.any((entry) => entry.slot == slot),
      orElse: () => MealSlot.snacks,
    );
  }

  /// What was logged since the screen opened.
  final _added = <Object>{};

  /// The common foods with their names, looked up once per language.
  List<(Food, String)> _common = const [];

  /// The lifter's own and the common ones, and the own it was made from.
  FoodIndex<(Food, String)>? _index;
  List<Food>? _indexed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = AppLocalizations.of(context);
    _common = [for (final food in foodCatalog) (food, food.label(l10n))];
    _index = null;
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  static Object _idOf(Food food) => food.key ?? food.id!;

  Future<void> _log(Future<bool> logged, Food food) =>
      _mark(logged, _idOf(food));

  Future<void> _mark(Future<bool> logged, Object id) async {
    if (await logged && mounted) setState(() => _added.add(id));
  }

  /// Before a sheet: otherwise the search takes the keyboard back when the
  /// sheet closes, over the day's bar.
  void _leaveSearch() => FocusManager.instance.primaryFocus?.unfocus();

  void _ask(Food food, double amount) {
    _leaveSearch();
    if (_isPicker) {
      _pickAsk(food, amount);
      return;
    }
    _log(askAndLogFood(context, food, amount, widget.day!, _slot), food);
  }

  Future<void> _pickAsk(Food food, double amount) async {
    final item = await askFoodForMeal(context, food, amount);
    if (item == null || !mounted) return;
    _emitPicked(item, _idOf(food));
  }

  void _pickQuick(Food food, double amount) {
    final l10n = AppLocalizations.of(context);
    _emitPicked(
      MealItem.ofFood(food, amount, name: food.label(l10n)),
      _idOf(food),
    );
  }

  void _emitPicked(MealItem item, Object id) {
    widget.onPick!(item);
    setState(() => _added.add(id));
  }

  Future<void> _newFood() async {
    _leaveSearch();
    final food = await editFood(context, null, name: _query.text.trim());
    if (food == null || !mounted) return;
    if (_isPicker) {
      await _pickAsk(food, food.usual);
      return;
    }
    await _log(
      askAndLogFood(context, food, food.usual, widget.day!, _slot),
      food,
    );
  }

  Future<void> _numbers() async {
    _leaveSearch();
    if (_isPicker) {
      final item = await askNumbersForMeal(context);
      if (item == null || !mounted) return;
      widget.onPick!(item);
      setState(() {});
      return;
    }
    await askAndLogNumbers(context, widget.day!, _slot);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final body = context.watch<BodyProvider>();
    final quiet = context.select<UserProvider, bool>(
      (user) => user.body.hideCalories,
    );
    final own = [for (final food in body.foods) (food, food.name)];
    final all = [...own, ..._common];

    // Each food starts from the amount eaten last.
    final last = {
      for (final entry in body.lastEaten)
        entry.catalogKey ?? entry.foodId!: entry,
    };
    double amountOf(Food food) {
      final entry = last[_idOf(food)];
      return entry != null && entry.perPortion == food.perPortion
          ? entry.amount ?? food.usual
          : food.usual;
    }

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.xs),
      child: Semantics(
        header: true,
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      ),
    );
    Widget row((Food, String) item) {
      final (food, name) = item;
      final amount = amountOf(food);
      final text = formatDecimal(amount);
      final much = food.perPortion
          ? l10n.foodPortions(amount, text)
          : l10n.foodGrams(text);
      return _FoodRow(
        name: name,
        under:
            '$much · '
            '${macroSumText(context, food.of(amount), quiet: quiet)}',
        isAdded: _added.contains(_idOf(food)),
        onTap: () => _ask(food, amount),
        onAdd: () => _isPicker
            ? _pickQuick(food, amount)
            : _log(logFood(context, food, amount, widget.day!, _slot), food),
      );
    }

    Widget meal(SavedMeal meal) => _FoodRow(
      name: meal.name,
      under:
          '${l10n.mealFoods(meal.items.length)} · '
          '${macroSumText(context, meal.macrosNow(knownFoods(body)), quiet: quiet)}',
      isAdded: _added.contains('meal ${meal.id}'),
      onTap: () {
        _leaveSearch();
        _mark(
          askAndLogMeal(context, meal, widget.day!, _slot),
          'meal ${meal.id}',
        );
      },
      onAdd: () =>
          _mark(logMeal(context, meal, widget.day!, _slot), 'meal ${meal.id}'),
    );

    final List<Widget Function()> rows;
    if (_query.text.trim().isEmpty) {
      final known = {for (final item in all) _idOf(item.$1): item};
      final lately = [for (final id in last.keys) ?known[id]]
          .take(_lately)
          .toList();
      rows = [
        if (!_isPicker && body.meals.isNotEmpty) ...[
          () => heading(l10n.mealsSaved),
          for (final each in body.meals) () => meal(each),
        ],
        for (final (title, items) in [
          (l10n.foodLately, lately),
          (l10n.foodOwn, own),
          (l10n.foodCommon, _common),
        ])
          if (items.isNotEmpty) ...[
            () => heading(title),
            for (final item in items) () => row(item),
          ],
        () => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: PanelNote(l10n.foodSource),
        ),
      ];
    } else {
      if (!identical(_indexed, body.foods)) _index = null;
      _indexed = body.foods;
      final index = _index ??= FoodIndex(all, (item) => item.$2);
      final found = index.search(_query.text);
      final meals = _isPicker
          ? const <SavedMeal>[]
          : FoodIndex(body.meals, (meal) => meal.name).search(_query.text);
      rows = [
        for (final each in meals) () => meal(each),
        if (found.isEmpty && meals.isEmpty)
          () => Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: PanelNote(l10n.foodNoMatch),
          ),
        for (final item in found) () => row(item),
      ];
    }

    return Scaffold(
      // The keyboard slides over the list, which ends with room for it: a
      // list that shrinks along builds rows on every step.
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: Text(l10n.macroAdd),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(
            _isPicker
                ? MediaQuery.textScalerOf(context).scale(16) * 1.5 + 56
                : MediaQuery.textScalerOf(context).scale(16) * 2.5 + 88,
          ),
          child: Column(
            children: [
              if (!_isPicker)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: StagePills<MealSlot>(
                      choices: {
                        for (final slot in MealSlot.values)
                          slot: slot.label(l10n),
                      },
                      selected: _slot,
                      onSelected: (slot) => setState(() => _slot = slot),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xs,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: TextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: l10n.foodSearch,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            tooltip: l10n.commonClear,
                            onPressed: () => setState(_query.clear),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _isPicker
          ? _MealPickBar(
              count: widget.mealCount?.call() ?? 0,
              macros: widget.mealMacros?.call() ?? Macros.zero,
            )
          : _DayBar(day: widget.day!),
      body: _FoodList(
        count: rows.length + 2,
        row: (context, index) => index > rows.length
            ? const _KeyboardRoom()
            : index > 0
            ? rows[index - 1]()
            : Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _newFood,
                      icon: const Icon(Icons.add),
                      label: Text(l10n.foodNew),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _numbers,
                      icon: const Icon(Icons.dialpad),
                      label: Text(l10n.foodNumbers),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// The page's list. While the page fades in and nothing can be seen yet, it
/// builds a few rows a frame: all at once they would hold the screen up.
class _FoodList extends StatefulWidget {
  const _FoodList({required this.count, required this.row});

  final int count;
  final Widget Function(BuildContext context, int index) row;

  @override
  State<_FoodList> createState() => _FoodListState();
}

class _FoodListState extends State<_FoodList> {
  static const _perFrame = 3;

  /// More than fit on any phone: from here on the list is whole.
  static const _screenful = 24;

  int _rows = _perFrame;

  /// The rows made while it grows, so a frame builds only its own.
  final _made = <int, Widget>{};
  bool get _grows => _rows < _screenful;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(_grow);
  }

  void _grow(Duration _) {
    if (!mounted) return;
    setState(() => _rows += _perFrame);
    if (_grows) {
      WidgetsBinding.instance.addPostFrameCallback(_grow);
    } else {
      _made.clear();
    }
  }

  @override
  void didUpdateWidget(_FoodList old) {
    super.didUpdateWidget(old);
    _made.clear();
  }

  @override
  Widget build(BuildContext context) => ListView.builder(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.sm,
    ),
    itemCount: _grows ? math.min(_rows, widget.count) : widget.count,
    itemBuilder: (context, index) => _grows
        ? _made[index] ??= widget.row(context, index)
        : widget.row(context, index),
  );
}

/// As tall as the keyboard: the last food can be scrolled clear of it.
class _KeyboardRoom extends StatelessWidget {
  const _KeyboardRoom();

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: MediaQuery.viewInsetsOf(context).bottom);
}

class _FoodRow extends StatelessWidget {
  const _FoodRow({
    required this.name,
    required this.under,
    required this.isAdded,
    required this.onTap,
    required this.onAdd,
  });

  final String name;
  final String under;
  final bool isAdded;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // A ListTile and an IconButton look the same but take twice as long to
    // build, and a dozen of them come with the page's first frames.
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.bodyLarge),
                    Text(
                      under,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Semantics(
              container: true,
              button: true,
              label: l10n.foodAddThis(name),
              child: InkWell(
                onTap: onAdd,
                // Clips the ripple, which otherwise paints the whole page.
                customBorder: const CircleBorder(),
                child: SizedBox.square(
                  dimension: 48,
                  child: Icon(
                    isAdded ? Icons.check_circle : Icons.add_circle_outline,
                    color: scheme.secondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the day comes to so far, and the way back.
class _DayBar extends StatelessWidget {
  const _DayBar({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final eaten = context.watch<BodyProvider>().macrosOn(day);
    return _SummaryBar(label: dayLabel(l10n, day), macros: eaten);
  }
}

/// What the saved meal being edited comes to so far, and the way back.
class _MealPickBar extends StatelessWidget {
  const _MealPickBar({required this.count, required this.macros});

  final int count;
  final Macros macros;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SummaryBar(label: l10n.mealFoods(count), macros: macros);
  }
}

class _SummaryBar extends StatelessWidget {
  const _SummaryBar({required this.label, required this.macros});

  final String label;
  final Macros macros;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final quiet = context.select<UserProvider, bool>(
      (user) => user.body.hideCalories,
    );
    return Material(
      color: theme.colorScheme.surfaceContainer,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        macroSumText(context, macros, quiet: quiet),
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.commonDone),
                ),
              ],
            ),
          ),
          const SystemNavBarSpacer(),
        ],
      ),
    );
  }
}
