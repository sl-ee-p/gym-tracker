import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../body/photo_measure.dart';

/// A photo of the lifter's body and the points put on it.
class BodyPhoto {
  const BodyPhoto({
    required this.file,
    required this.view,
    required this.date,
    required this.width,
    required this.height,
    required this.points,
  });

  final File file;
  final PhotoView view;
  final DateTime date;

  /// In pixels.
  final int width;
  final int height;
  final PhotoPoints points;

  double get aspect => width / height;

  BodyPhoto withPoints(PhotoPoints points) => BodyPhoto(
    file: file,
    view: view,
    date: date,
    width: width,
    height: height,
    points: points,
  );
}

typedef _Pixels = ({int width, int height, ByteData rgba});

/// The body photos: JPEGs and an index in the app's private folder.
///
/// They are kept out of the database on purpose, so no backup or export can
/// carry them, and out of Android's cloud backup (`backup_rules.xml`,
/// `data_extraction_rules.xml`): the Photos tab promises that they leave the
/// app only in an encrypted archive the lifter makes (`PhotoArchive`).
class BodyPhotoStore {
  /// Where they are; the rules above name the same folder.
  static const folder = 'body_photos';
  static const _index = 'index.json';

  /// The longer side, in pixels: enough to place a point to a few
  /// millimetres.
  static const _longSide = 1600;

  static const _askedKey = 'body_photo_asked_view';

  @visibleForTesting
  static Future<Directory> Function()? directoryOverride;

  /// The last piece of work on the index, while there is one. Each reads it,
  /// changes it and writes it back, so two at once would lose one's change,
  /// or trip over the other's file. Shared: every screen makes its own store.
  static Future<void>? _last;

  static Future<T> _inTurn<T>(Future<T> Function() work) {
    final before = _last;
    final result = before == null ? work() : before.then((_) => work());
    late final Future<void> done;
    void end() {
      if (identical(_last, done)) _last = null;
    }

    _last = done = result.then((_) => end(), onError: (_) => end());
    return result;
  }

  /// What a widget test left unfinished never ends: its clock is gone.
  @visibleForTesting
  static void reset() => _last = null;

