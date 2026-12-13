import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../dialogs/target_weight_dialog.dart';
import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';
import '../models/reminder_schedule.dart';
import '../providers/exercise_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../services/backup_service.dart';
import '../services/database_helper.dart';
import '../services/export_service.dart';
import '../services/pdf_report_service.dart';
import '../services/home_widget_service.dart';
import '../theme/app_theme.dart';
import '../utils/app_date.dart';
import '../utils/app_spacing.dart';
import '../utils/weight_format.dart';
import '../widgets/app_overflow_menu.dart';
import '../app_version.dart';
import '../widgets/coach/coach_goal_picker.dart';
import '../widgets/coach/coach_reset.dart';
import '../widgets/hex_color_picker.dart';
import 'categories_screen.dart';
import '../widgets/system_nav_bar_spacer.dart';

/// What an export writes. [label] is the menu entry; [extension] and
/// [description] feed the filename and the completion dialog.
enum _ExportFormat {
  json('Everything (JSON)', 'json',
      'every table, the format to keep for a full backup'),
  csvSets('Sets (CSV)', 'csv', 'one row per logged set'),
  csvWorkouts('Workouts (CSV)', 'csv', 'one row per completed workout'),
  csvWeight('Body weight (CSV)', 'csv', 'one row per weight entry'),
  csvMeasurements('Measurements (CSV)', 'csv', 'one row per body measurement'),
  pdf('Workout report (PDF)', 'pdf', 'a printable history of your workouts');

  const _ExportFormat(this.label, this.extension, this.description);

  final String label;
  final String extension;
  final String description;

  /// [label] in the app's language.
  String labelOf(AppLocalizations l10n) => switch (this) {
        json => l10n.exportJson,
        csvSets => l10n.exportSets,
        csvWorkouts => l10n.exportWorkouts,
        csvWeight => l10n.exportWeight,
        csvMeasurements => l10n.exportMeasurements,
        pdf => l10n.exportPdf,
      };

  /// [description] in the app's language.
  String descriptionOf(AppLocalizations l10n) => switch (this) {
        json => l10n.exportJsonBody,
        csvSets => l10n.exportSetsBody,
        csvWorkouts => l10n.exportWorkoutsBody,
        csvWeight => l10n.exportWeightBody,
        csvMeasurements => l10n.exportMeasurementsBody,
        pdf => l10n.exportPdfBody,
      };

  /// Distinguishes the CSVs from each other on disk — they used to be a
  /// single "csv" export, so the bare timestamped name is no longer enough.
  String get fileSuffix => switch (this) {
        _ExportFormat.json => 'export',
        _ExportFormat.csvSets => 'sets',
        _ExportFormat.csvWorkouts => 'workouts',
        _ExportFormat.csvWeight => 'weight',
        _ExportFormat.csvMeasurements => 'measurements',
        _ExportFormat.pdf => 'report',
      };
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _nameController = TextEditingController();
  bool _isEditingName = false;
  bool _isDataActionInProgress = false;

  /// Resolved once. Whether the launcher can take an "add widget" request
  /// doesn't change while this screen is open.
  final Future<bool> _pinSupported = HomeWidgetService.isPinSupported();

