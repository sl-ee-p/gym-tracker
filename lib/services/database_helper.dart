import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/exercise_category.dart';
import '../metrics/metrics.dart';
import '../models/exercise.dart';
import 'backup_inspector.dart';
import 'db_snapshots.dart';

/// The database couldn't be opened, almost always because a schema upgrade
/// threw. The file was put back as it was before the upgrade, so no data is
/// lost; the app shows its safe-mode screen instead of starting.
class DatabaseOpenFailure implements Exception {
  const DatabaseOpenFailure(this.error, {required this.path, this.snapshot});

  final Object error;

  /// The database file, as it was before the failed upgrade.
  final String path;

  /// The pre-upgrade snapshot, when an upgrade was due.
  final String? snapshot;

  @override
  String toString() => 'DatabaseOpenFailure: $error';
}

/// Why a backup can't be restored. A [FormatException], so callers that
/// only want a message still work; screens map [code] to the app's
/// language (`backupErrorText`), since this layer has no context.
class BackupValidationError extends FormatException {
  const BackupValidationError(this.code, super.message,
      {this.found, this.known, this.issues = const []});

  final BackupErrorCode code;

  /// For [BackupErrorCode.newerVersion]: the file's schema and this build's.
  final int? found;
  final int? known;

  /// For [BackupErrorCode.damaged]: what [BackupInspector] found, if it ran.
  final List<BackupIssue> issues;
}

enum BackupErrorCode {
  notJson,

  /// Not valid JSON either, but it starts as a PlateLog backup.
  truncated,
  notBackup,
  noVersion,
  newerVersion,
  noTables,
  damaged,

  /// An encrypted file from a newer version of the app.
  sealedNewer,

  /// An encrypted file whose start can't be read, or that this phone's own key
  /// doesn't open any more.
  sealedDamaged,

  /// An encrypted archive of body photos.
  photos,
}

/// What a backup file holds, for the restore confirmation.
class BackupSummary {
  const BackupSummary({
    required this.exportedAt,
    required this.schemaVersion,
    required this.workouts,
    required this.sets,
    required this.weightEntries,
    required this.measurements,
    required this.foodEntries,
    required this.habitDays,
  });

  final DateTime? exportedAt;
  final int schemaVersion;
  final int workouts;
  final int sets;
  final int weightEntries;
  final int measurements;
  final int foodEntries;

