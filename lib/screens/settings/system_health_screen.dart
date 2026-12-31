import 'dart:async';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_version.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/backup_errors.dart';
import '../../l10n/l10n_format.dart';
import '../../providers/user_provider.dart';
import '../../services/backup_service.dart';
import '../../services/database_consistency.dart';
import '../../services/database_helper.dart';
import '../../services/leftover_repair.dart';
import '../../services/system_health.dart';
import '../../widgets/coach/coach_goal_picker.dart';
import '../../widgets/system_nav_bar_spacer.dart';
import 'restore_flow.dart';
import '../../widgets/loading_indicator.dart';

/// Settings → About → System health (roadmap P2-M9): whether the database,
/// the backups and the permissions are in order, and a text about them to
/// copy that holds no training data.
class SystemHealthScreen extends StatefulWidget {
  const SystemHealthScreen({super.key});

  @override
  State<SystemHealthScreen> createState() => _SystemHealthScreenState();
}

class _SystemHealthScreenState extends State<SystemHealthScreen> {
  late final AppLifecycleListener _lifecycle;
  SystemHealth? _health;

  /// How many dated copies are still in the folder; null while [_looking],
  /// or when storage didn't say.
  int? _copiesPresent;
  bool _looking = true;

  ConsistencyReport? _report;
  Object? _checkError;
  bool _checking = false;

  /// What a clean-up would take away, and the workouts of the findings that
  /// have to be looked at by hand.
  LeftoverCounts _leftovers = const LeftoverCounts();
  Map<ConsistencyCheck, List<DateTime>> _days = const {};
  bool _includeCounts = false;

