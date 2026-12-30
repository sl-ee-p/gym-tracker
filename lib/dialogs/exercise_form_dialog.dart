import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/exercise.dart';
import 'unarchive_offer_dialog.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../theme/app_theme.dart';
import '../utils/weight_format.dart';
import '../l10n/app_localizations.dart';
import '../l10n/data_labels.dart';
import '../l10n/enum_labels.dart';

class ExerciseFormDialog extends StatefulWidget {
  final Exercise? exercise; // null for add, non-null for edit
  final String? initialName;
  
  const ExerciseFormDialog({super.key, this.exercise, this.initialName});

  @override
  State<ExerciseFormDialog> createState() => _ExerciseFormDialogState();
}

class _ExerciseFormDialogState extends State<ExerciseFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _muscleGroupsController = TextEditingController();
  final _barWeightController = TextEditingController();

  int? _selectedCategoryId;
  bool _isWeightBased = true;
  bool _isTimeBased = false;
  bool _isRepsBased = true;
  bool _usesPlateCalculator = false;
  bool _repsBothSides = false;
  LoadType _loadType = LoadType.external;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    
    if (widget.exercise != null) {
      // Edit Mode
      _nameController.text = widget.exercise!.name;
      _instructionsController.text = widget.exercise!.instructions ?? '';
      _muscleGroupsController.text = widget.exercise!.muscleGroups.join(', ');
      _selectedCategoryId = widget.exercise!.categoryId;
      _isWeightBased = widget.exercise!.isWeightBased;
      _isTimeBased = widget.exercise!.isTimeBased;
      _isRepsBased = widget.exercise!.isRepsBased;
      _usesPlateCalculator = widget.exercise!.usesPlateCalculator;
      _repsBothSides = widget.exercise!.repsBothSides;
      _loadType = widget.exercise!.loadType;
      // Shown in the display unit; converted back to kg on save.
      final barWeightKg = widget.exercise!.barWeightKg;
      if (barWeightKg != null) {
        _barWeightController.text = formatWeightValue(
          barWeightKg,
          unit: context.read<UserProvider>().weightUnit,
        );
      }
    } else if (widget.initialName != null && widget.initialName!.trim().isNotEmpty) {
      _nameController.text = widget.initialName!.trim();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _instructionsController.dispose();
    _muscleGroupsController.dispose();
    _barWeightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ExerciseProvider>(
      builder: (context, exerciseProvider, child) {
        final categories = exerciseProvider.categories;
        
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: Container(
            width: double.maxFinite,
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              // So a duplicate name is called out while typing rather than
              // only after tapping Save.
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.exercise == null ? AppLocalizations.of(context).exercisesAdd : AppLocalizations.of(context).exerciseFormEdit,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                          tooltip: AppLocalizations.of(context).commonClose,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Exercise Name
                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context).exerciseFormName,
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.fitness_center),
                      ),
                      validator: (value) {
                        final name = value?.trim() ?? '';
                        if (name.isEmpty) {
                          return AppLocalizations.of(context).exerciseFormNameRequired;
                        }
                        // excludingId is null when adding, and the exercise's
                        // own id when editing — so renaming an exercise to
                        // the name it already has still validates.
                        final clash = exerciseProvider.findByName(
                          name,
                          excludingId: widget.exercise?.id,
                        );
                        if (clash != null) {
                          return clash.isArchived
                              ? AppLocalizations.of(context).exerciseFormNameArchived(clash.name)
                              : AppLocalizations.of(context).exerciseFormNameExists(clash.name);
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Category Selection
                    DropdownButtonFormField<int>(
                      initialValue: categories
                              .any((c) => c.id == _selectedCategoryId)
                          ? _selectedCategoryId
                          : null,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context).exerciseFormCategory,
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.category),
                      ),
                      items: categories.map((category) {
                        return DropdownMenuItem<int>(
                          value: category.id,
                          child: Row(
                            children: [
                              Container(
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                  color: category.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(categoryLabel(AppLocalizations.of(context), category.name)),
                            ],
                          ),
                        );
                      }).toList(),
                      validator: (value) {
                        if (value == null) {
                          return AppLocalizations.of(context).exerciseFormCategoryRequired;
                        }
                        return null;
                      },
                      onChanged: (value) {
                        setState(() {
                          _selectedCategoryId = value;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // Instructions/Notes
                    TextFormField(
                      controller: _instructionsController,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context).exerciseFormNotes,
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.notes),
                        alignLabelWithHint: true,
                      ),
                      maxLines: 3,
                      textInputAction: TextInputAction.newline,
                    ),
                    const SizedBox(height: 16),

                    // Muscle Groups
                    TextFormField(
                      controller: _muscleGroupsController,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context).exerciseFormMuscles,
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.accessibility_new),
                        hintText: AppLocalizations.of(context).exerciseFormMusclesHint,
                        helperText: AppLocalizations.of(context).exerciseFormMusclesOrder,
                        helperMaxLines: 2,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Exercise Type Switches
                    Text(
                      AppLocalizations.of(context).exerciseFormType,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    
                    SwitchListTile(
                      title: Text(AppLocalizations.of(context).exerciseFormWeightBased),
                      subtitle: Text(AppLocalizations.of(context).exerciseFormWeightBasedBody),
                      value: _isWeightBased,
                      onChanged: (value) {
                        setState(() {
                          _isWeightBased = value;
                        });
                      },
                      contentPadding: EdgeInsets.zero,
                    ),
                    
                    SwitchListTile(
                      title: Text(AppLocalizations.of(context).exerciseFormTimeBased),
                      subtitle: Text(AppLocalizations.of(context).exerciseFormTimeBasedBody),
                      value: _isTimeBased,
                      onChanged: (value) {
                        setState(() {
                          _isTimeBased = value;
                        });
                      },
                      contentPadding: EdgeInsets.zero,
                    ),
                    
                    SwitchListTile(
                      title: Text(AppLocalizations.of(context).exerciseFormRepsBased),
                      subtitle: Text(AppLocalizations.of(context).exerciseFormRepsBasedBody),
                      value: _isRepsBased,
                      onChanged: (value) {
                        setState(() {
                          _isRepsBased = value;
                        });
                      },
                      contentPadding: EdgeInsets.zero,
                    ),

                    // One arm at a time or alternating, logged as the total:
                    // the coach's goals set rep ranges per side.
                    if (_isRepsBased)
                      SwitchListTile(
                        title: Text(AppLocalizations.of(context).exerciseFormRepsBothSides),
                        subtitle: Text(AppLocalizations.of(context).exerciseFormRepsBothSidesBody),
                        value: _repsBothSides,
                        onChanged: (value) {
                          setState(() {
                            _repsBothSides = value;
                          });
                        },
                        contentPadding: EdgeInsets.zero,
                      ),

                    // Only meaningful for a weight-based exercise, and only
                    // worth offering on movements actually loaded with plates
                    // — on a machine or a dumbbell press the calculator is
                    // just an extra icon in the weight field.
                    if (_isWeightBased) ...[
                      // What the logged weight means (plan 5): the load,
                      // added to body weight, or assistance taken off it.
                      const SizedBox(height: 8),
                      Text(
                        AppLocalizations.of(context).exerciseFormLoadType,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<LoadType>(
                          key: const ValueKey('loadTypeSelector'),
                          showSelectedIcon: false,
                          segments: [
                            for (final type in LoadType.values)
                              ButtonSegment(
                                value: type,
                                label: Text(type.localizedLabel(AppLocalizations.of(context))),
                              ),
                          ],
                          selected: {_loadType},
                          onSelectionChanged: (selection) {
                            setState(() => _loadType = selection.first);
                          },
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _loadType.localizedHelp(AppLocalizations.of(context)),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        title: Text(AppLocalizations.of(context).exerciseFormPlates),
                        subtitle: Text(AppLocalizations.of(context).exerciseFormPlatesBody),
                        value: _usesPlateCalculator,
                        onChanged: (value) {
                          setState(() {
                            _usesPlateCalculator = value;
                          });
                        },
                        contentPadding: EdgeInsets.zero,
                      ),
                      if (_usesPlateCalculator) ...[
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _barWeightController,
                          decoration: InputDecoration(
                            labelText: AppLocalizations.of(context).exerciseFormBarWeight,
                            border: const OutlineInputBorder(),
                            prefixIcon: const Icon(Icons.straighten),
                            suffixText: context.watch<UserProvider>().weightUnit,
                            helperText: AppLocalizations.of(context).exerciseFormBarWeightHelp,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: const [DecimalWeightInputFormatter()],
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return null; // empty means "use the default"
                            }
                            final unit = context.read<UserProvider>().weightUnit;
                            final parsed = parseWeightToKg(value, unit: unit);
                            if (parsed == null || parsed <= 0) {
                              return AppLocalizations.of(context).exerciseFormBarWeightInvalid;
                            }
                            return null;
                          },
                        ),
                      ],
                    ],

                    const SizedBox(height: 24),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isLoading ? null : () => Navigator.pop(context),
                            child: Text(AppLocalizations.of(context).commonCancel),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: FilledButton(
                            onPressed: _isLoading ? null : _saveExercise,
                            child: _isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(widget.exercise == null ? AppLocalizations.of(context).exercisesAdd : AppLocalizations.of(context).exerciseFormSaveChanges),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _saveExercise() async {
    // A new exercise named like an archived one: offer that one back (I5).
    if (widget.exercise == null) {
      final exercises = context.read<ExerciseProvider>();
      final clash = exercises.findByName(_nameController.text.trim());
      if (clash != null && clash.isArchived) {
        if (await offerUnarchive(context, clash) && mounted) {
          Navigator.pop(context, exercises.getExerciseById(clash.id!));
          return;
        }
        if (!mounted) return;
      }
    }
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!_isWeightBased && !_isTimeBased && !_isRepsBased) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).exerciseFormTypeRequired),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final exerciseProvider = context.read<ExerciseProvider>();
      final unit = context.read<UserProvider>().weightUnit;

      // Turning off "loaded with plates" also drops any saved bar weight,
      // so re-enabling it later starts from the global default rather than a
      // stale number the user can no longer see.
      final usesPlates = _isWeightBased && _usesPlateCalculator;
      final barWeightKg = usesPlates
          ? parseWeightToKg(_barWeightController.text, unit: unit)
          : null;

      // Parse muscle groups
      final muscleGroups = _muscleGroupsController.text
          .split(',')
          .map((group) => group.trim())
          .where((group) => group.isNotEmpty)
          .toList();

      final Exercise saved;
      if (widget.exercise == null) {
        // Add new exercise
        final newExercise = Exercise(
          name: _nameController.text.trim(),
          categoryId: _selectedCategoryId!,
          instructions: _instructionsController.text.trim().isNotEmpty
              ? _instructionsController.text.trim()
              : null,
          muscleGroups: muscleGroups,
          isWeightBased: _isWeightBased,
          isTimeBased: _isTimeBased,
          isRepsBased: _isRepsBased,
          usesPlateCalculator: usesPlates,
          barWeightKg: barWeightKg,
          repsBothSides: _isRepsBased && _repsBothSides,
          loadType: _isWeightBased ? _loadType : LoadType.external,
        );
        
        saved = await exerciseProvider.addExercise(newExercise);
      } else {
        // Update existing exercise
        final updatedExercise = widget.exercise!.copyWith(
          name: _nameController.text.trim(),
          categoryId: _selectedCategoryId,
          instructions: _instructionsController.text.trim(),
          clearInstructions: _instructionsController.text.trim().isEmpty,
          muscleGroups: muscleGroups,
          isWeightBased: _isWeightBased,
          isTimeBased: _isTimeBased,
          isRepsBased: _isRepsBased,
          usesPlateCalculator: usesPlates,
          barWeightKg: barWeightKg,
          clearBarWeight: barWeightKg == null,
          repsBothSides: _isRepsBased && _repsBothSides,
          loadType: _isWeightBased ? _loadType : LoadType.external,
        );
        
        final workouts = context.read<WorkoutProvider?>();
        final progress = context.read<ProgressProvider?>();
        await exerciseProvider.updateExercise(updatedExercise);
        saved = updatedExercise;
        // Its records were redone: by load type, another set can be the best.
        if (saved.loadType != widget.exercise!.loadType) {
          await workouts?.loadActiveWorkout();
          await workouts?.loadWorkoutHistory();
          await progress?.loadHeatmapData();
        }
      }

      if (mounted) {
        Navigator.pop(context, saved);
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.exercise == null 
                  ? AppLocalizations.of(context).exerciseFormAdded
                  : AppLocalizations.of(context).exerciseFormUpdated,
            ),
            backgroundColor: context.semanticColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            // DuplicateExerciseNameException already reads as a sentence; an
            // "Error:" prefix would only make it worse.
            content: Text(e is DuplicateExerciseNameException
                ? e.toString()
                : AppLocalizations.of(context).commonErrorDetail('$e')),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
}