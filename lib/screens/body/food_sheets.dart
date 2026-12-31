import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../food/food_catalog.dart';
import '../../food/macros.dart';
import '../../l10n/app_localizations.dart';
import '../../models/body_settings.dart';
import '../../models/daily_habits.dart';
import '../../models/food.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/body/body_state.dart';
import '../../widgets/body/number_sheet.dart';
import 'body_labels.dart';
import 'meal_edit_screen.dart';
import 'panel_parts.dart';

/// Runs [write] and says so if it fails.
Future<bool> _tryTo(BuildContext context, Future<void> Function() write) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await write();
    return true;
  } catch (e) {
    debugPrint('Food: could not save: $e');
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
    );
    return false;
  }
}

void _showUndo(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  String name,
  VoidCallback undo,
) => messenger
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
      content: Text(l10n.foodRemoved(name)),
      persist: false,
      action: SnackBarAction(label: l10n.backupsUndo, onPressed: undo),
    ),
  );

/// Logs [amount] of [food] on [day] without asking.
Future<bool> logFood(
  BuildContext context,
  Food food,
  double amount,
  DateTime day,
  MealSlot slot,
) {
  final body = context.read<BodyProvider>();
  final entry = FoodEntry.of(
    food,
    amount,
    day: DailyHabits.keyOf(day),
    slot: slot,
    name: food.label(AppLocalizations.of(context)),
  );
  return _tryTo(context, () => body.saveEntry(entry));
}

/// Asks how much of [food], allowing edits to a custom food along the way.
/// Returns the chosen food and amount, or null when dismissed.
Future<({Food food, double amount})?> _askFoodAmount(
  BuildContext context,
  Food food,
  double amount,
) async {
  final l10n = AppLocalizations.of(context);
  final answer = await showAppSheet<_AmountAnswer>(
    context: context,
    builder: (_) => _AmountSheet(
      title: food.label(l10n),
      macrosOf: food.of,
      perPortion: food.perPortion,
      amount: amount,
      piece: food.piece,
      save: l10n.commonAdd,
      canEditFood: food.id != null,
    ),
  );
  if (answer == null || !context.mounted) return null;
  if (answer.action == _AmountAction.editFood) {
    final next = await editFood(context, food);
    if (next == null || !context.mounted) return null;
    // Portions and grams don't convert.
    final same = next.perPortion == food.perPortion;
    return _askFoodAmount(context, next, same ? amount : next.usual);
  }
  return (food: food, amount: answer.amount);
}

/// Asks how much of [food], then logs it. True once it is logged.
Future<bool> askAndLogFood(
  BuildContext context,
  Food food,
  double amount,
  DateTime day,
  MealSlot slot,
) async {
  final picked = await _askFoodAmount(context, food, amount);
  if (picked == null || !context.mounted) return false;
  return logFood(context, picked.food, picked.amount, day, slot);
}

/// Asks how much of [food] to include in a saved meal. Null when dismissed.
Future<MealItem?> askFoodForMeal(
  BuildContext context,
  Food food,
  double amount,
) async {
  final picked = await _askFoodAmount(context, food, amount);
  if (picked == null || !context.mounted) return null;
  final l10n = AppLocalizations.of(context);
  return MealItem.ofFood(
    picked.food,
    picked.amount,
    name: picked.food.label(l10n),
  );
}

/// Asks for bare numbers to include in a saved meal. Null when dismissed.
Future<MealItem?> askNumbersForMeal(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final answer = await showAppSheet<_FormAnswer>(
    context: context,
    builder: (_) => _FoodForm(
      title: l10n.foodNumbers,
      hint: l10n.foodNumbersHint,
      isFood: false,
    ),
  );
  if (answer == null || !context.mounted) return null;
  return MealItem(name: answer.name, macros: answer.macros);
}

