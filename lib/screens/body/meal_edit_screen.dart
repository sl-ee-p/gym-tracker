import 'dart:ui' show lerpDouble;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../food/macros.dart';
import '../../l10n/app_localizations.dart';
import '../../models/food.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_spacing.dart';
import '../../widgets/system_nav_bar_spacer.dart';
import 'body_labels.dart';
import 'food_screen.dart';
import 'food_sheets.dart';
import 'panel_parts.dart';

/// Opens the full-page editor for a [SavedMeal] (plan 13, C1).
/// Returns the saved meal if changes were saved, or null if dismissed.
Future<SavedMeal?> openMealEdit(BuildContext context, SavedMeal meal) =>
    Navigator.of(context).push<SavedMeal>(
      MaterialPageRoute(builder: (_) => MealEditScreen(meal: meal)),
    );

/// Edits a saved meal's name, items, amounts and order (plan 13, C1).
///
/// Past entries already logged from this meal stay untouched. Saving writes
/// over the meal's own row in one transaction (keeping its id) and offers Undo
/// to restore the exact previous snapshot.
class MealEditScreen extends StatefulWidget {
  const MealEditScreen({super.key, required this.meal});

  final SavedMeal meal;

  @override
  State<MealEditScreen> createState() => _MealEditScreenState();
}

