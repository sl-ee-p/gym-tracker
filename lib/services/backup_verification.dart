/// What is known about a backup file after reading it back (roadmap P2-M6),
/// kept free of Flutter and storage so it can be tested as plain Dart.
library;

/// Why a backup can't be counted on.
enum BackupProblem {
  /// Making the export or handing it to storage failed.
  notWritten,

  /// Storage reported a save, but the file isn't there.
  missing,

  /// The file is there but can't be read back.
  unreadable,

  /// The file holds something else than what was written.
  damaged,

  /// The file is what was written, but a restore would refuse it: the data
  /// in the app is itself in a shape `BackupInspector` rejects.
  notRestorable;

  /// The file is known to be useless, not just unproven.
  bool get fileIsLost => this == missing || this == damaged;
}

/// Thrown when a backup wasn't written, or didn't pass the check after it.
/// `backupFailureText` puts it in the app's language.
class BackupFailure implements Exception {
  const BackupFailure(this.problem, {this.fileName, this.detail});

  final BackupProblem problem;
  final String? fileName;

  /// The underlying error, for the problems that have one.
  final String? detail;

  @override
  String toString() =>
      'Backup ${problem.name}'
      '${fileName == null ? '' : ' ($fileName)'}'
      '${detail == null ? '' : ': $detail'}';
}

/// The last backup's check, as remembered in SharedPreferences: when, which
/// file, and either what it holds or why it failed.
class BackupVerification {
  const BackupVerification({
    required this.at,
    this.fileName,
    this.workouts = 0,
    this.sets = 0,
    this.weightEntries = 0,
    this.failure,
  });

  final DateTime at;
  final String? fileName;
  final int workouts;
  final int sets;
  final int weightEntries;

  /// Null when the backup passed.
  final BackupFailure? failure;

  bool get ok => failure == null;

  Map<String, Object?> toJson() => {
    'at': at.toIso8601String(),
    'fileName': fileName,
    'workouts': workouts,
    'sets': sets,
    'weightEntries': weightEntries,
    'ok': ok,
    'problem': failure?.problem.name,
    'detail': failure?.detail,
  };

  /// Null for a record that can't be read: nothing is known then, which
  /// must never show as a pass.
  static BackupVerification? fromJson(Object? json) {
    if (json is! Map) return null;
    final at = DateTime.tryParse('${json['at']}');
    final ok = json['ok'];
    final problem = BackupProblem.values.asNameMap()[json['problem']];
    if (at == null || ok is! bool || ok != (problem == null)) return null;
    String? text(String key) =>
        json[key] is String ? json[key] as String : null;
    int count(String key) => json[key] is int ? json[key] as int : 0;
    return BackupVerification(
      at: at,
      fileName: text('fileName'),
      workouts: count('workouts'),
      sets: count('sets'),
      weightEntries: count('weightEntries'),
      failure: problem == null
          ? null
          : BackupFailure(
              problem,
              fileName: text('fileName'),
              detail: text('detail'),
            ),
    );
  }
}
