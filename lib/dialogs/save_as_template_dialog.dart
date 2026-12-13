import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../l10n/data_labels.dart';
import '../providers/exercise_provider.dart';
import '../providers/workout_provider.dart';

/// "Save as template" for a logged workout (plan 4 T2): asks for a name,
/// suggested from the workout's name or its main category, then saves the
/// workout's exercises, supersets and set counts as a new template.
Future<void> saveWorkoutAsTemplate(
  BuildContext context, {
  required int workoutId,
  String? workoutName,
  int? workoutCategoryId,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final workouts = context.read<WorkoutProvider>();
  final exercises = context.read<ExerciseProvider>();

  final draft = await workouts.templateDraftFor(workoutId);
  if (draft.isEmpty) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.templateNothingToSave)));
    return;
  }

  var suggestion = workoutName?.trim() ?? '';
  final categoryId = workoutCategoryId ?? draft.dominantCategoryId;
  if (suggestion.isEmpty && categoryId != null) {
    final category = exercises.getCategoryById(categoryId);
    if (category != null) suggestion = categoryLabel(l10n, category.name);
  }

  if (!context.mounted) return;
  final name = await showDialog<String>(
    context: context,
    builder: (_) => _TemplateNameDialog(initialName: suggestion),
  );
  if (name == null) return;

  try {
    final template = await workouts.saveWorkoutAsTemplate(
      workoutId,
      name: name,
      categoryId: categoryId,
      draft: draft,
    );
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.templateSavedAs(template.name))),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.templateSaveError('$e'))),
    );
  }
}

class _TemplateNameDialog extends StatefulWidget {
  const _TemplateNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_TemplateNameDialog> createState() => _TemplateNameDialogState();
}

class _TemplateNameDialogState extends State<_TemplateNameDialog> {
  late final _controller = TextEditingController(text: widget.initialName)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initialName.length,
    );
  bool _showError = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _showError = true);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.detailSaveAsTemplate),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: l10n.templateName,
          errorText: _showError ? l10n.templateNameRequired : null,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.commonSave)),
      ],
    );
  }
}
