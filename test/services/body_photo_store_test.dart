import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/photo_measure.dart';
import 'package:gym_app/services/body_photo_store.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory dir;
  late Directory photos;
  final store = BodyPhotoStore();

  setUp(() {
    dir = Directory.systemTemp.createTempSync('body_photos');
    photos = Directory(p.join(dir.path, 'store'));
    BodyPhotoStore.directoryOverride = () async => photos;
  });

  tearDown(() {
    BodyPhotoStore.directoryOverride = null;
    dir.deleteSync(recursive: true);
  });

  /// A photo as a phone writes it: lying on its side, with a rotation tag
  /// and the place it was taken. Its top left, once upright, is red.
  String phonePhoto() {
    final image = img.Image(width: 2400, height: 1800);
    img.fill(image, color: img.ColorRgb8(20, 40, 200));
    // Orientation 6: the stored left edge is the top once shown.
    img.fillRect(
      image,
      x1: 0,
      y1: 1500,
      x2: 300,
      y2: 1799,
      color: img.ColorRgb8(230, 20, 20),
    );
    image.exif.imageIfd.orientation = 6;
    image.exif.gpsIfd['GPSLatitude'] = img.IfdValueAscii('45.46');
    image.exif.imageIfd['Make'] = img.IfdValueAscii('PhoneMaker');
    final file = File(p.join(dir.path, 'IMG_1.jpg'))
      ..writeAsBytesSync(img.encodeJpg(image));
    return file.path;
  }

  test('a photo comes in upright, smaller, and without its metadata', () async {
    final source = phonePhoto();
    expect(
      String.fromCharCodes(File(source).readAsBytesSync()),
      contains('PhoneMaker'),
    );

    final photo = await store.add(source, PhotoView.front);
    expect((photo.width, photo.height), (1200, 1600));

    final bytes = photo.file.readAsBytesSync();
    final text = String.fromCharCodes(bytes);
    expect(text, isNot(contains('PhoneMaker')));
    expect(text, isNot(contains('45.46')));
    expect(text, isNot(contains('Exif')));
    final read = img.decodeJpg(bytes)!;
    expect(read.getPixel(60, 60).r, greaterThan(180), reason: 'upright');
    expect(read.getPixel(1100, 60).b, greaterThan(150));
    // The original is not touched.
    expect(File(source).existsSync(), isTrue);
  });

  test('points are saved, photos deleted one by one and all at once', () async {
    final source = phonePhoto();
    final first = await store.add(
      source,
      PhotoView.front,
      at: DateTime(2026, 10, 1),
    );
    final second = await store.add(
      source,
      PhotoView.side,
      at: DateTime(2026, 12, 1),
    );
    await store.save(
      first.withPoints(
        first.points.withLevel(PhotoLevel.waist, left: (x: .31, y: .42)),
      ),
    );

    var loaded = await store.load();
    expect(
      [for (final photo in loaded) photo.view],
      [PhotoView.front, PhotoView.side],
    );
    expect(loaded.first.points.levels[PhotoLevel.waist]!.$1.x, .31);

    await store.delete(second);
    expect(second.file.existsSync(), isFalse);
    loaded = await store.load();
    expect(loaded, hasLength(1));

    await store.deleteAll();
    expect(photos.existsSync(), isFalse);
    expect(await store.load(), isEmpty);
  });

  test(
    'something that is not a picture is refused and leaves nothing',
    () async {
      final file = File(p.join(dir.path, 'notes.jpg'))
        ..writeAsStringSync('not a picture');
      await expectLater(
        store.add(file.path, PhotoView.front),
        throwsFormatException,
      );
      expect(await store.load(), isEmpty);
      expect(
        photos.listSync().whereType<File>().where(
          (f) => f.path.endsWith('jpg'),
        ),
        isEmpty,
      );
    },
  );

  test('a damaged index or a missing file never throws', () async {
    final photo = await store.add(phonePhoto(), PhotoView.back);
    photo.file.deleteSync();
    expect(await store.load(), isEmpty);
    File(p.join(photos.path, 'index.json')).writeAsStringSync('{');
    expect(await store.load(), isEmpty);
  });

  test("Android's cloud backup leaves the photos' folder out", () {
    const folder = 'path="app_flutter/${BodyPhotoStore.folder}/"';
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android:fullBackupContent="@xml/backup_rules"'));
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
    for (final name in ['backup_rules', 'data_extraction_rules']) {
      final rules = File('android/app/src/main/res/xml/$name.xml')
          .readAsStringSync();
      expect(rules, contains('<exclude domain="root" $folder />'));
    }
  });

  test('two photos with the same time are both kept', () async {
    final source = phonePhoto();
    final at = DateTime(2026, 12, 28, 9);
    final first = await store.add(source, PhotoView.front, at: at);
    final second = await store.add(source, PhotoView.side, at: at);
    expect(second.file.path, isNot(first.file.path));

    final kept = await store.load();
    expect(
      {for (final photo in kept) photo.view},
      {PhotoView.front, PhotoView.side},
    );
    await store.delete(first);
    expect((await store.load()).single.view, PhotoView.side);
    expect(second.file.existsSync(), isTrue);
  });

  // A row of drags each saves without waiting for the one before, from
  // whichever screen's store.
  test('quick changes all land, and a load waits for them', () async {
    final source = phonePhoto();
    final first = await store.add(source, PhotoView.front);
    final second = await store.add(source, PhotoView.side);
    final saves = [
      for (var i = 0; i < 20; i++)
        BodyPhotoStore().save(
          (i.isEven ? first : second).withPoints(
            (i.isEven ? first : second).points.withLevel(
              PhotoLevel.waist,
              left: (x: i / 100, y: .4),
            ),
          ),
        ),
    ];
    final loaded = await store.load();
    expect(
      [for (final photo in loaded) photo.points.levels[PhotoLevel.waist]!.$1.x],
      [.18, .19],
    );
    await Future.wait(saves);
  });

  test('a photo that could not be put on record leaves no file', () async {
    final source = phonePhoto();
    await store.add(source, PhotoView.front);
    // Nothing can be written over the index while a folder has its name.
    final index = File(p.join(photos.path, 'index.json'))..deleteSync();
    Directory(index.path).createSync();
    await expectLater(
      store.add(source, PhotoView.side),
      throwsA(isA<FileSystemException>()),
    );
    expect(
      photos.listSync().where((f) => f.path.endsWith('.jpg')),
      hasLength(1),
    );
    // And the next one doesn't trip over it.
    Directory(index.path).deleteSync();
    await store.add(source, PhotoView.side);
    expect(await store.load(), hasLength(1));
  });

  test('the view asked for outlives the app', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await BodyPhotoStore.askedView(), PhotoView.front);
    await BodyPhotoStore.rememberAsked(PhotoView.side);
    // A new process reads it from the disk again.
    SharedPreferences.resetStatic();
    expect(await BodyPhotoStore.askedView(), PhotoView.side);
  });
}
