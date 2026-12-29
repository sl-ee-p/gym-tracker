import 'package:intl/intl.dart';

import 'app_locale.dart';

/// Dates and weekday names in the app's language ([AppLocale]), through
/// intl: "Mon" / "lun", "M" / "L", "3/12/2026" / "12/03/2026", "18:04".
class L10nFormat {
  L10nFormat._();

  static String get _locale => AppLocale.current.languageCode;

  /// A Monday, so `_monday + (weekday - 1) days` is that weekday.
  static final DateTime _monday = DateTime(2024, 1, 1);

  static DateTime _day(int weekday) =>
      _monday.add(Duration(days: weekday - DateTime.monday));

  /// "Mon" / "lun" for [weekday] (DateTime.monday … DateTime.sunday).
  static String weekdayShort(int weekday) =>
      DateFormat.E(_locale).format(_day(weekday));

  /// "Monday" / "lunedì".
  static String weekday(int weekday) =>
      DateFormat.EEEE(_locale).format(_day(weekday));

  /// "M" / "L".
  static String weekdayNarrow(int weekday) =>
      DateFormat.EEEEE(_locale).format(_day(weekday));

  /// Day first in both languages, as the app always showed it:
  /// "12/3/2026" in English, "12/03/2026" in Italian.
  static String date(DateTime d) => DateFormat(
    _locale == 'it' ? 'dd/MM/yyyy' : 'd/M/yyyy',
    _locale,
  ).format(d);

  /// "12 Mar 2026" / "12 mar 2026".
  static String dayMonthYear(DateTime d) =>
      DateFormat('d MMM y', _locale).format(d);

  /// "Mar '26" / "mar '26".
  static String monthYearShort(DateTime d) =>
      DateFormat("MMM ''yy", _locale).format(d);

  /// "Mar 12" / "12 mar".
  /// "December 2026", for History's month headers.
  static String monthYear(DateTime d) => DateFormat.yMMMM(_locale).format(d);

  static String monthDay(DateTime d) => DateFormat.MMMd(_locale).format(d);

  /// "18:04".
  static String clock(DateTime d) => DateFormat.Hm(_locale).format(d);
}
