import 'dart:typed_data';

import 'package:gym_app/services/backup_encryption.dart';

/// Stands in for the Android Keystore: [isAnotherPhone] is what a restored
/// phone looks like, with the wrapped key there and what opens it not.
class FakeKeyVault implements KeyVault {
  bool isAnotherPhone = false;
  int? _mask;

  bool get isEmpty => _mask == null;

  @override
  Future<Uint8List> wrap(Uint8List key) async {
    final mask = _mask ??= 0x5a;
    isAnotherPhone = false;
    return Uint8List.fromList([for (final byte in key) byte ^ mask]);
  }

  @override
  Future<Uint8List> unwrap(Uint8List wrapped) async {
    final mask = _mask;
    if (mask == null || isAnotherPhone) throw StateError('no key here');
    return Uint8List.fromList([for (final byte in wrapped) byte ^ mask]);
  }

  @override
  Future<void> forget() async => _mask = null;
}
