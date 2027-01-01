import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../crypto/sealed_file.dart';
import 'backup_verification.dart';

/// Locks a key away so that only this phone can take it out again.
abstract class KeyVault {
  Future<Uint8List> wrap(Uint8List key);

  /// Throws when what was wrapped isn't from here, or can't be read any more.
  Future<Uint8List> unwrap(Uint8List wrapped);

  /// Throws the vault's own key away: nothing it wrapped opens again.
  Future<void> forget();
}

/// The Android Keystore, through `MainActivity.kt`. Its key never leaves the
/// phone's secure hardware, and no backup of Android's carries it.
class AndroidKeyVault implements KeyVault {
  const AndroidKeyVault();

  static const _channel = MethodChannel('com.slp.platelog/vault');

  @override
  Future<Uint8List> wrap(Uint8List key) async =>
      (await _channel.invokeMethod<Uint8List>('wrap', key))!;

  @override
  Future<Uint8List> unwrap(Uint8List wrapped) async =>
      (await _channel.invokeMethod<Uint8List>('unwrap', wrapped))!;

  @override
  Future<void> forget() => _channel.invokeMethod<void>('forget');
}

enum BackupLock {
  off,
  on,

  /// Turned on, but the key isn't here: Android has brought the settings to a
  /// new phone, not what is in its Keystore. No backup is written then. One
  /// that anyone can read would be worse than one that says it failed.
  keyMissing,
}

/// Whether the backups are encrypted, and with which key (plan 13, E3).
///
/// The passphrase isn't kept. The key made from it is, wrapped by [vault], as
/// the automatic backup can't ask for it. Never in a backup, an export or the
/// diagnostics.
class BackupEncryption {
  const BackupEncryption._();

  /// The wrapped key and what it was made with, in SharedPreferences.
  static const prefsKey = 'backup_encryption';

  static const minPassphrase = 8;

  @visibleForTesting
  static KeyVault vault = const AndroidKeyVault();

  /// For a new passphrase, here and in `PhotoArchive`. Fewer in tests.
  static int rounds = SealKey.defaultRounds;

  static Future<BackupLock> state() async {
    try {
      return await key() == null ? BackupLock.off : BackupLock.on;
    } on BackupFailure {
      return BackupLock.keyMissing;
    }
  }

  /// The key to write backups with; null when they aren't encrypted. Throws a
  /// [BackupFailure] when they should be and the key isn't here.
  static Future<SealKey?> key() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(prefsKey);
    if (stored == null) return null;
    try {
      final record = jsonDecode(stored) as Map<String, dynamic>;
      return SealKey(
        bytes: await vault.unwrap(base64.decode(record['key'] as String)),
        salt: base64.decode(record['salt'] as String),
        rounds: record['rounds'] as int,
      );
    } catch (e) {
      debugPrint('The key of the backups can\'t be read: $e');
      throw const BackupFailure(BackupProblem.keyMissing);
    }
  }

  /// Encrypts with [passphrase] from now on. Takes a few seconds. What was
  /// encrypted with another one before still needs that one.
  static Future<void> turnOn(String passphrase) async {
    final key = await compute(_derive, (passphrase, rounds));
    final wrapped = await vault.wrap(key.bytes);
    // Before anything depends on it.
    if (!listEquals(await vault.unwrap(wrapped), key.bytes)) {
      throw StateError('The key came back changed.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      prefsKey,
      jsonEncode({
        'key': base64.encode(wrapped),
        'salt': base64.encode(key.salt),
        'rounds': key.rounds,
      }),
    );
  }

  static Future<SealKey> _derive((String, int) from) =>
      SealKey.derive(from.$1, rounds: from.$2);

  /// Backups are readable again from now on.
  static Future<void> turnOff() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(prefsKey);
    try {
      await vault.forget();
    } catch (e) {
      debugPrint('The vault kept its key: $e');
    }
  }
}