/// Changes the amount of [item], or its bare numbers when it has no amount.
/// Returns the updated item, or null when dismissed.
Future<MealItem?> editMealItem(
  BuildContext context,
  MealItem item,
  Iterable<Food> known,
) async {
  final l10n = AppLocalizations.of(context);
  if (item.amount case final amount?) {
    final food = item.backingFood(known);
    final answer = await showAppSheet<_AmountAnswer>(
      context: context,
      builder: (_) => _AmountSheet(
        title: item.label(l10n),
        macrosOf: (next) => item.withAmount(next, known).macros,
        perPortion: item.perPortion,
        amount: amount,
        piece: food?.piece,
        save: l10n.commonSave,
      ),
    );
    if (answer == null || !context.mounted) return null;
    return item.withAmount(answer.amount, known);
  }
  final answer = await showAppSheet<_FormAnswer>(
    context: context,
    builder: (_) => _FoodForm(
      title: l10n.foodNumbers,
      isFood: false,
      name: item.name,
      macros: item.macros,
    ),
  );
  if (answer == null || !context.mounted) return null;
  return MealItem(name: answer.name, macros: answer.macros);
}

/// Changes how much was eaten, or the numbers when it was only numbers.
Future<void> editEntry(BuildContext context, FoodEntry entry) async {
  final l10n = AppLocalizations.of(context);
  final body = context.read<BodyProvider>();
  final messenger = ScaffoldMessenger.of(context);

  Future<void> remove() async {
    if (!await _tryTo(context, () => body.deleteEntry(entry.id!))) return;
    _showUndo(messenger, l10n, entry.label(l10n), () => body.saveEntry(entry));
  }

  if (entry.amount case final amount?) {
    final answer = await showAppSheet<_AmountAnswer>(
      context: context,
      builder: (_) => _AmountSheet(
        title: entry.label(l10n),
        macrosOf: (amount) => entry.withAmount(amount).macros,
        perPortion: entry.perPortion,
        amount: amount,
        slot: entry.slot,
        save: l10n.commonSave,
        showSlot: true,
        canDelete: true,
      ),
    );
    if (answer == null || !context.mounted) return;
    if (answer.action == _AmountAction.delete) return remove();
    await _tryTo(
      context,
      () => body.saveEntry(
        entry.withAmount(answer.amount).copyWith(slot: () => answer.slot),
      ),
    );
    return;
  }

  final answer = await showAppSheet<_FormAnswer>(
    context: context,
    builder: (_) => _FoodForm(
      title: l10n.foodNumbers,
      isFood: false,
      name: entry.name,
      macros: entry.macros,
      slot: entry.slot,
      showSlot: true,
      canDelete: true,
    ),
  );
  if (answer == null || !context.mounted) return;
  if (answer.delete) return remove();
  await _tryTo(
    context,
    () => body.saveEntry(
      FoodEntry(
        id: entry.id,
        day: entry.day,
        name: answer.name,
        macros: answer.macros,
        slot: answer.slot,
      ),
    ),
  );
}

/// Asks for bare numbers and logs them. True once they are logged.
Future<bool> askAndLogNumbers(
  BuildContext context,
  DateTime day,
  MealSlot slot,
) async {
  final l10n = AppLocalizations.of(context);
  final body = context.read<BodyProvider>();
  final answer = await showAppSheet<_FormAnswer>(
    context: context,
    builder: (_) => _FoodForm(
      title: l10n.foodNumbers,
      hint: l10n.foodNumbersHint,
      isFood: false,
    ),
  );
  if (answer == null || !context.mounted) return false;
  return _tryTo(
    context,
    () => body.saveEntry(
      FoodEntry(
        day: DailyHabits.keyOf(day),
        name: answer.name,
        macros: answer.macros,
        slot: slot,
      ),
    ),
  );
}

/// Every food there is now, for what a saved meal comes to.
Iterable<Food> knownFoods(BodyProvider body) =>
    body.foods.followedBy(foodCatalog);

/// Logs [times] of [meal] on [day], with Undo.
Future<bool> logMeal(
  BuildContext context,
  SavedMeal meal,
  DateTime day,
  MealSlot slot, {
  double times = 1,
}) => _logMany(
  context,
  (body) => body.addEntries(
    meal.entries(
      day: DailyHabits.keyOf(day),
      slot: slot,
      times: times,
      known: knownFoods(body),
    ),
  ),
);

/// Logs on [day] what was eaten the day before, all of it or one meal.
Future<bool> copyDayBefore(
  BuildContext context,
  DateTime day, {
  MealSlot? slot,
}) => _logMany(context, (body) => body.copyDayBefore(day, slot: slot));

