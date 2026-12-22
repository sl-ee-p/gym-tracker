// Roadmap P2-M7: a backup is restored into a database of its own before it
// may touch the real one. Real SQLite; the live file is compared byte for
// byte.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/backup_verification.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late String livePath;
  late Map<String, dynamic> backup;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_trial');
    livePath = p.join(tempDir.path, 'gym_tracker.db');
    db = await DatabaseHelper().openDatabaseAt(livePath);
    DatabaseHelper.setDatabaseForTesting(db);
    BackupService.now = () => DateTime(2026, 12, 1, 18);

    final workout = await db.insert('workout_sessions', {
      'date': DateTime(2026, 11, 30, 18).toIso8601String(),
      'isCompleted': 1,
    });
    for (final (number, weight) in [(1, 60.0), (2, 70.0)]) {
      await db.insert('exercise_sets', {
        'workoutSessionId': workout,
        'exerciseId': 1,
        'setNumber': number,
        'weight': weight,
        'reps': 8,
        'timestamp': DateTime(2026, 11, 30, 18, number).toIso8601String(),
      });
    }
    backup = jsonDecode(
      await BackupService.exportAllAsJson(),
    ) as Map<String, dynamic>;
    // The live data is no longer what the backup holds.
    await db.delete('exercise_sets');
  });

  tearDown(() async {
    BackupService.trialFaultForTesting = null;
    BackupService.now = DateTime.now;
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  List<Map<String, dynamic>> rows(String table) =>
      (backup['tables'][table] as List).cast<Map<String, dynamic>>();

  /// Runs [body] and expects the live file as it was, and no other left.
  Future<void> expectLiveUntouched(Future<void> Function() body) async {
    final before = File(livePath).readAsBytesSync();
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    await body();
    expect(File(livePath).readAsBytesSync(), before);
    expect(
      [for (final f in tempDir.listSync()) p.basename(f.path)],
      ['gym_tracker.db'],
    );
    expect(prefs.getKeys(), keys);
  }

  Matcher fails(TrialProblem problem) =>
      throwsA(isA<TrialFailure>().having((e) => e.problem, 'problem', problem));

  test('a good backup passes, and the live database is untouched', () async {
    late List<Map<String, Object?>> sets;
    BackupService.trialFaultForTesting = (trial) async {
      expect(trial.path, isNot(livePath));
      sets = await trial.query('exercise_sets', orderBy: 'setNumber');
    };
    await expectLiveUntouched(() => BackupService.trialRestore(backup));
    // Records are replayed in the trial, not in the live database.
    expect([for (final set in sets) set['isPersonalRecord']], [0, 1]);
  });

  test('sets without their exercise are repaired, and still pass', () async {
    for (final set in rows('exercise_sets')) {
      set['exerciseId'] = 9999;
    }
    late int exercises;
    BackupService.trialFaultForTesting = (trial) async {
      exercises = (await trial.query('exercises')).length;
    };
    await expectLiveUntouched(() => BackupService.trialRestore(backup));
    expect(exercises, rows('exercises').length + 1);
  });

  test('a row the schema refuses fails the trial', () async {
    rows('workout_sessions').first['date'] = null;
    await expectLiveUntouched(
      () => expectLater(
        BackupService.trialRestore(backup),
        fails(TrialProblem.failed),
      ),
    );
  });

  test('rows that did not arrive fail the trial, with the counts', () async {
    BackupService.trialFaultForTesting = (trial) async {
      await trial.delete('exercise_sets', where: 'setNumber = 2');
    };
    await expectLiveUntouched(
      () => expectLater(
        BackupService.trialRestore(backup),
        throwsA(
          isA<TrialFailure>()
              .having((e) => e.problem, 'problem', TrialProblem.incomplete)
              .having((e) => e.issues.single.table, 'table', 'exercise_sets')
              .having((e) => e.issues.single.count, 'count', 1)
              .having((e) => e.issues.single.expected, 'expected', 2),
        ),
      ),
    );
  });

  test('a database that is not sound fails the trial', () async {
    BackupService.trialFaultForTesting = (trial) async {
      await trial.update('exercise_sets', {'exerciseId': 9999});
    };
    await expectLiveUntouched(
      () => expectLater(
        BackupService.trialRestore(backup),
        fails(TrialProblem.unsound),
      ),
    );
  });

  test('a trial left behind by a killed app is replaced', () async {
    File('$livePath.trial').writeAsStringSync('half a database');
    await expectLiveUntouched(() => BackupService.trialRestore(backup));
  });

  test('a trial left behind is deleted at the next start', () async {
    final path = p.join(tempDir.path, 'other.db');
    File('$path.trial').writeAsStringSync('half a database');
    final other = await DatabaseHelper().openWithSafetyNet(path);
    await other.close();
    expect(File('$path.trial').existsSync(), isFalse);
  });

  test(
    'a test restore that passes is remembered, a failed one is not',
    () async {
      final picked = BackupService.readBackup(jsonEncode(backup));
      expect(await BackupService.lastTrial(), isNull);
      await BackupService.testRestore(picked, fileName: 'platelog_a.json');

      BackupService.now = () => DateTime(2026, 12, 2);
      BackupService.trialFaultForTesting = (trial) =>
          trial.delete('exercise_sets');
      await expectLater(
        BackupService.testRestore(picked, fileName: 'platelog_b.json'),
        fails(TrialProblem.incomplete),
      );

      final last = (await BackupService.lastTrial())!;
      expect(last.fileName, 'platelog_a.json');
      expect(last.at, DateTime(2026, 12, 1, 18));
      expect((last.workouts, last.sets), (1, 2));
      // It is not the check of a written backup.
      expect(await BackupService.lastVerification(), isNull);
    },
  );
}
