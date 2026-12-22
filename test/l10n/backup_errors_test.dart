// Plan 1 V2 item 7: restore errors in the app's language.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/backup_errors.dart';
import 'package:gym_app/services/backup_inspector.dart';
import 'package:gym_app/services/backup_service.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final it = lookupAppLocalizations(const Locale('it'));
  final en = lookupAppLocalizations(const Locale('en'));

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
    expect(text, contains('99'));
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

  test('a backup cut short says so, in Italian and in English', () {
    const cut = '{"format": "${DatabaseHelper.exportFormat}", "tables": {"ex';
    expect(italian(cut), it.backupErrorTruncated);
    expect(italian(cut), contains('troncato'));
    expect(
      backupErrorText(
          en, const BackupValidationError(BackupErrorCode.truncated, '')),
      contains('cut short'),
    );
  });

  test('damage names the data it is in, one line per kind', () {
    const error = BackupValidationError(BackupErrorCode.damaged, '', issues: [
      BackupIssue(BackupIssueKind.missingTable, table: 'exercise_sets'),
      BackupIssue(BackupIssueKind.missingTable, table: 'workout_templates'),
      BackupIssue(BackupIssueKind.countMismatch,
          table: 'workout_sessions', count: 12, expected: 86),
      BackupIssue(BackupIssueKind.invalidRow, table: 'exercises'),
      BackupIssue(BackupIssueKind.duplicateRow, table: 'readiness'),
    ]);
    expect(
      backupErrorText(en, error),
      'The backup is incomplete. Missing: sets, templates.\n'
      "The backup doesn't hold what was saved in it: workouts (12 of 86).\n"
      'The backup is damaged. Missing or invalid values in: exercises.\n'
      'The backup is damaged. Repeated entries in: check-ins.',
    );
    expect(
      backupErrorText(it, error),
      'Il backup è incompleto. Mancano: serie, modelli.\n'
      'Il backup non contiene quello che vi era stato salvato: '
      'allenamenti (12 su 86).\n'
      'Il backup è danneggiato. Valori mancanti o non validi in: esercizi.\n'
      'Il backup è danneggiato. Voci ripetute in: check-in.',
    );
    expect(
      backupErrorText(
          it, const BackupValidationError(BackupErrorCode.damaged, '')),
      it.backupErrorDamaged,
    );
  });

  test('every table has a name in both languages', () {
    for (final l in [en, it]) {
      final names = {
        for (final table in DatabaseHelper.dataTables) l.backupTableName(table),
      };
      expect(names, hasLength(DatabaseHelper.dataTables.length));
      expect(names, isNot(contains(l.backupTableName('unknown'))));
    }
  });

  test('warnings: one text per kind, dangling rows summed', () {
    expect(
      backupWarningTexts(it, const [
        BackupIssue(BackupIssueKind.checksumMismatch),
        BackupIssue(BackupIssueKind.setWithoutExercise,
            table: 'exercise_sets', count: 4),
        BackupIssue(BackupIssueKind.danglingReference, table: 'readiness'),
        BackupIssue(BackupIssueKind.danglingReference,
            table: 'coach_feedback', count: 2),
      ]),
      [
        it.backupWarningChanged,
        it.backupWarningNoExercise(4),
        it.backupWarningReferences(3),
      ],
    );
    expect(backupWarningTexts(it, const []), isEmpty);
  });

  test('a plain FormatException keeps its own message', () {
    expect(backupErrorText(it, const FormatException('x')), 'x');
  });
}
