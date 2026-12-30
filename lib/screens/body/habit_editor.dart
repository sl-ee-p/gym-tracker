import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../body/habit_math.dart';
import '../../l10n/app_localizations.dart';
import '../../models/body_settings.dart';
import '../../models/daily_habits.dart';
import '../../models/habit_definition.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/body/habit_icon.dart';
import '../../widgets/body/number_sheet.dart';
import 'body_labels.dart';
import 'panel_parts.dart';

/// Changes a habit: its target, its days a week, when it is done, whether it
/// stands beside the figure. Without [habit], makes one.
Future<void> editHabit(BuildContext context, [HabitDefinition? habit]) =>
    showAppSheet<void>(
      context: context,
      builder: (_) => _HabitEditor(habit: habit),
    );

class _HabitEditor extends StatefulWidget {
  const _HabitEditor({required this.habit});

  final HabitDefinition? habit;

  @override
  State<_HabitEditor> createState() => _HabitEditorState();
}

class _HabitEditorState extends State<_HabitEditor> {
  final _form = GlobalKey<FormState>();
  late final _user = context.read<UserProvider>();
  late HabitDefinition _habit =
      widget.habit ??
      const HabitDefinition(
        kind: HabitKind.check,
        target: 1,
        icon: 'star',
        name: '',
      );
  late BodySettings _settings = _user.body;

  late final _name = TextEditingController(text: _habit.name);
  late final _unit = TextEditingController(text: _habit.unit);
  late final _cue = TextEditingController(text: _habit.cue);
  late final _target = TextEditingController(text: _shownTarget);
  late final _step = TextEditingController(text: formatDecimal(_habit.step));
  late final _glass = TextEditingController(
    text: formatDecimal(_settings.glassMl),
  );

  bool get _isWater => _habit.core == Habit.water;
  bool get _isOwn => _habit.key == null;
  HabitFormat get _format => HabitFormat(context, _settings);

  String get _shownTarget {
    // Not through [_format]: a late field can't ask for the context yet.
    final value = _habit.core == Habit.water
        ? _settings.waterShown(_habit.target)
        : _habit.target;
    return formatDecimal(
      _isWater && _settings.waterUnit == WaterUnit.ml
          ? value.roundToDouble()
          : value,
    );
  }

  @override
  void dispose() {
    for (final text in [_name, _unit, _cue, _target, _step, _glass]) {
      text.dispose();
    }
    super.dispose();
  }

  NumberField _field(AppLocalizations l10n) {
    final (min, max) = switch (_habit.core) {
      // Half a litre to eight.
      Habit.water => (_settings.waterShown(2), _settings.waterShown(32)),
      Habit.sleep => (6.0, 10.0),
      Habit.steps => (2000.0, 25000.0),
      null => (.1, 100000.0),
    };
    return NumberField(
      label: l10n.habitTarget,
      unit: _isOwn ? _unit.text : _format.unit(_habit, 100),
      min: min,
      max: max,
      decimals:
          _habit.core != Habit.steps &&
          !(_isWater && _settings.waterUnit == WaterUnit.ml),
    );
  }

  static const _stepField = NumberField(
    label: '',
    unit: '',
    min: .1,
    max: 10000,
  );
  static const _glassField = NumberField(
    label: '',
    unit: 'ml',
    min: BodySettings.minGlassMl,
    max: BodySettings.maxGlassMl,
    decimals: false,
  );

  /// Another unit or glass: the same water, in other numbers.
  void _changeWater(BodySettings to) {
    final typed = double.tryParse(_target.text.replaceAll(',', '.'));
    final stored = typed == null ? _habit.target : _settings.waterStored(typed);
    setState(() {
      _settings = to;
      _target.text = formatDecimal(
        to.waterUnit == WaterUnit.ml
            ? to.waterShown(stored).roundToDouble()
            : to.waterShown(stored),
      );
    });
  }