/// Runs [add], says how many foods it logged and offers to take them back.
Future<bool> _logMany(
  BuildContext context,
  Future<List<int>> Function(BodyProvider body) add,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final body = context.read<BodyProvider>();
  var ids = const <int>[];
  final done = await _tryTo(context, () async => ids = await add(body));
  if (!done || ids.isEmpty) return false;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(l10n.mealLogged(ids.length)),
        persist: false,
        action: SnackBarAction(
          label: l10n.backupsUndo,
          onPressed: () => body.deleteEntries(ids),
        ),
      ),
    );
  return true;
}

/// Asks how much of [meal], then logs it (or edits/deletes it). True once it
/// is logged.
Future<bool> askAndLogMeal(
  BuildContext context,
  SavedMeal meal,
  DateTime day,
  MealSlot slot,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final body = context.read<BodyProvider>();
  final answer = await showAppSheet<_MealAnswer>(
    context: context,
    builder: (_) => _MealSheet(meal: meal),
  );
  if (answer == null || !context.mounted) return false;
  switch (answer.action) {
    case _MealAction.delete:
      if (await _tryTo(context, () => body.deleteMeal(meal.id!))) {
        _showUndo(messenger, l10n, meal.name, () => body.saveMeal(meal));
      }
      return false;
    case _MealAction.edit:
      await openMealEdit(context, meal);
      return false;
    case _MealAction.add:
      return logMeal(context, meal, day, slot, times: answer.times);
  }
}

/// Asks for a name and keeps [entries] as a meal to log again.
Future<void> saveAsMeal(
  BuildContext context,
  List<FoodEntry> entries, {
  required String name,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final body = context.read<BodyProvider>();
  final named = await showAppSheet<String>(
    context: context,
    builder: (_) => _MealNameSheet(name: name, count: entries.length),
  );
  if (named == null || !context.mounted) return;
  final meal = SavedMeal(
    name: named,
    items: [for (final entry in entries) MealItem.of(entry)],
  );
  if (await _tryTo(context, () => body.saveMeal(meal))) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.mealSaved(named)), persist: false),
      );
  }
}

/// A new food of the lifter's own, or changes to one. Null when dismissed or
/// deleted.
Future<Food?> editFood(
  BuildContext context,
  Food? food, {
  String name = '',
}) async {
  final l10n = AppLocalizations.of(context);
  final body = context.read<BodyProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final answer = await showAppSheet<_FormAnswer>(
    context: context,
    builder: (_) => _FoodForm(
      title: food == null ? l10n.foodNew : l10n.foodEdit,
      isFood: true,
      name: food?.name ?? name,
      macros: food?.per,
      perPortion: food?.perPortion ?? false,
      canDelete: food != null,
    ),
  );
  if (answer == null || !context.mounted) return null;
  if (answer.delete) {
    if (await _tryTo(context, () => body.deleteFood(food!.id!))) {
      _showUndo(messenger, l10n, food!.name, () => body.saveFood(food));
    }
    return null;
  }
  Food? saved;
  await _tryTo(context, () async {
    saved = await body.saveFood(
      Food(
        id: food?.id,
        name: answer.name,
        per: answer.macros,
        perPortion: answer.perPortion,
      ),
    );
  });
  return saved;
}

/// The lifter's own daily targets.
Future<void> editMacroTargets(BuildContext context, BodyState state) async {
  final user = context.read<UserProvider>();
  final answer = await showAppSheet<({MacroTargets? own})>(
    context: context,
    builder: (_) => _TargetsSheet(state: state),
  );
  if (answer == null) return;
  await user.updateBody((b) => b.copyWith(macroTargets: () => answer.own));
}

/// The scrolling column every sheet here is, clear of the keyboard.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, this.hint, required this.children});

  final String title;
  final String? hint;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      AppSpacing.xl,
      0,
      AppSpacing.xl,
      AppSpacing.lg +
          MediaQuery.viewInsetsOf(context).bottom +
          MediaQuery.paddingOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        if (hint case final hint?) ...[
          const SizedBox(height: AppSpacing.xs),
          PanelNote(hint),
        ],
        const SizedBox(height: AppSpacing.lg),
        ...children,
      ],
    ),
  );
}

