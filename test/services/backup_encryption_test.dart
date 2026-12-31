// Encrypted backups (plan 13, E3): what is written, what opens it, and what
// happens when the key isn't there. Real SQLite, folders standing in for
// Downloads and a stand-in for the Android Keystore.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/crypto/sealed_file.dart';
import 'package:gym_app/services/backup_encryption.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/backup_verification.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_key_vault.dart';
import '../helpers/folder_backup_store.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const passphrase = 'panca piana 2026';

  late Directory dir;
  late Database db;
  late FaultyStore root, dated;
  late FakeKeyVault vault;
  var now = DateTime(2026, 12, 14, 18);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 14, 18);
    BackupService.now = () => now;
    dir = Directory.systemTemp.createTempSync('backup_encryption');
    db = await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db'));
    DatabaseHelper.setDatabaseForTesting(db);
    await DatabaseHelper().importAllTables(
      jsonDecode(
        File('test/fixtures/synthetic_history.json').readAsStringSync(),
      ) as Map<String, dynamic>,
    );
    FaultyStore folder(String name) =>
        FaultyStore(Directory(p.join(dir.path, name))..createSync());
    BackupService.rootStore = root = folder('root');
    BackupService.store = dated = folder('auto');
    BackupEncryption.vault = vault = FakeKeyVault();
    BackupEncryption.rounds = 10;
  });

  tearDown(() async {
    BackupService.now = DateTime.now;
    BackupService.rootStore = const DownloadsBackupFileStore.root();
    BackupService.store = const DownloadsBackupFileStore();
    BackupEncryption.vault = const AndroidKeyVault();
    BackupEncryption.rounds = SealKey.defaultRounds;
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    dir.deleteSync(recursive: true);
  });

  /// Answers with each of [tries] in turn, then gives up.
  AskPassphrase answer(List<String> tries, {List<bool>? seen}) =>
      (opens) async {
        for (final each in tries) {
          final right = await opens(each);
          seen?.add(right);
          if (right) return true;
        }
        return false;
      };

  Matcher refusedAs(BackupErrorCode code) =>
      throwsA(isA<BackupValidationError>().having((e) => e.code, 'code', code));

  Matcher failsAs(BackupProblem problem) =>
      throwsA(isA<BackupFailure>().having((e) => e.problem, 'why', problem));

  Future<Uint8List> todaysFile() async =>
      (await dated.read('platelog_2026-12-14.platelog'))!;

  test('off: everything as it was', () async {
    expect(await BackupEncryption.state(), BackupLock.off);
    expect((await BackupService.run()).succeeded, isTrue);
    expect(root.names, {
      'platelog_auto_backup.json',
      'platelog_auto_backup.csv',
    });
    expect(dated.names, {'platelog_2026-12-14.json'});
  });

  test(
    'on: every file is locked, and holds what the plain one would',
    () async {
      await BackupEncryption.turnOn(passphrase);
      expect(await BackupEncryption.state(), BackupLock.on);
      final outcome = await BackupService.run();
      expect(outcome.succeeded, isTrue);
      // No CSV either: the same sets for anyone to read.
      expect(root.names, {'platelog_auto_backup.platelog'});
      expect(dated.names, {'platelog_2026-12-14.platelog'});
      final last = (await BackupService.lastVerification())!;
      expect((last.ok, last.fileName), (true, 'platelog_2026-12-14.platelog'));
      expect(last.workouts, greaterThan(50));

      final file = await todaysFile();
      for (final word in ['Bench', 'exercise_sets', passphrase]) {
        expect(latin1.decode(file), isNot(contains(word)));
      }
      final read = await BackupService.readBackupFile(file);
      final now = await BackupService.exportAll();
      expect(
        (read.backup['integrity'] as Map)['sha256'],
        (now['integrity'] as Map)['sha256'],
      );

      // A second one that day replaces the first, as a plain one does.
      await BackupService.run();
      expect(dated.names, {'platelog_2026-12-14.platelog'});
      expect(await BackupService.datedBackups(), hasLength(1));
    },
  );

  test('the export by hand and the copy before a restore are too, the zip is '
      'not', () async {
    await BackupEncryption.turnOn(passphrase);
    expect(await BackupService.exportToDownloads('all.json'), 'all.platelog');
    final safety = await BackupService.writeSafetyCopy();
    expect(safety, endsWith('.platelog'));
    for (final name in ['all.platelog', safety]) {
      expect(SealedHeader.isStartOf((await root.read(name))!), isTrue);
    }
    await BackupService.exportZipToDownloads('all.zip');
    final zip = await BackupService.readBackupFile(
      (await root.read('all.zip'))!,
    );
    expect(zip.summary.workouts, greaterThan(50));
  });

  test(
    'without the key nothing is written, least of all a readable file',
    () async {
      await BackupEncryption.turnOn(passphrase);
      vault.isAnotherPhone = true;
      expect(await BackupEncryption.state(), BackupLock.keyMissing);
      final outcome = await BackupService.run();
      expect(outcome.failure!.problem, BackupProblem.keyMissing);
      expect(
        (await BackupService.lastVerification())!.failure!.problem,
        BackupProblem.keyMissing,
      );
      await expectLater(
        BackupService.exportToDownloads('all.json'),
        failsAs(BackupProblem.keyMissing),
      );
      await expectLater(
        BackupService.writeSafetyCopy(),
        failsAs(BackupProblem.keyMissing),
      );
      expect({...root.names, ...dated.names}, isEmpty);
      // The zip is readable on purpose, and needs no key.
      expect(await BackupService.exportZipToDownloads('all.zip'), 'all.zip');

      // Set again, it goes on.
      await BackupEncryption.turnOn(passphrase);
      expect((await BackupService.run()).succeeded, isTrue);
    },
  );

  group('opening one', () {
    late Uint8List file;

    setUp(() async {
      await BackupEncryption.turnOn(passphrase);
      await BackupService.run();
      file = await todaysFile();
    });

    test('on this phone needs no passphrase', () async {
      final read = await BackupService.readBackupFile(
        file,
        ask: (_) => fail('asked for it'),
      );
      expect(read.summary.workouts, greaterThan(50));
    });

    test('on another phone needs it, as many times as it takes', () async {
      vault.isAnotherPhone = true;
      final seen = <bool>[];
      final read = await BackupService.readBackupStream(
        Stream.fromIterable([file.sublist(0, 3), file.sublist(3)]),
        ask: answer(['panca', 'Panca piana 2026', ' $passphrase '], seen: seen),
      );
      expect(seen, [false, false, true]);
      expect(read.summary.workouts, greaterThan(50));
      await expectLater(
        BackupService.readBackupFile(file, ask: answer(['no'])),
        throwsA(isA<PassphraseNotGiven>()),
      );
      await expectLater(
        BackupService.readBackupFile(file),
        throwsA(isA<PassphraseNotGiven>()),
      );
    });

    test('made with an earlier passphrase needs that one', () async {
      await BackupEncryption.turnOn('un’altra frase');
      final read = await BackupService.readBackupFile(
        file,
        ask: answer(['un’altra frase', passphrase]),
      );
      expect(read.summary.workouts, greaterThan(50));
    });

    test('and restores like any other', () async {
      final before = await BackupService.exportAll();
      final sets = await db.query('exercise_sets');
      final read = await BackupService.readBackupFile(file);
      expect(read.backup['tables'], jsonDecode(jsonEncode(before['tables'])));
      await db.delete('exercise_sets');
      await BackupService.trialRestore(read.backup, file: read.file);
      await BackupService.restoreUndoable(read.backup, file: read.file);
      expect(await db.query('exercise_sets'), hasLength(sets.length));
    });

    test('damaged, newer, or of photos: refused in words', () async {
      final damaged = Uint8List.fromList(file)..[file.length ~/ 2] ^= 1;
      await expectLater(
        BackupService.readBackupFile(damaged),
        refusedAs(BackupErrorCode.sealedDamaged),
      );
      await expectLater(
        BackupService.readBackupFile(Uint8List.sublistView(file, 0, 60)),
        refusedAs(BackupErrorCode.sealedDamaged),
      );
      final newer = latin1
          .decode(file)
          .replaceFirst('"version":1', '"version":2');
      await expectLater(
        BackupService.readBackupFile(latin1.encode(newer)),
        refusedAs(BackupErrorCode.sealedNewer),
      );
      final photos = await sealBytes(
        Uint8List(10),
        kind: SealedKind.photos,
        key: (await BackupEncryption.key())!,
      );
      await expectLater(
        BackupService.readBackupFile(photos),
        refusedAs(BackupErrorCode.photos),
      );
    });

    test('with something else inside: said as it is, not as a wrong '
        'passphrase', () async {
      vault.isAnotherPhone = true;
      final key = await SealKey.derive(passphrase, rounds: 10);
      final other = await sealBytes(
        Uint8List.fromList(gzip.encode(utf8.encode('{"a": 1}'))),
        kind: SealedKind.backup,
        key: key,
      );
      await expectLater(
        BackupService.readBackupFile(other, ask: answer([passphrase])),
        refusedAs(BackupErrorCode.notBackup),
      );
    });
  });

  group('the readable copies from before', () {
    setUp(() async {
      now = DateTime(2026, 12, 13, 18);
      await BackupService.run();
      now = DateTime(2026, 12, 14, 18);
      await root.write('mine.json', utf8.encode('{}'));
      await BackupEncryption.turnOn(passphrase);
    });

    test(
      'go once an encrypted one has passed, the lifter\'s own stay',
      () async {
        await BackupService.run();
        expect(await BackupService.countPlainCopies(), 3);
        expect(await BackupService.deletePlainCopies(), 0);
        expect(root.names, {'mine.json', 'platelog_auto_backup.platelog'});
        expect(dated.names, {'platelog_2026-12-14.platelog'});
        expect(
          [for (final e in await BackupService.datedBackups()) e.fileName],
          ['platelog_2026-12-14.platelog'],
        );
      },
    );

    test('stay while the last backup is not a good encrypted one', () async {
      expect(await BackupService.deletePlainCopies(), 3);
      dated.fault = Fault.dropped;
      expect((await BackupService.run()).succeeded, isFalse);
      dated.fault = null;
      expect(await BackupService.deletePlainCopies(), 3);
      expect(dated.names, contains('platelog_2026-12-13.json'));
    });
  });

  test(
    'turned off: readable again, and the old ones need the passphrase',
    () async {
      await BackupEncryption.turnOn(passphrase);
      await BackupService.run();
      await BackupEncryption.turnOff();
      expect(await BackupEncryption.state(), BackupLock.off);
      expect(vault.isEmpty, isTrue);
      expect((await BackupService.run()).succeeded, isTrue);
      expect(dated.names, {
        'platelog_2026-12-14.platelog',
        'platelog_2026-12-14.json',
      });
      final file = await todaysFile();
      await expectLater(
        BackupService.readBackupFile(file),
        throwsA(isA<PassphraseNotGiven>()),
      );
      await BackupService.readBackupFile(file, ask: answer([passphrase]));
    },
  );

  test('the key is stored wrapped, and is in no backup', () async {
    await BackupEncryption.turnOn(passphrase);
    final prefs = await SharedPreferences.getInstance();
    final record =
        jsonDecode(prefs.getString(BackupEncryption.prefsKey)!) as Map;
    final key = (await BackupEncryption.key())!;
    // What is stored isn't the key itself.
    expect(record['key'], isNot(base64.encode(key.bytes)));
    final text = jsonEncode(await BackupService.exportAll());
    expect(text, isNot(contains(BackupEncryption.prefsKey)));
    expect(text, isNot(contains('${record['key']}')));
    expect(text, isNot(contains(base64.encode(key.bytes))));
  });
}
