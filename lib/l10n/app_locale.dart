import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

/// The app's current locale for code with no [BuildContext]: number
/// formatting, notifications, the home-screen widget and the PDF report.
/// [MaterialApp.builder] keeps it in step with the resolved locale, so it
/// follows both the Settings choice and the system language.
class AppLocale {
  AppLocale._();

  static Locale _current = const Locale('en');

  static Locale get current => _current;

  /// The strings for [current], for code that can't call
  /// `AppLocalizations.of(context)`.
  static AppLocalizations get l10n => lookupAppLocalizations(_current);

  /// '.' or ',' (Italian).
  static String get decimalSeparator =>
      _current.languageCode == 'it' ? ',' : '.';

  /// The resolved language, updated after the frame in which it changed, so
  /// listeners can re-render what lives outside the widget tree (the
  /// home-screen widget, scheduled reminders) without touching a build.
  static final ValueNotifier<Locale> changes = ValueNotifier(
    const Locale('en'),
  );

  /// Called from [MaterialApp.builder] with the resolved locale.
  static void update(Locale locale) {
    final resolved =
        AppLocalizations.supportedLocales.any(
          (l) => l.languageCode == locale.languageCode,
        )
        ? Locale(locale.languageCode)
        : const Locale('en');
    if (resolved == _current) return;
    _current = resolved;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      changes.value = _current;
    });
  }

  /// Tells a background isolate, which starts in English, the app's locale.
  static void setInIsolate(Locale locale) => _current = locale;

  /// For tests.
  @visibleForTesting
  static void reset() => _current = const Locale('en');
}