class _NumberInput extends StatelessWidget {
  const _NumberInput({
    required this.controller,
    required this.field,
    required this.validator,
    this.onChanged,
    this.onSubmitted,
    this.helper,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final NumberField field;
  final FormFieldValidator<String> validator;
  final VoidCallback? onChanged;

  /// Given on the last field only.
  final VoidCallback? onSubmitted;
  final String? helper;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    autofocus: autofocus,
    keyboardType: TextInputType.numberWithOptions(decimal: field.decimals),
    inputFormatters: [
      FilteringTextInputFormatter.allow(
        RegExp(field.decimals ? r'[0-9.,]' : r'[0-9]'),
      ),
      LengthLimitingTextInputFormatter(7),
    ],
    textInputAction: onSubmitted == null
        ? TextInputAction.next
        : TextInputAction.done,
    onChanged: onChanged == null ? null : (_) => onChanged!(),
    onFieldSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
    decoration: InputDecoration(
      labelText: field.label,
      suffixText: field.unit,
      helperText: helper,
      helperMaxLines: 2,
      errorMaxLines: 2,
    ),
    validator: validator,
  );
}

class _MealNameSheet extends StatefulWidget {
  const _MealNameSheet({required this.name, required this.count});

  final String name;
  final int count;

  @override
  State<_MealNameSheet> createState() => _MealNameSheetState();
}

class _MealNameSheetState extends State<_MealNameSheet> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);

  @override
  void initState() {
    super.initState();
    _name.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _name.text.length,
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).pop(_name.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Form(
      key: _form,
      child: _Sheet(
        title: l10n.mealSave,
        hint: l10n.mealSaveHint(widget.count),
        children: [
          TextFormField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
            decoration: InputDecoration(labelText: l10n.foodNameField),
            onFieldSubmitted: (_) => _save(),
            validator: (text) =>
                text!.trim().isEmpty ? l10n.foodNameMissing : null,
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(onPressed: _save, child: Text(l10n.commonSave)),
        ],
      ),
    );
  }
}

enum _MealAction { add, edit, delete }

typedef _MealAnswer = ({_MealAction action, double times});

/// A saved meal: how many times it, and what that comes to.
class _MealSheet extends StatefulWidget {
  const _MealSheet({required this.meal});

  final SavedMeal meal;

  @override
  State<_MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends State<_MealSheet> {
  double _times = 1;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final quiet = context.read<UserProvider>().body.hideCalories;
    final known = knownFoods(context.read<BodyProvider>()).toList();
    return _Sheet(
      title: widget.meal.name,
      children: [
        ChoiceChips<double>(
          choices: {
            for (final times in const [.5, 1.0, 1.5, 2.0])
              times: '${formatDecimal(times)} ×',
          },
          isSelected: (times) => times == _times,
          onTap: (times) => setState(() => _times = times),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final item in widget.meal.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    foodLabel(l10n, item.catalogKey, item.name),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Text(
                  switch (item.amount) {
                    null => macroSumText(
                      context,
                      item.macros * _times,
                      quiet: quiet,
                    ),
                    final amount when item.perPortion => l10n.foodPortions(
                      amount * _times,
                      formatDecimal(amount * _times),
                    ),
                    final amount => l10n.foodGrams(
                      formatDecimal(amount * _times),
                    ),
                  },
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          macroSumText(
            context,
            widget.meal.macrosNow(known) * _times,
            quiet: quiet,
          ),
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: () =>
              Navigator.of(context)
                  .pop((action: _MealAction.add, times: _times)),
          child: Text(l10n.commonAdd),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop((action: _MealAction.edit, times: 0.0)),
          child: Text(l10n.commonEdit),
        ),
        _DeleteButton(
          () =>
              Navigator.of(context)
                  .pop((action: _MealAction.delete, times: 0.0)),
        ),
      ],
    );
  }
}

/// Which meal an entry belongs to.
class _SlotChips extends StatelessWidget {
  const _SlotChips({required this.slot, required this.onSlot});

  final MealSlot? slot;
  final ValueChanged<MealSlot> onSlot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ChoiceChips<MealSlot>(
      choices: {for (final slot in MealSlot.values) slot: slot.label(l10n)},
      isSelected: (each) => each == slot,
      onTap: onSlot,
    );
  }
}

enum _AmountAction { save, delete, editFood }

typedef _AmountAnswer = ({_AmountAction action, double amount, MealSlot? slot});