  /// Keeps the view a photo is about to be taken for: Android may kill the
  /// app behind the camera, and hands the photo over on the next start.
  static Future<void> rememberAsked(PhotoView view) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_askedKey, view.name);
  }

  /// The view last asked for; the front when there is none.
  static Future<PhotoView> askedView() async {
    final prefs = await SharedPreferences.getInstance();
    return PhotoView.values.asNameMap()[prefs.getString(_askedKey)] ??
        PhotoView.front;
  }

  Future<Directory> _directory() async {
    final override = directoryOverride;
    final directory = override != null
        ? await override()
        : Directory(
            p.join((await getApplicationDocumentsDirectory()).path, folder),
          );
    return directory.create(recursive: true);
  }

  /// Every photo, oldest first, with what is still being saved. One whose
  /// file is gone is left out.
  Future<List<BodyPhoto>> load() => _inTurn(_read);

  Future<List<BodyPhoto>> _read() async {
    final directory = await _directory();
    final index = File(p.join(directory.path, _index));
    if (!await index.exists()) return const [];
    final Object? decoded;
    try {
      decoded = jsonDecode(await index.readAsString());
    } on FormatException catch (e) {
      debugPrint('Body photo index unreadable: $e');
      return const [];
    }
    final photos = <BodyPhoto>[];
    for (final entry in decoded is List ? decoded : const <Object?>[]) {
      final photo = fromEntry(entry, directory);
      if (photo != null && await photo.file.exists()) photos.add(photo);
    }
    photos.sort((a, b) => a.date.compareTo(b.date));
    return photos;
  }

  /// The photo an [entry] of the index stands for, in [directory] whatever
  /// path it names; null when it makes no sense.
  static BodyPhoto? fromEntry(Object? entry, Directory directory) {
    if (entry is! Map<String, dynamic>) return null;
    final name = entry['file'], date = entry['date'];
    final view = PhotoView.values.asNameMap()[entry['view']];
    final width = entry['width'], height = entry['height'];
    final at = date is String ? DateTime.tryParse(date) : null;
    if (name is! String || view == null || at == null) return null;
    if (width is! int || height is! int || width < 1 || height < 1) return null;
    final points = entry['points'];
    return BodyPhoto(
      file: File(p.join(directory.path, p.basename(name))),
      view: view,
      date: at,
      width: width,
      height: height,
      points: points is Map<String, dynamic>
          ? PhotoPoints.fromJson(view, points)
          : PhotoPoints.initial(view),
    );
  }

  static Map<String, Object?> toEntry(BodyPhoto photo) => {
    'file': p.basename(photo.file.path),
    'view': photo.view.name,
    'date': photo.date.toIso8601String(),
    'width': photo.width,
    'height': photo.height,
    'points': photo.points.toJson(),
  };

  static const _work = 'work';

  /// Runs [work] on the photos while nothing else can change them, with an
  /// empty folder for what is in the making. It is as private as they are, and
  /// gone afterwards; one a killed app left is emptied by the next.
  Future<T> withPhotos<T>(
    Future<T> Function(List<BodyPhoto> photos, Directory folder) work,
  ) => _inTurn(() async {
    final folder = Directory(p.join((await _directory()).path, _work));
    if (await folder.exists()) await folder.delete(recursive: true);
    await folder.create();
    try {
      return await work(await _read(), folder);
    } finally {
      await folder.delete(recursive: true);
    }
  });

  /// Adds those of [incoming] that aren't here yet, told by the picture, its
  /// view and its date, and returns how many. None replaces or changes one that is here.
  /// Their files are moved from where they are. All of them arrive or none.
  /// Call it inside [withPhotos], with the photos it hands over as [known].
  Future<int> takeIn(List<BodyPhoto> incoming, List<BodyPhoto> known) async {
    final directory = await _directory();
    Future<(Digest, PhotoView, DateTime)> print(BodyPhoto photo) async => (
      await sha256.bind(photo.file.openRead()).first,
      photo.view,
      photo.date,
    );
    final here = {for (final photo in known) await print(photo)};
    final added = <BodyPhoto>[];
    try {
      for (final photo in incoming) {
        if (!here.add(await print(photo))) continue;
        final file = await _unused(
          directory,
          '${photo.date.microsecondsSinceEpoch}',
        );
        added.add(
          BodyPhoto(
            file: await photo.file.rename(file.path),
            view: photo.view,
            date: photo.date,
            width: photo.width,
            height: photo.height,
            points: photo.points,
          ),
        );
      }
      if (added.isNotEmpty) await _write([...known, ...added]);
    } catch (_) {
      // Not in the index, so nothing would ever show or delete them.
      for (final photo in added) {
        if (await photo.file.exists()) await photo.file.delete();
      }
      rethrow;
    }
    return added.length;
  }

  /// Copies the picture at [path] in: upright, smaller, and without its
  /// metadata, so the place it was taken doesn't come along. Throws a
  /// [FormatException] when it isn't a picture this can read.
  Future<BodyPhoto> add(String path, PhotoView view, {DateTime? at}) async {
    final directory = await _directory();
    final date = at ?? DateTime.now();
    final file = await _unused(directory, '${date.microsecondsSinceEpoch}');
    try {
      final picture = await _decode(path);
      await compute(_save, (picture, file.path));
      final photo = BodyPhoto(
        file: file,
        view: view,
        date: date,
        width: picture.width,
        height: picture.height,
        points: PhotoPoints.initial(view),
      );
      await _inTurn(() async => _write([...await _read(), photo]));
      return photo;
    } catch (_) {
      // Not in the index, so nothing would ever show or delete it.
      for (final left in [file, File('${file.path}.part')]) {
        if (await left.exists()) await left.delete();
      }
      rethrow;
    }
  }

  /// A file that isn't there yet: two photos can carry the same time.
  static Future<File> _unused(Directory directory, String name) async {
    for (var i = 1; ; i++) {
      final file = File(
        p.join(directory.path, i == 1 ? '$name.jpg' : '${name}_$i.jpg'),
      );
      if (!await file.exists()) return file;
    }
  }

  /// The picture at [path], upright and no larger than [_longSide]. The
  /// phone's own decoder reads whatever its camera writes (HEIC too), and
  /// straight to the smaller size: a whole one takes over 100 MB.
  static Future<_Pixels> _decode(String path) async {
    ui.Codec? codec;
    ui.Image? image;
    try {
      // instantiateImageCodecWithSize takes ownership of the ImmutableBuffer
      // and disposes it internally.
      codec = await ui.instantiateImageCodecWithSize(
        await ui.ImmutableBuffer.fromFilePath(path),
        getTargetSize: (width, height) {
          final scale = math.min(1, _longSide / math.max(width, height));
          return ui.TargetImageSize(
            width: math.max(1, (width * scale).round()),
            height: math.max(1, (height * scale).round()),
          );
        },
      );
      image = (await codec.getNextFrame()).image;
      final bytes = await image.toByteData();
      if (bytes == null) throw const FormatException('Not a readable picture');
      return (width: image.width, height: image.height, rgba: bytes);
    } on FormatException {
      rethrow;
    } on Exception catch (e) {
      throw FormatException('Not a readable picture: $e');
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }

  /// Written from the pixels alone, so there is no metadata to leave out.
  static void _save((_Pixels, String) job) {
    final (picture, to) = job;
    final jpeg = img.encodeJpg(
      img.Image.fromBytes(
        width: picture.width,
        height: picture.height,
        bytes: picture.rgba.buffer,
        bytesOffset: picture.rgba.offsetInBytes,
        numChannels: 4,
      ),
      quality: 88,
    );
    File('$to.part')
      ..writeAsBytesSync(jpeg, flush: true)
      ..renameSync(to);
  }

  /// Saves [photo]'s points.
  Future<void> save(BodyPhoto photo) => _inTurn(
    () async => _write([
      for (final known in await _read())
        known.file.path == photo.file.path ? photo : known,
    ]),
  );

  Future<void> delete(BodyPhoto photo) => _inTurn(() async {
    await _write([
      for (final known in await _read())
        if (known.file.path != photo.file.path) known,
    ]);
    if (await photo.file.exists()) await photo.file.delete();
  });

  /// Deletes every photo and the index, and anything a killed import left.
  Future<void> deleteAll() => _inTurn(() async {
    final directory = await _directory();
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  /// Written beside the old index and moved over it, so a kill leaves one
  /// or the other.
  Future<void> _write(List<BodyPhoto> photos) async {
    final directory = await _directory();
    final temp = File(p.join(directory.path, '$_index.part'));
    await temp.writeAsString(
      jsonEncode([for (final photo in photos) toEntry(photo)]),
      flush: true,
    );
    await temp.rename(p.join(directory.path, _index));
  }
}
