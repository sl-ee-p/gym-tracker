// Plan 1 V2 item 7: restore errors in the app's language.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/backup_errors.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final it = lookupAppLocalizations(const Locale('it'));

  String italian(String contents) {
    try {
      BackupService.readBackup(contents);
    } on FormatException catch (e) {
      return backupErrorText(it, e);
    }
    fail('expected the backup to be refused');
  }

  test('a newer backup is refused in Italian, with both versions', () {
    final text = italian(jsonEncode({
      'format': DatabaseHelper.exportFormat,
      'schemaVersion': 99,
      'tables': <String, dynamic>{},
    }));
    expect(text, it.backupErrorNewer(99, DatabaseHelper.schemaVersion));
    expect(text, contains('v99'));
    expect(text, startsWith('Questo backup'));
  });

  test('every other refusal has its Italian text', () {
    expect(italian('not json'), it.backupErrorNotJson);
    expect(italian('{"format": "other"}'), it.backupErrorNotBackup);
    expect(
      italian(jsonEncode({'format': DatabaseHelper.exportFormat})),
      it.backupErrorNoVersion,
    );
    expect(
      italian(jsonEncode(
          {'format': DatabaseHelper.exportFormat, 'schemaVersion': 1})),
      it.backupErrorNoTables,
    );
  });

  test('a plain FormatException keeps its own message', () {
    expect(backupErrorText(it, const FormatException('x')), 'x');
  });
}
