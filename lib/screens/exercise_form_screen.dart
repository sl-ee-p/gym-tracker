import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../dialogs/unarchive_offer_dialog.dart';
import '../l10n/app_localizations.dart';
import '../l10n/data_labels.dart';
import '../l10n/enum_labels.dart';
import '../models/exercise.dart';
import '../models/exercise_set.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../theme/app_theme.dart';
import '../utils/app_spacing.dart';
import '../utils/rest_duration_format.dart';
import '../utils/weight_format.dart';
import '../widgets/muscle_group_picker.dart';
import '../widgets/rpe_picker_sheet.dart';
import '../widgets/system_nav_bar_spacer.dart';

/// Opens the full-page exercise editor to add or edit an [Exercise].
/// Returns the saved or unarchived exercise, or `null` if cancelled.
Future<Exercise?> openExerciseForm(
  BuildContext context, {
  Exercise? exercise,
  String? initialName,
}) => Navigator.of(context).push<Exercise>(
  MaterialPageRoute(
    builder: (_) => ExerciseFormScreen(
      exercise: exercise,
      initialName: initialName,
    ),
  ),
);

/// Full-page form for adding or editing an [Exercise] (plan 13, A5).
///
/// Replaces the old dialog so tappable muscle chips, the live 3D preview
/// figure and the keyboard fit comfortably on a 360 dp phone.
class ExerciseFormScreen extends StatefulWidget {
  final Exercise? exercise; // null for add, non-null for edit
  final String? initialName;

  const ExerciseFormScreen({super.key, this.exercise, this.initialName});

  @override
  State<ExerciseFormScreen> createState() => _ExerciseFormScreenState();
}