  @override
  void initState() {
    super.initState();
    final userProvider = context.read<UserProvider>();
    _nameController.text = userProvider.userName;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).commonSettings),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // User Profile Section
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).settingsProfile,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  
                  // User Name
                  Row(
                    children: [
                      const Icon(Icons.person),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _isEditingName
                            ? TextField(
                                controller: _nameController,
                                decoration: InputDecoration(
                                  labelText: AppLocalizations.of(context).settingsName,
                                  border: OutlineInputBorder(),
                                ),
                                autofocus: true,
                                onSubmitted: (_) => _saveName(),
                              )
                            : Consumer<UserProvider>(
                                builder: (context, userProvider, child) {
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppLocalizations.of(context).settingsName,
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      Text(
                                        userProvider.userName,
                                        style: Theme.of(context).textTheme.bodyLarge,
                                      ),
                                    ],
                                  );
                                },
                              ),
                      ),
                      IconButton(
                        icon: Icon(_isEditingName ? Icons.check : Icons.edit),
                        onPressed: _isEditingName ? _saveName : _editName,
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Current Weight
                  Consumer<UserProvider>(
                    builder: (context, userProvider, child) {
                      return Row(
                        children: [
                          const Icon(Icons.monitor_weight),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppLocalizations.of(context).settingsCurrentWeight,
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  userProvider.currentWeight != null
                                      ? userProvider.formatWeight(userProvider.currentWeight!)
                                      : AppLocalizations.of(context).commonNotSet,
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Unit Preferences
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).settingsUnits,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  
                  Consumer<UserProvider>(
                    builder: (context, userProvider, child) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.straighten),
                        title: Text(AppLocalizations.of(context).settingsWeightUnit),
                        subtitle: Text(userProvider.weightUnit.toUpperCase()),
                        trailing: DropdownButton<String>(
                          value: userProvider.weightUnit,
                          items: [
                            DropdownMenuItem(value: 'kg', child: Text(AppLocalizations.of(context).settingsKilograms)),
                            DropdownMenuItem(value: 'lbs', child: Text(AppLocalizations.of(context).settingsPounds)),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              userProvider.updateWeightUnit(value);
                            }
                          },
                        ),
                      );
                    },
                  ),

                  Consumer<UserProvider>(
                    builder: (context, userProvider, child) {
                      final unit = userProvider.weightUnit;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.fitness_center),
                        title: Text(AppLocalizations.of(context).settingsDefaultBar),
                        subtitle: Text(
                          AppLocalizations.of(context).settingsDefaultBarBody,
                        ),
                        trailing: Text(
                          formatWeight(userProvider.defaultBarWeightKg,
                              unit: unit),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        onTap: () => _editDefaultBarWeight(userProvider),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Training goal
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).settingsGoals,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  Consumer<UserProvider>(
                    builder: (context, userProvider, child) {
                      final goal = userProvider.weeklyWorkoutGoal;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.flag_outlined),
                            title: Text(AppLocalizations.of(context).settingsWeeklyGoal),
                            subtitle: Text(
                              AppLocalizations.of(context).settingsWeeklyGoalBody,
                            ),
                            trailing: Text(
                              AppLocalizations.of(context).settingsGoalPerWeek(goal),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          // A slider rather than a text field: the useful
                          // range is small and bounded, and 1-7 covers every
                          // realistic training split.
                          Slider(
                            value: goal.clamp(1, 7).toDouble(),
                            min: 1,
                            max: 7,
                            divisions: 6,
                            label: '$goal',
                            onChanged: (value) => userProvider
                                .updateWeeklyWorkoutGoal(value.round()),
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.monitor_weight_outlined),
                            title: Text(AppLocalizations.of(context).settingsTargetWeight),
                            subtitle: Text(
                              AppLocalizations.of(context).settingsTargetWeightBody,
                            ),
                            trailing: Text(
                              userProvider.targetWeight == null
                                  ? AppLocalizations.of(context).commonNotSet
                                  : userProvider
                                      .formatWeight(userProvider.targetWeight!),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            onTap: () => showTargetWeightDialog(context),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Workout logging options
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).settingsWorkoutSection,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  // These only switch the extra inputs on or off. Anything
                  // already logged keeps showing either way.
                  Consumer<UserProvider>(
                    builder: (context, userProvider, child) {
                      return Column(
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            secondary: const Icon(Icons.add_circle_outline),
                            title: Text(AppLocalizations.of(context).settingsPartials),
                            subtitle: Text(
                              AppLocalizations.of(context).settingsPartialsBody,
                            ),
                            value: userProvider.partialRepsEnabled,
                            onChanged: userProvider.updatePartialRepsEnabled,
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            secondary: const Icon(Icons.speed),
                            title: Text(AppLocalizations.of(context).settingsRpe),
                            subtitle: Text(AppLocalizations.of(context).settingsRpeBody),
                            value: userProvider.rpeEnabled,
                            onChanged: userProvider.updateRpeEnabled,
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            secondary: const Icon(Icons.trending_up),
                            title: Text(
                              AppLocalizations.of(context).coachSettingTitle,
                            ),
                            subtitle: Text(
                              AppLocalizations.of(context).coachSettingSubtitle,
                            ),
                            value: userProvider.coachEnabled,
                            onChanged: userProvider.updateCoachEnabled,
                          ),
                          if (userProvider.coachEnabled) ...[
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.flag_outlined),
                              title: Text(
                                AppLocalizations.of(context)
                                    .coachGoalSettingTitle,
                              ),
                              subtitle: Text(
                                coachGoalName(
                                  AppLocalizations.of(context),
                                  userProvider.coachGoal,
                                ),
                              ),
                              onTap: () => showCoachGoalDialog(context),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              secondary: const Icon(Icons.bedtime_outlined),
                              title: Text(
                                AppLocalizations.of(context)
                                    .readinessSettingTitle,
                              ),
                              subtitle: Text(
                                AppLocalizations.of(context)
                                    .readinessSettingSubtitle,
                              ),
                              value: userProvider.readinessPrompt,
                              onChanged: userProvider.updateReadinessPrompt,
                            ),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.restart_alt),
                              title: Text(
                                AppLocalizations.of(context).coachResetTitle,
                              ),
                              subtitle: Text(
                                AppLocalizations.of(context)
                                    .coachResetAllSubtitle,
                              ),
                              onTap: () => confirmCoachReset(context),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Reminders
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).settingsReminders,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Consumer<UserProvider>(
                    builder: (context, userProvider, child) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _ReminderSetting(
                            icon: Icons.fitness_center,
                            title: AppLocalizations.of(context).settingsWorkoutReminder,
                            schedule: userProvider.workoutReminder,
                            defaultDays: const {1, 3, 5},
                            onChanged: userProvider.updateWorkoutReminder,
                          ),
                          const Divider(height: 24),
                          _ReminderSetting(
                            icon: Icons.monitor_weight_outlined,
                            title: AppLocalizations.of(context).settingsWeighInReminder,
                            schedule: userProvider.weighInReminder,
                            defaultDays: const {1},
                            onChanged: userProvider.updateWeighInReminder,
                          ),
                          const Divider(height: 24),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            secondary: const Icon(Icons.volume_up_outlined),
                            title: Text(AppLocalizations.of(context).settingsNotificationSound),
                            subtitle: Text(
                              AppLocalizations.of(context).settingsNotificationSoundBody,
                            ),
                            value: userProvider.notificationSoundEnabled,
                            onChanged:
                                userProvider.updateNotificationSoundEnabled,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Exercise library management
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).settingsExerciseLibrary,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  Consumer<ExerciseProvider>(
                    builder: (context, exerciseProvider, child) {
                      final count = exerciseProvider.categories.length;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.category),
                        title: Text(AppLocalizations.of(context).commonCategories),
                        subtitle: Text(
                          AppLocalizations.of(context).settingsCategoriesBody(count),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const CategoriesScreen(),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Appearance
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).settingsAppearance,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),

                  Consumer<UserProvider>(
                    builder: (context, userProvider, child) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.brightness_6),
                        title: Text(AppLocalizations.of(context).settingsTheme),
                        subtitle: SegmentedButton<ThemeMode>(
                          // Labels only, like the language picker: "Sistema" broke mid-word
                          // beside an icon.
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text(AppLocalizations.of(context).settingsThemeLight),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text(AppLocalizations.of(context).settingsThemeDark),
                            ),
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text(AppLocalizations.of(context).settingsThemeSystem),
                            ),
                          ],
                          selected: {userProvider.themeMode},
                          onSelectionChanged: (selection) {
                            userProvider.updateThemeMode(selection.first);
                          },
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 8),

                  Consumer<UserProvider>(
                    builder: (context, userProvider, child) {
                      final l10n = AppLocalizations.of(context);
                      // '' stands for "follow the system": SegmentedButton
                      // needs a non-null value per segment.
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.language),
                        title: Text(l10n.settingsLanguage),
                        // No check icon: it wraps "Italiano" on a phone,
                        // and the fill already marks the choice.
                        subtitle: SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: '',
                              label: Text(l10n.settingsLanguageSystem),
                            ),
                            ButtonSegment(
                              value: 'en',
                              label: Text(l10n.languageEnglish),
                            ),
                            ButtonSegment(
                              value: 'it',
                              label: Text(l10n.languageItalian),
                            ),
                          ],
                          selected: {userProvider.locale?.languageCode ?? ''},
                          onSelectionChanged: (selection) {
                            final code = selection.first;
                            userProvider
                                .updateLanguage(code.isEmpty ? null : code);
                          },
                        ),
                      );
                    },
                  ),

                  const Divider(height: 24),

                  Consumer<UserProvider>(
                    builder: (context, userProvider, child) {
                      final hasCustomColors =
                          userProvider.accentColorLight != null ||
                              userProvider.accentColorDark != null ||
                              userProvider.highlightColorLight != null ||
                              userProvider.highlightColorDark != null;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  AppLocalizations.of(context).settingsColours,
                                  style:
                                      Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                              if (hasCustomColors)
                                TextButton(
                                  onPressed: userProvider.resetThemeColors,
                                  child: Text(AppLocalizations.of(context).commonReset),
                                ),
                            ],
                          ),
                          Text(
                            AppLocalizations.of(context).settingsColoursBody,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                          ),
                          const SizedBox(height: 8),
                          _ColorSettingTile(
                            label: AppLocalizations.of(context).settingsAccentLight,
                            value: userProvider.accentColorLight,
                            fallback: AppTheme.defaultAccent,
                            onPicked: (color) => userProvider
                                .updateThemeColors(accentLight: color.toARGB32()),
                          ),
                          _ColorSettingTile(
                            label: AppLocalizations.of(context).settingsHighlightLight,
                            value: userProvider.highlightColorLight,
                            fallback: AppTheme.defaultHighlightLight,
                            onPicked: (color) => userProvider
                                .updateThemeColors(highlightLight: color.toARGB32()),
                          ),
                          _ColorSettingTile(
                            label: AppLocalizations.of(context).settingsAccentDark,
                            value: userProvider.accentColorDark,
                            fallback: AppTheme.defaultAccent,
                            onPicked: (color) => userProvider
                                .updateThemeColors(accentDark: color.toARGB32()),
                          ),
                          _ColorSettingTile(
                            label: AppLocalizations.of(context).settingsHighlightDark,
                            value: userProvider.highlightColorDark,
                            fallback: AppTheme.defaultHighlightDark,
                            onPicked: (color) => userProvider
                                .updateThemeColors(highlightDark: color.toARGB32()),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // App Information
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).settingsAbout,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.info),
                    title: Text(AppLocalizations.of(context).settingsAppVersion),
                    subtitle: const Text(appVersion),
                  ),
                  
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.storage),
                    title: Text(AppLocalizations.of(context).settingsDataStorage),
                    subtitle: Text(AppLocalizations.of(context).settingsDataStorageBody),
                    trailing: TextButton(
                      onPressed: _showDataInfo,
                      child: Text(AppLocalizations.of(context).settingsInfo),
                    ),
                  ),

                  // Only rendered where the launcher can actually take a pin
                  // request — Android 8+, and not every launcher supports it.
                  // Elsewhere the widget is still addable by long-pressing the
                  // home screen, so there is nothing to explain here.
                  FutureBuilder<bool>(
                    // The future is held in a field, not created here: this
                    // builder runs on every settings rebuild and would
                    // otherwise fire a fresh platform call each time.
                    future: _pinSupported,
                    builder: (context, snapshot) {
                      if (snapshot.data != true) return const SizedBox.shrink();
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.widgets_outlined),
                        title: Text(AppLocalizations.of(context).settingsWidget),
                        subtitle: Text(
                          AppLocalizations.of(context).settingsWidgetBody,
                        ),
                        trailing: TextButton(
                          onPressed: HomeWidgetService.requestPin,
                          child: Text(AppLocalizations.of(context).commonAdd),
                        ),
                      );
                    },
                  ),

                  // Required, not decorative: the muscle-map artwork is
                  // CC BY 4.0, whose terms oblige the app to credit its
                  // author. See the flutter_body_atlas entry in pubspec.yaml.
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.accessibility_new),
                    title: Text(AppLocalizations.of(context).settingsArtwork),
                    subtitle: Text(
                      AppLocalizations.of(context).settingsArtworkBody,
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Data Management
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).settingsDataManagement,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  
                  Consumer<UserProvider>(
                    builder: (context, userProvider, child) {
                      final lastBackup = userProvider.lastBackupAt;
                      return SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.backup_outlined),
                        title: Text(AppLocalizations.of(context).settingsAutoBackup),
                        subtitle: Text(
                          userProvider.autoBackupEnabled
                              ? (lastBackup == null
                                  ? AppLocalizations.of(context).settingsAutoBackupBody
                                  : AppLocalizations.of(context).settingsLastBackup(_formatBackupTime(lastBackup)))
                              : AppLocalizations.of(context).settingsAutoBackupOff,
                        ),
                        value: userProvider.autoBackupEnabled,
                        onChanged: userProvider.updateAutoBackupEnabled,
                      );
                    },
                  ),

                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.upload_file),
                    title: Text(AppLocalizations.of(context).settingsExportData),
                    subtitle: Text(AppLocalizations.of(context).settingsExportDataBody),
                    trailing: AppOverflowMenu(
                      enabled: !_isDataActionInProgress,
                      items: [
                        for (final format in _ExportFormat.values)
                          AppMenuItem(
                            label: format.labelOf(AppLocalizations.of(context)),
                            icon: switch (format) {
                              _ExportFormat.json => Icons.data_object,
                              _ExportFormat.pdf => Icons.picture_as_pdf_outlined,
                              _ => Icons.table_chart_outlined,
                            },
                            onSelected: () => _exportData(format),
                          ),
                      ],
                      child: Text(AppLocalizations.of(context).settingsExport),
                    ),
                  ),

                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.settings_backup_restore),
                    title: Text(AppLocalizations.of(context).settingsRestore),
                    subtitle: Text(
                      AppLocalizations.of(context).settingsRestoreBody,
                    ),
                    trailing: TextButton(
                      onPressed:
                          _isDataActionInProgress ? null : _restoreFromBackup,
                      child: Text(AppLocalizations.of(context).settingsRestoreButton),
                    ),
                  ),

                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.delete_forever,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    title: Text(
                      AppLocalizations.of(context).settingsClearAll,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    subtitle: Text(AppLocalizations.of(context).settingsClearAllBody),
                    trailing: TextButton(
                      onPressed: _isDataActionInProgress ? null : _clearAllData,
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      child: Text(AppLocalizations.of(context).commonClear),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _editName() {
    setState(() {
      _isEditingName = true;
    });
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isNotEmpty) {
      await context.read<UserProvider>().updateUserName(name);
    }
    setState(() {
      _isEditingName = false;
    });
  }

  void _showDataInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).settingsDataInfoTitle),
        content: Text(
          AppLocalizations.of(context).settingsDataInfoBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).commonOk),
          ),
        ],
      ),
    );
  }

  /// "Today at 18:04" / "Yesterday at 18:04" / "12/3/2026 at 18:04".
  String _formatBackupTime(DateTime time) {
    final days = daysBetween(time, DateTime.now());
    final clock =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    if (days == 0) return AppLocalizations.of(context).settingsTimeToday(clock);
    if (days == 1) return AppLocalizations.of(context).settingsTimeYesterday(clock);
    return AppLocalizations.of(context).settingsTimeDate(L10nFormat.date(time), clock);
  }

  /// Prompts for the fallback bar weight used by the plate calculator when an
  /// exercise doesn't define its own. Entered and shown in the display unit;
  /// stored as kg like every other weight.
  Future<void> _editDefaultBarWeight(UserProvider userProvider) async {
    final unit = userProvider.weightUnit;
    final controller = TextEditingController(
      text: formatWeightValue(userProvider.defaultBarWeightKg, unit: unit),
    );

    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).settingsDefaultBar),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: const [DecimalWeightInputFormatter()],
          decoration: InputDecoration(
            labelText: AppLocalizations.of(context).settingsBarWeight,
            suffixText: unit,
            helperText: AppLocalizations.of(context).settingsBarWeightHelp,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).commonCancel),
          ),
          FilledButton(
            onPressed: () {
              final kg = parseWeightToKg(controller.text, unit: unit);
              Navigator.of(context).pop(kg != null && kg > 0 ? kg : null);
            },
            child: Text(AppLocalizations.of(context).commonSave),
          ),
        ],
      ),
    );

    controller.dispose();
    if (result != null) await userProvider.updateDefaultBarWeight(result);
  }

  Future<void> _exportData(_ExportFormat format) async {
    if (_isDataActionInProgress) return;

    setState(() {
      _isDataActionInProgress = true;
    });

    try {
      final timestamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;

      final databaseHelper = DatabaseHelper();
      final fileName =
          'platelog_${format.fileSuffix}_$timestamp.${format.extension}';

      // The PDF is bytes rather than text, so it takes the other
      // ExportService entry point; everything else is a string.
      final String exportLocationDescription;
      if (format == _ExportFormat.pdf) {
        final bytes = await PdfReportService.buildWorkoutHistoryReport(
          weightUnit: context.read<UserProvider>().weightUnit,
        );
        exportLocationDescription = await ExportService.exportBytesToDownloads(
          fileName: fileName,
          bytes: bytes,
        );
      } else {
        final content = switch (format) {
          _ExportFormat.json => await databaseHelper.exportAllTablesAsJson(),
          _ExportFormat.csvSets => await databaseHelper.exportAllSetsAsCsv(),
          _ExportFormat.csvWorkouts =>
            await databaseHelper.exportWorkoutsAsCsv(),
          _ExportFormat.csvWeight =>
            await databaseHelper.exportWeightEntriesAsCsv(),
          _ExportFormat.csvMeasurements =>
            await databaseHelper.exportMeasurementsAsCsv(),
          _ExportFormat.pdf => '', // unreachable, handled above
        };
        exportLocationDescription = await ExportService.exportToDownloads(
          fileName: fileName,
          content: content,
        );
      }

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppLocalizations.of(context).settingsExportDone),
          content: SelectableText(
            AppLocalizations.of(context).settingsExportedTo(format.descriptionOf(AppLocalizations.of(context)), exportLocationDescription),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppLocalizations.of(context).commonOk),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).settingsExportFailed('$e'))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDataActionInProgress = false;
        });
      }
    }
  }

  /// Reloads every provider after the database was replaced wholesale (Clear
  /// or Restore), in the same order startup uses: UserProvider first, since
  /// ProgressProvider needs its saved date range. Then re-applies what lives
  /// outside the app — scheduled reminders and the home-screen widget.
  Future<void> _reloadAllData() async {
    final userProvider = context.read<UserProvider>();
    final exerciseProvider = context.read<ExerciseProvider>();
    final workoutProvider = context.read<WorkoutProvider>();
    final progressProvider = context.read<ProgressProvider>();

    await userProvider.initialize();
    await Future.wait([
      exerciseProvider.initialize(),
      workoutProvider.initialize(),
      progressProvider.initialize(
        savedDateRange: userProvider.progressDateRange,
      ),
    ]);

    unawaited(userProvider.syncReminders());
    unawaited(HomeWidgetService.refresh(
      workoutDays: progressProvider.workoutDates.toSet(),
      workoutsThisWeek: progressProvider.workoutsThisWeek,
      weeklyGoal: userProvider.weeklyWorkoutGoal,
      themeMode: userProvider.themeMode,
      accentLight: userProvider.accentColorLight,
      accentDark: userProvider.accentColorDark,
      highlightLight: userProvider.highlightColorLight,
      highlightDark: userProvider.highlightColorDark,
    ));

    if (mounted) _nameController.text = userProvider.userName;
  }

  /// Replaces all data with a picked JSON backup — after confirming what it
  /// holds, and only once a safety copy of the current data is written.
  Future<void> _restoreFromBackup() async {
    if (_isDataActionInProgress) return;

    final ({Map<String, dynamic> backup, BackupSummary summary}) picked;
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: AppLocalizations.of(context).settingsChooseBackup,
        // Any, not custom ['json']: several Android file providers label a
        // .json in Downloads as a generic binary and grey it out. The
        // contents are validated below instead.
        type: FileType.any,
      );
      if (file == null) return;
      picked = BackupService.readBackup(utf8.decode(await file.readAsBytes()));
    } on FormatException catch (e) {
      if (!mounted) return;
      await _showRestoreError(e.message);
      return;
    } catch (e) {
      if (!mounted) return;
      await _showRestoreError(AppLocalizations.of(context).settingsReadFailed('$e'));
      return;
    }
    if (!mounted) return;

    final summary = picked.summary;
    final exportedAt = summary.exportedAt;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).settingsRestore),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (exportedAt != null)
              Text(AppLocalizations.of(context).settingsBackupFrom(_formatBackupTime(exportedAt))),
            const SizedBox(height: 8),
            Text(
              [
                AppLocalizations.of(context).settingsBackupSummary(summary.workouts, summary.sets, summary.weightEntries),
                if (summary.measurements > 0)
                  AppLocalizations.of(context).settingsBackupMeasurements(summary.measurements),
              ].join(' · '),
            ),
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context).settingsRestoreWarning,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppLocalizations.of(context).settingsRestoreButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDataActionInProgress = true);
    try {
      final String safetyCopy;
      try {
        safetyCopy = await BackupService.writeSafetyCopy();
      } catch (e) {
        if (!mounted) return;
        await _showRestoreError(
            AppLocalizations.of(context).settingsSafetyCopyFailed('$e'));
        return;
      }

      await BackupService.restore(picked.backup);
      if (!mounted) return;
      await _reloadAllData();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).settingsRestored(safetyCopy)),
          duration: const Duration(seconds: 6),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      await _showRestoreError(
          AppLocalizations.of(context).settingsRestoreFailedBody('$e'));
    } finally {
      if (mounted) setState(() => _isDataActionInProgress = false);
    }
  }

  Future<void> _showRestoreError(String message) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).settingsRestoreFailed),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).commonOk),
          ),
        ],
      ),
    );
  }

  Future<void> _clearAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).settingsClearAll),
        content: Text(
          AppLocalizations.of(context).settingsClearAllConfirm,
        ),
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
            child: Text(AppLocalizations.of(context).settingsClearAll),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _isDataActionInProgress = true;
    });

    try {
      await DatabaseHelper().clearAllData(reseedDefaults: true);

      if (!mounted) return;
      await _reloadAllData();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).settingsCleared)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).settingsClearFailed('$e'))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDataActionInProgress = false;
        });
      }
    }
  }
}
/// One weekly reminder: an on/off switch, the weekdays it fires on, and the
/// time. Every change saves immediately and reschedules — see
/// UserProvider.updateWorkoutReminder.
class _ReminderSetting extends StatelessWidget {
  const _ReminderSetting({
    required this.icon,
    required this.title,
    required this.schedule,
    required this.defaultDays,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final ReminderSchedule schedule;

  /// The days a freshly switched-on reminder starts with, so the switch
  /// alone does something useful.
  final Set<int> defaultDays;
  final Future<void> Function(ReminderSchedule) onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = schedule.isEnabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(icon),
          title: Text(title),
          subtitle: Text(enabled
              ? AppLocalizations.of(context).settingsReminderAt(_describeDays(context, schedule.days), formatMinutesOfDay(schedule.minutesOfDay))
              : AppLocalizations.of(context).commonOff),
          value: enabled,
          onChanged: (on) => onChanged(ReminderSchedule(
            days: on ? defaultDays : const {},
            minutesOfDay: schedule.minutesOfDay,
          )),
        ),
        if (enabled) ...[
          Wrap(
            spacing: 4,
            children: [
              for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                FilterChip(
                  label: Text(L10nFormat.weekdayNarrow(day)),
                  showCheckmark: false,
                  selected: schedule.days.contains(day),
                  onSelected: (selected) {
                    final days = Set<int>.from(schedule.days);
                    selected ? days.add(day) : days.remove(day);
                    onChanged(ReminderSchedule(
                        days: days, minutesOfDay: schedule.minutesOfDay));
                  },
                ),
            ],
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: Text(AppLocalizations.of(context).settingsTime),
            trailing: Text(
              formatMinutesOfDay(schedule.minutesOfDay),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime:
                    TimeOfDay(hour: schedule.hour, minute: schedule.minute),
              );
              if (picked == null) return;
              await onChanged(ReminderSchedule(
                days: schedule.days,
                minutesOfDay: picked.hour * 60 + picked.minute,
              ));
            },
          ),
        ],
      ],
    );
  }

  static String _describeDays(BuildContext context, Set<int> days) {
    if (days.length == 7) return AppLocalizations.of(context).settingsEveryDay;
    return (days.toList()..sort()).map(L10nFormat.weekdayShort).join(', ');
  }
}

/// One row of the colour settings: a swatch, the current hex, and a tap target
/// that opens the hex picker. Shows the built-in [fallback] greyed out when
/// [value] is null, so "not customised" is visibly different from "customised
/// to the same colour".
class _ColorSettingTile extends StatelessWidget {
  const _ColorSettingTile({
    required this.label,
    required this.value,
    required this.fallback,
    required this.onPicked,
  });

  final String label;
  final int? value;
  final Color fallback;
  final ValueChanged<Color> onPicked;

  @override
  Widget build(BuildContext context) {
    final color = value != null ? Color(value!) : fallback;
    final isDefault = value == null;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
      title: Text(label),
      subtitle: Text(
        isDefault ? AppLocalizations.of(context).settingsColourDefault(formatHexColor(color)) : formatHexColor(color),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final picked = await showHexColorPicker(
          context,
          title: label,
          initialColor: color,
        );
        if (picked != null) onPicked(picked);
      },
    );
  }
}
