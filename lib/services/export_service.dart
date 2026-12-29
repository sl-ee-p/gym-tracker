import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:media_store_plus/media_store_plus.dart';
import 'package:path_provider/path_provider.dart';

/// UI-free plumbing for writing exported app data to the public Downloads
/// folder (Android, via MediaStore) or the app documents folder (other
/// platforms). Shared by manual JSON export, manual CSV export, and the
/// silent post-workout auto-backup.
class ExportService {
  const ExportService._();

  /// Writes [content] to [fileName] and hands it to platform storage,
  /// returning a short human-readable location description. Throws on
  /// failure — callers decide how to surface that.
  ///
  /// Passing the SAME [fileName] on a later call overwrites the previous
  /// file in place (verified: MediaStore's saveFile deletes-then-recreates
  /// a matching display name in the same folder; the pre-Android-10
  /// fallback is a plain File.copy, which also overwrites). Manual exports
  /// should keep passing a fresh timestamped filename each call so they
  /// keep accumulating as separate files, same as today.
  ///
  /// [subfolder] goes under `Download/PlateLog/` (the dated automatic
  /// backups use `auto`).
  static Future<String> exportToDownloads({
    required String fileName,
    required String content,
    String? subfolder,
  }) {
    return _write(
      fileName: fileName,
      subfolder: subfolder,
      writeTempFile: (file) => file.writeAsString(content),
    );
  }

  static int _tempCounter = 0;

  static Future<Directory> _uniqueTempDir() async {
    final base = await getTemporaryDirectory();
    final nonce = '${DateTime.now().microsecondsSinceEpoch}_${++_tempCounter}';
    final dir = Directory('${base.path}${Platform.pathSeparator}export_$nonce');
    await dir.create(recursive: true);
    return dir;
  }

  /// Reads back a text file this app wrote with [exportToDownloads], or
  /// null if it is gone. MediaStore only hands an app the files it created
  /// itself (and only until it is reinstalled), which is all this needs.
  /// Throws a [FormatException] if the file isn't valid UTF-8.
  static Future<String?> readFromDownloads({
    required String fileName,
    String? subfolder,
  }) async {
    if (Platform.isAndroid) {
      final workDir = await _uniqueTempDir();
      final tempFile =
          File('${workDir.path}${Platform.pathSeparator}read_$fileName');
      try {
        await MediaStore.ensureInitialized();
        MediaStore.appFolder = _appFolder;
        final found = await MediaStore().readFile(
          fileName: fileName,
          tempFilePath: tempFile.path,
          dirType: DirType.download,
          dirName: DirName.download,
          relativePath: _relativePath(subfolder),
        );
        if (!found || !await tempFile.exists()) return null;
        return utf8.decode(await tempFile.readAsBytes());
      } finally {
        if (await workDir.exists()) await workDir.delete(recursive: true);
      }
    }
    final file = await _documentsFile(fileName, subfolder);
    return await file.exists() ? utf8.decode(await file.readAsBytes()) : null;
  }

  /// Whether a file this app wrote with [exportToDownloads] is still there,
  /// without reading it.
  static Future<bool> existsInDownloads({
    required String fileName,
    String? subfolder,
  }) async {
    if (Platform.isAndroid) {
      await MediaStore.ensureInitialized();
      MediaStore.appFolder = _appFolder;
      return MediaStore().isFileExist(
        fileName: fileName,
        dirType: DirType.download,
        dirName: DirName.download,
        relativePath: _relativePath(subfolder),
      );
    }
    return (await _documentsFile(fileName, subfolder)).exists();
  }

  /// Deletes a file this app wrote with [exportToDownloads]. True when it
  /// is gone afterwards, including when it was already missing.
  static Future<bool> deleteFromDownloads({
    required String fileName,
    String? subfolder,
  }) async {
    if (Platform.isAndroid) {
      await MediaStore.ensureInitialized();
      MediaStore.appFolder = _appFolder;
      return MediaStore().deleteFile(
        fileName: fileName,
        dirType: DirType.download,
        dirName: DirName.download,
        relativePath: _relativePath(subfolder),
      );
    }
    final file = await _documentsFile(fileName, subfolder);
    if (await file.exists()) await file.delete();
    return true;
  }

  static const _appFolder = 'PlateLog';

  static String? _relativePath(String? subfolder) =>
      subfolder == null ? null : '$_appFolder/$subfolder';

  static Future<File> _documentsFile(String fileName, String? subfolder) async {
    final appDirectory = await getApplicationDocumentsDirectory();
    final parts = [appDirectory.path, ?subfolder, fileName];
    return File(parts.join(Platform.pathSeparator));
  }

  /// Binary counterpart of [exportToDownloads], for formats that aren't text
  /// (the PDF report). Same destination, same overwrite contract.
  static Future<String> exportBytesToDownloads({
    required String fileName,
    required Uint8List bytes,
  }) {
    return _write(
      fileName: fileName,
      subfolder: null,
      writeTempFile: (file) => file.writeAsBytes(bytes),
    );
  }

  static Future<String> _write({
    required String fileName,
    required String? subfolder,
    required Future<void> Function(File file) writeTempFile,
  }) async {
    if (Platform.isAndroid) {
      // MediaStore takes a path, not bytes, so everything lands in a unique
      // cache subdirectory first (preserving fileName as basename) and is
      // handed over from there.
      final workDir = await _uniqueTempDir();
      final tempFile = File('${workDir.path}${Platform.pathSeparator}$fileName');
      try {
        await writeTempFile(tempFile);

        await MediaStore.ensureInitialized();
        MediaStore.appFolder = _appFolder;
        final saveInfo = await MediaStore().saveFile(
          tempFilePath: tempFile.path,
          dirType: DirType.download,
          dirName: DirName.download,
          relativePath: _relativePath(subfolder),
        );

        if (saveInfo == null) {
          throw Exception('Could not save "$fileName" to Downloads');
        }
        final folder = _relativePath(subfolder) ?? _appFolder;
        return 'Downloads/$folder/${saveInfo.name}';
      } finally {
        if (await workDir.exists()) await workDir.delete(recursive: true);
      }
    } else {
      final exportFile = await _documentsFile(fileName, subfolder);
      await exportFile.parent.create(recursive: true);
      await writeTempFile(exportFile);
      return exportFile.path;
    }
  }
}
