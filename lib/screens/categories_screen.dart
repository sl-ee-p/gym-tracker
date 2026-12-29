import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/exercise_category.dart';
import '../providers/exercise_provider.dart';
import '../utils/app_spacing.dart';
import '../widgets/app_overflow_menu.dart';
import '../widgets/hex_color_picker.dart';
import '../widgets/system_nav_bar_spacer.dart';
import '../l10n/app_localizations.dart';
import '../l10n/data_labels.dart';

/// Add, rename, recolour and delete exercise categories.
///
/// The data layer has supported all of this since the beginning
/// (ExerciseRepository's category CRUD, ExerciseProvider's wrappers) — there
/// was simply no screen wired to it, so the six seeded categories were
/// effectively fixed.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(title: Text(AppLocalizations.of(context).categoriesTitle)),
      body: Consumer<ExerciseProvider>(
        builder: (context, exerciseProvider, child) {
          final categories = exerciseProvider.categories;
          if (categories.isEmpty) {
            return const _EmptyCategories();
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final category = categories[index];
              final exerciseCount = exerciseProvider.activeExercises
                  .where((exercise) => exercise.categoryId == category.id)
                  .length;
              final archivedCount = exerciseProvider.archivedExercises
                  .where((exercise) => exercise.categoryId == category.id)
                  .length;

              return ListTile(
                leading: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: category.color,
                    shape: BoxShape.circle,
                  ),
                ),
                title: Text(categoryLabel(AppLocalizations.of(context), category.name)),
                subtitle: Text(
                  [
                    if (category.description != null &&
                        category.description!.trim().isNotEmpty)
                      category.description!.trim(),
                    AppLocalizations.of(context).categoriesExerciseCount(exerciseCount),
                    if (archivedCount > 0)
                      AppLocalizations.of(context).categoriesArchivedCount(archivedCount),
                  ].join(' · '),
                ),
                trailing: AppOverflowMenu(
                  tooltip: AppLocalizations.of(context).categoriesOptions,
                  items: [
                    AppMenuItem(
                      label: AppLocalizations.of(context).commonEdit,
                      icon: Icons.edit,
                      onSelected: () => _editCategory(context, category),
                    ),
                    AppMenuItem(
                      label: AppLocalizations.of(context).commonDelete,
                      icon: Icons.delete,
                      isDestructive: true,
                      // Never let the last category go: Exercise.categoryId is
                      // a required non-null column, so there has to be
                      // somewhere for a new exercise to live.
                      enabled: categories.length > 1,
                      onSelected: () => _deleteCategory(context, category),
                    ),
                  ],
                ),
                onTap: () => _editCategory(context, category),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editCategory(context, null),
        icon: const Icon(Icons.add),
        label: Text(AppLocalizations.of(context).categoriesNew),
      ),
    );
  }

  Future<void> _editCategory(
    BuildContext context,
    ExerciseCategory? category,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final result = await showDialog<ExerciseCategory>(
      context: context,
      builder: (context) => _CategoryFormDialog(category: category),
    );
    if (result == null || !context.mounted) return;

    final exerciseProvider = context.read<ExerciseProvider>();
    try {
      if (category == null) {
        await exerciseProvider.addCategory(result);
      } else {
        await exerciseProvider.updateCategory(result);
      }
    } catch (e) {
      // The name column is UNIQUE, so this is nearly always a duplicate.
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.toString().contains('UNIQUE')
                ? l10n.categoriesExists(result.name)
                : l10n.categoriesSaveError('$e'),
          ),
        ),
      );
    }
  }

  Future<void> _deleteCategory(
    BuildContext context,
    ExerciseCategory category,
  ) async {
    if (category.id == null) return;
    final exerciseProvider = context.read<ExerciseProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);

    final count = await exerciseProvider.countExercisesInCategory(category.id!);
    if (!context.mounted) return;

    // A category still holding exercises can't just be deleted — the FK isn't
    // enforced, so those exercises would keep pointing at a category that no
    // longer exists, and deleting them instead would take their entire logged
    // history with them. Offer to move them somewhere else.
    int? reassignTo;
    if (count > 0) {
      reassignTo = await _pickReassignTarget(context, category, count);
      if (reassignTo == null || !context.mounted) return;
    } else {
      final label = categoryLabel(l10n, category.name);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppLocalizations.of(context).categoriesDeleteTitle),
          content: Text(AppLocalizations.of(context).categoriesDeleteBody(label)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(AppLocalizations.of(context).commonCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(AppLocalizations.of(context).commonDelete),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    try {
      if (reassignTo != null) {
        await exerciseProvider.reassignExercises(category.id!, reassignTo);
      }
      await exerciseProvider.deleteCategory(category.id!);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.categoriesDeleted(categoryLabel(l10n, category.name)))),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.categoriesDeleteError('$e'))),
      );
    }
  }

  /// Asks which category [count] exercises should move to before
  /// [category] is deleted. Returns the target id, or null if cancelled.
  Future<int?> _pickReassignTarget(
    BuildContext context,
    ExerciseCategory category,
    int count,
  ) {
    // Archived exercises move too, so their history keeps a category.
    final archived = context
        .read<ExerciseProvider>()
        .archivedExercises
        .where((exercise) => exercise.categoryId == category.id)
        .length;
    final others = context
        .read<ExerciseProvider>()
        .categories
        .where((other) => other.id != null && other.id != category.id)
        .toList();

    return showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).categoriesDeleteNamed(
          categoryLabel(AppLocalizations.of(context), category.name),
        )),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).categoriesMoveExercises(count),
            ),
            if (archived > 0) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                AppLocalizations.of(context).categoriesMoveArchived(archived),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final other in others)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: other.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        title: Text(categoryLabel(AppLocalizations.of(context), other.name)),
                        onTap: () => Navigator.of(context).pop(other.id),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).commonCancel),
          ),
        ],
      ),
    );
  }
}

