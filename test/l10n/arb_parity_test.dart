// Every English string must exist in Italian with the same placeholders, so a
// missing or mistyped translation fails the suite instead of falling back to
// English (or breaking gen-l10n) at build time.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';

Map<String, dynamic> _arb(String locale) =>
    jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
        as Map<String, dynamic>;

Iterable<String> _messageKeys(Map<String, dynamic> arb) =>
    arb.keys.where((k) => !k.startsWith('@'));

/// Placeholder names a message uses: `{name}` and the `{name, plural, …}`
/// selector. Plural bodies like `=1{1 session}` or `=0{today}` don't match:
/// their brace follows the case's selector, never a space or another brace.
Set<String> _placeholdersIn(String message) =>
    RegExp(r'(?<![\w=])\{(\w+)[},]')
        .allMatches(message)
        .map((m) => m.group(1)!)
        .toSet();

void main() {
  final en = _arb('en');
  final it = _arb('it');

  test('Italian has exactly the English keys', () {
    expect(_messageKeys(it).toSet(), _messageKeys(en).toSet());
  });

  test('each Italian string uses the placeholders declared in English', () {
    for (final key in _messageKeys(en)) {
      final meta = en['@$key'] as Map<String, dynamic>?;
      final declared =
          ((meta?['placeholders'] as Map<String, dynamic>?) ?? const {}).keys
              .toSet();
      expect(
        _placeholdersIn(it[key] as String),
        declared,
        reason: '"$key" in app_it.arb',
      );
    }
  });

  test('every English string has a description', () {
    for (final key in _messageKeys(en)) {
      expect(
        (en['@$key'] as Map<String, dynamic>?)?['description'],
        isA<String>(),
        reason: '"$key" in app_en.arb',
      );
    }
  });

  test('Italian plurals resolve', () {
    final l10n = lookupAppLocalizations(const Locale('it'));

    expect(l10n.coachStalledBanner(1), 'Nessun progresso da 1 sessione');
    expect(l10n.coachStalledBanner(3), 'Nessun progresso da 3 sessioni');
    expect(
      l10n.coachLearnedPush(2),
      startsWith('2 valutazioni di questo esercizio'),
    );
  });

  test('both languages are supported', () {
    expect(
      AppLocalizations.supportedLocales.map((l) => l.languageCode),
      containsAll(['en', 'it']),
    );
  });
}
