import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../food/macros.dart';
import '../../l10n/app_localizations.dart';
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
) {
  final body = context.read<BodyProvider>();
  final entry = FoodEntry.of(
    food,
    amount,
    day: DailyHabits.keyOf(day),
    name: food.label(AppLocalizations.of(context)),
  );
  return _tryTo(context, () => body.saveEntry(entry));
}

/// Asks how much of [food], then logs it. True once it is logged.
Future<bool> askAndLogFood(
  BuildContext context,
  Food food,
  double amount,
  DateTime day,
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
  if (answer == null || !context.mounted) return false;
  if (answer.action == _AmountAction.editFood) {
    final next = await editFood(context, food);
    if (next == null || !context.mounted) return false;
    // Portions and grams don't convert.
    final same = next.perPortion == food.perPortion;
    return askAndLogFood(context, next, same ? amount : next.usual, day);
  }
  return logFood(context, food, answer.amount, day);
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
        save: l10n.commonSave,
        canDelete: true,
      ),
    );
    if (answer == null || !context.mounted) return;
    if (answer.action == _AmountAction.delete) return remove();
    await _tryTo(
      context,
      () => body.saveEntry(entry.withAmount(answer.amount)),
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
      ),
    ),
  );
}

/// Asks for bare numbers and logs them. True once they are logged.
Future<bool> askAndLogNumbers(BuildContext context, DateTime day) async {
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
      ),
    ),
  );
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

enum _AmountAction { save, delete, editFood }

typedef _AmountAnswer = ({_AmountAction action, double amount});

/// How much of a food, with what it comes to.
class _AmountSheet extends StatefulWidget {
  const _AmountSheet({
    required this.title,
    required this.macrosOf,
    required this.perPortion,
    required this.amount,
    this.piece,
    required this.save,
    this.canDelete = false,
    this.canEditFood = false,
  });

  final String title;
  final Macros Function(double amount) macrosOf;
  final bool perPortion;
  final double amount;
  final double? piece;
  final String save;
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
    Navigator.of(context).pop((action: action, amount: _amount));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final field = _field(l10n);
    final macros = widget.macrosOf(_amount);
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
            PanelFigure(
              value: formatWhole(context, macros.kcal),
              label: 'kcal',
            ),
            for (final macro in Macro.values)
              PanelFigure(
                value: '${formatDecimal(_tenth(macros[macro]))} g',
                label: macro.label(l10n),
              ),
          ]),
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
    this.canDelete = false,
  });

  final String title;
  final String? hint;

  /// Needs a name, and says what its numbers are for.
  final bool isFood;
  final String name;
  final Macros? macros;
  final bool perPortion;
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
  late bool _perPortion = widget.perPortion;

  static TextEditingController _number(double? value) => TextEditingController(
    text: value == null ? '' : formatDecimal(_tenth(value)),
  );

  @override
  void dispose() {
    _name.dispose();
    _kcal.dispose();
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

  double _gramsOf(AppLocalizations l10n, Macro macro) =>
      _field(l10n, macro).parse(_grams[macro]!.text) ?? 0;

  Macros _read(AppLocalizations l10n) {
    final grams = Macros.ofGrams(
      protein: _gramsOf(l10n, Macro.protein),
      carbs: _gramsOf(l10n, Macro.carbs),
      fat: _gramsOf(l10n, Macro.fat),
    );
    return Macros(
      kcal: _field(l10n, null).parse(_kcal.text) ?? grams.kcal,
      protein: grams.protein,
      carbs: grams.carbs,
      fat: grams.fat,
    );
  }

  String? _validate(AppLocalizations l10n, Macro? macro) {
    final text = (macro == null ? _kcal : _grams[macro]!).text;
    final field = _field(l10n, macro);
    if (text.trim().isNotEmpty && field.parse(text) == null) {
      return l10n.bodyNumberRange(field.range);
    }
    final read = _read(l10n);
    if (macro == null) {
      // Water has nothing, but nobody logs a meal of nothing.
      return read.kcal == 0 && _allEmpty ? l10n.measureInvalid : null;
    }
    // Labels round: a little over is fine.
    return macro == Macro.fat &&
            _per100 &&
            read.protein + read.carbs + read.fat > 101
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
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fromMacros = Macros.ofGrams(
      protein: _gramsOf(l10n, Macro.protein),
      carbs: _gramsOf(l10n, Macro.carbs),
      fat: _gramsOf(l10n, Macro.fat),
    ).kcal;

    Widget input(Macro? macro) => Expanded(
      child: _NumberInput(
        controller: macro == null ? _kcal : _grams[macro]!,
        field: _field(l10n, macro),
        // A new food named after the search goes on with its numbers.
        autofocus: macro == null && !widget.canDelete && widget.name.isNotEmpty,
        onChanged: () => setState(() {}),
        onSubmitted: macro == Macro.fat ? _save : null,
        helper: macro == null && fromMacros > 0
            ? l10n.foodKcalFromMacros(formatWhole(context, fromMacros))
            : null,
        validator: (_) => _validate(l10n, macro),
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              input(null),
              const SizedBox(width: AppSpacing.md),
              input(Macro.protein),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              input(Macro.carbs),
              const SizedBox(width: AppSpacing.md),
              input(Macro.fat),
            ],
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

  static TextEditingController _number(int? value) =>
      TextEditingController(text: value == null ? '' : '$value');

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

  MacroTargets? _read(NumberField protein, NumberField fat) {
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
    final protein = _grams(l10n.macroProtein, _gramRange.protein);
    final fat = _grams(l10n.macroFat, _gramRange.fat);
    final read = _read(protein, fat);

    String? range(NumberField field, String? text) =>
        field.parse(text ?? '') == null
        ? l10n.bodyNumberRange(field.range)
        : null;

    void save() {
      if (!_form.currentState!.validate()) return;
      Navigator.of(context).pop((own: _read(protein, fat)));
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
        hint: l10n.macroTargetsHint,
        children: [
          input(
            _kcal,
            _kcalField,
            more: () =>
                (read?.kcalForCarbs ?? 0) < 0 ? l10n.macroTargetsTooMuch : null,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: input(_protein, protein)),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: input(_fat, fat, onSubmitted: save)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            l10n.macroTargetsCarbs(
              read == null ? '–' : formatWhole(context, read.carbs),
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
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