class _EmptyCategories extends StatelessWidget {
  const _EmptyCategories();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.category_outlined,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(AppLocalizations.of(context).categoriesNone, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(
              AppLocalizations.of(context).categoriesNoneBody,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Add/edit form. Pops the built [ExerciseCategory] — persisting is the
/// caller's job, so the dialog stays free of provider and error handling.
class _CategoryFormDialog extends StatefulWidget {
  const _CategoryFormDialog({this.category});

  final ExerciseCategory? category;

  @override
  State<_CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<_CategoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late Color _color;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.category?.name ?? '');
    _descriptionController =
        TextEditingController(text: widget.category?.description ?? '');
    _color = widget.category?.color ?? const Color(0xFF0B6E77);
  }

  /// A default category shows translated ("Gambe" for "Legs"), so the
  /// field does too; saving it unchanged keeps the stored English name.
  String? _shownLabel;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stored = widget.category?.name;
    if (stored == null || _shownLabel != null) return;
    final label = categoryLabel(AppLocalizations.of(context), stored);
    _shownLabel = label;
    if (label != stored) _nameController.text = label;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickColor() async {
    final picked = await showHexColorPicker(
      context,
      title: AppLocalizations.of(context).categoriesColourTitle,
      initialColor: _color,
    );
    if (picked != null && mounted) setState(() => _color = picked);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final description = _descriptionController.text.trim();
    Navigator.of(context).pop(
      (widget.category ?? ExerciseCategory(name: '')).copyWith(
        name: _nameController.text.trim() == _shownLabel
            ? widget.category!.name
            : _nameController.text.trim(),
        description: description,
        clearDescription: description.isEmpty,
        colorValue: _color.toARGB32(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.category == null ? AppLocalizations.of(context).categoriesNew : AppLocalizations.of(context).categoriesEdit),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context).categoriesNameLabel,
                border: OutlineInputBorder(),
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? AppLocalizations.of(context).categoriesNameRequired
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(context).categoriesDescription,
                hintText: AppLocalizations.of(context).categoriesDescriptionHint,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            InkWell(
              onTap: _pickColor,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: AppLocalizations.of(context).categoriesColour,
                  border: OutlineInputBorder(),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: _color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text(formatHexColor(_color)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppLocalizations.of(context).commonCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(AppLocalizations.of(context).commonSave)),
      ],
    );
  }
}