/// How much of a food, with what it comes to.
class _AmountSheet extends StatefulWidget {
  const _AmountSheet({
    required this.title,
    required this.macrosOf,
    required this.perPortion,
    required this.amount,
    this.piece,
    this.slot,
    required this.save,
    this.showSlot = false,
    this.canDelete = false,
    this.canEditFood = false,
  });

  final String title;
  final Macros Function(double amount) macrosOf;
  final bool perPortion;
  final double amount;
  final double? piece;

  /// Of what is logged already, with [showSlot]: it can move to another.
  final MealSlot? slot;
  final String save;
  final bool showSlot;
  final bool canDelete;
  final bool canEditFood;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  final _form = GlobalKey<FormState>();
  late final _text = TextEditingController(text: formatDecimal(widget.amount));

  /// The amount shown, for when the field can't be read.
  late double _amount = widget.amount;
  late MealSlot? _slot = widget.slot;

  double get _step => widget.perPortion ? .5 : widget.piece ?? 10;

  @override
  void initState() {
    super.initState();
    _text.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _text.text.length,
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  NumberField _field(AppLocalizations l10n) => NumberField(
    label: l10n.foodAmount,
    unit: widget.perPortion ? l10n.foodPortionUnit : 'g',
    min: widget.perPortion ? .1 : 1,
    max: widget.perPortion ? 50 : 5000,
  );

  void _read() {
    final typed = _field(AppLocalizations.of(context)).parse(_text.text);
    if (typed != null) setState(() => _amount = typed);
  }

  void _stepBy(double by) {
    final field = _field(AppLocalizations.of(context));
    final next = (_amount + by).clamp(field.min, field.max).toDouble();
    setState(() => _amount = next);
    _text.text = formatDecimal(next);
  }

  void _close(_AmountAction action) {
    if (action == _AmountAction.save && !_form.currentState!.validate()) return;
    Navigator.of(context).pop((action: action, amount: _amount, slot: _slot));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final field = _field(l10n);
    final macros = widget.macrosOf(_amount);
    final quiet = context.select<UserProvider, bool>(
      (user) => user.body.hideCalories,
    );
    return Form(
      key: _form,
      child: _Sheet(
        title: widget.title,
        hint: switch (widget.piece) {
          final piece? => l10n.foodPiece(formatDecimal(piece)),
          null => null,
        },
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton.filledTonal(
                onPressed: () => _stepBy(-_step),
                icon: const Icon(Icons.remove),
                tooltip: l10n.foodLess,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _NumberInput(
                  controller: _text,
                  field: field,
                  autofocus: true,
                  onChanged: _read,
                  onSubmitted: () => _close(_AmountAction.save),
                  validator: (text) => field.parse(text ?? '') == null
                      ? l10n.bodyNumberRange(field.range)
                      : null,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              IconButton.filledTonal(
                onPressed: () => _stepBy(_step),
                icon: const Icon(Icons.add),
                tooltip: l10n.foodMore,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          PanelFigures([
            if (!quiet)
              PanelFigure(
                value: formatWhole(context, macros.kcal),
                label: 'kcal',
              ),
            for (final macro in Macro.values)
              if (!quiet || macro == Macro.protein)
                PanelFigure(
                  value: '${formatDecimal(_tenth(macros[macro]))} g',
                  label: macro.label(l10n),
                ),
            if (quiet)
              PanelFigure(
                value: '${formatDecimal(_tenth(macros.fiber))} g',
                label: l10n.macroFiber,
              ),
          ]),
          if (widget.showSlot) ...[
            const SizedBox(height: AppSpacing.md),
            _SlotChips(
              slot: _slot,
              onSlot: (slot) => setState(() => _slot = slot),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: () => _close(_AmountAction.save),
            child: Text(widget.save),
          ),
          if (widget.canEditFood)
            TextButton(
              onPressed: () => _close(_AmountAction.editFood),
              child: Text(l10n.foodEdit),
            ),
          if (widget.canDelete)
            _DeleteButton(() => _close(_AmountAction.delete)),
        ],
      ),
    );
  }
}

double _tenth(double value) => (value * 10).roundToDouble() / 10;

class _DeleteButton extends StatelessWidget {
  const _DeleteButton(this.onPressed);

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.error,
    ),
    child: Text(AppLocalizations.of(context).commonDelete),
  );
}

typedef _FormAnswer = ({
  bool delete,
  String name,
  bool perPortion,
  Macros macros,
  MealSlot? slot,
});

/// A food's name and label, or only what a meal came to.
class _FoodForm extends StatefulWidget {
  const _FoodForm({
    required this.title,
    this.hint,
    required this.isFood,
    this.name = '',
    this.macros,
    this.perPortion = false,
    this.slot,
    this.showSlot = false,
    this.canDelete = false,
  });

  final String title;
  final String? hint;

  /// Of numbers logged already.
  final MealSlot? slot;

  /// Needs a name, and says what its numbers are for.
  final bool isFood;
  final String name;
  final Macros? macros;
  final bool perPortion;
  final bool showSlot;
  final bool canDelete;

  @override
  State<_FoodForm> createState() => _FoodFormState();
}

class _FoodFormState extends State<_FoodForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.name);
  late final _kcal = _number(widget.macros?.kcal);
  late final _grams = {
    for (final macro in Macro.values) macro: _number(widget.macros?[macro]),
  };
  late final _fiber = _number(widget.macros?.fiber);
  late bool _perPortion = widget.perPortion;
  late MealSlot? _slot = widget.slot;

