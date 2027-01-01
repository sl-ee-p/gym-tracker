import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../crypto/sealed_file.dart';
import 'backup_encryption.dart';
import 'body_photo_store.dart';
import 'device_storage.dart';
import 'export_service.dart';

enum PhotoArchiveProblem {
  /// Not an encrypted file of this app.
  notArchive,

  /// An encrypted backup: Settings restores those.
  backup,

  /// From a newer version of the app.
  newer,

  /// It opened, but what is in it can't be used; or its start can't be read.
  damaged,

  /// The archive that was just made doesn't read back as it was written.
  notWritten,
}

class PhotoArchiveException implements Exception {
  const PhotoArchiveException(this.problem);

  final PhotoArchiveProblem problem;

  @override
  String toString() => 'PhotoArchiveException(${problem.name})';
}

/// Body photos on their way to another phone (plan 13, E4): all of them and
/// their points in one encrypted file, which the lifter makes, moves and brings
/// in by hand. The one way they leave the app.
///
/// Inside is a zip of the pictures as they are and an index. Everything goes
/// through files, a piece at a time: a hundred photos aren't in memory
/// together. What is in the making stays in the photos' own private folder.
class PhotoArchive {
  PhotoArchive({BodyPhotoStore? store}) : _store = store ?? BodyPhotoStore();

  final BodyPhotoStore _store;

  static const _index = 'index.json';
  static const _maxIndexBytes = 5 << 20;

  /// Far above any photo of this app: those are 1600 pixels at the most.
  static const _maxPhotoBytes = 20 << 20;
  static const _maxPhotos = 10000;

  static final _photoName = RegExp(r'^[0-9]{1,20}(_[0-9]{1,6})?\.jpg$');

  /// Puts a file in Downloads and returns where; replaced in tests.
  @visibleForTesting
  static Future<String> Function({required String fileName, required File file})
  save = ExportService.exportFileToDownloads;

  /// Hands over a copy of what is in Downloads; replaced in tests.
  @visibleForTesting
  static Future<bool?> Function(String, Future<bool> Function(File)) readBack =
      ExportService.withDownloaded<bool>;

  /// Writes every photo to Downloads as [fileName], locked with [passphrase],
  /// checks that it reads back, and returns where it is.
  Future<String> make(String fileName, String passphrase) =>
      _store.withPhotos((photos, folder) async {
        var size = 0;
        for (final photo in photos) {
          size += await photo.file.length();
        }
        // The zip, the archive, and its copy on the way to Downloads.
        final free = await DeviceStorage.freeBytes(folder.path);
        if (free != null && free < 3 * size) {
          throw StorageFull(needed: 3 * size, free: free);
        }
        final sealed = p.join(folder.path, 'sealed');
        final print = await compute(_pack, (
          entries: [for (final photo in photos) BodyPhotoStore.toEntry(photo)],
          files: [for (final photo in photos) photo.file.path],
          zip: p.join(folder.path, 'zip'),
          sealed: sealed,
          passphrase: passphrase,
          rounds: BackupEncryption.rounds,
        ));
        final location = await save(fileName: fileName, file: File(sealed));
        final same = await readBack(
          location.split('/').last,
          (copy) async => await compute(_print, copy.path) == print,
        );
        if (same != true) {
          throw const PhotoArchiveException(PhotoArchiveProblem.notWritten);
        }
        return location;
      });

  /// Zips and seals, and returns the fingerprint of the result.
  static Future<String> _pack(
    ({
      List<Map<String, Object?>> entries,
      List<String> files,
      String zip,
      String sealed,
      String passphrase,
      int rounds,
    })
    job,
  ) async {
    // Stored, not packed: a JPEG doesn't get any smaller.
    final zip = ZipFileEncoder()..create(job.zip, level: ZipFileEncoder.store);
    zip.addArchiveFile(
      ArchiveFile.string(_index, jsonEncode({'photos': job.entries})),
    );
    for (final path in job.files) {
      await zip.addFile(File(path), p.basename(path), ZipFileEncoder.store);
    }
    await zip.close();
    final key = await SealKey.derive(job.passphrase, rounds: job.rounds);
    await _pour(
      sealStream(File(job.zip).openRead(), kind: SealedKind.photos, key: key),
      File(job.sealed),
    );
    await File(job.zip).delete();
    return _print(job.sealed);
  }

