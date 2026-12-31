import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'export_service.dart';

/// Hands an exported file to another app through Android's own share sheet
/// (`MainActivity.kt`), with leave to read that one file.
class FileShare {
  const FileShare._();

  static const _channel = MethodChannel('com.slp.platelog/share');

  /// Whether there is a share sheet to open.
  static bool get isAvailable => isAvailableForTesting ?? Platform.isAndroid;

  @visibleForTesting
  static bool? isAvailableForTesting;

  /// Finds the file's address; replaced in tests.
  @visibleForTesting
  static Future<Uri?> Function(String fileName) addressOf =
      ExportService.addressOf;

  /// Opens the sheet for [fileName] in `Download/PlateLog/`. False when it
  /// couldn't: the file is gone, or nothing on the phone takes one.
  static Future<bool> share(String fileName, {required String mimeType}) async {
    try {
      final address = await addressOf(fileName);
      if (address == null) return false;
      return await _channel.invokeMethod<bool>('share', {
            'uri': '$address',
            'mimeType': mimeType,
          }) ??
          false;
    } catch (e) {
      debugPrint('Could not share $fileName: $e');
      return false;
    }
  }
}
