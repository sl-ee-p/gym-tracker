import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// What [BackupInspector.inspect] can find in a backup (roadmap P2-M5).
enum BackupIssueKind {
  /// A table every export of that schema version writes isn't there.
  missingTable,

  /// `"integrity"` counted another number of rows when the file was written.
  countMismatch,

  /// A row that isn't an object, or lacks a value its table needs, or holds
  /// one of the wrong type.
  invalidRow,

  /// Two rows of one table with the same id, or the same values in one of
  /// its [BackupInspector.uniqueKeys].
  duplicateRow,

  /// `"integrity"` itself isn't in the expected shape.
  invalidIntegrity,

  /// Sets whose exercise isn't in the file. Real in a backup from before
  /// v16, when exercises were hard-deleted; the restore repairs them
  /// (`ExerciseRepository.repairOrphanedSets`).
  setWithoutExercise,

  /// Any other row that points at a row the file doesn't have.
  danglingReference,

  /// The tables aren't the ones the checksum was taken on: edited by hand,
  /// or a value corrupted without breaking the JSON.
  checksumMismatch;

  /// A warning is shown and the restore can go ahead; anything else blocks
  /// it. References only warn: old versions of the app left dangling rows
  /// behind, and refusing their backups would lose everything else.
  bool get isWarning =>
      this == setWithoutExercise ||
      this == danglingReference ||
      this == checksumMismatch;
}

/// One kind of problem in one table: how many rows, and for
/// [BackupIssueKind.countMismatch] how many there should be.
class BackupIssue {
  const BackupIssue(this.kind, {this.table, this.count = 1, this.expected});

  final BackupIssueKind kind;
  final String? table;
  final int count;
  final int? expected;

  @override
  String toString() =>
      '${kind.name}${table == null ? '' : ' in $table'}: $count'
      '${expected == null ? '' : ' of $expected'}';
}

class BackupInspection {
  const BackupInspection(this.issues);

  final List<BackupIssue> issues;

  List<BackupIssue> get errors => [
    for (final issue in issues)
      if (!issue.kind.isWarning) issue,
  ];

  List<BackupIssue> get warnings => [
    for (final issue in issues)
      if (issue.kind.isWarning) issue,
  ];
}

/// How a column's values must look in the JSON.
class BackupColumn {
  const BackupColumn(
    this.type, {
    this.nullable = false,
    this.optional = false,
    this.isDate = false,
  });

  /// SQLite's name for it: INTEGER, REAL or TEXT.
  final String type;

  /// The value may be null (and so may be left out).
  final bool nullable;

  /// The column has a default, so a row may leave it out: every column
  /// added by a migration is nullable or one of these.
  final bool optional;

  /// The app parses it as a date. One it can't parse would stop a whole
  /// screen from loading once restored.
  final bool isDate;

  bool accepts(Object? value) => switch (value) {
    null => nullable,
    // A number too big for a double decodes as infinity.
    final num n =>
      n.isFinite &&
          (type == 'REAL' || (type == 'INTEGER' && n == n.truncate())),
    final String text =>
      type == 'TEXT' && (!isDate || DateTime.tryParse(text) != null),
    _ => false,
  };
}

/// Checks a decoded JSON export without a database (pure Dart), so an
/// incomplete or damaged file is refused before anything is replaced, and
/// writes the `"integrity"` block those checks compare with.
///
/// Expects what `DatabaseHelper.validateBackup` accepts: a schema version
/// this build knows and a map of tables.
class BackupInspector {
  const BackupInspector._();

  static const _id = BackupColumn('INTEGER');
  static const _int = BackupColumn('INTEGER');
  static const _intOrNull = BackupColumn('INTEGER', nullable: true);
  static const _intDefault = BackupColumn('INTEGER', optional: true);
  static const _real = BackupColumn('REAL');
  static const _realOrNull = BackupColumn('REAL', nullable: true);
  static const _realDefault = BackupColumn('REAL', optional: true);
  static const _text = BackupColumn('TEXT');
  static const _textOrNull = BackupColumn('TEXT', nullable: true);
  static const _textDefault = BackupColumn('TEXT', optional: true);
  static const _date = BackupColumn('TEXT', isDate: true);
  static const _dateOrNull = BackupColumn('TEXT', nullable: true, isDate: true);

