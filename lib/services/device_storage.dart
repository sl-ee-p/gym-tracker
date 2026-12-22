import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Too little free space to copy the data aside and change it. Thrown before
/// anything is touched; `dataErrorText` puts it in the app's language.
class StorageFull implements Exception {
  const StorageFull({required this.needed, required this.free});

  /// Both in bytes.
  final int needed;
  final int free;

  static const _mb = 1024 * 1024;

  /// Rounded apart, so the two can't read as equal.
  int get neededMb => (needed / _mb).ceil();
  int get freeMb => free ~/ _mb;

  @override
  String toString() =>
      'Not enough free space: $neededMb MB needed, $freeMb MB free';
}

/// Free space on the phone, asked of Android's StatFs (`MainActivity.kt`).
class DeviceStorage {
  const DeviceStorage._();

  static const _channel = MethodChannel('com.slp.platelog/storage');

  @visibleForTesting
  static Future<int?> Function(String path)? freeBytesForTesting;

  /// Bytes the app can still write next to [path], or null when the phone
  /// doesn't say: that must not stop anyone from restoring a backup.
  static Future<int?> freeBytes(String path) async {
    if (freeBytesForTesting != null) return freeBytesForTesting!(path);
    try {
      return await _channel.invokeMethod<int>('freeBytes', {'path': path});
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('Could not read the free space: $e');
      return null;
    }
  }
}
