import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../utils/app_spacing.dart';
import '../../utils/weight_format.dart';
import '../app_sheet.dart';

/// One field of a [showNumberSheet].
class NumberField {
  const NumberField({
    required this.label,
    required this.unit,
    required this.min,
    required this.max,
    this.value,
    this.decimals = true,
  });

  final String label;
  final String unit;

  /// The accepted range, in [unit].
  final double min;
  final double max;
  final double? value;
  final bool decimals;

  double? parse(String text) {
    final value = double.tryParse(text.trim().replaceAll(',', '.'));
    // Match formatDecimal's 2-decimal display precision so a pre-filled
    // boundary value in imperial units (e.g. 120 cm -> 47.24 in) round-trips.
    final lo = decimals ? (min * 100).floorToDouble() / 100 : min;
    final hi = decimals ? (max * 100).ceilToDouble() / 100 : max;
    if (value == null || value < lo || value > hi) return null;
    return decimals || value == value.roundToDouble() ? value : null;
  }

  /// In whole numbers, but for a start under 1: 0.1 portions is not 1.
  String get range =>
      '${formatDecimal(decimals && min < 1 ? min : min.ceilToDouble())}–'
      '${formatDecimal(max.floorToDouble())}';
}

/// Asks for one or two numbers in a sheet over the figure. Returns a value
/// per field, null for one left empty, or null when it was dismissed.
/// [clearable] accepts everything empty: that forgets the values.
Future<List<double?>?> showNumberSheet(
  BuildContext context, {
  required String title,
  required List<NumberField> fields,
  String? hint,
  bool clearable = false,
}) => showAppSheet<List<double?>>(
  context: context,
  builder: (_) => _NumberSheet(
    title: title,
    fields: fields,
    hint: hint,
    clearable: clearable,
  ),
);

class _NumberSheet extends StatefulWidget {
  const _NumberSheet({
    required this.title,
    required this.fields,
    required this.hint,
    required this.clearable,
  });

  final String title;
  final List<NumberField> fields;
  final String? hint;
  final bool clearable;

  @override
  State<_NumberSheet> createState() => _NumberSheetState();
}

class _NumberSheetState extends State<_NumberSheet> {
  final _form = GlobalKey<FormState>();
  late final _texts = [
    for (final field in widget.fields)
      TextEditingController(
        text: field.value == null ? '' : formatDecimal(field.value!),
      ),
  ];

  @override
  void initState() {
    super.initState();
    // Ready to be typed over.
    final first = _texts.first;
    first.selection = TextSelection(
      baseOffset: 0,
      extentOffset: first.text.length,
    );
  }

  @override
  void dispose() {
    for (final text in _texts) {
      text.dispose();
    }
    super.dispose();
  }

  bool get _allEmpty => _texts.every((text) => text.text.trim().isEmpty);

  String? _validate(int index) {
    final l10n = AppLocalizations.of(context);
    final text = _texts[index].text;
    if (text.trim().isEmpty) {
      return _allEmpty && !widget.clearable && index == 0
          ? l10n.measureInvalid
          : null;
    }
    final field = widget.fields[index];
    return field.parse(text) == null ? l10n.bodyNumberRange(field.range) : null;
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).pop([
      for (final (i, field) in widget.fields.indexed)
        field.parse(_texts[i].text),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final insets = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.lg + insets + MediaQuery.paddingOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: theme.textTheme.titleLarge),
            if (widget.hint case final hint?) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                hint,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, field) in widget.fields.indexed) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: TextFormField(
                      controller: _texts[i],
                      autofocus: i == 0,
                      keyboardType: TextInputType.numberWithOptions(
                        decimal: field.decimals,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(field.decimals ? r'[0-9.,]' : r'[0-9]'),
                        ),
                        LengthLimitingTextInputFormatter(7),
                      ],
                      textInputAction: i < widget.fields.length - 1
                          ? TextInputAction.next
                          : TextInputAction.done,
                      onFieldSubmitted: (_) {
                        if (i == widget.fields.length - 1) _save();
                      },
                      decoration: InputDecoration(
                        labelText: field.label,
                        suffixText: field.unit,
                        errorMaxLines: 2,
                      ),
                      validator: (_) => _validate(i),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(onPressed: _save, child: Text(l10n.commonSave)),
          ],
        ),
      ),
    );
  }
}
