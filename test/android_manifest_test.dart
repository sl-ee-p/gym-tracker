import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/app_links.dart';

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

  test('Flutter leaves the links to the app', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    final activity = manifest.substring(
      manifest.indexOf('<activity'),
      manifest.indexOf('</activity>'),
    );
    // On the activity: on the application Flutter doesn't read it.
    expect(
      activity,
      matches(
        RegExp(
          r'<meta-data\s+android:name="flutter_deeplinking_enabled"\s+'
          r'android:value="false"',
        ),
      ),
    );
  });

  test('Android knows every link of the app by the same name', () {
    final activity = File(
      'android/app/src/main/kotlin/com/slp/platelog/MainActivity.kt',
    ).readAsStringSync();
    for (final icon in ['workout', 'weight', 'food', 'body']) {
      expect(activity, contains('R.drawable.sc_$icon'));
      expect(AppLink.values.asNameMap(), contains(icon));
    }
    final widget = File(
      'android/app/src/main/kotlin/com/slp/platelog/HeatmapWidgetProvider.kt',
    ).readAsStringSync();
    final address = RegExp('LAUNCH_URI = "(.*)"').firstMatch(widget)!.group(1);
    expect(AppLink.parse(address), AppLink.heatmap);
  });
}