  /// Without a field for the energy: it is worked out from the grams.
  late final _quiet = context.read<UserProvider>().body.hideCalories;

  static TextEditingController _number(double? value) => TextEditingController(
    text: value == null ? '' : formatDecimal(_tenth(value)),
  );

  @override
  void dispose() {
    _name.dispose();
    _kcal.dispose();
    _fiber.dispose();
    for (final text in _grams.values) {
      text.dispose();
    }
    super.dispose();
  }

  bool get _per100 => widget.isFood && !_perPortion;

  NumberField _field(AppLocalizations l10n, Macro? macro) => NumberField(
    label: macro?.label(l10n) ?? 'kcal',
    unit: macro == null ? '' : 'g',
    min: 0,
    max: switch (macro) {
      // Pure fat has 900.
      null => _per100 ? 900 : 10000,
      _ => _per100 ? 100 : 1000,
    },
  );

  NumberField _fiberField(AppLocalizations l10n) => NumberField(
    label: l10n.macroFiber,
    unit: 'g',
    min: 0,
    max: _per100 ? 100 : 1000,
  );

  double _gramsOf(AppLocalizations l10n, Macro macro) =>
      _field(l10n, macro).parse(_grams[macro]!.text) ?? 0;

  Macros _read(AppLocalizations l10n) {
    final grams = Macros.ofGrams(
      protein: _gramsOf(l10n, Macro.protein),
      carbs: _gramsOf(l10n, Macro.carbs),
      fat: _gramsOf(l10n, Macro.fat),
      fiber: _fiberField(l10n).parse(_fiber.text) ?? 0,
    );
    return Macros(
      // Unseen, the label's own figure stays while the grams do.
      kcal: _quiet && _sameGrams(grams)
          ? widget.macros!.kcal
          : (_quiet ? null : _field(l10n, null).parse(_kcal.text)) ??
                grams.kcal,
      protein: grams.protein,
      carbs: grams.carbs,
      fat: grams.fat,
      fiber: grams.fiber,
    );
  }

  bool _sameGrams(Macros grams) {
    final before = widget.macros;
    return before != null &&
        Macro.values.every(
          (macro) => _tenth(before[macro]) == _tenth(grams[macro]),
        ) &&
        _tenth(before.fiber) == _tenth(grams.fiber);
  }

  String? _validate(AppLocalizations l10n, Macro? macro) {
    final text = (macro == null ? _kcal : _grams[macro]!).text;
    final field = _field(l10n, macro);
    if (text.trim().isNotEmpty && field.parse(text) == null) {
      return l10n.bodyNumberRange(field.range);
    }
    final read = _read(l10n);
    if (macro == (_quiet ? Macro.protein : null)) {
      // Water has nothing, but nobody logs a meal of nothing.
      return read.kcal == 0 && _allEmpty ? l10n.measureInvalid : null;
    }
    // Labels round: a little over is fine.
    return macro == Macro.fat &&
            _per100 &&
            read.protein + read.carbs + read.fat + read.fiber > 101
        ? l10n.foodTooMuch
        : null;
  }