  /// The first schema version whose exports are known to hold each table.
  /// Templates (v2) and groups (v7) count from v8, the oldest export code
  /// after v1 still in the repo: a v2–v7 file may be complete without them.
  static const Map<String, int> tableSince = {
    'user_profiles': 1,
    'exercise_categories': 1,
    'exercises': 1,
    'workout_sessions': 1,
    'exercise_sets': 1,
    'weight_entries': 1,
    'workout_templates': 8,
    'workout_exercise_groups': 8,
    'body_measurements': 8,
    'coach_feedback': 10,
    'readiness': 12,
    'daily_habits': 18,
    'foods': 18,
    'food_entries': 18,
    'habit_definitions': 19,
    'habit_logs': 19,
    'meal_templates': 19,
    'meal_template_items': 19,
  };

  /// The current schema's columns, held to the real one by
  /// test/services/backup_inspector_test.dart.
  static const Map<String, Map<String, BackupColumn>> columns = {
    'user_profiles': {
      'id': _id,
      'name': _text,
      'createdDate': _date,
      'currentWeight': _realOrNull,
      'weightUnit': _textDefault,
      'themeMode': _textDefault,
      'defaultBarWeightKg': _realDefault,
      'accentColorLight': _intOrNull,
      'accentColorDark': _intOrNull,
      'highlightColorLight': _intOrNull,
      'highlightColorDark': _intOrNull,
      'weeklyWorkoutGoal': _intDefault,
      'homeLayout': _textOrNull,
      'autoBackupEnabled': _intDefault,
      'lastBackupAt': _dateOrNull,
      'progressDateRange': _textOrNull,
      'lastProgressExerciseId': _intOrNull,
      'restTimerSeconds': _intOrNull,
      'partialRepsEnabled': _intDefault,
      'rpeEnabled': _intDefault,
      'targetWeight': _realOrNull,
      'targetWeightStart': _realOrNull,
      'workoutReminderDays': _textOrNull,
      'workoutReminderMinutes': _intDefault,
      'weighInReminderDays': _textOrNull,
      'weighInReminderMinutes': _intDefault,
      'notificationSoundEnabled': _intDefault,
      'coachEnabled': _intDefault,
      'languageCode': _textOrNull,
      'readinessPrompt': _intDefault,
      'coachGoal': _textDefault,
      'templateRotation': _intDefault,
      'sex': _textOrNull,
      'birthYear': _intOrNull,
      'heightCm': _realOrNull,
      'bodyGoal': _textOrNull,
      'trainingDays': _intOrNull,
      'equipment': _textOrNull,
      'priorityMuscles': _textOrNull,
      'bodyLight': _textOrNull,
      'kcalGoal': _intOrNull,
      'proteinGoal': _intOrNull,
      'fatGoal': _intOrNull,
      'waterUnit': _textOrNull,
      'waterGlassMl': _realOrNull,
      'waterTrainingExtra': _intDefault,
      'hideCalories': _intDefault,
      'hideDayScore': _intDefault,
      'macroCycling': _intDefault,
      'adaptiveTdee': _intDefault,
      'habitReminderDays': _textOrNull,
      'habitReminderMinutes': _intDefault,
    },
    'exercise_categories': {
      'id': _id,
      'name': _text,
      'description': _textOrNull,
      'colorValue': _int,
    },
    'exercises': {
      'id': _id,
      'name': _text,
      'categoryId': _int,
      'instructions': _textOrNull,
      'muscleGroups': _textOrNull,
      'isWeightBased': _intDefault,
      'isTimeBased': _intDefault,
      'isRepsBased': _intDefault,
      'isFavorite': _intDefault,
      'usesPlateCalculator': _intDefault,
      'barWeightKg': _realOrNull,
      'repsBothSides': _intDefault,
      'archivedAt': _textOrNull,
      'loadType': _textDefault,
      'restSeconds': _intOrNull,
      'repMin': _intOrNull,
      'repMax': _intOrNull,
      'targetRpe': _realOrNull,
    },
    'workout_sessions': {
      'id': _id,
      'date': _date,
      'name': _textOrNull,
      'categoryId': _intOrNull,
      'notes': _textOrNull,
      'duration': _intOrNull,
      'isCompleted': _intDefault,
      'templateId': _intOrNull,
    },
    'exercise_sets': {
      'id': _id,
      'workoutSessionId': _int,
      'exerciseId': _int,
      'setNumber': _int,
      'weight': _realOrNull,
      'reps': _intOrNull,
      'duration': _intOrNull,
      'notes': _textOrNull,
      'timestamp': _date,
      'isWarmup': _intDefault,
      'continuesSet': _intDefault,
      'isPersonalRecord': _intDefault,
      'partialReps': _intOrNull,
      'rpe': _realOrNull,
    },
    'weight_entries': {
      'id': _id,
      'weight': _real,
      'date': _date,
      'notes': _textOrNull,
    },
    'workout_templates': {
      'id': _id,
      'name': _text,
      'categoryId': _intOrNull,
      'notes': _textOrNull,
      'exerciseIds': _textOrNull,
      'createdDate': _date,
      'exerciseGroupIds': _textOrNull,
      'setCounts': _textOrNull,
      'sortOrder': _intOrNull,
    },
    'workout_exercise_groups': {
      'id': _id,
      'workoutSessionId': _int,
      'exerciseId': _int,
      'groupId': _int,
      'groupOrder': _int,
    },
    'body_measurements': {
      'id': _id,
      'type': _text,
      'value': _real,
      'date': _date,
      'notes': _textOrNull,
    },
    'coach_feedback': {
      'id': _id,
      'workoutSessionId': _int,
      'exerciseId': _int,
      'date': _date,
      'action': _text,
      'weightKg': _real,
      'repsMin': _int,
      'repsMax': _int,
      'rating': _int,
    },
    'readiness': {
      'id': _id,
      'workoutSessionId': _int,
      'date': _date,
      'sleep': _int,
      'soreness': _int,
      'energy': _int,
      'score': _int,
    },
    'daily_habits': {
      'id': _id,
      'day': _date,
      'water': _realOrNull,
      'sleep': _realOrNull,
      'steps': _realOrNull,
      'energy': _intOrNull,
    },
    'foods': {
      'id': _id,
      'name': _text,
      'perPortion': _intDefault,
      'kcal': _real,
      'protein': _real,
      'carbs': _real,
      'fat': _real,
      'fiber': _realDefault,
    },
    'food_entries': {
      'id': _id,
      'day': _date,
      'catalogKey': _textOrNull,
      'foodId': _intOrNull,
      'name': _text,
      'amount': _realOrNull,
      'perPortion': _intDefault,
      'kcal': _real,
      'protein': _real,
      'carbs': _real,
      'fat': _real,
      'fiber': _realDefault,
      'mealSlot': _textOrNull,
    },
    'habit_definitions': {
      'id': _id,
      'key': _textOrNull,
      'name': _text,
      'icon': _textOrNull,
      'kind': _text,
      'unit': _textOrNull,
      'target': _real,
      'step': _realDefault,
      'weeklyTarget': _intDefault,
      'cue': _textOrNull,
      'pinned': _intDefault,
      'sortOrder': _intDefault,
      'archivedAt': _dateOrNull,
    },
    'habit_logs': {
      'id': _id,
      'day': _date,
      'habitId': _int,
      'value': _real,
    },
    'meal_templates': {'id': _id, 'name': _text, 'sortOrder': _intDefault},
    'meal_template_items': {
      'id': _id,
      'templateId': _int,
      'catalogKey': _textOrNull,
      'foodId': _intOrNull,
      'name': _text,
      'amount': _realOrNull,
      'perPortion': _intDefault,
      'kcal': _real,
      'protein': _real,
      'carbs': _real,
      'fat': _real,
      'fiber': _realDefault,
      'sortOrder': _intDefault,
    },
  };

