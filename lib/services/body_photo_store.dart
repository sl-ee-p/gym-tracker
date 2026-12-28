import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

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

/// The body photos: JPEGs and an index in the app's private folder.
///
/// They are kept out of the database on purpose, so no backup or export can
/// carry them, and out of Android's cloud backup (`backup_rules.xml`,
/// `data_extraction_rules.xml`): the Photos tab promises that they never
/// leave the phone.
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

  /// Every photo, oldest first. One whose file is gone is left out.
  Future<List<BodyPhoto>> load() async {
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
      if (entry is! Map<String, dynamic>) continue;
      final name = entry['file'], date = entry['date'];
      final view = PhotoView.values.asNameMap()[entry['view']];
      final width = entry['width'], height = entry['height'];
      final at = date is String ? DateTime.tryParse(date) : null;
      if (name is! String || view == null || at == null) continue;
      if (width is! int || height is! int || width < 1 || height < 1) continue;
      final file = File(p.join(directory.path, p.basename(name)));
      if (!await file.exists()) continue;
      final points = entry['points'];
      photos.add(
        BodyPhoto(
          file: file,
          view: view,
          date: at,
          width: width,
          height: height,
          points: points is Map<String, dynamic>
              ? PhotoPoints.fromJson(view, points)
              : PhotoPoints.initial(view),
        ),
      );
    }
    photos.sort((a, b) => a.date.compareTo(b.date));
    return photos;
  }

  /// Copies the picture at [path] in: upright, smaller, and without its
  /// metadata, so the place it was taken doesn't come along. Throws a
  /// [FormatException] when it isn't a picture this can read.
  Future<BodyPhoto> add(String path, PhotoView view, {DateTime? at}) async {
    final directory = await _directory();
    final date = at ?? DateTime.now();
    final file = await _unused(directory, '${date.microsecondsSinceEpoch}');
    final size = await compute(_import, (path, file.path));
    if (size == null) throw const FormatException('Not a readable picture');
    final photo = BodyPhoto(
      file: file,
      view: view,
      date: date,
      width: size.$1,
      height: size.$2,
      points: PhotoPoints.initial(view),
    );
    await _write([...await load(), photo]);
    return photo;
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

  static (int, int)? _import((String, String) job) {
    final (from, to) = job;
    final decoded = img.decodeImage(File(from).readAsBytesSync());
    if (decoded == null) return null;
    var picture = img.bakeOrientation(decoded);
    final long = math.max(picture.width, picture.height);
    if (long > _longSide) {
      picture = img.copyResize(
        picture,
        width: (picture.width * _longSide / long).round(),
        height: (picture.height * _longSide / long).round(),
        interpolation: img.Interpolation.average,
      );
    }
    // A picture with no metadata of its own to write.
    picture
      ..exif = img.ExifData()
      ..iccProfile = null
      ..textData = null;
    final temp = File('$to.part')
      ..writeAsBytesSync(img.encodeJpg(picture, quality: 88), flush: true);
    temp.renameSync(to);
    return (picture.width, picture.height);
  }

  /// Saves [photo]'s points.
  Future<void> save(BodyPhoto photo) async => _write([
    for (final known in await load())
      known.file.path == photo.file.path ? photo : known,
  ]);

  Future<void> delete(BodyPhoto photo) async {
    await _write([
      for (final known in await load())
        if (known.file.path != photo.file.path) known,
    ]);
    if (await photo.file.exists()) await photo.file.delete();
  }

  /// Deletes every photo and the index, and anything a killed import left.
  Future<void> deleteAll() async {
    final directory = await _directory();
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  /// Written beside the old index and moved over it, so a kill leaves one
  /// or the other.
  Future<void> _write(List<BodyPhoto> photos) async {
    final directory = await _directory();
    final temp = File(p.join(directory.path, '$_index.part'));
    await temp.writeAsString(
      jsonEncode([
        for (final photo in photos)
          {
            'file': p.basename(photo.file.path),
            'view': photo.view.name,
            'date': photo.date.toIso8601String(),
            'width': photo.width,
            'height': photo.height,
            'points': photo.points.toJson(),
          },
      ]),
      flush: true,
    );
    await temp.rename(p.join(directory.path, _index));
  }
}
