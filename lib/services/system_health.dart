import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../app_version.dart';
import 'backup_rotation.dart';
import 'backup_service.dart';
import 'backup_verification.dart';
import 'database_consistency.dart';
import 'database_helper.dart';
import 'db_snapshots.dart';
import 'device_storage.dart';
import 'notification_service.dart';

/// How much training data there is. Only ever copied when the lifter ticks
/// the box for it.
typedef DataCounts = ({
  int workouts,
  int sets,
  int exercises,
  int templates,
  int weightEntries,
});

/// The settings System health shows, as the lifter chose them.
typedef HealthSettings = ({
  /// The chosen language code, or null to follow the phone.
  String? languageCode,

  /// The language on screen.
  String shownLanguage,
  String weightUnit,
  bool coachEnabled,
  String coachGoal,
});

/// What Settings → System health shows (roadmap P2-M9). Every value is read
/// on its own, so one that can't be told is null and the rest still show.
class SystemHealth {
  const SystemHealth({
    required this.at,
    this.schemaVersion,
    this.databaseBytes,
    this.freeBytes,
    this.verification,
    this.trial,
    this.copies = const [],
    this.snapshots,
    this.undo,
    this.notificationsAllowed,
    this.exactAlarmsAllowed,
    this.counts,
  });

  final DateTime at;
  final int? schemaVersion;

  /// The database with its `-wal` and `-shm` files.
  final int? databaseBytes;
  final int? freeBytes;
  final BackupVerification? verification;
  final BackupVerification? trial;

  /// The dated copies on record.
  final List<AutoBackupEntry> copies;
  final int? snapshots;
  final UndoableChange? undo;
  final bool? notificationsAllowed;
  final bool? exactAlarmsAllowed;
  final DataCounts? counts;

  static Future<SystemHealth> collect() async {
    final notificationsFuture = _try(
      NotificationService.instance.notificationsAllowed,
    );
    final schemaVersionFuture = _try(
      () async => (await DatabaseHelper().database).getVersion(),
    );
    final databaseBytesFuture = _try(_databaseBytes);
    final freeBytesFuture = _try(
      () async => DeviceStorage.freeBytes(
        p.dirname((await DatabaseHelper().database).path),
      ),
    );
    final verificationFuture = _try(BackupService.lastVerification);
    final trialFuture = _try(BackupService.lastTrial);
    final copiesFuture = _try(BackupService.datedBackups);
    final snapshotsFuture = _try(() async => (await DbSnapshots.all()).length);
    final undoFuture = _try(DbSnapshots.pendingUndo);
    final countsFuture = _try(_count);

    final notifications = await notificationsFuture;
    // It answers false when it can't tell; no answer about notifications
    // means there is nobody to ask.
    final exactAlarmsFuture = notifications == null
        ? Future<bool?>.value(null)
        : _try(NotificationService.instance.refreshExactAlarmCapability);

    return SystemHealth(
      at: DateTime.now(),
      schemaVersion: await schemaVersionFuture,
      databaseBytes: await databaseBytesFuture,
      freeBytes: await freeBytesFuture,
      verification: await verificationFuture,
      trial: await trialFuture,
      copies: await copiesFuture ?? const [],
      snapshots: await snapshotsFuture,
      undo: await undoFuture,
      notificationsAllowed: notifications,
      exactAlarmsAllowed: await exactAlarmsFuture,
      counts: await countsFuture,
    );
  }

  static Future<T?> _try<T>(Future<T?> Function() read) async {
    try {
      return await read();
    } catch (e) {
      debugPrint('System health could not read a value: $e');
      return null;
    }
  }

  static Future<int> _databaseBytes() async {
    final path = (await DatabaseHelper().database).path;
    var bytes = 0;
    for (final file in await DatabaseHelper.databaseFiles(path)) {
      bytes += await file.length();
    }
    return bytes;
  }

  static Future<DataCounts> _count() async {
    final rows = await DatabaseHelper().rawQuery('''
      SELECT
        (SELECT COUNT(*) FROM workout_sessions WHERE isCompleted = 1) workouts,
        (SELECT COUNT(*) FROM exercise_sets) sets,
        (SELECT COUNT(*) FROM exercises) exercises,
        (SELECT COUNT(*) FROM workout_templates) templates,
        (SELECT COUNT(*) FROM weight_entries) weightEntries
    ''');
    int count(String name) => rows.single[name]! as int;
    return (
      workouts: count('workouts'),
      sets: count('sets'),
      exercises: count('exercises'),
      templates: count('templates'),
      weightEntries: count('weightEntries'),
    );
  }

  /// The text "Copy diagnostics" copies: English whatever the app's language,
  /// for whoever reads it, and one value per line.
  ///
  /// It must never hold training data: no names, and no error details or
  /// sample ids either, since those can quote the rows they are about. The
  /// [counts] go in only with [includeCounts].
  String diagnostics({
    required HealthSettings settings,
    required int? copiesPresent,
    ConsistencyReport? report,
    bool includeCounts = false,
  }) {
    String permission(bool? allowed) => switch (allowed) {
      null => 'unknown',
      true => 'allowed',
      false => 'not allowed',
    };
    String bytes(int? value) => value == null ? 'unknown' : '$value bytes';
    final language = settings.languageCode;
    final counts = includeCounts ? this.counts : null;
    return [
      'PlateLog diagnostics, ${_time(at)}',
      'version: ${versionLabel()}',
      'database version: ${schemaVersion ?? 'unknown'}',
      'database size: ${bytes(databaseBytes)}',
      'free storage: ${bytes(freeBytes)}',
      'data check: ${_checkText(report)}',
      'last backup: ${_backupText(verification)}',
      'daily copies: ${copies.length} on record, '
          '${copiesPresent ?? 'unknown'} present',
      'last test restore: ${trial == null ? 'never' : _time(trial!.at)}',
      'safety copies: ${snapshots ?? 'unknown'}',
      'undo: ${undo == null ? 'none' : '${undo!.reason}, ${_time(undo!.at)}'}',
      'notifications: ${permission(notificationsAllowed)}',
      'exact alarms: ${permission(exactAlarmsAllowed)}',
      'language: ${language ?? 'system (${settings.shownLanguage})'}',
      'weight unit: ${settings.weightUnit}',
      'coach: ${settings.coachEnabled ? 'on' : 'off'}',
      'goal: ${settings.coachGoal}',
      if (counts != null) ...[
        'workouts: ${counts.workouts}',
        'sets: ${counts.sets}',
        'exercises: ${counts.exercises}',
        'templates: ${counts.templates}',
        'weight entries: ${counts.weightEntries}',
      ],
    ].join('\n');
  }

  static String _checkText(ConsistencyReport? report) {
    if (report == null) return 'not run';
    if (report.isClean) return 'clean';
    return [
      for (final finding in report.findings)
        if (!finding.check.informational)
          '${finding.check.name} ${finding.count}',
    ].join(', ');
  }

  static String _backupText(BackupVerification? check) {
    if (check == null) return 'none checked';
    final failure = check.failure;
    return '${failure == null ? 'verified' : 'failed (${failure.problem.name})'}'
        ', ${_time(check.at)}';
  }

  /// "2026-12-22 18:04".
  static String _time(DateTime time) =>
      time.toIso8601String().substring(0, 16).replaceFirst('T', ' ');
}