  /// The columns the schema keeps unique besides `id`: a second row with the
  /// same values can't be inserted.
  static const Map<String, List<String>> uniqueKeys = {
    'exercise_categories': ['name'],
    'workout_exercise_groups': ['workoutSessionId', 'exerciseId'],
    'coach_feedback': ['workoutSessionId', 'exerciseId'],
    'readiness': ['workoutSessionId'],
    'daily_habits': ['day'],
    'habit_definitions': ['key'],
    'habit_logs': ['day', 'habitId'],
  };

  /// The `"integrity"` block of an export of [tables]: what wrote it, how
  /// many rows each table has, and a checksum. [commit] is empty in a build
  /// that wasn't stamped with one.
  static Map<String, dynamic> integrityOf(
    Map<String, dynamic> tables, {
    required String appVersion,
    required String commit,
  }) => {
    'appVersion': appVersion,
    'commit': commit.isEmpty ? 'dev' : commit,
    'counts': {
      for (final entry in tables.entries)
        entry.key: (entry.value as List).length,
    },
    'tablesSha256': tablesSha256(tables),
  };

  /// SHA-256 of [tables] as compact JSON with sorted keys, so neither the
  /// indentation nor the order of the columns matters. Rows keep their
  /// order.
  ///
  /// Row by row: five years as one text, on top of a sorted copy of every
  /// row, took over 100 MB.
  static String tablesSha256(Map<String, dynamic> tables) {
    final digest = _DigestSink();
    final hash = sha256.startChunkedConversion(digest);
    final encoder = JsonUtf8Encoder();
    final pending = BytesBuilder(copy: false);
    void add(List<int> bytes) {
      pending.add(bytes);
      if (pending.length > 1 << 16) hash.add(pending.takeBytes());
    }

    void text(String text) => add(utf8.encode(text));
    var separator = '{';
    for (final table in tables.keys.toList()..sort()) {
      text('$separator${jsonEncode(table)}:');
      separator = ',';
      final rows = tables[table];
      if (rows is! List || rows.isEmpty) {
        add(encoder.convert(_sorted(rows)));
        continue;
      }
      for (final (i, row) in rows.indexed) {
        text(i == 0 ? '[' : ',');
        add(encoder.convert(_sorted(row)));
      }
      text(']');
    }
    text(tables.isEmpty ? '{}' : '}');
    hash
      ..add(pending.takeBytes())
      ..close();
    return digest.value.toString();
  }