class _ExerciseFormScreenState extends State<ExerciseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _barWeightController = TextEditingController();
  final _repMinController = TextEditingController();
  final _repMaxController = TextEditingController();

  List<String> _selectedMuscles = [];
  int? _selectedCategoryId;
  bool _isWeightBased = true;
  bool _isTimeBased = false;
  bool _isRepsBased = true;
  bool _usesPlateCalculator = false;
  bool _repsBothSides = false;
  LoadType _loadType = LoadType.external;
  int? _restSeconds;
  double? _targetRpe;

  /// Half a rep range is an error only once the lifter tried to save it.
  bool _triedToSave = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();

    if (widget.exercise != null) {
      final exercise = widget.exercise!;
      _nameController.text = exercise.name;
      _instructionsController.text = exercise.instructions ?? '';
      // Keep the exact stored entries, order and case so saving without edits
      // is a lossless round trip.
      _selectedMuscles = List<String>.of(exercise.muscleGroups);
      _selectedCategoryId = exercise.categoryId;
      _isWeightBased = exercise.isWeightBased;
      _isTimeBased = exercise.isTimeBased;
      _isRepsBased = exercise.isRepsBased;
      _usesPlateCalculator = exercise.usesPlateCalculator;
      _repsBothSides = exercise.repsBothSides;
      _loadType = exercise.loadType;
      _restSeconds = exercise.restSeconds;
      _targetRpe = exercise.targetRpe;
      if (exercise.ownReps case final own?) {
        _repMinController.text = '${own.lo}';
        _repMaxController.text = '${own.hi}';
      }
      // Shown in the display unit; converted back to kg on save.
      final barWeightKg = exercise.barWeightKg;
      if (barWeightKg != null) {
        _barWeightController.text = formatWeightValue(
          barWeightKg,
          unit: context.read<UserProvider>().weightUnit,
        );
      }
    } else if (widget.initialName != null &&
        widget.initialName!.trim().isNotEmpty) {
      _nameController.text = widget.initialName!.trim();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _instructionsController.dispose();
    _barWeightController.dispose();
    _repMinController.dispose();
    _repMaxController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isEditing = widget.exercise != null;

    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(
        title: Text(isEditing ? l10n.exerciseFormEdit : l10n.exercisesAdd),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _saveExercise,
            child: Text(l10n.commonSave),
          ),
        ],
      ),
      body: Consumer<ExerciseProvider>(
        builder: (context, exerciseProvider, child) {
          final categories = exerciseProvider.categories;

          return Form(
            key: _formKey,
            // So a duplicate name is called out while typing rather than only
            // after tapping Save.
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Exercise Name
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: l10n.exerciseFormName,
                          // "… è archiviato: ripristinalo da …" takes two lines.
                          errorMaxLines: 3,
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.fitness_center),
                        ),
                        validator: (value) {
                          final name = value?.trim() ?? '';
                          if (name.isEmpty) {
                            return l10n.exerciseFormNameRequired;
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
                                ? l10n.exerciseFormNameArchived(clash.name)
                                : l10n.exerciseFormNameExists(clash.name);
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Category Selection
                      DropdownButtonFormField<int>(
                        initialValue:
                            categories.any((c) => c.id == _selectedCategoryId)
                                ? _selectedCategoryId
                                : null,
                        decoration: InputDecoration(
                          labelText: l10n.exerciseFormCategory,
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.category),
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
                                Text(categoryLabel(l10n, category.name)),
                              ],
                            ),
                          );
                        }).toList(),
                        validator: (value) {
                          if (value == null) {
                            return l10n.exerciseFormCategoryRequired;
                          }
                          return null;
                        },
                        onChanged: (value) {
                          setState(() {
                            _selectedCategoryId = value;
                          });
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Instructions/Notes
                      TextFormField(
                        controller: _instructionsController,
                        decoration: InputDecoration(
                          labelText: l10n.exerciseFormNotes,
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.notes),
                          alignLabelWithHint: true,
                        ),
                        maxLines: 3,
                        textInputAction: TextInputAction.newline,
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Muscle Groups by tapping + live 3D figure
                      MuscleGroupPicker(
                        selected: _selectedMuscles,
                        onChanged: (next) =>
                            setState(() => _selectedMuscles = next),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Exercise Type Switches
                      Text(
                        l10n.exerciseFormType,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      SwitchListTile(
                        title: Text(l10n.exerciseFormWeightBased),
                        subtitle: Text(l10n.exerciseFormWeightBasedBody),
                        value: _isWeightBased,
                        onChanged: (value) {
                          setState(() {
                            _isWeightBased = value;
                          });
                        },
                        contentPadding: EdgeInsets.zero,
                      ),

                      SwitchListTile(
                        title: Text(l10n.exerciseFormTimeBased),
                        subtitle: Text(l10n.exerciseFormTimeBasedBody),
                        value: _isTimeBased,
                        onChanged: (value) {
                          setState(() {
                            _isTimeBased = value;
                          });
                        },
                        contentPadding: EdgeInsets.zero,
                      ),

                      SwitchListTile(
                        title: Text(l10n.exerciseFormRepsBased),
                        subtitle: Text(l10n.exerciseFormRepsBasedBody),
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
                          title: Text(l10n.exerciseFormRepsBothSides),
                          subtitle: Text(l10n.exerciseFormRepsBothSidesBody),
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
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          l10n.exerciseFormLoadType,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<LoadType>(
                            key: const ValueKey('loadTypeSelector'),
                            showSelectedIcon: false,
                            segments: [
                              for (final type in LoadType.values)
                                ButtonSegment(
                                  value: type,
                                  label: Text(type.localizedLabel(l10n)),
                                ),
                            ],
                            selected: {_loadType},
                            onSelectionChanged: (selection) {
                              setState(() => _loadType = selection.first);
                            },
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _loadType.localizedHelp(l10n),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SwitchListTile(
                          title: Text(l10n.exerciseFormPlates),
                          subtitle: Text(l10n.exerciseFormPlatesBody),
                          value: _usesPlateCalculator,
                          onChanged: (value) {
                            setState(() {
                              _usesPlateCalculator = value;
                            });
                          },
                          contentPadding: EdgeInsets.zero,
                        ),
                        if (_usesPlateCalculator) ...[
                          const SizedBox(height: AppSpacing.sm),
                          TextFormField(
                            controller: _barWeightController,
                            decoration: InputDecoration(
                              labelText: l10n.exerciseFormBarWeight,
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.straighten),
                              suffixText:
                                  context.watch<UserProvider>().weightUnit,
                              helperText: l10n.exerciseFormBarWeightHelp,
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: const [
                              DecimalWeightInputFormatter(),
                            ],
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return null; // empty means "use the default"
                              }
                              final unit =
                                  context.read<UserProvider>().weightUnit;
                              final parsed = parseWeightToKg(value, unit: unit);
                              if (parsed == null || parsed <= 0) {
                                return l10n.exerciseFormBarWeightInvalid;
                              }
                              return null;
                            },
                          ),
                        ],
                      ],

                      const SizedBox(height: AppSpacing.xl),
                      ..._targets(context),
                      const SizedBox(height: AppSpacing.xl),

                      FilledButton(
                        onPressed: _isLoading ? null : _saveExercise,
                        child: _isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                isEditing
                                    ? l10n.exerciseFormSaveChanges
                                    : l10n.exercisesAdd,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// The rests on offer: what the timer's own steps reach most.
  static const _rests = [30, 45, 60, 75, 90, 105, 120, 150, 180, 210, 240, 300];

  /// What the lifter wants for this exercise, whatever the coach would say
  /// (plan 13, G1). All optional.
  List<Widget> _targets(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final rpeEnabled = context.select<UserProvider, bool>((u) => u.rpeEnabled);
    DropdownMenuItem<T?> none<T>() => DropdownMenuItem(
      child: Text(
        l10n.exerciseFormTargetNone,
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
    Widget reps(TextEditingController controller, String label) => TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(2),
      ],
      // The error of both stands under both, in one line of its own.
      onChanged: (_) => setState(() {}),
    );
    final repsWrong =
        !_ownRepsValid &&
        (_triedToSave ||
            (_repMinController.text.isNotEmpty &&
                _repMaxController.text.isNotEmpty));
    return [
      Text(l10n.exerciseFormTargets, style: theme.textTheme.titleMedium),
      const SizedBox(height: AppSpacing.xs),
      Text(l10n.exerciseFormTargetsBody, style: theme.textTheme.bodySmall),
      const SizedBox(height: AppSpacing.lg),
      DropdownButtonFormField<int?>(
        key: const ValueKey('restSelector'),
        initialValue: _restSeconds,
        decoration: InputDecoration(
          labelText: l10n.exerciseFormRest,
          border: const OutlineInputBorder(),
          prefixIcon: const Icon(Icons.timer_outlined),
        ),
        items: [
          none(),
          for (final seconds in {..._rests, ?_restSeconds}.toList()..sort())
            DropdownMenuItem(
              value: seconds,
              child: Text(formatRestDuration(Duration(seconds: seconds))),
            ),
        ],
        onChanged: (value) => setState(() => _restSeconds = value),
      ),
      if (_isRepsBased) ...[
        const SizedBox(height: AppSpacing.lg),
        FormField<void>(
          validator: (_) => _ownRepsValid ? null : '',
          builder: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: reps(_repMinController, l10n.exerciseFormRepsFrom),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: reps(_repMaxController, l10n.exerciseFormRepsTo),
                  ),
                ],
              ),
              if (repsWrong || _repsBothSides)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    0,
                  ),
                  child: Semantics(
                    liveRegion: repsWrong,
                    child: Text(
                      repsWrong
                          ? l10n.exerciseFormRepsInvalid(Exercise.maxOwnReps)
                          : l10n.exerciseFormRepsSideHelp,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: repsWrong
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
      // Nothing to aim with when sets aren't rated, unless it was set before.
      if (_isRepsBased && (rpeEnabled || _targetRpe != null)) ...[
        const SizedBox(height: AppSpacing.lg),
        DropdownButtonFormField<double?>(
          key: const ValueKey('targetRpeSelector'),
          initialValue: _targetRpe,
          decoration: InputDecoration(
            labelText: l10n.exerciseFormTargetRpe,
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.speed),
          ),
          items: [
            none(),
            for (final rpe in {...rpeValues, ?_targetRpe}.toList()..sort())
              DropdownMenuItem(value: rpe, child: Text(formatRpe(rpe))),
          ],
          onChanged: (value) => setState(() => _targetRpe = value),
        ),
      ],
    ];
  }

  /// The range typed, or null while it is empty, half or the wrong way round.
  ({int lo, int hi})? get _ownReps => Exercise.ownRepsOf(
    int.tryParse(_repMinController.text),
    int.tryParse(_repMaxController.text),
  );

  bool get _ownRepsValid =>
      _ownReps != null ||
      (_repMinController.text.isEmpty && _repMaxController.text.isEmpty);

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
    setState(() => _triedToSave = true);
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
      final l10n = AppLocalizations.of(context);
      final messenger = ScaffoldMessenger.of(context);
      final successColor = context.semanticColors.success;

      // Turning off "loaded with plates" also drops any saved bar weight,
      // so re-enabling it later starts from the global default rather than a
      // stale number the user can no longer see.
      final usesPlates = _isWeightBased && _usesPlateCalculator;
      final barWeightKg = usesPlates
          ? parseWeightToKg(_barWeightController.text, unit: unit)
          : null;

      // Stored in selection order with exact text and case preserved.
      final muscleGroups = List<String>.of(_selectedMuscles);

      final ownReps = _isRepsBased ? _ownReps : null;
      final targetRpe = _isRepsBased ? _targetRpe : null;

      final Exercise saved;
      if (widget.exercise == null) {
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
          restSeconds: _restSeconds,
          repMin: ownReps?.lo,
          repMax: ownReps?.hi,
          targetRpe: targetRpe,
        );

        saved = await exerciseProvider.addExercise(newExercise);
      } else {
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
          restSeconds: _restSeconds,
          clearRest: _restSeconds == null,
          ownReps: ownReps,
          clearOwnReps: ownReps == null,
          targetRpe: targetRpe,
          clearTargetRpe: targetRpe == null,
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
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              widget.exercise == null
                  ? l10n.exerciseFormAdded
                  : l10n.exerciseFormUpdated,
            ),
            backgroundColor: successColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            // DuplicateExerciseNameException already reads as a sentence; an
            // "Error:" prefix would only make it worse.
            content: Text(
              e is DuplicateExerciseNameException
                  ? e.toString()
                  : AppLocalizations.of(context).commonErrorDetail('$e'),
            ),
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
