import '../services/backup_rotation.dart';
import '../services/backup_inspector.dart';
import '../services/backup_verification.dart';
import '../services/database_helper.dart';
import '../services/device_storage.dart';
import 'app_localizations.dart';

/// A restore error in the app's language. [BackupValidationError]s carry a
/// code; any other [FormatException] shows its own message.
String backupErrorText(AppLocalizations l, FormatException e) {
  if (e is! BackupValidationError) return e.message;
  return switch (e.code) {
    BackupErrorCode.notJson => l.backupErrorNotJson,
    BackupErrorCode.truncated => l.backupErrorTruncated,
    BackupErrorCode.notBackup => l.backupErrorNotBackup,
    BackupErrorCode.noVersion => l.backupErrorNoVersion,
    BackupErrorCode.newerVersion =>
      l.backupErrorNewer(e.found ?? 0, e.known ?? 0),
    BackupErrorCode.noTables => l.backupErrorNoTables,
    BackupErrorCode.damaged => _damagedText(l, e.issues),
    BackupErrorCode.sealedNewer => l.backupErrorSealedNewer,
    BackupErrorCode.sealedDamaged => l.backupErrorSealedDamaged,
    BackupErrorCode.photos => l.backupErrorPhotos,
  };
}

/// One line per kind of damage, naming the data it is in.
String _damagedText(AppLocalizations l, List<BackupIssue> issues) {
  String? line(BackupIssueKind kind, String Function(String details) text) {
    final found = issues.where((issue) => issue.kind == kind);
    if (found.isEmpty) return null;
    return text([
      for (final issue in found)
        kind == BackupIssueKind.countMismatch
            ? l.backupCountItem(
                l.backupTableName(issue.table ?? ''),
                issue.count,
                issue.expected ?? 0,
              )
            : l.backupTableName(issue.table ?? ''),
    ].join(', '));
  }

  final lines = [
    ?line(BackupIssueKind.missingTable, l.backupErrorMissing),
    ?line(BackupIssueKind.countMismatch, l.backupErrorCounts),
    ?line(BackupIssueKind.invalidRow, l.backupErrorInvalidRows),
    ?line(BackupIssueKind.duplicateRow, l.backupErrorDuplicates),
  ];
  return lines.isEmpty ? l.backupErrorDamaged : lines.join('\n');
}

/// What the restore dialog says about a file that can be restored but isn't
/// quite right, one text per kind.
List<String> backupWarningTexts(AppLocalizations l, List<BackupIssue> issues) {
  int count(BackupIssueKind kind) => issues
      .where((issue) => issue.kind == kind)
      .fold(0, (sum, issue) => sum + issue.count);
  final orphans = count(BackupIssueKind.setWithoutExercise);
  final dangling = count(BackupIssueKind.danglingReference);
  return [
    if (count(BackupIssueKind.checksumMismatch) > 0) l.backupWarningChanged,
    if (orphans > 0) l.backupWarningNoExercise(orphans),
    if (dangling > 0) l.backupWarningReferences(dangling),
  ];
}

/// Why a backup that was just written can't be counted on, naming the file.
String backupFailureText(AppLocalizations l, BackupFailure failure) {
  final file = failure.fileName;
  final detail = failure.detail ?? l.commonUnknownError;
  final reason = switch (failure.problem) {
    BackupProblem.notWritten => l.backupFailureNotWritten(detail),
    BackupProblem.missing => l.backupFailureMissing,
    BackupProblem.unreadable => l.backupFailureUnreadable(detail),
    BackupProblem.damaged => l.backupFailureDamaged,
    BackupProblem.notRestorable => l.backupFailureNotRestorable(detail),
    BackupProblem.keyMissing => l.backupFailureKeyMissing,
  };
  return file == null ? reason : '$file: $reason';
}

/// Why the data couldn't be restored, cleared, merged, reset or put back.
String dataErrorText(AppLocalizations l, Object error) => switch (error) {
      StorageFull(:final neededMb, :final freeMb) =>
        l.storageFull(neededMb, freeMb),
      final BackupFailure e => backupFailureText(l, e),
      final FormatException e => backupErrorText(l, e),
      _ => '$error',
    };

/// Why a backup didn't pass its trial restore.
String trialErrorText(AppLocalizations l, Object error) => switch (error) {
      TrialFailure(problem: TrialProblem.incomplete, :final issues) =>
        l.backupTrialIncomplete([
          for (final issue in issues)
            l.backupCountItem(
              l.backupTableName(issue.table ?? ''),
              issue.count,
              issue.expected ?? 0,
            ),
        ].join(', ')),
      TrialFailure(problem: TrialProblem.unsound, :final detail) =>
        l.backupTrialUnsound(detail ?? l.commonUnknownError),
      TrialFailure(:final detail) =>
        l.backupTrialFailed(detail ?? l.commonUnknownError),
      StorageFull() || FormatException() => dataErrorText(l, error),
      _ => l.backupTrialFailed('$error'),
    };

/// That a backup holds much less than the one before, and of what.
String backupShrankText(AppLocalizations l10n, Set<BackupContent> shrunk) =>
    l10n.workoutBackupShrank(
      [
        for (final content in BackupContent.values)
          if (shrunk.contains(content))
            switch (content) {
              BackupContent.workouts => l10n.contentWorkouts,
              BackupContent.food => l10n.contentFood,
              BackupContent.habitDays => l10n.contentHabitDays,
              BackupContent.weighIns => l10n.contentWeighIns,
              BackupContent.measurements => l10n.contentMeasurements,
            },
      ].join(', '),
    );
