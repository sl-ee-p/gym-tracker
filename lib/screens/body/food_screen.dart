import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../food/food_catalog.dart';
import '../../food/food_search.dart';
import '../../l10n/app_localizations.dart';
import '../../models/food.dart';
import '../../providers/body_provider.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import '../../widgets/system_nav_bar_spacer.dart';
import 'body_labels.dart';
import 'food_sheets.dart';
import 'panel_parts.dart';

/// Picks foods for [day]: a tap asks how much, the plus logs the amount in
/// its row at once. Stays open, so a meal of four things is four taps.
class FoodScreen extends StatefulWidget {
  const FoodScreen({super.key, required this.day});

  final DateTime day;

  @override
  State<FoodScreen> createState() => _FoodScreenState();
}

class _FoodScreenState extends State<FoodScreen> {
  static const _lately = 8;

  final _query = TextEditingController();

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

  Future<void> _log(Future<bool> logged, Food food) async {
    if (await logged && mounted) setState(() => _added.add(_idOf(food)));
  }

  /// Before a sheet: otherwise the search takes the keyboard back when the
  /// sheet closes, over the day's bar.
  void _leaveSearch() => FocusManager.instance.primaryFocus?.unfocus();

  void _ask(Food food, double amount) {
    _leaveSearch();
    _log(askAndLogFood(context, food, amount, widget.day), food);
  }

  Future<void> _newFood() async {
    _leaveSearch();
    final food = await editFood(context, null, name: _query.text.trim());
    if (food == null || !mounted) return;
    await _log(askAndLogFood(context, food, food.usual, widget.day), food);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final body = context.watch<BodyProvider>();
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
      return _FoodRow(
        food: food,
        name: name,
        amount: amount,
        isAdded: _added.contains(_idOf(food)),
        onTap: () => _ask(food, amount),
        onAdd: () => _log(logFood(context, food, amount, widget.day), food),
      );
    }

    final List<Widget Function()> rows;
    if (_query.text.trim().isEmpty) {
      final known = {for (final item in all) _idOf(item.$1): item};
      final lately = [for (final id in last.keys) ?known[id]]
          .take(_lately)
          .toList();
      rows = [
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
      rows = [
        if (found.isEmpty)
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
          preferredSize: const Size.fromHeight(72),
          child: Padding(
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
        ),
      ),
      bottomNavigationBar: _DayBar(day: widget.day),
      body: ListView.builder(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        itemCount: rows.length + 2,
        itemBuilder: (context, index) => index > rows.length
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
                      onPressed: () {
                        _leaveSearch();
                        askAndLogNumbers(context, widget.day);
                      },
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

/// As tall as the keyboard: the last food can be scrolled clear of it.
class _KeyboardRoom extends StatelessWidget {
  const _KeyboardRoom();

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: MediaQuery.viewInsetsOf(context).bottom);
}

class _FoodRow extends StatelessWidget {
  const _FoodRow({
    required this.food,
    required this.name,
    required this.amount,
    required this.isAdded,
    required this.onTap,
    required this.onAdd,
  });

  final Food food;
  final String name;
  final double amount;
  final bool isAdded;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final macros = food.of(amount);
    final text = formatDecimal(amount);
    final much = food.perPortion
        ? l10n.foodPortions(amount, text)
        : l10n.foodGrams(text);
    final sum = l10n.macroSum(
      formatWhole(context, macros.kcal),
      formatWhole(context, macros.protein),
    );
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(name),
      subtitle: Text('$much · $sum'),
      onTap: onTap,
      trailing: IconButton(
        onPressed: onAdd,
        tooltip: l10n.foodAddThis(name),
        color: Theme.of(context).colorScheme.secondary,
        icon: Icon(isAdded ? Icons.check_circle : Icons.add_circle_outline),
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
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final eaten = context.watch<BodyProvider>().macrosOn(day);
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
                        dayLabel(l10n, day),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        l10n.macroSum(
                          formatWhole(context, eaten.kcal),
                          formatWhole(context, eaten.protein),
                        ),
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
