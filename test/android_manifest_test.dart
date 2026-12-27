import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Left out, Flutter's build tool can add `true` by itself: from 1.26.0 to
/// 1.26.3 it did, and the app flashed blocks and tore on a Mali phone. See the
/// comment in the manifest.
void main() {
  test('the manifest turns HCPP off in so many words', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(
      manifest,
      matches(
        RegExp(
          r'<meta-data\s+'
          r'android:name="io\.flutter\.embedding\.android\.EnableHcpp"\s+'
          r'android:value="false"',
        ),
      ),
    );
  });
}