  static Future<void> _pour(Stream<List<int>> from, File to) async {
    final sink = await to.open(mode: FileMode.write);
    try {
      await for (final piece in from) {
        await sink.writeFrom(piece);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  static Future<String> _print(String path) async =>
      '${await sha256.bind(File(path).openRead()).first}';

  /// Adds the photos of the archive in [file] that aren't here yet. [ask] gets
  /// a function that tries a passphrase, as for a backup. Nothing is changed
  /// before the whole archive has been opened and every picture in it looked
  /// at. Null when the lifter gives up. Throws a [PhotoArchiveException].
  Future<({int added, int known})?> bringIn(
    Stream<List<int>> file, {
    required Future<bool> Function(Future<bool> Function(String) opens) ask,
  }) => _store.withPhotos((photos, folder) async {
    final sealed = File(p.join(folder.path, 'sealed'));
    await _pour(_onlyOurs(file), sealed);
    final start = await sealed
        .openRead(0, 1024)
        .fold(BytesBuilder(), (all, chunk) => all..add(chunk));
    final SealedHeader header;
    try {
      header =
          SealedHeader.read(start.takeBytes()) ??
          (throw const SealedFileException(SealedProblem.damaged));
    } on SealedFileException catch (e) {
      throw PhotoArchiveException(
        e.problem == SealedProblem.newer
            ? PhotoArchiveProblem.newer
            : PhotoArchiveProblem.damaged,
      );
    }
    if (header.kind != SealedKind.photos) {
      throw const PhotoArchiveException(PhotoArchiveProblem.backup);
    }

    final out = Directory(p.join(folder.path, 'photos'));
    PhotoArchiveException? refusal;
    List<Map<String, dynamic>>? entries;
    final opened = await ask((passphrase) async {
      if (await out.exists()) await out.delete(recursive: true);
      await out.create();
      try {
        entries = await compute(_unpack, (
          sealed: sealed.path,
          zip: p.join(folder.path, 'zip'),
          out: out.path,
          passphrase: passphrase,
        ));
      } on SealedFileException {
        return false;
      } on PhotoArchiveException catch (e) {
        // The passphrase was right.
        refusal = e;
      }
      return true;
    });
    if (refusal != null) throw refusal!;
    if (!opened || entries == null) return null;

    final incoming = <BodyPhoto>[];
    for (final entry in entries!) {
      final photo = BodyPhotoStore.fromEntry(entry, out);
      if (photo == null || !await _isPicture(photo)) throw _damaged;
      incoming.add(photo);
    }
    final added = await _store.takeIn(incoming, photos);
    return (added: added, known: incoming.length - added);
  });

  static const _damaged = PhotoArchiveException(PhotoArchiveProblem.damaged);

  /// [file] as long as it begins like one of ours: a film picked by mistake is
  /// turned down before it is copied.
  static Stream<List<int>> _onlyOurs(Stream<List<int>> file) async* {
    final start = BytesBuilder();
    bool? isOurs;
    await for (final chunk in file) {
      if (isOurs == null) {
        start.add(chunk);
        isOurs = SealedHeader.isStartOf(start.toBytes());
        if (isOurs == false) break;
      }
      yield chunk;
    }
    if (isOurs != true) {
      throw const PhotoArchiveException(PhotoArchiveProblem.notArchive);
    }
  }

  /// Opens the archive, and writes the pictures its index names to `out`.
  /// Returns the index. No name or size in there is trusted.
  static Future<List<Map<String, dynamic>>> _unpack(
    ({String sealed, String zip, String out, String passphrase}) job,
  ) async {
    final sealed = File(job.sealed);
    final start = await sealed
        .openRead(0, 1024)
        .fold(BytesBuilder(), (all, chunk) => all..add(chunk));
    final header = SealedHeader.read(start.takeBytes())!;
    final key = await SealKey.derive(
      job.passphrase,
      salt: header.salt,
      rounds: header.rounds,
    );
    await _pour(
      openStream(
        sealed.openRead(header.bytes.length),
        header: header,
        key: key,
      ),
      File(job.zip),
    );
    final input = InputFileStream(job.zip);
    try {
      final archive = ZipDecoder().decodeStream(input);
      final index = archive.find(_index);
      if (index == null || index.size > _maxIndexBytes) throw _damaged;
      final entries =
          ((jsonDecode(utf8.decode(index.readBytes()!))
                      as Map<String, dynamic>)['photos']
                  as List)
              .cast<Map<String, dynamic>>();
      if (entries.length > _maxPhotos) throw _damaged;
      final seen = <String>{};
      for (final entry in entries) {
        final name = entry['file'] as String;
        final file = archive.find(name);
        if (!_photoName.hasMatch(name) ||
            !seen.add(name) ||
            file == null ||
            file.size > _maxPhotoBytes) {
          throw _damaged;
        }
        final output = OutputFileStream(p.join(job.out, name));
        file.writeContent(output);
        await output.close();
      }
      return entries;
    } on PhotoArchiveException {
      rethrow;
    } catch (e) {
      debugPrint('The archive of photos makes no sense: $e');
      throw _damaged;
    } finally {
      await input.close();
      await File(job.zip).delete();
    }
  }

  /// Whether the file is a picture of the size its entry says.
  static Future<bool> _isPicture(BodyPhoto photo) async {
    ui.ImageDescriptor? picture;
    ui.Codec? codec;
    ui.Image? image;
    try {
      picture = await ui.ImageDescriptor.encoded(
        await ui.ImmutableBuffer.fromFilePath(photo.file.path),
      );
      if (picture.width != photo.width || picture.height != photo.height) {
        return false;
      }
      codec = await picture.instantiateCodec(targetWidth: 64);
      image = (await codec.getNextFrame()).image;
      return true;
    } on Exception catch (e) {
      debugPrint('Not a picture: $e');
      return false;
    } finally {
      image?.dispose();
      codec?.dispose();
      picture?.dispose();
    }
  }
}