  /// What the app would start from, in stored units; null for the rest.
  double? get _suggested => switch (_habit.core) {
    Habit.water => _roundWater(
      suggestedWaterMl(sex: _settings.sex, weightKg: _user.currentWeight) /
          BodySettings.defaultGlassMl,
    ),
    Habit.steps => suggestedSteps(
      _settings.ageIn(BodyProvider.now().year),
    ).toDouble(),
    _ => null,
  };

  /// Whole glasses and ounces, tenths of a litre.
  double _roundWater(double stored) {
    final shown = _settings.waterShown(stored);
    return _settings.waterStored(
      _settings.waterUnit == WaterUnit.litre
          ? (shown * 10).roundToDouble() / 10
          : shown.roundToDouble(),
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    final body = context.read<BodyProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final typed = _habit.isCheck
        ? 1.0
        : _field(l10n).parse(_target.text) ?? _habit.target;
    String? text(TextEditingController from) =>
        from.text.trim().isEmpty ? null : from.text.trim();
    final settings = _settings;
    final last = body.allHabitDefinitions.last.sortOrder;
    final saved = _habit.copyWith(
      name: _isOwn ? _name.text.trim() : null,
      unit: () => _isOwn && !_habit.isCheck ? text(_unit) : _habit.unit,
      cue: () => text(_cue),
      target: _isWater
          ? _habit.clean(settings.waterStored(typed))
          : _habit.isCheck
          ? 1
          : typed,
      step: _isOwn && !_habit.isCheck
          ? _stepField.parse(_step.text) ?? 1
          : null,
      sortOrder: widget.habit == null ? last + 1 : null,
    );
    navigator.pop();
    try {
      if (_isWater) {
        await _user.updateBody(
          (b) => b.copyWith(
            waterUnit: settings.waterUnit,
            glassMl: settings.glassMl,
            waterTrainingExtra: settings.waterTrainingExtra,
          ),
        );
      }
      await body.saveHabit(saved);
    } catch (e) {
      debugPrint('Habits: could not save: $e');
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
      );
    }
  }

