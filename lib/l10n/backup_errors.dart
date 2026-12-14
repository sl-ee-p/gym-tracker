import '../services/database_helper.dart';
import 'app_localizations.dart';

/// A restore error in the app's language. [BackupValidationError]s carry a
/// code; any other [FormatException] shows its own message.
String backupErrorText(AppLocalizations l, FormatException e) {
  if (e is! BackupValidationError) return e.message;
  return switch (e.code) {
    BackupErrorCode.notJson => l.backupErrorNotJson,
    BackupErrorCode.notBackup => l.backupErrorNotBackup,
    BackupErrorCode.noVersion => l.backupErrorNoVersion,
    BackupErrorCode.newerVersion =>
      l.backupErrorNewer(e.found ?? 0, e.known ?? 0),
    BackupErrorCode.noTables => l.backupErrorNoTables,
    BackupErrorCode.damaged => l.backupErrorDamaged,
  };
}
