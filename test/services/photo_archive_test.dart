// Body photos to another phone (plan 13, E4): what goes in comes out byte for
// byte, nothing that is there changes, and a file that is wrong in any way
// changes nothing at all.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/photo_measure.dart';
import 'package:gym_app/crypto/sealed_file.dart';
import 'package:gym_app/services/backup_encryption.dart';
import 'package:gym_app/services/body_photo_store.dart';
import 'package:gym_app/services/device_storage.dart';
import 'package:gym_app/services/export_service.dart';
import 'package:gym_app/services/photo_archive.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const passphrase = 'panca piana 2026';

  late Directory dir, here, there, downloads;
  final store = BodyPhotoStore();

  setUp(() {
    dir = Directory.systemTemp.createTempSync('photo_archive');
    here = Directory(p.join(dir.path, 'here'));
    there = Directory(p.join(dir.path, 'there'));
    downloads = Directory(p.join(dir.path, 'downloads'))..createSync();
    BodyPhotoStore.directoryOverride = () async => here;
    BackupEncryption.rounds = 10;
    PhotoArchive.save = ({required fileName, required file}) async {
      await file.rename(p.join(downloads.path, fileName));
      return 'Downloads/PlateLog/$fileName';
    };
    PhotoArchive.readBack = (name, check) async {
      final file = File(p.join(downloads.path, name));
      return file.existsSync() ? await check(file) : null;
    };
  });

  tearDown(() {
    BodyPhotoStore.directoryOverride = null;
    BackupEncryption.rounds = SealKey.defaultRounds;
    PhotoArchive.save = ExportService.exportFileToDownloads;
    PhotoArchive.readBack = ExportService.withDownloaded<bool>;
    DeviceStorage.freeBytesForTesting = null;
    dir.deleteSync(recursive: true);
  });

  var shade = 0;

  Uint8List jpeg({int width = 60, int height = 80}) {
    final image = img.Image(width: width, height: height);
    img.fill(image, color: img.ColorRgb8(shade++ * 20 % 256, 90, 200));
    return img.encodeJpg(image);
  }

  Future<BodyPhoto> add(PhotoView view, DateTime at) {
    final file = File(p.join(dir.path, 'IMG.jpg'))..writeAsBytesSync(jpeg());
    return store.add(file.path, view, at: at);
  }

  Future<File> make() async {
    final location = await PhotoArchive().make('photos.platelog', passphrase);
    expect(location, 'Downloads/PlateLog/photos.platelog');
    return File(p.join(downloads.path, 'photos.platelog'));
  }

  Future<({int added, int known})?> bringIn(
    List<int> file, {
    List<String> tries = const [passphrase],
  }) => PhotoArchive().bringIn(
    Stream.fromIterable([
      for (var i = 0; i < file.length; i += 1000)
        file.sublist(i, i + 1000 > file.length ? file.length : i + 1000),
    ]),
    ask: (opens) async {
      for (final each in tries) {
        if (await opens(each)) return true;
      }
      return false;
    },
  );

  Matcher refusedAs(PhotoArchiveProblem problem) => throwsA(
    isA<PhotoArchiveException>().having((e) => e.problem, 'problem', problem),
  );

  /// Everything in a folder of photos, to compare before and after.
  Map<String, List<int>> contents(Directory folder) => {
    if (folder.existsSync())
      for (final file in folder.listSync(recursive: true).whereType<File>())
        p.relative(file.path, from: folder.path): file.readAsBytesSync(),
  };

  Future<Uint8List> sealed(
    Map<String, List<int>> files, {
    SealedKind kind = SealedKind.photos,
  }) async {
    final archive = Archive();
    files.forEach(
      (name, bytes) => archive.addFile(ArchiveFile.bytes(name, bytes)),
    );
    return sealBytes(
      ZipEncoder().encodeBytes(archive),
      kind: kind,
      key: await SealKey.derive(passphrase, rounds: 10),
    );
  }

  Map<String, Object?> entry(
    String file, {
    Object? width = 60,
    Object? date = '2026-10-01T08:00:00.000',
  }) => {
    'file': file,
    'view': 'front',
    'date': date,
    'width': width,
    'height': 80,
    'points': PhotoPoints.initial(PhotoView.front).toJson(),
  };

  List<int> index(List<Map<String, Object?>> entries) =>
      utf8.encode(jsonEncode({'photos': entries}));

  test('there and back: the same pictures, dates and points', () async {
    final first = await add(PhotoView.front, DateTime(2026, 10, 1, 8));
    await add(PhotoView.side, DateTime(2026, 12, 1, 8));
    final moved = PhotoPoints.fromJson(PhotoView.front, {
      ...first.points.toJson(),
      'head': [.5, .031],
    });
    await store.save(first.withPoints(moved));
    final before = contents(here);
    final file = await make();
    // Making one leaves everything as it was, and nothing lying around.
    expect(contents(here), before);
    expect(downloads.listSync(), hasLength(1));
    final bytes = file.readAsBytesSync();
    expect(latin1.decode(bytes), isNot(contains('JFIF')));
    expect(latin1.decode(bytes), isNot(contains('.jpg')));

    BodyPhotoStore.directoryOverride = () async => there;
    expect(await bringIn(bytes, tries: ['panca', passphrase]), (
      added: 2,
      known: 0,
    ));
    final arrived = await store.load();
    expect(
      [for (final photo in arrived) (photo.view, photo.date)],
      [
        (PhotoView.front, DateTime(2026, 10, 1, 8)),
        (PhotoView.side, DateTime(2026, 12, 1, 8)),
      ],
    );
    expect(arrived.first.points.toJson(), moved.toJson());
    expect(contents(there), before);
  });

  test('a second time adds nothing, and points placed since stay', () async {
    await add(PhotoView.front, DateTime(2026, 10, 1));
    await add(PhotoView.back, DateTime(2026, 10, 2));
    final bytes = (await make()).readAsBytesSync();
    final kept = (await store.load()).first;
    final points = PhotoPoints.fromJson(PhotoView.front, {
      ...kept.points.toJson(),
      'head': [.4, .02],
    });
    await store.save(kept.withPoints(points));
    final before = contents(here);
    expect(await bringIn(bytes), (added: 0, known: 2));
    expect(contents(here), before);

    // One deleted since comes back, the other isn't doubled.
    await store.delete((await store.load()).last);
    expect(await bringIn(bytes), (added: 1, known: 1));
    expect(await store.load(), hasLength(2));
    expect((await store.load()).first.points.toJson(), points.toJson());
  });

  test('one picture used for two views arrives as two', () async {
    final picture = File(p.join(dir.path, 'IMG.jpg'))
      ..writeAsBytesSync(jpeg());
    for (final (view, day) in [
      (PhotoView.front, 1),
      (PhotoView.side, 1),
      (PhotoView.front, 2),
    ]) {
      await store.add(picture.path, view, at: DateTime(2026, 10, day));
    }
    final bytes = (await make()).readAsBytesSync();
    BodyPhotoStore.directoryOverride = () async => there;
    expect(await bringIn(bytes), (added: 3, known: 0));
    expect(await bringIn(bytes), (added: 0, known: 3));
  });

  test('another photo of the same moment keeps its own file', () async {
    final at = DateTime(2026, 10, 1);
    await add(PhotoView.front, at);
    final bytes = (await make()).readAsBytesSync();
    BodyPhotoStore.directoryOverride = () async => there;
    final mine = await add(PhotoView.front, at);
    final before = mine.file.readAsBytesSync();
    expect(await bringIn(bytes), (added: 1, known: 0));
    expect(mine.file.readAsBytesSync(), before);
    expect({
      for (final photo in await store.load()) photo.file.path,
    }, hasLength(2));
  });

  test('giving up, a wrong file, and a damaged one change nothing', () async {
    await add(PhotoView.front, DateTime(2026, 10, 1));
    final bytes = (await make()).readAsBytesSync();
    BodyPhotoStore.directoryOverride = () async => there;
    await add(PhotoView.front, DateTime(2026, 11, 1));
    final before = contents(there);

    expect(await bringIn(bytes, tries: ['no', 'neither']), isNull);
    expect(await bringIn(bytes.sublist(0, bytes.length - 1)), isNull);
    expect(await bringIn([...bytes]..[bytes.length - 40] ^= 1), isNull);
    await expectLater(
      bringIn(jpeg()),
      refusedAs(PhotoArchiveProblem.notArchive),
    );
    await expectLater(bringIn([]), refusedAs(PhotoArchiveProblem.notArchive));
    await expectLater(
      bringIn(bytes.sublist(0, 40)),
      refusedAs(PhotoArchiveProblem.damaged),
    );
    await expectLater(
      bringIn(await sealed({}, kind: SealedKind.backup)),
      refusedAs(PhotoArchiveProblem.backup),
    );
    await expectLater(
      bringIn(
        latin1.encode(
          latin1.decode(bytes).replaceFirst('"version":1', '"version":2'),
        ),
      ),
      refusedAs(PhotoArchiveProblem.newer),
    );
    expect(contents(there), before);
  });

  group('an archive that opens but makes no sense:', () {
    final good = jpeg();
    for (final (what, files) in [
      ('no index', {'1.jpg': good}),
      ('an index that isn\'t one', {'index.json': utf8.encode('[1')}),
      (
        'a name that climbs out of the folder',
        {
          'index.json': index([entry('../../../1.jpg')]),
          '../../../1.jpg': good,
        },
      ),
      (
        'a name for something else',
        {
          'index.json': index([entry('index.json')]),
        },
      ),
      (
        'a photo that isn\'t in it',
        {
          'index.json': index([entry('1.jpg')]),
        },
      ),
      (
        'the same one twice',
        {
          'index.json': index([entry('1.jpg'), entry('1.jpg')]),
          '1.jpg': good,
        },
      ),
      (
        'a second one that is no picture',
        {
          'index.json': index([entry('1.jpg'), entry('2.jpg')]),
          '1.jpg': good,
          '2.jpg': utf8.encode('not a picture'),
        },
      ),
      (
        'another size than it says',
        {
          'index.json': index([entry('1.jpg', width: 61)]),
          '1.jpg': good,
        },
      ),
      (
        'no date',
        {
          'index.json': index([entry('1.jpg', date: null)]),
          '1.jpg': good,
        },
      ),
    ]) {
      test(what, () async {
        await add(PhotoView.front, DateTime(2026, 11, 1));
        final before = contents(here);
        await expectLater(
          bringIn(await sealed(files)),
          refusedAs(PhotoArchiveProblem.damaged),
        );
        expect(contents(here), before);
        // Nor anything beside the folder.
        expect(File(p.join(dir.path, '1.jpg')).existsSync(), isFalse);
      });
    }

    test('and one with nothing wrong is fine', () async {
      expect(
        await bringIn(
          await sealed({
            'index.json': index([entry('1.jpg')]),
            '1.jpg': good,
          }),
        ),
        (added: 1, known: 0),
      );
    });
  });

  test('one that doesn\'t read back is said to have failed', () async {
    await add(PhotoView.front, DateTime(2026, 10, 1));
    final before = contents(here);
    PhotoArchive.readBack = (name, check) async {
      final file = File(p.join(downloads.path, name));
      file.writeAsBytesSync(file.readAsBytesSync()..last ^= 1);
      return check(file);
    };
    await expectLater(
      PhotoArchive().make('photos.platelog', passphrase),
      refusedAs(PhotoArchiveProblem.notWritten),
    );
    PhotoArchive.readBack = (_, _) async => null;
    await expectLater(
      PhotoArchive().make('photos.platelog', passphrase),
      refusedAs(PhotoArchiveProblem.notWritten),
    );
    expect(contents(here), before);
  });

  test('needs room for itself first', () async {
    await add(PhotoView.front, DateTime(2026, 10, 1));
    DeviceStorage.freeBytesForTesting = (_) async => 100;
    await expectLater(
      PhotoArchive().make('photos.platelog', passphrase),
      throwsA(isA<StorageFull>()),
    );
    expect(downloads.listSync(), isEmpty);
  });

  test('what a killed app left in the making is cleared away', () async {
    await add(PhotoView.front, DateTime(2026, 10, 1));
    final left = File(p.join(here.path, 'work', 'zip'))
      ..createSync(recursive: true);
    await make();
    expect(left.existsSync(), isFalse);
    expect(left.parent.existsSync(), isFalse);
  });
}