  Future<void> _remove() async {
    final l10n = AppLocalizations.of(context);
    final body = context.read<BodyProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final habit = widget.habit!;
    final label = habit.label(l10n);
    Navigator.of(context).pop();
    try {
      await body.removeHabit(habit);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.habitRemoved(label)), persist: false),
        );
    } catch (e) {
      debugPrint('Habits: could not remove: $e');
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.commonSaveFailed('$e'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final field = _field(l10n);
    final suggested = _suggested;

    String? inRange(NumberField field, String? text) =>
        field.parse(text ?? '') == null
        ? l10n.bodyNumberRange(field.range)
        : null;
    Widget number(
      TextEditingController controller,
      NumberField field, {
      required String label,
      VoidCallback? onChanged,
    }) => TextFormField(
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(decimal: field.decimals),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          RegExp(field.decimals ? r'[0-9.,]' : r'[0-9]'),
        ),
        LengthLimitingTextInputFormatter(7),
      ],
      decoration: InputDecoration(
        labelText: label,
        suffixText: field.unit,
        errorMaxLines: 2,
      ),
      onChanged: onChanged == null ? null : (_) => onChanged(),
      validator: (text) => inRange(field, text),
    );
    const gap = SizedBox(height: AppSpacing.md);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.lg +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.habit == null ? l10n.habitNew : _habit.label(l10n),
              style: theme.textTheme.titleLarge,
            ),
            gap,
            if (_isOwn) ...[
              TextFormField(
                controller: _name,
                autofocus: widget.habit == null,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [LengthLimitingTextInputFormatter(40)],
                decoration: InputDecoration(labelText: l10n.foodNameField),
                validator: (text) =>
                    text!.trim().isEmpty ? l10n.foodNameMissing : null,
              ),
              gap,
              Wrap(
                children: [
                  for (final (i, MapEntry(key: name, value: icon))
                      in habitIcons.entries.indexed)
                    IconButton(
                      tooltip: l10n.habitIcon(i + 1),
                      isSelected: _habit.icon == name,
                      style: IconButton.styleFrom(
                        backgroundColor: _habit.icon == name
                            ? theme.colorScheme.secondaryContainer
                            : null,
                      ),
                      onPressed: () =>
                          setState(() => _habit = _habit.copyWith(icon: name)),
                      icon: Icon(icon),
                    ),
                ],
              ),
              // What was logged can't change from done to an amount.
              if (widget.habit == null) ...[
                ChoiceChips<HabitKind>(
                  choices: {
                    HabitKind.check: l10n.habitKindCheck,
                    HabitKind.count: l10n.habitKindCount,
                  },
                  isSelected: (kind) => kind == _habit.kind,
                  onTap: (kind) => setState(
                    () => _habit = HabitDefinition(
                      kind: kind,
                      target: 1,
                      icon: _habit.icon,
                      weeklyTarget: _habit.weeklyTarget,
                      isPinned: _habit.isPinned,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
            if (_isWater) ...[
              ChoiceChips<WaterUnit>(
                choices: {
                  WaterUnit.glass: l10n.waterGlasses,
                  WaterUnit.ml: 'ml',
                  WaterUnit.litre: l10n.waterLitres,
                  WaterUnit.ounce: 'fl oz',
                },
                isSelected: (unit) => unit == _settings.waterUnit,
                onTap: (unit) =>
                    _changeWater(_settings.copyWith(waterUnit: unit)),
              ),
              if (_settings.waterUnit != WaterUnit.ounce) ...[
                gap,
                number(
                  _glass,
                  _glassField,
                  label: l10n.waterGlassSize,
                  onChanged: () {
                    final ml = _glassField.parse(_glass.text);
                    if (ml != null) {
                      _changeWater(_settings.copyWith(glassMl: ml));
                    }
                  },
                ),
              ],
              gap,
            ],
            if (!_habit.isCheck) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: number(_target, field, label: l10n.habitTarget),
                  ),
                  if (_isOwn) ...[
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: TextFormField(
                        controller: _unit,
                        inputFormatters: [LengthLimitingTextInputFormatter(8)],
                        decoration: InputDecoration(labelText: l10n.habitUnit),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ],
              ),
              if (_isOwn) ...[
                gap,
                number(_step, _stepField, label: l10n.habitStep),
              ],
              if (suggested != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () => setState(
                      () => _target.text = formatDecimal(
                        _format.shown(_habit, suggested),
                      ),
                    ),
                    child: Text(
                      l10n.habitSuggested(_format.full(_habit, suggested)),
                    ),
                  ),
                )
              else if (_habit.core == Habit.sleep) ...[
                const SizedBox(height: AppSpacing.sm),
                PanelNote(l10n.habitSleepFloor),
              ],
              if (_isWater)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.waterTraining),
                  value: _settings.waterTrainingExtra,
                  onChanged: (on) => setState(
                    () =>
                        _settings = _settings.copyWith(waterTrainingExtra: on),
                  ),
                ),
            ],
            gap,
            Text(l10n.habitDaysAWeek, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            SegmentedButton<int>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                padding: WidgetStatePropertyAll(EdgeInsets.zero),
              ),
              segments: [
                for (var days = 1; days <= 7; days++)
                  ButtonSegment(value: days, label: Text('$days')),
              ],
              selected: {_habit.weeklyTarget},
              onSelectionChanged: (days) => setState(
                () => _habit = _habit.copyWith(weeklyTarget: days.single),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            PanelNote(l10n.habitDaysHint),
            gap,
            TextFormField(
              controller: _cue,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [LengthLimitingTextInputFormatter(60)],
              decoration: InputDecoration(
                labelText: l10n.habitCue,
                hintText: l10n.habitCueHint,
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.habitPinned),
              subtitle: Text(l10n.habitPinnedBody),
              value: _habit.isPinned,
              onChanged: (on) =>
                  setState(() => _habit = _habit.copyWith(isPinned: on)),
            ),
            gap,
            FilledButton(onPressed: _save, child: Text(l10n.commonSave)),
            if (widget.habit != null)
              TextButton(onPressed: _remove, child: Text(l10n.habitRemove)),
          ],
        ),
      ),
    );
  }
}