  static Object? _sorted(Object? value) => switch (value) {
    final Map<dynamic, dynamic> map => {
      for (final key in map.keys.cast<String>().toList()..sort())
        key: _sorted(map[key]),
    },
    final List<dynamic> list => [for (final item in list) _sorted(item)],
    _ => value,
  };

  /// Without [checksum], the one in `"integrity"` isn't compared.
  static BackupInspection inspect(
    Map<String, dynamic> backup, {
    bool checksum = true,
  }) {
    final version = backup['schemaVersion'] as int;
    final tables = backup['tables'] as Map<String, dynamic>;
    final issues = <BackupIssue>[];

    for (final MapEntry(key: table, value: since) in tableSince.entries) {
      if (tables[table] == null && version >= since) {
        issues.add(BackupIssue(BackupIssueKind.missingTable, table: table));
      }
    }

    _checkIntegrity(backup, tables, issues, compareChecksum: checksum);

    final ids = <String, Set<int>>{};
    for (final table in columns.keys) {
      if (tables[table] != null) {
        ids[table] = _checkRows(table, tables[table], issues);
      }
    }

    // The references are read from rows known to be well formed.
    if (issues.every((issue) => issue.kind.isWarning)) {
      _checkReferences(tables, ids, issues);
    }
    return BackupInspection(issues);
  }

  /// Files from before 1.15.0 have no `"integrity"`: nothing to compare.
  static void _checkIntegrity(
    Map<String, dynamic> backup,
    Map<String, dynamic> tables,
    List<BackupIssue> issues, {
    required bool compareChecksum,
  }) {
    if (!backup.containsKey('integrity')) return;
    final integrity = backup['integrity'];
    final counts = integrity is Map ? integrity['counts'] : null;
    if (integrity is! Map ||
        counts is! Map ||
        counts.values.any((count) => count is! int)) {
      issues.add(const BackupIssue(BackupIssueKind.invalidIntegrity));
      return;
    }
    var complete = true;
    for (final MapEntry(key: table, value: expected) in counts.entries) {
      final rows = tables[table];
      final found = rows is List ? rows.length : 0;
      if (rows is List && found == expected) continue;
      complete = false;
      // A missing table is reported once, as missing.
      if (issues.any((issue) => issue.table == table)) continue;
      issues.add(
        BackupIssue(
          BackupIssueKind.countMismatch,
          table: table as String,
          count: found,
          expected: expected as int,
        ),
      );
    }
    final checksum = integrity['tablesSha256'];
    if (compareChecksum &&
        complete &&
        checksum != null &&
        checksum != tablesSha256(tables)) {
      issues.add(const BackupIssue(BackupIssueKind.checksumMismatch));
    }
  }