class _MealEditScreenState extends State<MealEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.meal.name);
  late final List<({int id, MealItem item})> _items = [
    for (var i = 0; i < widget.meal.items.length; i++)
      (id: i, item: widget.meal.items[i]),
  ];
  late int _nextId = widget.meal.items.length;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Macros _totalMacros(Iterable<Food> known) =>
      _items.fold(Macros.zero, (sum, row) => sum + row.item.macrosNow(known));

  Future<void> _editItem(int index, List<Food> known) async {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final updated = await editMealItem(context, _items[index].item, known);
    if (updated == null || !mounted) return;
    setState(() {
      final row = _items[index];
      _items[index] = (id: row.id, item: updated);
    });
  }

  void _removeItem(int index) {
    if (_saving) return;
    setState(() => _items.removeAt(index));
  }

  void _reorder(int oldIndex, int newIndex) {
    if (_saving ||
        oldIndex == newIndex ||
        oldIndex < 0 ||
        oldIndex >= _items.length ||
        newIndex < 0 ||
        newIndex >= _items.length) {
      return;
    }
    setState(() {
      final moved = _items.removeAt(oldIndex);
      _items.insert(newIndex, moved);
    });
  }

  Future<void> _addFood() async {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FoodScreen.forMeal(
          onPick: (item) {
            if (!mounted) return;
            setState(() => _items.add((id: _nextId++, item: item)));
          },
          mealCount: () => _items.length,
          mealMacros: () =>
              _totalMacros(knownFoods(context.read<BodyProvider>())),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_form.currentState!.validate()) return;
    if (_items.isEmpty) return;

    setState(() => _saving = true);
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final body = context.read<BodyProvider>();
    final previous = widget.meal;
    final updated = SavedMeal(
      id: previous.id,
      name: _name.text.trim(),
      items: [for (final row in _items) row.item],
    );

    try {
      await body.saveMeal(updated);
      if (!mounted) return;
      final navigator = Navigator.of(context);
      if (navigator.canPop()) {
        navigator.pop(updated);
      } else {
        setState(() => _saving = false);
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.mealUpdated(updated.name)),
            persist: false,
            action: SnackBarAction(
              label: l10n.backupsUndo,
              onPressed: () async {
                try {
                  await body.saveMeal(previous);
                } catch (e) {
                  debugPrint('Food: could not undo meal edit: $e');
                  messenger.showSnackBar(
                    SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
                  );
                }
              },
            ),
          ),
        );
    } catch (e) {
      debugPrint('Food: could not save meal: $e');
      if (mounted) {
        setState(() => _saving = false);
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final body = context.watch<BodyProvider>();
    final quiet = context.select<UserProvider, bool>(
      (user) => user.body.hideCalories,
    );
    final known = knownFoods(body).toList();
    final total = _totalMacros(known);

    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(
        title: Text(l10n.mealEditTitle),
        actions: [
          TextButton(
            onPressed: _saving || _items.isEmpty ? null : _save,
            child: Text(l10n.commonSave),
          ),
        ],
      ),
      body: Form(
        key: _form,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ReorderableListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              buildDefaultDragHandles: false,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              onReorderItem: _reorder,
              proxyDecorator: (child, index, animation) => AnimatedBuilder(
                animation: animation,
                builder: (context, child) {
                  final elevation = lerpDouble(
                    0,
                    6,
                    Curves.easeInOut.transform(animation.value),
                  )!;
                  return Material(
                    elevation: elevation,
                    color: Colors.transparent,
                    child: child,
                  );
                },
                child: child,
              ),
              header: Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.lg,
                  bottom: AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [LengthLimitingTextInputFormatter(60)],
                      decoration: InputDecoration(
                        labelText: l10n.foodNameField,
                      ),
                      validator: (text) =>
                          text!.trim().isEmpty ? l10n.foodNameMissing : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    PanelCard(
                      children: [
                        PanelFigures([
                          if (!quiet)
                            PanelFigure(
                              value: formatWhole(context, total.kcal),
                              label: 'kcal',
                            ),
                          for (final macro in Macro.values)
                            if (!quiet || macro == Macro.protein)
                              PanelFigure(
                                value: l10n.foodGrams(
                                  formatWhole(context, total[macro]),
                                ),
                                label: macro.label(l10n),
                              ),
                          if (quiet)
                            PanelFigure(
                              value: l10n.foodGrams(
                                formatWhole(context, total.fiber),
                              ),
                              label: l10n.macroFiber,
                            ),
                        ]),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              l10n.mealFoods(_items.length),
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        TextButton.icon(
                          onPressed: _saving ? null : _addFood,
                          icon: const Icon(Icons.add),
                          label: Text(l10n.macroAdd),
                        ),
                      ],
                    ),
                    if (_items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: PanelNote(l10n.mealEditEmpty),
                      ),
                  ],
                ),
              ),
              footer: Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.xl,
                ),
                child: PanelNote(l10n.mealEditHistoryNote),
              ),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final row = _items[index];
                final item = row.item;
                final name = item.label(l10n);
                final macros = item.macrosNow(known);
                final amount = item.amountText(l10n);
                final sum = macroSumText(context, macros, quiet: quiet);
                return _MealItemRow(
                  key: ValueKey(row.id),
                  index: index,
                  name: name,
                  under: amount == null ? sum : '$amount · $sum',
                  onEdit: _saving ? null : () => _editItem(index, known),
                  onRemove: _saving ? null : () => _removeItem(index),
                  onMoveUp: !_saving && index > 0
                      ? () => _reorder(index, index - 1)
                      : null,
                  onMoveDown: !_saving && index < _items.length - 1
                      ? () => _reorder(index, index + 1)
                      : null,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _MealItemRow extends StatelessWidget {
  const _MealItemRow({
    super.key,
    required this.index,
    required this.name,
    required this.under,
    required this.onEdit,
    required this.onRemove,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final int index;
  final String name;
  final String under;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final actions = <CustomSemanticsAction, VoidCallback>{
      CustomSemanticsAction(label: l10n.mealMoveUp): ?onMoveUp,
      CustomSemanticsAction(label: l10n.mealMoveDown): ?onMoveDown,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        customSemanticsActions: actions.isEmpty ? null : actions,
        child: Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onEdit,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.xs,
                  AppSpacing.sm,
                  AppSpacing.xs,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    ReorderableDragStartListener(
                      index: index,
                      child: ExcludeSemantics(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Icon(
                            Icons.drag_handle,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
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
                    const SizedBox(width: AppSpacing.xs),
                    IconButton(
                      onPressed: onRemove,
                      icon: const Icon(Icons.close),
                      tooltip: l10n.mealRemoveItem(name),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