  /// Days with any habit logged.
  final int habitDays;
}

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  /// The first open while it runs, so two callers at startup share it
  /// instead of both running the upgrade check on one file.
  static Future<Database>? _opening;

  /// Single source of truth for the schema version. Bump this — and only
  /// this — every time a migration is added below.
  ///
  /// Checklist for adding the Nth migration:
  ///  1. Bump [_databaseVersion] from N-1 to N.
  ///  2. Edit [_createTables]: bake the new column into its table's
  ///     `CREATE TABLE`, or append a new `CREATE TABLE`/`CREATE INDEX`
  ///     block — so a fresh install gets the full schema in one shot.
  ///     Never touch a table's DDL that isn't changing.
  ///  3. Add a new `Future<void> _upgradeToVN(Database db) async {...}`
  ///     containing only the delta (`ALTER TABLE ... ADD COLUMN`, or the
  ///     identical new `CREATE TABLE`/`CREATE INDEX` text used in step 2).
  ///     Never edit a previously-shipped `_upgradeToVN` function.
  ///  4. In [_onUpgrade], append `if (oldVersion < N) { await
  ///     _upgradeToVN(db); }` as a new `if`, not `else if`, below the
  ///     existing ones — a device several versions behind must run every
  ///     intermediate step, in order.
  ///  5. Update any affected model's toMap()/fromMap() and the relevant
  ///     repository.
  ///  6. Add a migration test in test/database_migration_test.dart that
  ///     freezes the *previous* version's schema as literal SQL, seeds
  ///     sample rows, runs the upgrade, and asserts old rows survive and
  ///     the new schema is present. Keep earlier migration tests
  ///     unmodified and passing.
  ///  7. Bump pubspec.yaml's version build number.
  ///  8. Manually smoke-test upgrading a real pre-change install before
  ///     shipping.
  static const int _databaseVersion = 21;

  /// The schema version this build writes and understands. Exposed for the
  /// backup importer, which refuses files from a newer build.
  static int get schemaVersion => _databaseVersion;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final opening = _opening ??= _initDatabase();
    try {
      return _database = await opening;
    } finally {
      if (identical(_opening, opening)) _opening = null;
    }
  }

  Future<Database> _initDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'gym_tracker.db');
    return openWithSafetyNet(path);
  }

  /// Opens [path] like [openDatabaseAt], but first copies the database
  /// aside when a schema upgrade is due ([DbSnapshots]). If opening throws,
  /// the copy is put back and a [DatabaseOpenFailure] is thrown, so a broken
  /// migration can never leave a half-upgraded file behind. [version] is
  /// for tests only.
  Future<Database> openWithSafetyNet(String path, {int? version}) async {
    final target = version ?? _databaseVersion;
    // Left behind if the app was killed during a trial restore.
    await _cleanLeftoverTrials(path);
    String? snapshot;
    try {
      final leftover = File('$path$_swapSuffix');
      if (await leftover.exists()) await leftover.delete();
      if (await File(path).exists()) {
        // Read-write, with no version, so nothing is created or upgraded.
        // A process Android killed can leave its last commits in -wal, and
        // a copy of the main file alone would miss them (roadmap N1): the
        // snapshot goes through SQLite, and closing this connection
        // checkpoints the WAL into the main file.
        final probe = await openDatabase(path, singleInstance: false);
        try {
          final current = await probe.getVersion();
          if (current > 0 && current < target) {
            snapshot = (await DbSnapshots.ofOpenDatabase(
              probe,
              'upgrade-v$current',
            )).path;
          }
        } finally {
          await probe.close();
        }
      }
    } catch (e) {
      // Unreadable, or no room for the copy: don't upgrade without one.
      throw DatabaseOpenFailure(e, path: path);
    }
    try {
      return await openDatabaseAt(path, version: version);
    } catch (e) {
      debugPrint('Opening the database failed: $e');
      if (snapshot != null) {
        try {
          await _swapIn(File(snapshot), path);
        } catch (putBack) {
          debugPrint('Putting the pre-upgrade copy back failed: $putBack');
        }
      }
      throw DatabaseOpenFailure(e, path: path, snapshot: snapshot);
    }
  }

  /// Swaps the database file for [source] (a [DbSnapshots] copy) and
  /// reopens it, upgrading it if it is older. The caller reloads the
  /// providers, as after a restore.
  Future<void> replaceWithFile(File source) async {
    final db = await database;
    final path = db.path;
    // Whoever asks for the database meanwhile waits for the new one. Opening
    // it themselves would delete the copy being swapped in as a leftover.
    final reopened = Completer<Database>();
    reopened.future.ignore();
    _opening = reopened.future;
    _database = null;
    try {
      await db.close();
      await _swapIn(source, path);
    } catch (_) {
      // The old file is still there: the app keeps a database either way,
      // and the swap's error is the one to report.
      try {
        await _reopen(path, reopened);
      } catch (e) {
        debugPrint('Reopening the database after a failed swap failed: $e');
      }
      rethrow;
    }
    await _reopen(path, reopened);
  }

  Future<void> _reopen(String path, Completer<Database> reopened) async {
    try {
      final db = await openWithSafetyNet(path);
      _database = db;
      reopened.complete(db);
    } catch (e, stack) {
      reopened.completeError(e, stack);
      rethrow;
    } finally {
      if (identical(_opening, reopened.future)) _opening = null;
    }
  }

  /// The files SQLite keeps for the database at [path] that exist now,
  /// main file first: commits not checkpointed yet live in `-wal`, and a
  /// copy of the database needs them all (roadmap N3).
  static Future<List<File>> databaseFiles(String path) async => [
    for (final suffix in const ['', '-wal', '-shm'])
      if (await File('$path$suffix').exists()) File('$path$suffix'),
  ];

  static const _swapSuffix = '.replacing';
  static const _trialSuffix = '.trial';
  static int _trialSeq = 0;

  static Future<void> _cleanLeftoverTrials(String dbPath) async {
    final prefix = '${File(dbPath).uri.pathSegments.last}$_trialSuffix';
    final parent = File(dbPath).parent;
    if (!await parent.exists()) return;
    await for (final entity in parent.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (name == prefix || name.startsWith('$prefix.')) {
        await _deleteTrial(entity.path);
      }
    }
  }

  /// Runs [action] on a new database at the current schema, in a file of its
  /// own that is deleted afterwards (roadmap P2-M7). The app's database is
  /// only asked for its path, so [action] must pass the one it is given to
  /// everything it calls.
  Future<T> withTrialDatabase<T>(Future<T> Function(Database trial) action) async {
    final dbPath = (await database).path;
    await _cleanLeftoverTrials(dbPath);
    final path = '$dbPath$_trialSuffix.${++_trialSeq}';
    await deleteDatabase(path);
    try {
      final trial = await openDatabaseAt(path);
      try {
        return await action(trial);
      } finally {
        await trial.close();
      }
    } finally {
      await _deleteTrial(path);
    }
  }

  /// Best effort: the next trial, or the next start, tries again.
  static Future<void> _deleteTrial(String path) async {
    try {
      await deleteDatabase(path);
    } catch (e) {
      debugPrint('Could not delete the trial database: $e');
    }
  }

  /// Replaces the closed database at [path] with a copy of [source], so
  /// that a kill at any point leaves either the old file or the new one,
  /// never a partial copy (roadmap N2): the copy goes to a sibling file and
  /// reaches the disk first, then a rename (atomic on one filesystem) swaps
  /// it in.
  static Future<void> _swapIn(File source, String path) async {
    final temp = File('$path$_swapSuffix');
    try {
      await source.copy(temp.path);
      final raf = await temp.open(mode: FileMode.append);
      try {
        await raf.flush();
      } finally {
        await raf.close();
      }
      await replaceFaultForTesting?.call();
    } catch (_) {
      if (await temp.exists()) await temp.delete();
      rethrow;
    }
    // A -wal or -shm left from the old file would be replayed against the
    // new one.
    for (final suffix in const ['-wal', '-shm', '-journal']) {
      final file = File('$path$suffix');
      if (await file.exists()) await file.delete();
    }
    await temp.rename(path);
  }

  /// A consistent copy of the open database, before a restore or a clear.
  Future<File> snapshot(String reason) async =>
      DbSnapshots.ofOpenDatabase(await database, reason);

  /// Runs after a database swap's copy, before the rename, so a test can
  /// stand in for a kill there.
  @visibleForTesting
  static Future<void> Function()? replaceFaultForTesting;

  /// Runs at the end of every upgrade, inside its transaction, so a test can
  /// make one fail after it has changed something.
  @visibleForTesting
  static Future<void> Function(Database db)? upgradeFaultForTesting;

  /// Opens (creating or upgrading as needed) the production schema at an
  /// arbitrary path, using the exact same callbacks the app uses.
  /// Exposed (not `_`-private) only so migration tests can point the real
  /// schema logic at a fixture file. Not for use by app code.
  @visibleForTesting
  Future<Database> openDatabaseAt(String path, {int? version}) {
    return openDatabase(
      path,
      version: version ?? _databaseVersion,
      onCreate: _createTables,
      onUpgrade: _onUpgrade,
      onDowngrade: _onDowngrade,
      onOpen: (db) async {
        await db.transaction((txn) async {
          await _seedDefaultData(txn);
          await repairExerciseCategories(txn);
        });
      },
    );
  }

  /// Points the singleton at [db] so repository tests can run against a temp
  /// file opened by [openDatabaseAt]. Pass null to forget it. Same rationale
  /// as [openDatabaseAt]: not for use by app code.
  @visibleForTesting
  static void setDatabaseForTesting(Database? db) {
    _database = db;
    _opening = null;
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Intentionally `if`, not `else if` — see the checklist above. All
    // statements here run inside the single transaction sqflite already
    // opens for this callback; do not wrap them in db.transaction().
    if (oldVersion < 2) {
      await _upgradeToV2(db);
    }
    if (oldVersion < 3) {
      await _upgradeToV3(db);
    }
    if (oldVersion < 4) {
      await _upgradeToV4(db);
    }
    if (oldVersion < 5) {
      await _upgradeToV5(db);
    }
    if (oldVersion < 6) {
      await _upgradeToV6(db);
    }
    if (oldVersion < 7) {
      await _upgradeToV7(db);
    }
    if (oldVersion < 8) {
      await _upgradeToV8(db);
    }
    if (oldVersion < 9) {
      await _upgradeToV9(db);
    }
    if (oldVersion < 10) {
      await _upgradeToV10(db);
    }
    if (oldVersion < 11) {
      await _upgradeToV11(db);
    }
    if (oldVersion < 12) {
      await _upgradeToV12(db);
    }
    if (oldVersion < 13) {
      await _upgradeToV13(db);
    }
    if (oldVersion < 14) {
      await _upgradeToV14(db);
    }
    if (oldVersion < 15) {
      await _upgradeToV15(db);
    }
    if (oldVersion < 16) {
      await _upgradeToV16(db);
    }
    if (oldVersion < 17) {
      await _upgradeToV17(db);
    }
    if (oldVersion < 18) {
      await _upgradeToV18(db);
    }
    if (oldVersion < 19) {
      await _upgradeToV19(db);
    }
    if (oldVersion < 20) {
      await _upgradeToV20(db);
    }
    if (oldVersion < 21) {
      await _upgradeToV21(db);
    }
    await upgradeFaultForTesting?.call(db);
  }

  /// Plan 15: a set that completes the one before it. Every set logged until
  /// now is one of its own.
  Future<void> _upgradeToV21(Database db) async {
    await db.execute(
      'ALTER TABLE exercise_sets ADD COLUMN '
      'continuesSet INTEGER NOT NULL DEFAULT 0',
    );
  }

  /// Plan 13, G1: the lifter's own rest, rep range and effort for an
  /// exercise. All empty, so nothing changes until the lifter sets one.
  Future<void> _upgradeToV20(Database db) async {
    for (final column in const [
      'restSeconds INTEGER',
      'repMin INTEGER',
      'repMax INTEGER',
      'targetRpe REAL',
    ]) {
      await db.execute('ALTER TABLE exercises ADD COLUMN $column');
    }
  }

  /// Plan 11: habits with targets of one's own and habits of one's own,
  /// fibre, the meals of a day and saved meals. Everything has a default, and
  /// a habit without a row is as it was: nothing changes until the lifter
  /// changes it.
  Future<void> _upgradeToV19(Database db) async {
    for (final column in const [
      'waterUnit TEXT',
      'waterGlassMl REAL',
      'waterTrainingExtra INTEGER NOT NULL DEFAULT 0',
      'hideCalories INTEGER NOT NULL DEFAULT 0',
      'hideDayScore INTEGER NOT NULL DEFAULT 0',
      'macroCycling INTEGER NOT NULL DEFAULT 0',
      'adaptiveTdee INTEGER NOT NULL DEFAULT 1',
      'habitReminderDays TEXT',
      'habitReminderMinutes INTEGER NOT NULL DEFAULT 1260',
    ]) {
      await db.execute('ALTER TABLE user_profiles ADD COLUMN $column');
    }
    await db.execute('ALTER TABLE foods ADD COLUMN fiber REAL NOT NULL DEFAULT 0');
    await db.execute('ALTER TABLE food_entries ADD COLUMN fiber REAL NOT NULL DEFAULT 0');
    await db.execute('ALTER TABLE food_entries ADD COLUMN mealSlot TEXT');
    await db.execute(_habitDefinitionsTable);
    await db.execute(_habitDefinitionsIndex);
    await db.execute(_habitLogsTable);
    await db.execute(_habitLogsDayIndex);
    await db.execute(_habitLogsHabitIndex);
    await db.execute(_mealTemplatesTable);
    await db.execute(_mealTemplateItemsTable);
    await db.execute(_mealTemplateItemsIndex);
  }

  /// A habit that isn't as it comes: `key` names one of the app's own (water,
  /// sleep, steps and the optional ones), null is the lifter's. Water, sleep
  /// and steps without a row have their defaults, so a backup from before v19
  /// needs none. New in v19.
  static const String _habitDefinitionsTable = '''
      CREATE TABLE habit_definitions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        key TEXT,
        name TEXT NOT NULL,
        icon TEXT,
        kind TEXT NOT NULL,
        unit TEXT,
        target REAL NOT NULL,
        step REAL NOT NULL DEFAULT 1,
        weeklyTarget INTEGER NOT NULL DEFAULT 6,
        cue TEXT,
        pinned INTEGER NOT NULL DEFAULT 0,
        sortOrder INTEGER NOT NULL DEFAULT 0,
        archivedAt TEXT
      )
    ''';
  static const String _habitDefinitionsIndex =
      'CREATE UNIQUE INDEX idx_habit_definitions_key ON habit_definitions (key)';

  /// What was done of a habit on a local calendar day. Water, sleep and steps
  /// stay in `daily_habits`. New in v19.
  static const String _habitLogsTable = '''
      CREATE TABLE habit_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day TEXT NOT NULL,
        habitId INTEGER NOT NULL,
        value REAL NOT NULL
      )
    ''';
  static const String _habitLogsDayIndex =
      'CREATE UNIQUE INDEX idx_habit_logs_day ON habit_logs (day, habitId)';
  static const String _habitLogsHabitIndex =
      'CREATE INDEX idx_habit_logs_habit ON habit_logs (habitId, day)';

  /// A meal to log again: its foods keep the numbers they had, so deleting a
  /// food breaks none. New in v19.
  static const String _mealTemplatesTable = '''
      CREATE TABLE meal_templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        sortOrder INTEGER NOT NULL DEFAULT 0
      )
    ''';
  static const String _mealTemplateItemsTable = '''
      CREATE TABLE meal_template_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        templateId INTEGER NOT NULL,
        catalogKey TEXT,
        foodId INTEGER,
        name TEXT NOT NULL,
        amount REAL,
        perPortion INTEGER NOT NULL DEFAULT 0,
        kcal REAL NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL,
        fiber REAL NOT NULL DEFAULT 0,
        sortOrder INTEGER NOT NULL DEFAULT 0
      )
    ''';
  static const String _mealTemplateItemsIndex =
      'CREATE INDEX idx_meal_template_items_template ON meal_template_items (templateId)';

  /// Plan 9: the Body screen's profile and plan, the daily habits and the
  /// food. Every new column is nullable, so nothing is assumed about an existing lifter.
  Future<void> _upgradeToV18(Database db) async {
    for (final column in const [
      'sex TEXT',
      'birthYear INTEGER',
      'heightCm REAL',
      'bodyGoal TEXT',
      'trainingDays INTEGER',
      'equipment TEXT',
      'priorityMuscles TEXT',
      'bodyLight TEXT',
      'kcalGoal INTEGER',
      'proteinGoal INTEGER',
      'fatGoal INTEGER',
    ]) {
      await db.execute('ALTER TABLE user_profiles ADD COLUMN $column');
    }
    await db.execute(_dailyHabitsTable);
    await db.execute(_dailyHabitsIndex);
    await db.execute(_foodsTable);
    await db.execute(_foodEntriesTable);
    await db.execute(_foodEntriesIndex);
  }

  /// One row per local calendar day (`2026-12-28`): glasses of water, hours
  /// of sleep, steps, and energy from 1 to 5. New in v18.
  static const String _dailyHabitsTable = '''
      CREATE TABLE daily_habits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day TEXT NOT NULL,
        water REAL,
        sleep REAL,
        steps REAL,
        energy INTEGER
      )
    ''';
  static const String _dailyHabitsIndex =
      'CREATE UNIQUE INDEX idx_daily_habits_day ON daily_habits (day)';

  /// The foods the lifter typed in: kcal and grams in 100 g, or in one
  /// portion. New in v18. The app's own list is not here (`foodCatalog`).
  static const String _foodsTable = '''
      CREATE TABLE foods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        perPortion INTEGER NOT NULL DEFAULT 0,
        kcal REAL NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL
      )
    ''';

  /// What was eaten on each local calendar day, with the kcal and grams it
  /// came to. `catalogKey` or `foodId` says which food it was; both are null
  /// for plain numbers, and a `foodId` may outlive its food. New in v18.
  static const String _foodEntriesTable = '''
      CREATE TABLE food_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day TEXT NOT NULL,
        catalogKey TEXT,
        foodId INTEGER,
        name TEXT NOT NULL,
        amount REAL,
        perPortion INTEGER NOT NULL DEFAULT 0,
        kcal REAL NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL
      )
    ''';
  static const String _foodEntriesIndex =
      'CREATE INDEX idx_food_entries_day ON food_entries (day)';

  /// Plan 5 B1: what an exercise's logged weight means (external,
  /// bodyweight or assisted). Every existing exercise stays external and no
  /// set is reinterpreted, so a downgrade still reads the data the same way.
  Future<void> _upgradeToV17(Database db) async {
    await db.execute("ALTER TABLE exercises ADD COLUMN loadType TEXT NOT NULL DEFAULT 'external'");
  }

  /// Plan 2 S3: exercises are archived instead of deleted once they have
  /// sets. Sets already orphaned by an earlier delete get an archived
  /// exercise of their own (`Deleted exercise #<id>`), so history shows a
  /// stable name the lifter can rename or merge. Frozen copy of the repair:
  /// the live one for restores is [ExerciseRepository.repairOrphanedSets].
  Future<void> _upgradeToV16(Database db) async {
    await db.execute('ALTER TABLE exercises ADD COLUMN archivedAt TEXT');
    final orphans = await db.rawQuery(
      'SELECT DISTINCT exerciseId FROM exercise_sets '
      'WHERE exerciseId IS NOT NULL AND NOT EXISTS '
      '(SELECT 1 FROM exercises e WHERE e.id = exercise_sets.exerciseId) '
      'ORDER BY exerciseId',
    );
    if (orphans.isEmpty) return;
    final category = (await db.rawQuery(
      'SELECT MIN(id) AS id FROM exercise_categories',
    )).first['id'] as int? ?? 1;
    final now = DateTime.now().toIso8601String();
    for (final row in orphans) {
      final id = row['exerciseId'] as int;
      await db.insert('exercises', {
        'id': id,
        'name': 'Deleted exercise #$id',
        'categoryId': category,
        'archivedAt': now,
      });
    }
  }

  /// Plan 4 T3/T4: a set count per template exercise (parallel to
  /// exerciseIds, like exerciseGroupIds), the templates' own order, the
  /// template a workout was started from, and the rotation switch.
  Future<void> _upgradeToV15(Database db) async {
    await db.execute('ALTER TABLE workout_templates ADD COLUMN setCounts TEXT');
    await db.execute('ALTER TABLE workout_templates ADD COLUMN sortOrder INTEGER');
    await db.execute('ALTER TABLE workout_sessions ADD COLUMN templateId INTEGER');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN templateRotation INTEGER NOT NULL DEFAULT 0');
  }

  /// One-arm and alternating lifts logged as the total of both sides
  /// (docs/COACH.md § 15): off, so every exercise reads as before.
  Future<void> _upgradeToV14(Database db) async {
    await db.execute('ALTER TABLE exercises ADD COLUMN repsBothSides INTEGER NOT NULL DEFAULT 0');
  }

  /// The training goal (docs/COACH.md § 15). Balanced is the coach as it
  /// was, so nothing changes for an existing install until a goal is set.
  Future<void> _upgradeToV13(Database db) async {
    await db.execute("ALTER TABLE user_profiles ADD COLUMN coachGoal TEXT NOT NULL DEFAULT 'balanced'");
  }

  /// The readiness check-in (docs/COACH.md § 14): the Settings switch,
  /// off by default so nothing changes until the lifter turns it on, and
  /// the check-ins table.
  Future<void> _upgradeToV12(Database db) async {
    await db.execute('ALTER TABLE user_profiles ADD COLUMN readinessPrompt INTEGER NOT NULL DEFAULT 0');
    await db.execute(_readinessTable);
    await db.execute(_readinessIndex);
  }

  /// One check-in per workout: sleep, soreness and energy from 1 (bad) to
  /// 3 (good), and the score (-2..2) they gave. New in v12. No cascade
  /// ever fires, so deleteWorkout and clearAllData remove these rows
  /// themselves.
  static const String _readinessTable = '''
      CREATE TABLE readiness (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        workoutSessionId INTEGER NOT NULL,
        date TEXT NOT NULL,
        sleep INTEGER NOT NULL,
        soreness INTEGER NOT NULL,
        energy INTEGER NOT NULL,
        score INTEGER NOT NULL,
        FOREIGN KEY (workoutSessionId) REFERENCES workout_sessions (id) ON DELETE CASCADE
      )
    ''';
  static const String _readinessIndex =
      'CREATE UNIQUE INDEX idx_readiness_workout ON readiness (workoutSessionId)';

  /// The language setting. Null follows the system language, so nothing
  /// changes for an existing install until the user picks one.
  Future<void> _upgradeToV11(Database db) async {
    await db.execute('ALTER TABLE user_profiles ADD COLUMN languageCode TEXT');
  }

  /// The coach switch (defaulted on) and the coach's feedback table.
  Future<void> _upgradeToV10(Database db) async {
    await db.execute('ALTER TABLE user_profiles ADD COLUMN coachEnabled INTEGER NOT NULL DEFAULT 1');
    await db.execute(_coachFeedbackTable);
    await db.execute(_coachFeedbackIndex);
  }

  /// One rating per exercise per workout: how the coach's suggestion felt
  /// (-1 too hard, 0 about right, 1 too easy), with the suggestion as shown.
  /// New in v10. Like every other table here, no foreign key cascade ever
  /// fires, so deleteWorkout and clearAllData remove these rows themselves.
  static const String _coachFeedbackTable = '''
      CREATE TABLE coach_feedback (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        workoutSessionId INTEGER NOT NULL,
        exerciseId INTEGER NOT NULL,
        date TEXT NOT NULL,
        action TEXT NOT NULL,
        weightKg REAL NOT NULL,
        repsMin INTEGER NOT NULL,
        repsMax INTEGER NOT NULL,
        rating INTEGER NOT NULL,
        FOREIGN KEY (workoutSessionId) REFERENCES workout_sessions (id) ON DELETE CASCADE,
        FOREIGN KEY (exerciseId) REFERENCES exercises (id)
      )
    ''';
  static const String _coachFeedbackIndex =
      'CREATE UNIQUE INDEX idx_coach_feedback_unique ON coach_feedback (workoutSessionId, exerciseId)';

  /// The notification sound switch. Defaulted on, so nothing changes for an
  /// existing install until the user turns it off.
  Future<void> _upgradeToV9(Database db) async {
    await db.execute('ALTER TABLE user_profiles ADD COLUMN notificationSoundEnabled INTEGER NOT NULL DEFAULT 1');
  }

  Future<void> _upgradeToV2(Database db) async {
    await db.execute('ALTER TABLE exercises ADD COLUMN isFavorite INTEGER NOT NULL DEFAULT 0');
    await db.execute('ALTER TABLE exercise_sets ADD COLUMN isWarmup INTEGER NOT NULL DEFAULT 0');
    await db.execute('''
      CREATE TABLE workout_templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        categoryId INTEGER,
        notes TEXT,
        exerciseIds TEXT,
        createdDate TEXT NOT NULL,
        FOREIGN KEY (categoryId) REFERENCES exercise_categories (id)
      )
    ''');
    await db.execute('CREATE INDEX idx_workout_templates_createdDate ON workout_templates (createdDate)');
  }

  Future<void> _upgradeToV3(Database db) async {
    await db.execute("ALTER TABLE user_profiles ADD COLUMN themeMode TEXT NOT NULL DEFAULT 'system'");
  }

  Future<void> _upgradeToV4(Database db) async {
    await db.execute('ALTER TABLE exercises ADD COLUMN usesPlateCalculator INTEGER NOT NULL DEFAULT 0');
    await db.execute('ALTER TABLE exercises ADD COLUMN barWeightKg REAL');
    await db.execute('ALTER TABLE exercise_sets ADD COLUMN isPersonalRecord INTEGER NOT NULL DEFAULT 0');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN defaultBarWeightKg REAL NOT NULL DEFAULT 20.0');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN accentColorLight INTEGER');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN accentColorDark INTEGER');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN highlightColorLight INTEGER');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN highlightColorDark INTEGER');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN weeklyWorkoutGoal INTEGER NOT NULL DEFAULT 3');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN homeLayout TEXT');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN autoBackupEnabled INTEGER NOT NULL DEFAULT 1');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN lastBackupAt TEXT');

    await _backfillPersonalRecords(db);
    await _backfillPlateCalculatorFlags(db);
  }

  Future<void> _upgradeToV5(Database db) async {
    await db.execute('ALTER TABLE user_profiles ADD COLUMN progressDateRange TEXT');
  }

  Future<void> _upgradeToV6(Database db) async {
    await db.execute(
        'ALTER TABLE user_profiles ADD COLUMN lastProgressExerciseId INTEGER');
    await db.execute(
        'ALTER TABLE user_profiles ADD COLUMN restTimerSeconds INTEGER');

    await _purgeOrphanedSets(db);

    // Removing rows can only lower a running maximum, so a set that was
    // beaten only by a phantom orphan is a record after all. The backfill is
    // additive — it only ever sets the flag to 1 — and nothing that was
    // already flagged can become wrong when rows are removed, so replaying it
    // here corrects exactly the sets the orphans had masked.
    await _backfillPersonalRecords(db);
  }

  /// Adds exercise supersets/circuits: which exercises within a workout (or
  /// template) should be performed back-to-back, and in what order.
  ///
  /// Purely additive — a template's new `exerciseGroupIds` column is null on
  /// every existing row, and no `workout_exercise_groups` row exists for a
  /// workout logged before this migration, both of which already mean
  /// "every exercise is standalone" to the code that reads them. No backfill
  /// is needed or possible: grouping is a choice the user makes, not
  /// something derivable from historical data.
  Future<void> _upgradeToV7(Database db) async {
    await db.execute('ALTER TABLE workout_templates ADD COLUMN exerciseGroupIds TEXT');
    await db.execute('''
      CREATE TABLE workout_exercise_groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        workoutSessionId INTEGER NOT NULL,
        exerciseId INTEGER NOT NULL,
        groupId INTEGER NOT NULL,
        groupOrder INTEGER NOT NULL,
        FOREIGN KEY (workoutSessionId) REFERENCES workout_sessions (id),
        FOREIGN KEY (exerciseId) REFERENCES exercises (id)
      )
    ''');
    await db.execute('CREATE INDEX idx_workout_exercise_groups_workout ON workout_exercise_groups (workoutSessionId)');
    await db.execute('CREATE UNIQUE INDEX idx_workout_exercise_groups_unique ON workout_exercise_groups (workoutSessionId, exerciseId)');
  }

  /// Partial reps and RPE per set, the settings that switch their inputs on,
  /// a body-weight goal, workout/weigh-in reminders, and body measurements.
  ///
  /// Every new column is nullable or defaulted, so old rows need no backfill:
  /// null partials/RPE/goal/reminder days all already mean "not used".
  ///
  /// The one backfill is personal records: v8 changes the rule from "heavier
  /// than every earlier set" to "no earlier set matched both the weight and
  /// the reps", so every flag is recomputed under the new rule.
  Future<void> _upgradeToV8(Database db) async {
    await db.execute('ALTER TABLE exercise_sets ADD COLUMN partialReps INTEGER');
    await db.execute('ALTER TABLE exercise_sets ADD COLUMN rpe REAL');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN partialRepsEnabled INTEGER NOT NULL DEFAULT 0');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN rpeEnabled INTEGER NOT NULL DEFAULT 0');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN targetWeight REAL');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN targetWeightStart REAL');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN workoutReminderDays TEXT');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN workoutReminderMinutes INTEGER NOT NULL DEFAULT 1080');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN weighInReminderDays TEXT');
    await db.execute('ALTER TABLE user_profiles ADD COLUMN weighInReminderMinutes INTEGER NOT NULL DEFAULT 450');
    await db.execute('''
      CREATE TABLE body_measurements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        value REAL NOT NULL,
        date TEXT NOT NULL,
        notes TEXT
      )
    ''');
    await db.execute('CREATE INDEX idx_body_measurements_type_date ON body_measurements (type, date)');

    await _backfillRepPersonalRecordsV8(db);
  }

  /// Recomputes every `isPersonalRecord` flag under the v8 rep-PR rule.
  ///
  /// A frozen copy of the rule in utils/personal_records.dart, not a call to
  /// it: a shipped migration must keep doing exactly what it did, even if
  /// the live rule is later changed. Replays each exercise's non-warm-up
  /// sets that have both weight and reps, in timestamp order. A set is a
  /// record when at least one earlier set exists and none of them had both
  /// weight >= this weight and reps >= these reps. Joined to
  /// workout_sessions, like WorkoutRepository.recalculatePersonalRecords.
  Future<void> _backfillRepPersonalRecordsV8(DatabaseExecutor db) async {
    final rows = await db.rawQuery(
      'SELECT es.id, es.exerciseId, es.weight, es.reps FROM exercise_sets es '
      'INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id '
      'WHERE es.isWarmup = 0 AND es.weight IS NOT NULL AND es.reps IS NOT NULL '
      'ORDER BY es.exerciseId ASC, es.timestamp ASC, es.id ASC',
    );

    final recordIds = <int>[];
    int? currentExerciseId;
    // The earlier sets no other earlier set beats on both weight and reps.
    // Checking against these alone is equivalent to checking every earlier set.
    var frontier = <(double, int)>[];
    for (final row in rows) {
      final exerciseId = (row['exerciseId'] as num).toInt();
      if (exerciseId != currentExerciseId) {
        currentExerciseId = exerciseId;
        frontier = [];
      }
      final weight = (row['weight'] as num).toDouble();
      final reps = (row['reps'] as num).toInt();
      final matched = frontier.any((p) => p.$1 >= weight && p.$2 >= reps);
      if (frontier.isNotEmpty && !matched) {
        recordIds.add((row['id'] as num).toInt());
      }
      if (!matched) {
        frontier = [
          for (final p in frontier)
            if (!(weight >= p.$1 && reps >= p.$2)) p,
          (weight, reps),
        ];
      }
    }

    await db.rawUpdate('UPDATE exercise_sets SET isPersonalRecord = 0');
    const chunkSize = 500;
    for (var i = 0; i < recordIds.length; i += chunkSize) {
      final chunk = recordIds.sublist(
        i,
        i + chunkSize > recordIds.length ? recordIds.length : i + chunkSize,
      );
      final placeholders = List.filled(chunk.length, '?').join(',');
      await db.rawUpdate(
        'UPDATE exercise_sets SET isPersonalRecord = 1 WHERE id IN ($placeholders)',
        chunk,
      );
    }
  }

  /// Deletes `exercise_sets` rows whose workout no longer exists.
  ///
  /// [WorkoutRepository.deleteWorkout] used to delete only the
  /// `workout_sessions` row and trust the `ON DELETE CASCADE` declared on
  /// `exercise_sets.workoutSessionId`. That cascade never fired: SQLite
  /// enforces foreign keys per-connection and only when `PRAGMA foreign_keys`
  /// is ON, which this app has never set (deliberately — see
  /// ExerciseRepository.deleteCategory and WorkoutProvider.duplicateWorkout,
  /// which both rely on FKs being off). So every cancelled or deleted workout
  /// left its sets behind.
  ///
  /// Those rows are unreachable from the UI — every chart, list, export and
  /// history query joins `workout_sessions` — but they were still counted by
  /// the all-time max weight, which is why it read high. The repository now
  /// deletes sets explicitly; this clears the ones already on disk.
  Future<void> _purgeOrphanedSets(DatabaseExecutor db) async {
    // NOT EXISTS rather than NOT IN: NULL-safe, and it can use
    // idx_exercise_sets_workout.
    await db.execute(
      'DELETE FROM exercise_sets WHERE NOT EXISTS ('
      'SELECT 1 FROM workout_sessions ws WHERE ws.id = exercise_sets.workoutSessionId)',
    );
  }

  /// Reconstructs which existing sets were personal records at the time they
  /// were logged, so the "New best" badge appears on old workouts too.
  ///
  /// Replays each exercise's sets in timestamp order, tracking a running max.
  /// Mirrors the live rule in WorkoutProvider.addSet exactly, including its
  /// two edges: warm-ups and sets missing weight/reps never count, and an
  /// exercise's very first set is not a record (there is no prior max to beat).
  Future<void> _backfillPersonalRecords(DatabaseExecutor db) async {
    final rows = await db.query(
      'exercise_sets',
      columns: ['id', 'exerciseId', 'weight'],
      where: 'isWarmup = 0 AND weight IS NOT NULL AND reps IS NOT NULL',
      // id breaks ties so two sets sharing a timestamp replay deterministically.
      orderBy: 'exerciseId ASC, timestamp ASC, id ASC',
    );

    final recordIds = <int>[];
    int? currentExerciseId;
    double? runningMax;
    for (final row in rows) {
      final exerciseId = (row['exerciseId'] as num).toInt();
      if (exerciseId != currentExerciseId) {
        currentExerciseId = exerciseId;
        runningMax = null;
      }
      final weight = (row['weight'] as num).toDouble();
      if (runningMax != null && weight > runningMax) {
        recordIds.add((row['id'] as num).toInt());
      }
      if (runningMax == null || weight > runningMax) {
        runningMax = weight;
      }
    }

    if (recordIds.isEmpty) return;
    // Chunked so a long history can't blow past SQLite's variable limit.
    const chunkSize = 500;
    for (var i = 0; i < recordIds.length; i += chunkSize) {
      final chunk = recordIds.sublist(
        i,
        i + chunkSize > recordIds.length ? recordIds.length : i + chunkSize,
      );
      final placeholders = List.filled(chunk.length, '?').join(',');
      await db.rawUpdate(
        'UPDATE exercise_sets SET isPersonalRecord = 1 WHERE id IN ($placeholders)',
        chunk,
      );
    }
  }

  /// Turns on the plate calculator for the seeded barbell movements that
  /// existing installs already have. Matches on the exact seeded names in
  /// [Exercise.barbellExerciseNames] — the same list fresh installs use — so
  /// the two paths can't drift. Anything the user renamed or created stays
  /// off until they flag it in the exercise editor.
  Future<void> _backfillPlateCalculatorFlags(DatabaseExecutor db) async {
    final names = Exercise.barbellExerciseNames.toList();
    final placeholders = List.filled(names.length, '?').join(',');
    await db.rawUpdate(
      'UPDATE exercises SET usesPlateCalculator = 1 WHERE name IN ($placeholders)',
      names,
    );
  }

  Future<void> _onDowngrade(Database db, int oldVersion, int newVersion) async {
    // sqflite's default behavior with no onDowngrade is to silently
    // rewrite PRAGMA user_version downward instead of failing, which can
    // desync the version bookkeeping from the actual on-disk schema. Fail
    // loudly instead: this throws inside sqflite's own transaction, which
    // rolls back automatically, leaving the file untouched and safely
    // retryable. main.dart's AppInitializer already catches this and shows
    // a "Failed to initialize" screen with Retry — no new UI is needed.
    throw StateError(
      'gym_tracker.db is at schema v$oldVersion but this build only knows '
      'up to v$newVersion — this build is older than the one that last '
      'wrote this database file. Reinstall the latest version of the app.',
    );
  }

  Future<void> _createTables(Database db, int version) async {
    // User Profile table
    await db.execute('''
      CREATE TABLE user_profiles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        createdDate TEXT NOT NULL,
        currentWeight REAL,
        weightUnit TEXT NOT NULL DEFAULT 'kg',
        themeMode TEXT NOT NULL DEFAULT 'system',
        defaultBarWeightKg REAL NOT NULL DEFAULT 20.0,
        accentColorLight INTEGER,
        accentColorDark INTEGER,
        highlightColorLight INTEGER,
        highlightColorDark INTEGER,
        weeklyWorkoutGoal INTEGER NOT NULL DEFAULT 3,
        homeLayout TEXT,
        autoBackupEnabled INTEGER NOT NULL DEFAULT 1,
        lastBackupAt TEXT,
        progressDateRange TEXT,
        lastProgressExerciseId INTEGER,
        restTimerSeconds INTEGER,
        partialRepsEnabled INTEGER NOT NULL DEFAULT 0,
        rpeEnabled INTEGER NOT NULL DEFAULT 0,
        targetWeight REAL,
        targetWeightStart REAL,
        workoutReminderDays TEXT,
        workoutReminderMinutes INTEGER NOT NULL DEFAULT 1080,
        weighInReminderDays TEXT,
        weighInReminderMinutes INTEGER NOT NULL DEFAULT 450,
        notificationSoundEnabled INTEGER NOT NULL DEFAULT 1,
        coachEnabled INTEGER NOT NULL DEFAULT 1,
        languageCode TEXT,
        readinessPrompt INTEGER NOT NULL DEFAULT 0,
        coachGoal TEXT NOT NULL DEFAULT 'balanced',
        templateRotation INTEGER NOT NULL DEFAULT 0,
        sex TEXT,
        birthYear INTEGER,
        heightCm REAL,
        bodyGoal TEXT,
        trainingDays INTEGER,
        equipment TEXT,
        priorityMuscles TEXT,
        bodyLight TEXT,
        kcalGoal INTEGER,
        proteinGoal INTEGER,
        fatGoal INTEGER,
        waterUnit TEXT,
        waterGlassMl REAL,
        waterTrainingExtra INTEGER NOT NULL DEFAULT 0,
        hideCalories INTEGER NOT NULL DEFAULT 0,
        hideDayScore INTEGER NOT NULL DEFAULT 0,
        macroCycling INTEGER NOT NULL DEFAULT 0,
        adaptiveTdee INTEGER NOT NULL DEFAULT 1,
        habitReminderDays TEXT,
        habitReminderMinutes INTEGER NOT NULL DEFAULT 1260
      )
    ''');

    // Exercise Categories table
    await db.execute('''
      CREATE TABLE exercise_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        description TEXT,
        colorValue INTEGER NOT NULL
      )
    ''');

    // Exercises table
    await db.execute('''
      CREATE TABLE exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        categoryId INTEGER NOT NULL,
        instructions TEXT,
        muscleGroups TEXT,
        isWeightBased INTEGER NOT NULL DEFAULT 1,
        isTimeBased INTEGER NOT NULL DEFAULT 0,
        isRepsBased INTEGER NOT NULL DEFAULT 1,
        isFavorite INTEGER NOT NULL DEFAULT 0,
        usesPlateCalculator INTEGER NOT NULL DEFAULT 0,
        barWeightKg REAL,
        repsBothSides INTEGER NOT NULL DEFAULT 0,
        archivedAt TEXT,
        loadType TEXT NOT NULL DEFAULT 'external',
        restSeconds INTEGER,
        repMin INTEGER,
        repMax INTEGER,
        targetRpe REAL,
        FOREIGN KEY (categoryId) REFERENCES exercise_categories (id)
      )
    ''');

    // Workout Sessions table
    await db.execute('''
      CREATE TABLE workout_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        name TEXT,
        categoryId INTEGER,
        notes TEXT,
        duration INTEGER,
        isCompleted INTEGER NOT NULL DEFAULT 0,
        templateId INTEGER,
        FOREIGN KEY (categoryId) REFERENCES exercise_categories (id)
      )
    ''');

    // Exercise Sets table
    await db.execute('''
      CREATE TABLE exercise_sets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        workoutSessionId INTEGER NOT NULL,
        exerciseId INTEGER NOT NULL,
        setNumber INTEGER NOT NULL,
        weight REAL,
        reps INTEGER,
        duration INTEGER,
        notes TEXT,
        timestamp TEXT NOT NULL,
        isWarmup INTEGER NOT NULL DEFAULT 0,
        isPersonalRecord INTEGER NOT NULL DEFAULT 0,
        partialReps INTEGER,
        rpe REAL,
        continuesSet INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (workoutSessionId) REFERENCES workout_sessions (id) ON DELETE CASCADE,
        FOREIGN KEY (exerciseId) REFERENCES exercises (id)
      )
    ''');

    // Weight Entries table
    await db.execute('''
      CREATE TABLE weight_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        weight REAL NOT NULL,
        date TEXT NOT NULL,
        notes TEXT
      )
    ''');

    // Workout Templates table — new in v2. Uses a comma-joined exerciseIds
    // TEXT column, matching this codebase's existing precedent
    // (Exercise.muscleGroups is stored the same way) rather than a join
    // table — templates only ever need "load this template's ordered
    // exercise list," never "which templates contain exercise X."
    await db.execute('''
      CREATE TABLE workout_templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        categoryId INTEGER,
        notes TEXT,
        exerciseIds TEXT,
        createdDate TEXT NOT NULL,
        exerciseGroupIds TEXT,
        setCounts TEXT,
        sortOrder INTEGER,
        FOREIGN KEY (categoryId) REFERENCES exercise_categories (id)
      )
    ''');

    // Exercise groups (supersets/circuits) table — new in v7. Which exercises
    // within a workout should be performed back-to-back, and in what order.
    // A separate table rather than a comma-joined column on exercise_sets or
    // workout_sessions: unlike a template's exerciseIds/exerciseGroupIds
    // (which only ever need "load this template's ordered list"), a live
    // workout needs "which group is exercise X in," which this table's
    // unique (workoutSessionId, exerciseId) index enforces directly — an
    // exercise can only ever be in one group per workout.
    await db.execute('''
      CREATE TABLE workout_exercise_groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        workoutSessionId INTEGER NOT NULL,
        exerciseId INTEGER NOT NULL,
        groupId INTEGER NOT NULL,
        groupOrder INTEGER NOT NULL,
        FOREIGN KEY (workoutSessionId) REFERENCES workout_sessions (id),
        FOREIGN KEY (exerciseId) REFERENCES exercises (id)
      )
    ''');

    // Body measurements table — new in v8. Long format (one row per
    // measurement, keyed by a stable MeasurementType.key) rather than one
    // column per body part, so logging just a waist doesn't write nine nulls
    // and a type can be added without a migration. Lengths are cm, body fat
    // is a percentage.
    await db.execute('''
      CREATE TABLE body_measurements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        value REAL NOT NULL,
        date TEXT NOT NULL,
        notes TEXT
      )
    ''');

    // Create indexes for better performance
    await db.execute('CREATE INDEX idx_exercise_sets_workout ON exercise_sets (workoutSessionId)');
    await db.execute('CREATE INDEX idx_exercise_sets_exercise ON exercise_sets (exerciseId)');
    await db.execute('CREATE INDEX idx_weight_entries_date ON weight_entries (date)');
    await db.execute('CREATE INDEX idx_workout_sessions_date ON workout_sessions (date)');
    await db.execute('CREATE INDEX idx_workout_templates_createdDate ON workout_templates (createdDate)');
    await db.execute('CREATE INDEX idx_workout_exercise_groups_workout ON workout_exercise_groups (workoutSessionId)');
    await db.execute('CREATE UNIQUE INDEX idx_workout_exercise_groups_unique ON workout_exercise_groups (workoutSessionId, exerciseId)');
    await db.execute('CREATE INDEX idx_body_measurements_type_date ON body_measurements (type, date)');

    await db.execute(_coachFeedbackTable);
    await db.execute(_coachFeedbackIndex);

    await db.execute(_readinessTable);
    await db.execute(_readinessIndex);

    await db.execute(_dailyHabitsTable);
    await db.execute(_dailyHabitsIndex);

    await db.execute(_foodsTableV19);
    await db.execute(_foodEntriesTableV19);
    await db.execute(_foodEntriesIndex);

    await db.execute(_habitDefinitionsTable);
    await db.execute(_habitDefinitionsIndex);
    await db.execute(_habitLogsTable);
    await db.execute(_habitLogsDayIndex);
    await db.execute(_habitLogsHabitIndex);
    await db.execute(_mealTemplatesTable);
    await db.execute(_mealTemplateItemsTable);
    await db.execute(_mealTemplateItemsIndex);
  }

  /// `foods` and `food_entries` with what v19 added; [_foodsTable] and
  /// [_foodEntriesTable] are v18's and belong to its migration.
  static const String _foodsTableV19 = '''
      CREATE TABLE foods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        perPortion INTEGER NOT NULL DEFAULT 0,
        kcal REAL NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL,
        fiber REAL NOT NULL DEFAULT 0
      )
    ''';
  static const String _foodEntriesTableV19 = '''
      CREATE TABLE food_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day TEXT NOT NULL,
        catalogKey TEXT,
        foodId INTEGER,
        name TEXT NOT NULL,
        amount REAL,
        perPortion INTEGER NOT NULL DEFAULT 0,
        kcal REAL NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL,
        fiber REAL NOT NULL DEFAULT 0,
        mealSlot TEXT
      )
    ''';

  Future<void> _seedDefaultData(DatabaseExecutor db) async {
    // Check if data already exists
    final categoryCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM exercise_categories')
    ) ?? 0;

    if (categoryCount == 0) {
      // Insert default categories. Their ids are 1 to 6 on a new database
      // only: AUTOINCREMENT goes on counting after "Clear all data".
      final categoryIds = <int>[
        for (final category in ExerciseCategory.getDefaultCategories())
          await db.insert('exercise_categories', category.toMap()),
      ];

      // Insert default exercises, whose categoryId is the category's place
      // in that list.
      final exercises = Exercise.getDefaultExercises();
      for (final exercise in exercises) {
        await db.insert('exercises', {
          ...exercise.toMap(),
          'categoryId': categoryIds[exercise.categoryId - 1],
        });
      }
    }
  }

  /// Gives a category back to the exercises whose category row is missing.
  /// Until 1.21.0, "Clear all data" left every default exercise pointing at
  /// ids 1 to 6 while the new categories had others: those go to the default
  /// category of that place, by name, and anything else to the first one.
  /// Runs on every open and after a restore; finds nothing otherwise.
  static Future<void> repairExerciseCategories(DatabaseExecutor db) async {
    final lost = await db.rawQuery(
      'SELECT DISTINCT categoryId FROM exercises WHERE NOT EXISTS '
      '(SELECT 1 FROM exercise_categories c WHERE c.id = exercises.categoryId)',
    );
    if (lost.isEmpty) return;
    final categories = await db.query('exercise_categories', orderBy: 'id');
    if (categories.isEmpty) return;
    final defaults = ExerciseCategory.getDefaultCategories();
    for (final row in lost) {
      final id = (row['categoryId'] as num?)?.toInt();
      final name = id != null && id >= 1 && id <= defaults.length
          ? defaults[id - 1].name
          : null;
      final target = categories.firstWhere(
        (c) => c['name'] == name,
        orElse: () => categories.first,
      );
      await db.update(
        'exercises',
        {'categoryId': target['id']},
        where: id == null ? 'categoryId IS NULL' : 'categoryId = ?',
        whereArgs: id == null ? null : [id],
      );
    }
  }

  /// Written into every JSON export, and required by the importer.
  static const String exportFormat = 'gym-tracker-json-export-v1';

  /// Every user-data table, in the order the JSON export writes them. The
  /// importer restores exactly this list.
  static const List<String> dataTables = [
    'user_profiles',
    'exercise_categories',
    'exercises',
    'workout_sessions',
    'exercise_sets',
    'weight_entries',
    'workout_templates',
    'workout_exercise_groups',
    'body_measurements',
    'coach_feedback',
    'readiness',
    'daily_habits',
    'foods',
    'food_entries',
    'habit_definitions',
    'habit_logs',
    'meal_templates',
    'meal_template_items',
  ];

  Future<Map<String, dynamic>> exportAllTables() async {
    final db = await database;
    // One transaction, so a set logged while an automatic backup runs can't
    // land between two tables.
    final tableData = await db.transaction((txn) async => <String, dynamic>{
      for (final table in dataTables) table: await txn.query(table),
    });

    return {
      'exportedAt': DateTime.now().toIso8601String(),
      'schemaVersion': _databaseVersion,
      'format': exportFormat,
      'tables': tableData,
    };
  }

  Future<String> exportAllTablesAsJson() async {
    final exportData = await exportAllTables();
    return const JsonEncoder.withIndent('  ').convert(exportData);
  }

  /// Checks that [decoded] is a JSON export this build can restore, and
  /// returns its row counts for the confirmation dialog. Throws a
  /// [FormatException] with a user-readable message otherwise.
  ///
  /// Accepts any schema version up to this build's own — [importAllTables]
  /// fills in columns an older file lacks — but refuses a newer one, whose
  /// rows may depend on columns this build has never heard of.
  static BackupSummary validateBackup(Object? decoded) {
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != exportFormat) {
      throw const BackupValidationError(BackupErrorCode.notBackup,
          'This is not a PlateLog backup (JSON "Everything" export).');
    }
    final version = decoded['schemaVersion'];
    if (version is! int || version < 1) {
      throw const BackupValidationError(BackupErrorCode.noVersion,
          'The backup has no schema version.');
    }
    if (version > _databaseVersion) {
      throw BackupValidationError(
          BackupErrorCode.newerVersion,
          'This backup was made by a newer version of the app (schema '
          'v$version; this one knows up to v$_databaseVersion). Update the '
          'app, then restore.',
          found: version,
          known: _databaseVersion);
    }
    final tables = decoded['tables'];
    if (tables is! Map<String, dynamic>) {
      throw const BackupValidationError(
          BackupErrorCode.noTables, 'The backup has no tables.');
    }
    int count(String table) {
      final rows = tables[table];
      return rows is List ? rows.length : 0;
    }

    final exportedAt = decoded['exportedAt'];
    return BackupSummary(
      exportedAt: exportedAt is String ? DateTime.tryParse(exportedAt) : null,
      schemaVersion: version,
      workouts: count('workout_sessions'),
      sets: count('exercise_sets'),
      weightEntries: count('weight_entries'),
      measurements: count('body_measurements'),
      foodEntries: count('food_entries'),
      habitDays: {
        for (final table in const ['daily_habits', 'habit_logs'])
          if (tables[table] case final List<Object?> rows)
            for (final row in rows)
              if (row is Map) row['day'],
      }.length,
    );
  }

  static const _rowsPerBatch = 500;

  /// Replaces every table with the contents of a JSON export — the inverse
  /// of [exportAllTables]. Validates first with [validateBackup].
  ///
  /// One transaction: if any row fails to insert, everything rolls back and
  /// the current data is untouched. Each row keeps only the keys that are
  /// current columns of its table, so an export from an older schema loads —
  /// every column added since then is nullable or has a default — and a
  /// table the file doesn't have (e.g. body_measurements, pre-v8) is simply
  /// left empty. Ids are kept as exported, so references between rows
  /// (a set's workout, a template's exercises) stay intact.
  ///
  /// Personal-record flags are imported as-is; the caller should recompute
  /// them, since an older file's flags follow an older rule.
  ///
  /// [into] is another database at the current schema ([withTrialDatabase]);
  /// left out, it is the app's own.
  Future<void> importAllTables(Map<String, dynamic> backup,
      {Database? into}) async {
    validateBackup(backup);
    final tables = backup['tables'] as Map<String, dynamic>;
    final db = into ?? await database;

    await db.transaction((txn) async {
      for (final table in dataTables) {
        await txn.delete(table);
      }
      for (final table in dataTables) {
        final rows = tables[table];
        if (rows == null) continue;
        if (rows is! List) {
          throw BackupValidationError(BackupErrorCode.damaged,
              '"$table" in the backup is not a list of rows.');
        }
        final columns = {
          for (final info in await txn.rawQuery('PRAGMA table_info($table)'))
            info['name'] as String,
        };
        // Many rows a call: one by one, a long history is tens of thousands
        // of trips to the platform side.
        var batch = txn.batch();
        for (final row in rows) {
          if (row is! Map<String, dynamic>) {
            throw BackupValidationError(BackupErrorCode.damaged,
                'A row in "$table" is not an object.');
          }
          batch.insert(table, {
            for (final entry in row.entries)
              if (columns.contains(entry.key)) entry.key: entry.value,
          });
          if (batch.length == _rowsPerBatch) {
            await batch.commit(noResult: true);
            batch = txn.batch();
          }
        }
        await batch.commit(noResult: true);
      }
    });
  }

  Future<String> exportAllSetsAsCsv() async {
    final db = await database;
    // LEFT JOIN exercises (not INNER): before v16 an exercise could be
    // hard-deleted with no cascade to its sets, and a restore of such a
    // backup could in principle still leave one without its row, so an
    // INNER JOIN could silently drop history from a durable export. Since
    // v16 exercises with sets are archived, never deleted.
    final rows = await db.rawQuery('''
      SELECT
        ws.date as workoutDate, ws.name as workoutName, e.name as exerciseName,
        es.setNumber, es.weight, es.reps, es.partialReps, es.rpe,
        es.duration as durationSeconds, es.isWarmup, es.isPersonalRecord, es.notes,
        e.loadType, es.continuesSet
      FROM exercise_sets es
      INNER JOIN workout_sessions ws ON es.workoutSessionId = ws.id
      LEFT JOIN exercises e ON es.exerciseId = e.id
      ORDER BY ws.date ASC, es.id ASC
    ''');
    // On another isolate: a backup writes this after every workout.
    return compute(_setsAsCsv, rows);
  }

  static String _setsAsCsv(List<Map<String, Object?>> rows) {
    final buffer = StringBuffer();
    // loadType (v17, last so older column positions hold): what weight
    // means, the load, the added load (bodyweight) or the assistance.
    // continuesSet (v21) after it: this row completes the set before it.
    buffer.writeln('date,workoutName,exerciseName,setNumber,weight,reps,partialReps,rpe,durationSeconds,isWarmup,isPersonalRecord,notes,loadType,continuesSet');
    for (final row in rows) {
      buffer.writeln([
        _csvField(row['workoutDate']), _csvField(row['workoutName']),
        _csvField(row['exerciseName'] ?? '(deleted exercise)'), _csvField(row['setNumber']),
        _csvField(row['weight']), _csvField(row['reps']),
        _csvField(row['partialReps']), _csvField(row['rpe']),
        _csvField(row['durationSeconds']),
        _csvField(row['isWarmup'] == 1 ? 'true' : 'false'),
        _csvField(row['isPersonalRecord'] == 1 ? 'true' : 'false'),
        _csvField(row['notes']),
        _csvField(row['loadType'] ?? LoadType.external.storedName),
        _csvField(row['continuesSet'] == 1 ? 'true' : 'false'),
      ].join(','));
    }
    return buffer.toString();
  }

  /// One row per completed workout: the summary a spreadsheet is actually
  /// useful for. Volume counts external lifts only, as Analytics does
  /// (bodyweight and assisted sets log added load or assistance). The per-set CSV above is the detail view; this is the
  /// overview, and computing the aggregates in SQL keeps it a single query
  /// rather than the N+1 the history screen does in Dart.
  Future<String> exportWorkoutsAsCsv() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        ws.date, ws.name, ws.duration as durationMinutes, ws.notes,
        c.name as categoryName,
        $setCountSql as totalSets,
        COUNT(CASE WHEN es.isWarmup = 1 THEN es.id END) as warmupSets,
        COUNT(CASE WHEN $countedSetSql
            AND COALESCE(e.loadType, 'external') != 'external' THEN es.id END)
            as bodyLoadSets,
        COUNT(DISTINCT es.exerciseId) as exerciseCount,
        SUM(CASE WHEN es.isWarmup = 0
            THEN $volumeWeightSql * COALESCE(es.reps, 0) ELSE 0 END) as totalVolume
      FROM workout_sessions ws
      LEFT JOIN exercise_sets es ON es.workoutSessionId = ws.id
      LEFT JOIN exercises e ON e.id = es.exerciseId
      LEFT JOIN exercise_categories c ON ws.categoryId = c.id
      WHERE ws.isCompleted = 1
      GROUP BY ws.id
      ORDER BY ws.date ASC
    ''');

    final buffer = StringBuffer();
    buffer.writeln(
        // sets = working sets; totalVolumeKg is external lifts only, so
        // bodyLoadSets (bodyweight/assisted working sets) and warmupSets
        // follow, last so older column positions hold (P2-M3).
        'date,name,category,durationMinutes,exercises,sets,totalVolumeKg,notes,'
        'warmupSets,bodyLoadSets');
    for (final row in rows) {
      buffer.writeln([
        _csvField(row['date']),
        _csvField(row['name']),
        _csvField(row['categoryName']),
        _csvField(row['durationMinutes']),
        _csvField(row['exerciseCount']),
        _csvField(row['totalSets']),
        _csvField(row['totalVolume']),
        _csvField(row['notes']),
        _csvField(row['warmupSets']),
        _csvField(row['bodyLoadSets']),
      ].join(','));
    }
    return buffer.toString();
  }

  /// Body-weight log, one row per entry.
  Future<String> exportWeightEntriesAsCsv() async {
    final db = await database;
    final rows = await db.query('weight_entries', orderBy: 'date ASC');

    final buffer = StringBuffer();
    buffer.writeln('date,weightKg,notes');
    for (final row in rows) {
      buffer.writeln([
        _csvField(row['date']),
        _csvField(row['weight']),
        _csvField(row['notes']),
      ].join(','));
    }
    return buffer.toString();
  }

  /// Body measurements, one row per entry. Values are stored units — cm for
  /// lengths, percent for body fat — so the header says so.
  Future<String> exportMeasurementsAsCsv() async {
    final db = await database;
    final rows =
        await db.query('body_measurements', orderBy: 'date ASC, id ASC');

    final buffer = StringBuffer();
    buffer.writeln('date,type,value,unit,notes');
    for (final row in rows) {
      buffer.writeln([
        _csvField(row['date']),
        _csvField(row['type']),
        _csvField(row['value']),
        _csvField(row['type'] == 'bodyFat' ? '%' : 'cm'),
        _csvField(row['notes']),
      ].join(','));
    }
    return buffer.toString();
  }

  /// Every habit of every day logged, one row each, so a habit added later
  /// adds no column. Water is in ml whatever the app shows it in; energy is 1
  /// to 5; a habit that is only done or not has 1.
  Future<String> exportHabitsAsCsv() async {
    final db = await database;
    final days = await db.query('daily_habits', orderBy: 'day ASC');
    final logs = await db.rawQuery('''
      SELECT l.day, l.value, COALESCE(NULLIF(d.name, ''), d.key) AS habit,
        COALESCE(d.unit,
          CASE WHEN d.key IN ('mobility', 'outdoors') THEN 'min' END) AS unit
      FROM habit_logs l
      LEFT JOIN habit_definitions d ON d.id = l.habitId
      ORDER BY l.day ASC, l.habitId ASC
    ''');
    return compute(_habitsAsCsv, (days, logs));
  }

  static String _habitsAsCsv(
      (List<Map<String, Object?>>, List<Map<String, Object?>>) data) {
    final (days, logs) = data;
    final rows = <(String, String)>[
      for (final day in days)
        for (final (habit, unit, factor) in const [
          ('water', 'ml', 250),
          ('sleep', 'h', 1),
          ('steps', '', 1),
          ('energy', '1-5', 1),
        ])
          if (day[habit] case final num value when value > 0)
            (
              day['day']! as String,
              '$habit,${_csvNumber(value * factor)},$unit'
            ),
      for (final log in logs)
        (
          log['day']! as String,
          [
            _csvField(log['habit'] ?? '(deleted habit)'),
            _csvNumber(log['value']! as num),
            _csvField(log['unit']),
          ].join(',')
        ),
    ];
    // By day; within one, in the order above.
    final indexed = [for (var i = 0; i < rows.length; i++) i]
      ..sort((a, b) {
        final byDay = rows[a].$1.compareTo(rows[b].$1);
        return byDay != 0 ? byDay : a - b;
      });
    final buffer = StringBuffer()..writeln('day,habit,value,unit');
    for (final i in indexed) {
      buffer.writeln('${rows[i].$1},${rows[i].$2}');
    }
    return buffer.toString();
  }

  /// 1250 and not 1250.0, without the last digits of a sum.
  static String _csvNumber(num value) {
    final short = (value * 1000).round() / 1000;
    return short == short.roundToDouble() ? '${short.round()}' : '$short';
  }

  /// Everything eaten, one row per entry, with the kcal and grams it came to.
  Future<String> exportFoodAsCsv() async {
    final db = await database;
    final rows = await db.query('food_entries', orderBy: 'day ASC, id ASC');
    return compute(_foodAsCsv, rows);
  }

  static String _foodAsCsv(List<Map<String, Object?>> rows) {
    final buffer = StringBuffer()
      ..writeln('day,meal,name,amount,unit,kcal,proteinG,carbsG,fatG,fiberG');
    for (final row in rows) {
      buffer.writeln([
        _csvField(row['day']),
        _csvField(row['mealSlot']),
        _csvField(row['name']),
        row['amount'] == null ? '' : _csvNumber(row['amount']! as num),
        row['amount'] == null
            ? ''
            : row['perPortion'] == 1
                ? 'portion'
                : 'g',
        for (final column in const ['kcal', 'protein', 'carbs', 'fat', 'fiber'])
          _csvNumber(row[column] as num? ?? 0),
      ].join(','));
    }
    return buffer.toString();
  }

  static final _csvSpecial = RegExp('[,"\r\n]');

  static String _csvField(Object? value) {
    if (value == null) return '';
    final text = value.toString();
    if (text.contains(_csvSpecial)) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }

  Future<void> clearAllData({bool reseedDefaults = true}) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.delete('exercise_sets');
      await txn.delete('workout_exercise_groups');
      await txn.delete('workout_sessions');
      await txn.delete('weight_entries');
      await txn.delete('user_profiles');
      await txn.delete('exercises');
      await txn.delete('exercise_categories');
      await txn.delete('workout_templates');
      await txn.delete('body_measurements');
      await txn.delete('coach_feedback');
      await txn.delete('readiness');
      await txn.delete('daily_habits');
      await txn.delete('foods');
      await txn.delete('food_entries');
      await txn.delete('habit_definitions');
      await txn.delete('habit_logs');
      await txn.delete('meal_templates');
      await txn.delete('meal_template_items');

      if (reseedDefaults) {
        await _seedDefaultData(txn);
      }
    });
  }

  // Generic CRUD operations
  Future<int> insert(String table, Map<String, dynamic> data) async {
    final db = await database;
    return await db.insert(table, data);
  }

  Future<List<Map<String, dynamic>>> query(String table, {
    String? where,
    List<dynamic>? whereArgs,
    String? orderBy,
    int? limit,
  }) async {
    final db = await database;
    return await db.query(
      table,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
      limit: limit,
    );
  }

  Future<int> update(String table, Map<String, dynamic> data, {
    required String where,
    required List<dynamic> whereArgs,
  }) async {
    final db = await database;
    return await db.update(table, data, where: where, whereArgs: whereArgs);
  }

  Future<int> delete(String table, {
    required String where,
    required List<dynamic> whereArgs,
  }) async {
    final db = await database;
    return await db.delete(table, where: where, whereArgs: whereArgs);
  }

  Future<List<Map<String, dynamic>>> rawQuery(String sql, [List<dynamic>? arguments]) async {
    final db = await database;
    return await db.rawQuery(sql, arguments);
  }

  /// For UPDATE/DELETE statements that don't fit the [update] wrapper.
  /// Returns the number of rows affected.
  Future<int> rawUpdate(String sql, [List<dynamic>? arguments]) async {
    final db = await database;
    return await db.rawUpdate(sql, arguments);
  }

  /// Runs [action] in a single transaction, so a multi-statement write either
  /// lands whole or not at all.
  ///
  /// Exposed because repositories only have the single-statement wrappers
  /// above, and at least one write genuinely spans two tables: deleting a
  /// workout must remove its sets too, and a half-applied delete is exactly
  /// the orphaned-row state [_purgeOrphanedSets] exists to clean up.
  Future<T> transaction<T>(Future<T> Function(Transaction txn) action) async {
    final db = await database;
    return await db.transaction(action);
  }
}