  /// Checks one table's rows and returns their ids.
  static Set<int> _checkRows(
    String table,
    Object? rows,
    List<BackupIssue> issues,
  ) {
    final ids = <int>{};
    if (rows is! List) {
      issues.add(BackupIssue(BackupIssueKind.invalidRow, table: table));
      return ids;
    }
    final spec = columns[table]!;
    final uniqueKey = uniqueKeys[table];
    final keys = <String>{};
    var invalid = 0;
    var duplicates = 0;
    for (final row in rows) {
      if (row is! Map || !_isValid(row, spec)) {
        invalid++;
        continue;
      }
      final newId = ids.add((row['id'] as num).toInt());
      // SQLite lets any number of rows have no key: a habit of one's own.
      final newKey =
          uniqueKey == null ||
          uniqueKey.any((column) => row[column] == null) ||
          keys.add(jsonEncode([for (final column in uniqueKey) row[column]]));
      if (!newId || !newKey) duplicates++;
    }
    if (invalid > 0) {
      issues.add(
        BackupIssue(BackupIssueKind.invalidRow, table: table, count: invalid),
      );
    }
    if (duplicates > 0) {
      issues.add(
        BackupIssue(
          BackupIssueKind.duplicateRow,
          table: table,
          count: duplicates,
        ),
      );
    }
    return ids;
  }

  static bool _isValid(
    Map<dynamic, dynamic> row,
    Map<String, BackupColumn> spec,
  ) {
    for (final MapEntry(key: name, value: column) in spec.entries) {
      if (!row.containsKey(name)) {
        if (column.nullable || column.optional) continue;
        return false;
      }
      if (!column.accepts(row[name])) return false;
    }
    return true;
  }

  /// The same references as `DatabaseConsistency.check`, which needs an
  /// open database.
  static void _checkReferences(
    Map<String, dynamic> tables,
    Map<String, Set<int>> ids,
    List<BackupIssue> issues,
  ) {
    final workouts = ids['workout_sessions'] ?? const <int>{};
    final exercises = ids['exercises'] ?? const <int>{};
    List<Map<dynamic, dynamic>> rowsOf(String table) =>
        ((tables[table] as List?) ?? const []).cast<Map<dynamic, dynamic>>();
    bool dangling(Map<dynamic, dynamic> row, String column, Set<int> targets) =>
        !targets.contains((row[column] as num).toInt());

    void add(BackupIssueKind kind, String table, int count) {
      if (count > 0) issues.add(BackupIssue(kind, table: table, count: count));
    }

    final sets = rowsOf('exercise_sets');
    add(
      BackupIssueKind.setWithoutExercise,
      'exercise_sets',
      sets.where((row) => dangling(row, 'exerciseId', exercises)).length,
    );
    add(
      BackupIssueKind.danglingReference,
      'exercise_sets',
      sets.where((row) => dangling(row, 'workoutSessionId', workouts)).length,
    );
    for (final table in const ['workout_exercise_groups', 'coach_feedback']) {
      add(
        BackupIssueKind.danglingReference,
        table,
        rowsOf(table)
            .where(
              (row) =>
                  dangling(row, 'workoutSessionId', workouts) ||
                  dangling(row, 'exerciseId', exercises),
            )
            .length,
      );
    }
    add(
      BackupIssueKind.danglingReference,
      'readiness',
      rowsOf('readiness')
          .where((row) => dangling(row, 'workoutSessionId', workouts))
          .length,
    );
    for (final (table, column, target) in const [
      ('habit_logs', 'habitId', 'habit_definitions'),
      ('meal_template_items', 'templateId', 'meal_templates'),
    ]) {
      add(
        BackupIssueKind.danglingReference,
        table,
        rowsOf(table)
            .where((row) => dangling(row, column, ids[target] ?? const {}))
            .length,
      );
    }
    // Templates store their exercises as comma-joined ids (WorkoutTemplate).
    add(
      BackupIssueKind.danglingReference,
      'workout_templates',
      rowsOf('workout_templates')
          .where(
            (row) => (row['exerciseIds'] as String? ?? '')
                .split(',')
                .where((id) => id.trim().isNotEmpty)
                .any((id) => !exercises.contains(int.tryParse(id.trim()))),
          )
          .length,
    );
  }
}

/// Keeps the one digest a chunked hash ends with.
class _DigestSink implements Sink<Digest> {
  late final Digest value;

  @override
  void add(Digest digest) => value = digest;

  @override
  void close() {}
}
