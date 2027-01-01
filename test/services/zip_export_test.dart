// Plan 13 D3: "Everything (.zip)" and restoring from it. Real SQLite, a
// folder standing in for Downloads.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/backup_verification.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/file_share.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/folder_backup_store.dart';

/// A sound zip, whose backup isn't quite the one that went in.
Uint8List _packedWrong(
  ({Uint8List json, Map<String, String> others}) contents,
) {
  final json = Uint8List.fromList(contents.json)..last = 0x20;
  return ZipEncoder().encodeBytes(
    Archive()..addFile(ArchiveFile.bytes(BackupService.zippedBackup, json)),
  );
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late Database db;
  late FaultyStore root;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('zip_export');
    db = await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db'));
    DatabaseHelper.setDatabaseForTesting(db);
    await DatabaseHelper().importAllTables(
      jsonDecode(
        File('test/fixtures/synthetic_history.json').readAsStringSync(),
      ) as Map<String, dynamic>,
    );
    await db.update('exercises', {'name': 'Più forza 💪'}, where: 'id = 1');
    BackupService.rootStore = root = FaultyStore(
      Directory(p.join(dir.path, 'root'))..createSync(),
    );
  });

  tearDown(() async {
    BackupService.rootStore = const DownloadsBackupFileStore.root();
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<Uint8List> export() async {
    expect(await BackupService.exportZipToDownloads('all.zip'), 'all.zip');
    return (await root.read('all.zip'))!;
  }

  Future<ReadableBackup> read(List<int> bytes, {int chunk = 1 << 16}) =>
      BackupService.readBackupStream(
        Stream.fromIterable([
          for (var i = 0; i < bytes.length; i += chunk)
            bytes.sublist(i, math.min(i + chunk, bytes.length)),
        ]),
      );

  Matcher refusedAs(BackupErrorCode code) =>
      throwsA(isA<BackupValidationError>().having((e) => e.code, 'code', code));

  test('holds the backup first and every spreadsheet as it is', () async {
    final archive = ZipDecoder().decodeBytes(await export());
    expect(
      [for (final file in archive) file.name],
      [
        'platelog_backup.json',
        'platelog_sets.csv',
        'platelog_workouts.csv',
        'platelog_weight.csv',
        'platelog_measurements.csv',
        'platelog_habits.csv',
        'platelog_food.csv',
      ],
    );
    expect(
      utf8.decode(archive.find('platelog_sets.csv')!.readBytes()!),
      await DatabaseHelper().exportAllSetsAsCsv(),
    );
    final last = (await BackupService.lastVerification())!;
    expect((last.ok, last.fileName), (true, 'all.zip'));
    expect(last.workouts, greaterThan(50));
  });

  test('a restore from it is a restore from the JSON', () async {
    final zip = await export();
    await BackupService.exportToDownloads('all.json');
    final json = (await root.read('all.json'))!;
    final fromZip = await read(zip), fromJson = await read(json);
    expect(fromZip.warnings, isEmpty);
    expect(fromZip.summary.sets, fromJson.summary.sets);
    expect(fromZip.backup['tables'], fromJson.backup['tables']);
    expect(fromZip.backup['prefs'], fromJson.backup['prefs']);

    Future<List<Object?>> rows() async => [
      for (final table in DatabaseHelper.dataTables)
        await db.query(table, orderBy: 'id'),
    ];
    // A restore works the record flags out again.
    await BackupService.restore(fromJson.backup);
    final before = await rows();
    await db.delete('exercise_sets');
    await BackupService.trialRestore(fromZip.backup, file: fromZip.file);
    await BackupService.restore(fromZip.backup);
    expect(await rows(), before);
  });

  test('read a byte at a time as well', () async {
    final zip = await export();
    // The first bytes one by one, where it is told from another file.
    final backup = await BackupService.readBackupStream(
      Stream.fromIterable([
        for (var i = 0; i < 80; i++) [zip[i]],
        zip.sublist(80),
      ]),
    );
    expect(backup.summary.workouts, greaterThan(50));
  });

  test('cut short anywhere, or changed inside: refused in words', () async {
    final zip = await export();
    for (final part in [.1, .5, .9, .999]) {
      await expectLater(
        read(zip.sublist(0, (zip.length * part).round())),
        refusedAs(BackupErrorCode.truncated),
        reason: '$part',
      );
    }
    final changed = Uint8List.fromList(zip);
    changed[zip.length ~/ 3] ^= 0xff;
    await expectLater(read(changed), refusedAs(BackupErrorCode.truncated));

    // One digit of a weight, in a zip that doesn't compress: it still opens,
    // and only the checksum knows.
    final json = ZipDecoder()
        .decodeBytes(zip)
        .find(BackupService.zippedBackup)!
        .readBytes()!;
    final stored = ZipEncoder().encodeBytes(
      Archive()..addFile(
        ArchiveFile.noCompress(BackupService.zippedBackup, json.length, json),
      ),
    );
    expect((await read(stored)).summary.workouts, greaterThan(50));
    final at = latin1.decode(stored).indexOf('"weight": 6') + 10;
    expect(at, greaterThan(10));
    stored[at] = '7'.codeUnitAt(0);
    await expectLater(read(stored), refusedAs(BackupErrorCode.truncated));
  });

  test('another zip is turned down at its first bytes', () async {
    final other = ZipEncoder().encodeBytes(
      Archive()..addFile(ArchiveFile.string('holiday.txt', 'x' * 1000)),
    );
    var asked = 0;
    Stream<List<int>> endless() async* {
      for (var i = 0; i < 60; i += 10) {
        yield other.sublist(i, i + 10);
      }
      for (; asked < 1000; asked++) {
        yield List.filled(1 << 16, 0);
      }
    }

    await expectLater(
      BackupService.readBackupStream(endless()),
      refusedAs(BackupErrorCode.notJson),
    );
    expect(asked, lessThan(5));
    // Too few bytes to be anything.
    await expectLater(
      read([0x50, 0x4b, 3]),
      refusedAs(BackupErrorCode.notJson),
    );
  });

  for (final fault in [Fault.cut, Fault.dropped, Fault.writeThrows]) {
    test('storage that fails ($fault) is a failed backup', () async {
      root.fault = fault;
      await expectLater(
        BackupService.exportZipToDownloads('all.zip'),
        throwsA(isA<BackupFailure>()),
      );
      expect((await BackupService.lastVerification())!.ok, isFalse);
    });
  }

  test('packed wrong: found by opening it again after writing', () async {
    final right = BackupService.zipper;
    BackupService.zipper = _packedWrong;
    addTearDown(() => BackupService.zipper = right);
    await expectLater(
      export(),
      throwsA(
        isA<BackupFailure>()
            .having((e) => e.problem, 'problem', BackupProblem.damaged)
            .having((e) => e.fileName, 'file', 'all.zip'),
      ),
    );
    expect((await BackupService.lastVerification())!.ok, isFalse);
  });

  group('Share', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('com.slp.platelog/share');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    Object? answer = true;

    setUp(() {
      calls.clear();
      answer = true;
      FileShare.addressOf = (name) async =>
          name == 'gone.json' ? null : Uri.parse('content://media/1');
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (answer is Exception) throw answer! as Exception;
        return answer;
      });
    });

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('hands over the address and the kind of file', () async {
      expect(await FileShare.share('a.zip', mimeType: 'application/zip'), true);
      expect(calls.single.arguments, {
        'uri': 'content://media/1',
        'mimeType': 'application/zip',
      });
    });

    test('a file that is gone, or a phone that can’t: false', () async {
      expect(await FileShare.share('gone.json', mimeType: 'x/y'), isFalse);
      expect(calls, isEmpty);
      answer = false;
      expect(await FileShare.share('a.json', mimeType: 'x/y'), isFalse);
      answer = PlatformException(code: 'no');
      expect(await FileShare.share('a.json', mimeType: 'x/y'), isFalse);
    });
  });
}
