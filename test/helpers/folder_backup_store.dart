import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:gym_app/services/backup_service.dart';
import 'package:path/path.dart' as p;

/// Stands in for `Download/PlateLog/auto/`.
class FolderStore implements BackupFileStore {
  FolderStore(this.dir);

  final Directory dir;

  File _file(String name) => File(p.join(dir.path, name));

  Set<String> get names => {for (final f in dir.listSync()) p.basename(f.path)};

  @override
  Future<String> write(String fileName, String content) async {
    await _file(fileName).writeAsString(content);
    return fileName;
  }

  @override
  Future<String?> read(String fileName) async => _file(fileName).existsSync()
      ? utf8.decode(_file(fileName).readAsBytesSync())
      : null;

  @override
  Future<bool> exists(String fileName) async => _file(fileName).existsSync();

  @override
  Future<bool> delete(String fileName) async {
    if (_file(fileName).existsSync()) _file(fileName).deleteSync();
    return true;
  }
}

/// What can go wrong between a write and the file it should leave.
enum Fault {
  dropped,
  cut,
  cutInLetter,
  stale,
  writeThrows,
  readThrows,
  writeHangs,
  readHangs,
}

/// A [FolderStore] that loses, cuts or refuses files while [fault] is set.
class FaultyStore extends FolderStore {
  FaultyStore(super.dir, {this.fault});

  Fault? fault;

  @override
  Future<String> write(String fileName, String content) async {
    final bytes = utf8.encode(content);
    switch (fault) {
      case Fault.dropped:
        await delete(fileName);
      case Fault.cut:
        await _file(fileName).writeAsBytes(bytes.sublist(0, bytes.length ~/ 2));
      case Fault.cutInLetter:
        // Between the two bytes of the first ù.
        await _file(fileName)
            .writeAsBytes(bytes.sublist(0, bytes.indexOf(0xC3) + 1));
      case Fault.stale:
        await _file(fileName).writeAsString('{"an": "older file"}');
      case Fault.writeThrows:
        throw const FileSystemException('No space left on device');
      case Fault.writeHangs:
        return Completer<String>().future;
      case Fault.readThrows || Fault.readHangs || null:
        return super.write(fileName, content);
    }
    return fileName;
  }

  @override
  Future<String?> read(String fileName) => switch (fault) {
    Fault.readThrows => throw const FileSystemException('Permission denied'),
    Fault.readHangs => Completer<String?>().future,
    _ => super.read(fileName),
  };

  @override
  Future<bool> exists(String fileName) => switch (fault) {
    Fault.readThrows => throw const FileSystemException('Permission denied'),
    Fault.readHangs => Completer<bool>().future,
    _ => super.exists(fileName),
  };
}
