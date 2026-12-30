// Roadmap P2-M6: a backup only counts once storage gives back what was
// written. Real SQLite, folders standing in for Downloads/PlateLog, and
// stores that lose, cut or hang on a file.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/backup_verification.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/folder_backup_store.dart';

const _today = 'platelog_2026-12-01.json';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late FaultyStore dated;
  late FaultyStore root;
  late DateTime clock;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_verify');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    Directory folder(String name) =>
        Directory(p.join(tempDir.path, name))..createSync();
    BackupService.store = dated = FaultyStore(folder('auto'));
    BackupService.rootStore = root = FaultyStore(folder('root'));
    clock = DateTime(2026, 12, 1, 18);
    BackupService.now = () => clock;
    for (var i = 0; i < 3; i++) {
      await db.insert('workout_sessions', {
        'date': clock.toIso8601String(),
        'name': 'Più forza 💪',
        'isCompleted': 1,
      });
    }
  });

  tearDown(() async {
    BackupService.store = const DownloadsBackupFileStore();
    BackupService.rootStore = const DownloadsBackupFileStore.root();
    BackupService.now = DateTime.now;
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<BackupVerification> last() async =>
      (await BackupService.lastVerification())!;

  test('a good backup is verified, with what it holds', () async {
    expect(await BackupService.lastVerification(), isNull);
    final outcome = await BackupService.run();
    expect(outcome.succeeded, isTrue);
    expect(outcome.failure, isNull);
    expect(root.names, {BackupService.jsonFileName, BackupService.csvFileName});

    final verification = await last();
    expect(verification.ok, isTrue);
    expect(verification.at, clock);
    expect(verification.fileName, _today);
    expect(verification.workouts, 3);
    expect(verification.sets, 0);
  });

  test('a name cut inside an emoji still reads back as written', () async {
    await db.update('workout_sessions', {'name': '💪'.substring(0, 1)});
    expect((await BackupService.run()).failure, isNull);
  });

  for (final (fault, problem) in [
    (Fault.dropped, BackupProblem.missing),
    (Fault.cut, BackupProblem.damaged),
    (Fault.cutInLetter, BackupProblem.damaged),
    (Fault.stale, BackupProblem.damaged),
    (Fault.writeThrows, BackupProblem.notWritten),
    (Fault.readThrows, BackupProblem.unreadable),
  ]) {
    test('a dated copy with $fault fails as ${problem.name}', () async {
      dated.fault = fault;
      final outcome = await BackupService.run();
      expect(outcome.succeeded, isFalse);
      expect(outcome.failure!.problem, problem);
      expect(outcome.failure!.fileName, _today);
      expect(await BackupService.datedBackups(), isEmpty);

      final verification = await last();
      expect(verification.ok, isFalse);
      expect(verification.failure!.problem, problem);
      expect(verification.fileName, _today);

      // The next good one clears it.
      dated.fault = null;
      expect((await BackupService.run()).succeeded, isTrue);
      expect((await last()).ok, isTrue);
    });

    test(
      'a latest file with $fault fails, and the dated copy is still made',
      () async {
        root.fault = fault;
        final outcome = await BackupService.run();
        expect(outcome.succeeded, isFalse);
        expect(outcome.failure!.problem, problem);
        expect(outcome.failure!.fileName, BackupService.jsonFileName);
        expect((await last()).ok, isFalse);
        expect((await BackupService.datedBackups()).single.fileName, _today);
        expect(dated.names, {_today});
      },
    );
  }

  test('backups, trials and changes asked for at once take turns', () async {
    final slow = _SlowStore(Directory(p.join(tempDir.path, 'auto')));
    BackupService.store = BackupService.rootStore = slow;
    final backup = await BackupService.exportAll();
    final done = <String>[];
    final results = await Future.wait<Object?>([
      BackupService.run().then((outcome) {
        done.add('backup');
        return outcome.succeeded;
      }),
      BackupService.trialRestore(backup).then((_) => done.add('trial')),
      BackupService.exportToDownloads('mine.json')
          .then((_) => done.add('export')),
      BackupService.run().then((outcome) {
        done.add('again');
        return outcome.succeeded;
      }),
    ]);
    expect(done, ['backup', 'trial', 'export', 'again']);
    expect((results.first, results.last), (true, true));
    expect(slow.most, 1);
    expect((await BackupService.datedBackups()).single.fileName, _today);
  });

  test('one that fails leaves the next its turn', () async {
    final bad = BackupService.trialRestore({'format': 'not ours'});
    final next = BackupService.run();
    await expectLater(bad, throwsFormatException);
    expect((await next).succeeded, isTrue);
  });

  testWidgets('storage that never answers is a failure, not a wait', (
    tester,
  ) async {
    for (final (fault, problem) in [
      (Fault.writeHangs, BackupProblem.notWritten),
      (Fault.readHangs, BackupProblem.unreadable),
    ]) {
      BackupFailure? failure;
      unawaited(
        BackupService.writeVerified(
          _HangingStore(fault),
          'a.json',
          utf8.encode('{}'),
        ).then<void>(
          (_) {},
          onError: (Object e) => failure = e as BackupFailure,
        ),
      );
      await tester.pump(
        BackupService.storageTimeout - const Duration(seconds: 1),
      );
      expect(failure, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(failure!.problem, problem);
    }
  });

  test('files are compared to the last byte, whatever their length', () {
    for (final length in [0, 1, 7, 8, 9, 16, 1003]) {
      final bytes = Uint8List.fromList([for (var i = 0; i < length; i++) i]);
      expect(BackupService.sameBytes(bytes, Uint8List.fromList(bytes)), isTrue);
      expect(BackupService.sameBytes(bytes, Uint8List(length + 1)), isFalse);
      for (final at in {0, length ~/ 2, length - 1}) {
        if (at < 0 || at >= length) continue;
        final other = Uint8List.fromList(bytes)..[at] ^= 1;
        expect(BackupService.sameBytes(bytes, other), isFalse, reason: '$at');
      }
      // Part of a longer one, where words can't be read.
      final shifted = Uint8List.fromList([9, ...bytes]);
      expect(
        BackupService.sameBytes(bytes, Uint8List.sublistView(shifted, 1)),
        isTrue,
      );
    }
  });

  test('a bad copy prunes nothing', () async {
    for (var d = 0; d < 20; d++) {
      expect((await BackupService.run()).succeeded, isTrue);
      clock = clock.add(const Duration(days: 1));
    }
    final before = dated.names;
    final listed = (await BackupService.datedBackups()).length;
    dated.fault = Fault.cut;
    await BackupService.run();
    expect(dated.names, containsAll(before));
    expect(await BackupService.datedBackups(), hasLength(listed));
  });

  // An export of data a restore would refuse used to go over the good copy
  // of that morning, which stayed on the list.
  test('a copy that could not be restored leaves the earlier one', () async {
    await BackupService.run();
    final good = await BackupService.readDated(_today);
    clock = clock.add(const Duration(hours: 2));
    await db.insert('weight_entries', {'date': 'yesterday', 'weight': 80.0});
    final outcome = await BackupService.run();
    expect(outcome.failure!.problem, BackupProblem.notRestorable);
    expect((await BackupService.datedBackups()).single.fileName, _today);
    expect(await BackupService.readDated(_today), good);
    expect(dated.names, {_today, 'platelog_2026-12-01_2000.json'});
  });

  test('a bad copy over today\'s earlier one takes it off the list', () async {
    await BackupService.run();
    expect(await BackupService.datedBackups(), hasLength(1));
    dated.fault = Fault.readThrows;
    await BackupService.run();
    expect(
      await BackupService.datedBackups(),
      hasLength(1),
      reason: 'unproven, but maybe fine',
    );
    dated.fault = Fault.cut;
    await BackupService.run();
    expect(await BackupService.datedBackups(), isEmpty);
  });

  test('data a restore would refuse is not a good backup', () async {
    await db.execute("UPDATE workout_sessions SET duration = 'an hour'");
    final outcome = await BackupService.run();
    expect(outcome.failure!.problem, BackupProblem.notRestorable);
    expect(outcome.failure!.detail, contains('workout_sessions'));
    expect(await BackupService.datedBackups(), isEmpty);
    // The files are written all the same: they hold what the app holds.
    expect(dated.names, {_today});
    expect(root.names, contains(BackupService.jsonFileName));

    // And it doesn't stand in the way of restoring a good one.
    final copy = await BackupService.writeSafetyCopy();
    expect(root.names, contains(copy));
  });

  group('manual export', () {
    test('is checked, and recorded', () async {
      expect(await BackupService.exportToDownloads('mine.json'), 'mine.json');
      expect((await last()).ok, isTrue);
      expect((await last()).fileName, 'mine.json');
    });

    test('that is cut short throws', () async {
      root.fault = Fault.cut;
      await expectLater(
        BackupService.exportToDownloads('mine.json'),
        throwsA(
          isA<BackupFailure>().having(
            (e) => e.problem,
            'problem',
            BackupProblem.damaged,
          ),
        ),
      );
      expect((await last()).failure!.fileName, 'mine.json');
    });
  });

  test('a safety copy that is not there stops the restore, and is not the '
      'last backup', () async {
    await BackupService.run();
    await BackupService.writeSafetyCopy();
    expect((await last()).fileName, _today);
    root.fault = Fault.dropped;
    await expectLater(
      BackupService.writeSafetyCopy(),
      throwsA(
        isA<BackupFailure>().having(
          (e) => e.problem,
          'problem',
          BackupProblem.missing,
        ),
      ),
    );
  });

  group('BackupVerification', () {
    test('survives JSON', () {
      final failed = BackupVerification(
        at: clock,
        fileName: 'a.json',
        failure: const BackupFailure(
          BackupProblem.unreadable,
          fileName: 'a.json',
          detail: 'EACCES',
        ),
      );
      final back = BackupVerification.fromJson(
        jsonDecode(jsonEncode(failed.toJson())),
      )!;
      expect(back.at, clock);
      expect(back.failure.toString(), failed.failure.toString());
    });

    test('a record that makes no sense is no record, never a pass', () async {
      final good = BackupVerification(at: clock).toJson();
      expect(BackupVerification.fromJson(good)!.ok, isTrue);
      for (final bad in <Object?>[
        null,
        'x',
        {...good, 'at': 'soon'},
        {...good, 'ok': false},
        {...good, 'ok': false, 'problem': 'from a newer version'},
        {...good, 'problem': 'damaged'},
      ]) {
        expect(BackupVerification.fromJson(bad), isNull, reason: '$bad');
      }
      SharedPreferences.setMockInitialValues({
        BackupService.verifiedKey: '{"at',
      });
      expect(await BackupService.lastVerification(), isNull);
    });
  });
}

class _HangingStore implements BackupFileStore {
  _HangingStore(this.fault);

  final Fault fault;

  @override
  Future<String> write(String fileName, Uint8List bytes) =>
      fault == Fault.writeHangs
      ? Completer<String>().future
      : Future.value(fileName);

  @override
  Future<Uint8List?> read(String fileName) => Completer<Uint8List?>().future;

  @override
  Future<bool> exists(String fileName) => Completer<bool>().future;

  @override
  Future<bool> delete(String fileName) async => true;
}

/// Counts how many writes were ever under way at once.
class _SlowStore extends FolderStore {
  _SlowStore(super.dir);

  int _now = 0;
  int most = 0;

  @override
  Future<String> write(String fileName, Uint8List bytes) async {
    _now++;
    if (_now > most) most = _now;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    _now--;
    return super.write(fileName, bytes);
  }
}
