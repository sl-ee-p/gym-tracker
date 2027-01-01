import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/user_provider.dart';
import '../utils/weight_format.dart';
import '../l10n/app_localizations.dart';

/// Sets, changes or removes the body-weight goal. Entered in the display
/// unit, stored as kg like every other weight. Shared by Settings, the Body
/// Weight tab and the Home block, so all three behave the same.
Future<void> showTargetWeightDialog(BuildContext context) async {
  final userProvider = context.read<UserProvider>();
  final unit = userProvider.weightUnit;
  final current = userProvider.targetWeight;

  // null: cancelled. A record so "remove" (kg: null) is distinguishable.
  final result = await showDialog<({double? kg})>(
    context: context,
    builder: (context) => _TargetWeightDialog(unit: unit, currentKg: current),
  );

  if (result == null) return;
  final kg = result.kg;
  if (kg == null) {
    await userProvider.clearTargetWeight();
  } else {
    await userProvider.updateTargetWeight(kg);
  }
}

class _TargetWeightDialog extends StatefulWidget {
  const _TargetWeightDialog({required this.unit, this.currentKg});

  final String unit;
  final double? currentKg;

  @override
  State<_TargetWeightDialog> createState() => _TargetWeightDialogState();
}

class _TargetWeightDialogState extends State<_TargetWeightDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.currentKg == null
          ? ''
          : formatWeightValue(widget.currentKg!, unit: widget.unit),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final kg = parseWeightToKg(_controller.text, unit: widget.unit);
    if (kg == null || kg <= 0) {
      setState(() {
        _errorText = AppLocalizations.of(context).validationInvalid;
      });
      return;
    }
    Navigator.of(context).pop((kg: kg));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.settingsTargetWeight),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: const [DecimalWeightInputFormatter()],
        decoration: InputDecoration(
          labelText: l10n.targetLabel,
          suffixText: widget.unit,
          helperText: l10n.targetHelp,
          helperMaxLines: 2,
          errorMaxLines: 2,
          errorText: _errorText,
        ),
        onChanged: (_) {
          if (_errorText != null) setState(() => _errorText = null);
        },
        onSubmitted: (_) => _save(),
      ),
      actions: [
        if (widget.currentKg != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop((kg: null)),
            child: Text(l10n.commonRemove),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