  @override
  void initState() {
    super.initState();
    // Back from Android's settings, where a permission may have changed.
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_load()));
    unawaited(_load());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final health = await SystemHealth.collect();
    if (!mounted) return;
    setState(() {
      _health = health;
      _looking = true;
    });
    // On its own: storage can take long to answer, or never do.
    final present = await BackupService.countPresent(health.copies);
    if (!mounted || !identical(_health, health)) return;
    setState(() {
      _copiesPresent = present;
      _looking = false;
    });
  }

  Future<void> _check() async {
    setState(() => _checking = true);
    ConsistencyReport? report;
    var leftovers = const LeftoverCounts();
    final days = <ConsistencyCheck, List<DateTime>>{};
    Object? error;
    try {
      final db = await DatabaseHelper().database;
      report = await DatabaseConsistency.check(db, fullIntegrityCheck: true);
      // Nothing is written into a damaged file, not even to take it back.
      if (!report.isClean && report[ConsistencyCheck.integrity] == null) {
        leftovers = await LeftoverRepair.preview(db);
      }
      for (final check in const [
        ConsistencyCheck.futureSet,
        ConsistencyCheck.duplicateSetNumber,
      ]) {
        if (report[check] case final finding?) {
          days[check] = await DatabaseConsistency.workoutDaysOf(db, finding);
        }
      }
    } catch (e) {
      report = null;
      error = e;
    }
    if (!mounted) return;
    setState(() {
      _leftovers = leftovers;
      _days = days;
      _report = report;
      _checkError = error;
      _checking = false;
    });
  }

  /// The lines of the clean-up dialog.
  List<String> _goes(AppLocalizations l10n, LeftoverCounts counts) => [
    if (counts.groups > 0) l10n.healthFindGroup(counts.groups),
    if (counts.ratings > 0) l10n.healthFindFeedback(counts.ratings),
    if (counts.checkIns > 0) l10n.healthFindReadiness(counts.checkIns),
    if (counts.habitLogs > 0) l10n.healthFindHabitLog(counts.habitLogs),
    if (counts.mealItems > 0) l10n.healthFindMealItem(counts.mealItems),
    if (counts.templates > 0) l10n.healthCleanTemplates(counts.templates),
  ];

  Future<void> _cleanUp() async {
    if (_checking) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final reload = providerReloader(context);
    final goes = _goes(l10n, _leftovers);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.healthCleanTitle),
        scrollable: true,
        content: Text(
          [
            if (goes.isNotEmpty)
              [l10n.healthCleanGoes, for (final each in goes) '• $each']
                  .join('\n'),
            if (_leftovers.sets > 0) l10n.healthCleanSets(_leftovers.sets),
            l10n.healthCleanSafe,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.healthCleanButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _checking = true);
    String said;
    try {
      await BackupService.repairUndoable();
      await reload();
      said = l10n.healthCleanDone;
    } catch (e) {
      debugPrint('The clean-up failed: $e');
      said = l10n.healthCleanFailed(dataErrorText(l10n, e));
    }
    messenger.showSnackBar(SnackBar(content: Text(said)));
    if (!mounted) return;
    await _check();
    await _load();
  }

  /// Where to go with what no clean-up may touch; null when it may.
  String? _where(AppLocalizations l10n, ConsistencyCheck check) {
    final dates = [
      for (final day in _days[check] ?? const <DateTime>[])
        L10nFormat.date(day),
    ].join(', ');
    return switch (check) {
      ConsistencyCheck.futureSet => l10n.healthWhereFuture(dates),
      ConsistencyCheck.duplicateSetNumber => l10n.healthWhereDuplicate(dates),
      ConsistencyCheck.multipleActiveWorkouts => l10n.healthWhereActive,
      ConsistencyCheck.setWithoutWorkout => l10n.healthWhereNoWorkout,
      ConsistencyCheck.integrity => l10n.healthWhereIntegrity,
      _ => null,
    };
  }

  Future<void> _copy(String text) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = AppLocalizations.of(context).healthCopied;
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(SnackBar(content: Text(copied)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final health = _health;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.healthTitle)),
      bottomNavigationBar: const SystemNavBarSpacer(),
      body: health == null
          ? const LoadingIndicator()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _appCard(l10n, health),
                _checkCard(l10n),
                _backupsCard(l10n, health),
                _phoneCard(l10n, health),
                _settingsCard(l10n),
                _diagnosticsCard(l10n, health),
              ],
            ),
    );
  }

  Widget _appCard(AppLocalizations l10n, SystemHealth health) => _HealthCard(
    title: l10n.settingsAbout,
    children: [
      _HealthRow(l10n.settingsAppVersion, versionLabel()),
      _HealthRow(
        l10n.healthSchema,
        '${health.schemaVersion ?? l10n.healthUnknown}',
      ),
      _HealthRow(
        l10n.healthDatabaseSize,
        _size(health.databaseBytes) ?? l10n.healthUnknown,
      ),
    ],
  );

  Widget _checkCard(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final report = _report;
    final error = _checkError;
    return _HealthCard(
      title: l10n.healthCheckTitle,
      children: [
        Text(l10n.healthCheckBody, style: theme.textTheme.bodySmall),
        if (error != null)
          _HealthRow(l10n.healthCheckFailed('$error'), '', problem: true)
        else if (report != null) ...[
          _HealthRow(
            report.isClean ? l10n.healthCheckClean : l10n.healthCheckFound,
            _problems(l10n, report).join('\n'),
            problem: !report.isClean,
          ),
          if (!_leftovers.isEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                onPressed: _checking ? null : _cleanUp,
                icon: const Icon(Icons.cleaning_services_outlined),
                label: Text(l10n.healthCleanButton),
              ),
            ),
          for (final finding in report.findings)
            if (_where(l10n, finding.check) case final where?)
              _HealthRow(_findingText(l10n, finding), where),
          for (final finding in report.findings)
            if (finding.check.informational)
              _HealthRow(_findingText(l10n, finding), ''),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _checking ? null : _check,
          icon: const Icon(Icons.fact_check_outlined),
          label: Text(l10n.healthCheckButton),
        ),
      ],
    );
  }

  Widget _backupsCard(AppLocalizations l10n, SystemHealth health) {
    final lastBackup = context.watch<UserProvider>().lastBackupAt;
    final verification = health.verification;
    final failure = verification?.failure;
    final passed = lastBackup == null
        ? l10n.backupsNever
        : l10n.settingsLastBackup(formatBackupTime(context, lastBackup));
    final trial = health.trial;
    final undo = health.undo;
    final recorded = health.copies.length;
    final present = _copiesPresent;
    return _HealthCard(
      title: l10n.backupsTitle,
      children: [
        if (verification == null)
          _HealthRow(
            passed,
            lastBackup == null ? '' : l10n.healthBackupUnchecked,
          )
        else if (failure == null)
          _HealthRow(
            l10n.backupsVerified(formatBackupTime(context, verification.at)),
            l10n.settingsBackupSummary(
              verification.workouts,
              verification.sets,
              verification.weightEntries,
            ),
          )
        else
          _HealthRow(
            l10n.backupsNotVerified(formatBackupTime(context, verification.at)),
            '${backupFailureText(l10n, failure)}\n$passed',
            problem: true,
          ),
        _HealthRow(
          l10n.healthCopies,
          recorded == 0
              ? l10n.healthCopiesNone
              : _looking
              ? l10n.healthCopiesChecking(recorded)
              : present == null
              ? l10n.healthCopiesUnknown(recorded)
              : l10n.healthCopiesValue(recorded, present),
          problem: !_looking && present != null && present < recorded,
        ),
        _HealthRow(
          l10n.healthTrial,
          trial == null
              ? l10n.healthTrialNever
              : l10n.backupsTestLast(formatBackupTime(context, trial.at)),
        ),
        _HealthRow(
          l10n.healthSnapshots,
          '${health.snapshots ?? l10n.healthUnknown}',
        ),
        _HealthRow(
          l10n.backupsUndo,
          undo == null
              ? l10n.healthUndoNone
              : '${undoTitle(l10n, undo)}\n'
                    '${l10n.backupsUndoBody(formatBackupTime(context, undo.at))}',
        ),
      ],
    );
  }

  Widget _phoneCard(AppLocalizations l10n, SystemHealth health) {
    String permission(bool? allowed, String off) => switch (allowed) {
      null => l10n.healthUnknown,
      true => l10n.healthAllowed,
      false => off,
    };
    return _HealthCard(
      title: l10n.healthPhone,
      children: [
        _HealthRow(
          l10n.healthFreeStorage,
          _size(health.freeBytes) ?? l10n.healthUnknown,
        ),
        _HealthRow(
          l10n.healthNotifications,
          permission(health.notificationsAllowed, l10n.healthNotificationsOff),
          problem: health.notificationsAllowed == false,
        ),
        _HealthRow(
          l10n.healthExactAlarms,
          permission(health.exactAlarmsAllowed, l10n.healthExactAlarmsOff),
          problem: health.exactAlarmsAllowed == false,
        ),
      ],
    );
  }

  Widget _settingsCard(AppLocalizations l10n) {
    final user = context.watch<UserProvider>();
    final shown = Localizations.localeOf(context).languageCode == 'it'
        ? l10n.languageItalian
        : l10n.languageEnglish;
    return _HealthCard(
      title: l10n.commonSettings,
      children: [
        _HealthRow(
          l10n.settingsLanguage,
          user.locale == null
              ? '${l10n.settingsLanguageSystem} ($shown)'
              : shown,
        ),
        _HealthRow(
          l10n.settingsWeightUnit,
          user.weightUnit == 'lbs'
              ? l10n.settingsPounds
              : l10n.settingsKilograms,
        ),
        _HealthRow(
          l10n.coachTitle,
          user.coachEnabled ? l10n.healthOn : l10n.commonOff,
        ),
        _HealthRow(
          l10n.coachGoalSettingTitle,
          coachGoalName(l10n, user.coachGoal),
        ),
      ],
    );
  }

  Widget _diagnosticsCard(AppLocalizations l10n, SystemHealth health) {
    final theme = Theme.of(context);
    final user = context.watch<UserProvider>();
    final text = health.diagnostics(
      settings: (
        languageCode: user.locale?.languageCode,
        shownLanguage: Localizations.localeOf(context).languageCode,
        weightUnit: user.weightUnit,
        coachEnabled: user.coachEnabled,
        coachGoal: user.coachGoal.name,
      ),
      copiesPresent: _looking ? null : _copiesPresent,
      report: _report,
      includeCounts: _includeCounts,
    );
    return _HealthCard(
      title: l10n.healthDiagnostics,
      children: [
        Text(l10n.healthDiagnosticsBody, style: theme.textTheme.bodySmall),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(l10n.healthCounts),
          subtitle: Text(l10n.healthCountsBody),
          value: _includeCounts,
          onChanged: (value) => setState(() => _includeCounts = value!),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: SelectableText(
            text,
            style: theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => _copy(text),
          icon: const Icon(Icons.copy),
          label: Text(l10n.healthCopy),
        ),
      ],
    );
  }

  /// "4.2 MB", or "12.3 GB" from one gigabyte up.
  String? _size(int? bytes) {
    if (bytes == null) return null;
    const mb = 1024 * 1024;
    const gb = 1024 * mb;
    final format = NumberFormat(
      '0.0',
      Localizations.localeOf(context).languageCode,
    );
    return bytes >= gb
        ? '${format.format(bytes / gb)} GB'
        : '${format.format(bytes / mb)} MB';
  }

  /// What was found, a line per kind: a superset or a rating can miss its
  /// workout or its exercise, which read the same here.
  List<String> _problems(AppLocalizations l10n, ConsistencyReport report) {
    final counts = <ConsistencyCheck, int>{};
    for (final finding in report.findings) {
      if (finding.check.informational) continue;
      if (_where(l10n, finding.check) != null) continue;
      final kind = switch (finding.check) {
        ConsistencyCheck.groupWithoutExercise =>
          ConsistencyCheck.groupWithoutWorkout,
        ConsistencyCheck.feedbackWithoutExercise =>
          ConsistencyCheck.feedbackWithoutWorkout,
        final check => check,
      };
      counts[kind] = (counts[kind] ?? 0) + finding.count;
    }
    return [
      for (final MapEntry(key: check, value: count) in counts.entries)
        _findingText(l10n, ConsistencyFinding(check, count, const [])),
    ];
  }

  String _findingText(AppLocalizations l10n, ConsistencyFinding finding) {
    final count = finding.count;
    return switch (finding.check) {
      ConsistencyCheck.integrity => l10n.healthFindIntegrity,
      ConsistencyCheck.setWithoutWorkout => l10n.healthFindSetWithoutWorkout(
        count,
      ),
      ConsistencyCheck.setWithoutExercise => l10n.healthFindSetWithoutExercise(
        count,
      ),
      ConsistencyCheck.groupWithoutWorkout ||
      ConsistencyCheck.groupWithoutExercise => l10n.healthFindGroup(count),
      ConsistencyCheck.feedbackWithoutWorkout ||
      ConsistencyCheck.feedbackWithoutExercise => l10n.healthFindFeedback(
        count,
      ),
      ConsistencyCheck.readinessWithoutWorkout => l10n.healthFindReadiness(
        count,
      ),
      ConsistencyCheck.habitLogWithoutHabit => l10n.healthFindHabitLog(count),
      ConsistencyCheck.mealItemWithoutMeal => l10n.healthFindMealItem(count),
      ConsistencyCheck.templateWithMissingExercise => l10n.healthFindTemplate(
        count,
      ),
      ConsistencyCheck.multipleActiveWorkouts => l10n.healthFindActive(count),
      ConsistencyCheck.futureSet => l10n.healthFindFuture(count),
      ConsistencyCheck.duplicateSetNumber => l10n.healthFindDuplicate(count),
      ConsistencyCheck.emptyCompletedWorkout => l10n.healthFindEmpty(count),
    };
  }
}

class _HealthCard extends StatelessWidget {
  const _HealthCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// A label with its value under it, so long Italian texts wrap instead of
/// squeezing each other. A [problem] gets an icon and the error color.
class _HealthRow extends StatelessWidget {
  const _HealthRow(this.label, this.value, {this.problem = false});

  final String label;
  final String value;
  final bool problem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = problem ? theme.colorScheme.error : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodyMedium),
                if (value.isNotEmpty)
                  Text(
                    value,
                    style: theme.textTheme.bodySmall?.copyWith(color: color),
                  ),
              ],
            ),
          ),
          if (problem) Icon(Icons.error_outline, size: 20, color: color),
        ],
      ),
    );
  }
}
