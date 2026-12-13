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
  final controller = TextEditingController(
    text: current == null ? '' : formatWeightValue(current, unit: unit),
  );

  // null: cancelled. A record so "remove" (kg: null) is distinguishable.
  final result = await showDialog<({double? kg})>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(AppLocalizations.of(context).settingsTargetWeight),
      content: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: const [DecimalWeightInputFormatter()],
        decoration: InputDecoration(
          labelText: AppLocalizations.of(context).targetLabel,
          suffixText: unit,
          helperText: AppLocalizations.of(context).targetHelp,
        ),
      ),
      actions: [
        if (current != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop((kg: null)),
            child: Text(AppLocalizations.of(context).commonRemove),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppLocalizations.of(context).commonCancel),
        ),
        FilledButton(
          onPressed: () {
            final kg = parseWeightToKg(controller.text, unit: unit);
            if (kg == null || kg <= 0) return;
            Navigator.of(context).pop((kg: kg));
          },
          child: Text(AppLocalizations.of(context).commonSave),
        ),
      ],
    ),
  );

  controller.dispose();
  if (result == null) return;
  final kg = result.kg;
  if (kg == null) {
    await userProvider.clearTargetWeight();
  } else {
    await userProvider.updateTargetWeight(kg);
  }
}
