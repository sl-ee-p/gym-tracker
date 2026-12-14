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
  Future<String?> read(String fileName) async =>
      _file(fileName).existsSync() ? _file(fileName).readAsString() : null;

  @override
  Future<bool> delete(String fileName) async {
    if (_file(fileName).existsSync()) _file(fileName).deleteSync();
    return true;
  }
}
