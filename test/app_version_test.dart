import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/app_version.dart';

void main() {
  String pubspecVersion() =>
      File('pubspec.yaml')
          .readAsLinesSync()
          .firstWhere((l) => l.startsWith('version:'))
          .substring(8)
          .trim();

  test('appVersion matches pubspec.yaml', () {
    expect(appVersion, pubspecVersion().split('+').first);
  });

  test('appBuildNumber matches pubspec.yaml', () {
    expect(appBuildNumber, int.parse(pubspecVersion().split('+').last));
  });

  group('versionLabel', () {
    test('says dev without the define', () {
      expect(versionLabel(sha: ''), '$appVersion+$appBuildNumber · dev');
    });

    test('shows the short commit', () {
      expect(
        versionLabel(sha: '1a2b3c4d5e6f7a8b9c0d'),
        '$appVersion+$appBuildNumber · 1a2b3c4',
      );
    });

    test('marks a dirty tree', () {
      expect(
        versionLabel(sha: '1a2b3c4d5e', dirty: true),
        '$appVersion+$appBuildNumber · 1a2b3c4-dirty',
      );
    });
  });
}
