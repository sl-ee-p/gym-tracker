import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/workout_template.dart';
import '../providers/exercise_provider.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import 'template_editor_screen.dart';
import 'workout_screen.dart';
import '../widgets/app_overflow_menu.dart';
import '../widgets/system_nav_bar_spacer.dart';
import '../l10n/app_localizations.dart';
import '../l10n/data_labels.dart';

class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(title: Text(AppLocalizations.of(context).commonTemplates)),
      body: Consumer<WorkoutProvider>(
        builder: (context, workoutProvider, child) {
          final templates = workoutProvider.templates;

          if (templates.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.playlist_add_check,
                    size: 64,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(context).templatesNone,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppLocalizations.of(context).templatesNoneBody,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            );
          }

          return ReorderableListView.builder(
            padding: const EdgeInsets.all(16),
            header: templates.length >= 2 ? const _RotationSwitch() : null,
            itemCount: templates.length,
            onReorderItem: workoutProvider.reorderTemplates,
            itemBuilder: (context, index) {
              final template = templates[index];
              return _TemplateCard(
                key: ValueKey(template.id),
                template: template,
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const TemplateEditorScreen()),
          );
        },
        icon: const Icon(Icons.add),
        label: Text(AppLocalizations.of(context).templatesNew),
      ),
    );
  }
}

/// Plan 4 T4: whether the Coach tab picks these templates in list order.
class _RotationSwitch extends StatelessWidget {
  const _RotationSwitch();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final user = context.watch<UserProvider>();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: SwitchListTile(
        secondary: const Icon(Icons.autorenew),
        title: Text(l10n.templatesRotation),
        subtitle: Text(l10n.templatesRotationBody),
        value: user.templateRotation,
        onChanged: user.updateTemplateRotation,
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  final WorkoutTemplate template;

  const _TemplateCard({super.key, required this.template});

  @override
  Widget build(BuildContext context) {
    return Consumer<ExerciseProvider>(
      builder: (context, exerciseProvider, child) {
        final category = template.categoryId != null
            ? exerciseProvider.getCategoryById(template.categoryId!)
            : null;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            onTap: () => _edit(context),
            title: Text(template.name),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (category != null) Text(categoryLabel(AppLocalizations.of(context), category.name)),
                Text(
                  AppLocalizations.of(context).categoriesExerciseCount(template.exerciseIds.length),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.play_arrow),
                  tooltip: AppLocalizations.of(context).templatesStart,
                  onPressed: () => _startFromTemplate(context),
                ),
                AppOverflowMenu(
                  tooltip: AppLocalizations.of(context).templatesOptions,
                  items: [
                    AppMenuItem(
                      label: AppLocalizations.of(context).templatesEdit,
                      icon: Icons.edit_outlined,
                      onSelected: () => _edit(context),
                    ),
                    AppMenuItem(
                      label: AppLocalizations.of(context).templatesDuplicate,
                      icon: Icons.copy_outlined,
                      onSelected: () => _duplicate(context),
                    ),
                    AppMenuItem(
                      label: AppLocalizations.of(context).templatesDelete,
                      icon: Icons.delete_outline,
                      isDestructive: true,
                      onSelected: () => _confirmDelete(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _edit(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => TemplateEditorScreen(initial: template)),
    );
  }

  Future<void> _duplicate(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final copy = await context
          .read<WorkoutProvider>()
          .duplicateTemplate(template, name: l10n.templatesCopyName(template.name));
      messenger.showSnackBar(SnackBar(content: Text(l10n.templatesCopied(copy.name))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.templateSaveError('$e'))));
    }
  }

  Future<void> _startFromTemplate(BuildContext context) async {
    final workoutProvider = context.read<WorkoutProvider>();

    if (workoutProvider.hasActiveWorkout) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).templatesActiveWorkout),
        ),
      );
      return;
    }

    try {
      await workoutProvider.startWorkoutFromTemplate(template.id!);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).templatesStartError('$e'))),
        );
      }
      return;
    }

    if (context.mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const WorkoutScreen()),
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).templatesDeleteTitle),
        content: Text(AppLocalizations.of(context).templatesDeleteBody(template.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(AppLocalizations.of(context).commonDelete),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final messenger = ScaffoldMessenger.of(context);
      final l10n = AppLocalizations.of(context);
      try {
        await context.read<WorkoutProvider>().deleteTemplate(template.id!);
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.templatesDeleteFailed('$e'))),
        );
      }
    }
  }
}