  bool get _allEmpty =>
      [_kcal, ..._grams.values].every((text) => text.text.trim().isEmpty);

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).pop((
      delete: false,
      name: _name.text.trim(),
      perPortion: _perPortion,
      macros: _read(AppLocalizations.of(context)),
      slot: _slot,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fromMacros = Macros.ofGrams(
      protein: _gramsOf(l10n, Macro.protein),
      carbs: _gramsOf(l10n, Macro.carbs),
      fat: _gramsOf(l10n, Macro.fat),
      fiber: _fiberField(l10n).parse(_fiber.text) ?? 0,
    ).kcal;

    Widget input(Macro? macro) => Expanded(
      child: _NumberInput(
        controller: macro == null ? _kcal : _grams[macro]!,
        field: _field(l10n, macro),
        // A new food named after the search goes on with its numbers.
        autofocus: macro == null && !widget.canDelete && widget.name.isNotEmpty,
        onChanged: () => setState(() {}),
        helper: macro == null && fromMacros > 0
            ? l10n.foodKcalFromMacros(formatWhole(context, fromMacros))
            : null,
        validator: (_) => _validate(l10n, macro),
      ),
    );

    final fiber = Expanded(
      child: _NumberInput(
        controller: _fiber,
        field: _fiberField(l10n),
        onChanged: () => setState(() {}),
        onSubmitted: _save,
        validator: (text) =>
            text!.trim().isNotEmpty && _fiberField(l10n).parse(text) == null
            ? l10n.bodyNumberRange(_fiberField(l10n).range)
            : null,
      ),
    );

    return Form(
      key: _form,
      child: _Sheet(
        title: widget.title,
        hint: widget.hint,
        children: [
          TextFormField(
            controller: _name,
            autofocus: widget.name.isEmpty,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
            decoration: InputDecoration(
              labelText: widget.isFood
                  ? l10n.foodNameField
                  : l10n.foodNameOptional,
            ),
            validator: (text) => widget.isFood && text!.trim().isEmpty
                ? l10n.foodNameMissing
                : null,
          ),
          if (widget.isFood) ...[
            const SizedBox(height: AppSpacing.sm),
            ChoiceChips(
              choices: {false: l10n.foodPer100, true: l10n.foodPerPortion},
              isSelected: (perPortion) => perPortion == _perPortion,
              onTap: (perPortion) => setState(() => _perPortion = perPortion),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          for (final (left, right) in [
            if (_quiet) ...[
              (input(Macro.protein), input(Macro.carbs)),
              (input(Macro.fat), fiber),
            ] else ...[
              (input(null), input(Macro.protein)),
              (input(Macro.carbs), input(Macro.fat)),
              (fiber, const Spacer()),
            ],
          ]) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                left,
                const SizedBox(width: AppSpacing.md),
                right,
              ],
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (widget.showSlot)
            _SlotChips(
              slot: _slot,
              onSlot: (slot) => setState(() => _slot = slot),
            ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(onPressed: _save, child: Text(l10n.commonSave)),
          if (widget.canDelete)
            _DeleteButton(
              () => Navigator.of(context).pop((
                delete: true,
                name: '',
                perPortion: false,
                macros: Macros.zero,
                slot: null,
              )),
            ),
        ],
      ),
    );
  }
}

class _TargetsSheet extends StatefulWidget {
  const _TargetsSheet({required this.state});

  final BodyState state;

  @override
  State<_TargetsSheet> createState() => _TargetsSheetState();
}

class _TargetsSheetState extends State<_TargetsSheet> {
  final _form = GlobalKey<FormState>();
  late final _kcal = _number(widget.state.macroTargets?.kcal);
  late final _protein = _number(widget.state.proteinTarget);
  late final _fat = _number(widget.state.macroTargets?.fat);

  /// As the sheet opened. Saved like that, worked-out targets stay worked out:
  /// only a number the lifter changed makes them their own.
  late final List<String> _opened;
  List<String> get _typed => [_kcal.text, _protein.text, _fat.text];

  static TextEditingController _number(int? value) =>
      TextEditingController(text: value == null ? '' : '$value');

  @override
  void initState() {
    super.initState();
    _opened = _typed;
  }

  @override
  void dispose() {
    _kcal.dispose();
    _protein.dispose();
    _fat.dispose();
    super.dispose();
  }

  // Under 1,200 kcal a day is a matter for a doctor, not for an app.
  static const _kcalField = NumberField(
    label: 'kcal',
    unit: '',
    min: 1200,
    max: 8000,
    decimals: false,
  );
  static const _gramRange = (protein: (20.0, 400.0), fat: (20.0, 400.0));

  NumberField _grams(String label, (double, double) range) => NumberField(
    label: label,
    unit: 'g',
    min: range.$1,
    max: range.$2,
    decimals: false,
  );

  MacroTargets? _read(
    NumberField protein,
    NumberField fat, {
    required bool quiet,
  }) {
    if (quiet) {
      final base = widget.state.macroTargets;
      final p = protein.parse(_protein.text)?.round();
      if (base == null || p == null) return base;
      final minKcal = p * 4 + base.fat * 9;
      return MacroTargets(
        kcal: base.kcal < minKcal ? minKcal : base.kcal,
        protein: p,
        fat: base.fat,
      );
    }
    final values = [
      _kcalField.parse(_kcal.text),
      protein.parse(_protein.text),
      fat.parse(_fat.text),
    ];
    if (values.contains(null)) return null;
    final [kcal, p, f] = [for (final value in values) value!.round()];
    return MacroTargets(kcal: kcal, protein: p, fat: f);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = context.select<UserProvider, BodySettings>(
      (user) => user.body,
    );
    final quiet = settings.hideCalories;
    void change(BodySettings Function(BodySettings) to) =>
        context.read<UserProvider>().updateBody(to);
    final protein = _grams(l10n.macroProtein, _gramRange.protein);
    final fat = _grams(l10n.macroFat, _gramRange.fat);
    final read = _read(protein, fat, quiet: quiet);

    String? range(NumberField field, String? text) =>
        field.parse(text ?? '') == null
        ? l10n.bodyNumberRange(field.range)
        : null;

    void save() {
      if (!_form.currentState!.validate()) return;
      Navigator.of(context).pop(
        listEquals(_typed, _opened)
            ? null
            : (own: _read(protein, fat, quiet: quiet)),
      );
    }

    Widget input(
      TextEditingController controller,
      NumberField field, {
      VoidCallback? onSubmitted,
      String? Function()? more,
    }) => _NumberInput(
      controller: controller,
      field: field,
      onChanged: () => setState(() {}),
      onSubmitted: onSubmitted,
      validator: (text) => range(field, text) ?? more?.call(),
    );

    return Form(
      key: _form,
      child: _Sheet(
        title: l10n.macroTargets,
        hint: quiet ? null : l10n.macroTargetsHint,
        children: [
          if (!quiet) ...[
            input(
              _kcal,
              _kcalField,
              more: () => (read?.kcalForCarbs ?? 0) < 0
                  ? l10n.macroTargetsTooMuch
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          // Alone it needs the energy and the fat there are already.
          if (!quiet || widget.state.macroTargets != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: input(
                    _protein,
                    protein,
                    onSubmitted: quiet ? save : null,
                  ),
                ),
                if (!quiet) ...[
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: input(_fat, fat, onSubmitted: save)),
                ],
              ],
            ),
          if (!quiet) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              l10n.macroTargetsCarbs(
                read == null ? '–' : formatWhole(context, read.carbs),
              ),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.macroQuiet),
            subtitle: Text(l10n.macroQuietBody),
            value: quiet,
            onChanged: (on) => change((b) => b.copyWith(hideCalories: on)),
          ),
          if (!quiet)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.macroCycle),
              subtitle: Text(l10n.macroCycleBody),
              value: settings.macroCycling,
              onChanged: (on) => change((b) => b.copyWith(macroCycling: on)),
            ),
          if (!quiet)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.energySwitch),
              subtitle: Text(l10n.energySwitchBody),
              value: settings.adaptiveEnergy,
              onChanged: (on) => change((b) => b.copyWith(adaptiveEnergy: on)),
            ),
          const SizedBox(height: AppSpacing.md),
          if (!quiet || widget.state.macroTargets != null)
            FilledButton(onPressed: save, child: Text(l10n.commonSave)),
          if (widget.state.settings.macroTargets != null)
            TextButton(
              onPressed: () => Navigator.of(context).pop((own: null)),
              child: Text(l10n.macroTargetsSuggested),
            ),
        ],
      ),
    );
  }
}
