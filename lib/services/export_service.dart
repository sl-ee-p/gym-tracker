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

  /// How long storage gets to write, read or delete one file. The MediaStore
  /// plugin never answers when it throws on the Android side.
  static const storageTimeout = Duration(seconds: 30);

  /// Hands [action] a folder of its own in the cache, so two exports with the
  /// same file name can't take each other's file away, and clears it up
  /// whatever happened.
  static Future<T> _withTempFolder<T>(
    Future<T> Function(Directory folder) action,
  ) async {
    final folder = await (await getTemporaryDirectory()).createTemp('export_');
    try {
      return await action(folder);
    } finally {
      if (await folder.exists()) await folder.delete(recursive: true);
    }
  }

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

  /// Reads back a file this app wrote with [exportBytesToDownloads], or
  /// null if it is gone. MediaStore only hands an app the files it created
  /// itself (and only until it is reinstalled), which is all this needs.
  static Future<Uint8List?> readFromDownloads({
    required String fileName,
    String? subfolder,
  }) async {
    if (Platform.isAndroid) {
      return _withTempFolder((folder) async {
        final tempFile =
            File('${folder.path}${Platform.pathSeparator}$fileName');
        await MediaStore.ensureInitialized();
        MediaStore.appFolder = _appFolder;
        final found = await MediaStore()
            .readFile(
              fileName: fileName,
              tempFilePath: tempFile.path,
              dirType: DirType.download,
              dirName: DirName.download,
              relativePath: _relativePath(subfolder),
            )
            .timeout(storageTimeout);
        if (!found || !await tempFile.exists()) return null;
        return tempFile.readAsBytes();
      });
    }
    final file = await _documentsFile(fileName, subfolder);
    return await file.exists() ? file.readAsBytes() : null;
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
      return MediaStore()
          .isFileExist(
            fileName: fileName,
            dirType: DirType.download,
            dirName: DirName.download,
            relativePath: _relativePath(subfolder),
          )
          .timeout(storageTimeout);
    }
    return (await _documentsFile(fileName, subfolder)).exists();
  }

  /// Android's address (`content://…`) of a file this app wrote to
  /// `Download/PlateLog/`, to hand it to another app; null when it is gone.
  static Future<Uri?> addressOf(String fileName) async {
    await MediaStore.ensureInitialized();
    MediaStore.appFolder = _appFolder;
    return MediaStore()
        .getFileUri(
          fileName: fileName,
          dirType: DirType.download,
          dirName: DirName.download,
        )
        .timeout(storageTimeout);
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
      final deleted = await MediaStore()
          .deleteFile(
            fileName: fileName,
            dirType: DirType.download,
            dirName: DirName.download,
            relativePath: _relativePath(subfolder),
          )
          .timeout(storageTimeout);
      if (deleted) return true;
      return !await existsInDownloads(
        fileName: fileName,
        subfolder: subfolder,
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
    String? subfolder,
  }) {
    return _write(
      fileName: fileName,
      subfolder: subfolder,
      writeTempFile: (file) => file.writeAsBytes(bytes),
    );
  }

  /// The same for a [file] that is there already, however large: it is moved,
  /// not read.
  static Future<String> exportFileToDownloads({
    required String fileName,
    required File file,
  }) {
    return _write(
      fileName: fileName,
      subfolder: null,
      writeTempFile: (temp) async {
        await file.copy(temp.path);
        await file.delete();
      },
    );
  }

  /// Hands [check] a copy of a file this app wrote to `Download/PlateLog/`,
  /// for one too large to read into memory ([readFromDownloads]); null when it
  /// is gone.
  static Future<T?> withDownloaded<T>(
    String fileName,
    Future<T> Function(File copy) check,
  ) async {
    if (!Platform.isAndroid) {
      final file = await _documentsFile(fileName, null);
      return await file.exists() ? await check(file) : null;
    }
    return _withTempFolder((folder) async {
      final copy = File('${folder.path}${Platform.pathSeparator}$fileName');
      await MediaStore.ensureInitialized();
      MediaStore.appFolder = _appFolder;
      final found = await MediaStore()
          .readFile(
            fileName: fileName,
            tempFilePath: copy.path,
            dirType: DirType.download,
            dirName: DirName.download,
          )
          .timeout(storageTimeout);
      return found && await copy.exists() ? await check(copy) : null;
    });
  }

  static Future<String> _write({
    required String fileName,
    required String? subfolder,
    required Future<void> Function(File file) writeTempFile,
  }) async {
    if (Platform.isAndroid) {
      // MediaStore takes a path, not bytes, so everything lands in the cache
      // directory first and is handed over from there. The plugin deletes it
      // after a save, but not when the save fails.
      return _withTempFolder((temp) async {
        final tempFile = File('${temp.path}${Platform.pathSeparator}$fileName');
        await writeTempFile(tempFile);

        await MediaStore.ensureInitialized();
        MediaStore.appFolder = _appFolder;
        final saveInfo = await MediaStore()
            .saveFile(
              tempFilePath: tempFile.path,
              dirType: DirType.download,
              dirName: DirName.download,
              relativePath: _relativePath(subfolder),
            )
            .timeout(storageTimeout);

        if (saveInfo == null) {
          throw Exception('Could not save "$fileName" to Downloads');
        }
        final folder = _relativePath(subfolder) ?? _appFolder;
        return 'Downloads/$folder/${saveInfo.name}';
      });
    } else {
      final exportFile = await _documentsFile(fileName, subfolder);
      await exportFile.parent.create(recursive: true);
      await writeTempFile(exportFile);
      return exportFile.path;
    }
  }
}
