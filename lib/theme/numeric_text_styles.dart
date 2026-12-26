import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Dedicated styles for weights/reps/timers/stat numbers, using tabular
/// (monospaced) figures so columns of numbers line up and stay glanceable
/// one-handed mid-rest.
class NumericTextStyles {
  const NumericTextStyles._();

  static const _tabular = [FontFeature.tabularFigures()];

  // Looked up once: every row of every set asks for these on each build, and
  // GoogleFonts goes through its list of files each time.

  static final _display = GoogleFonts.inter(
    fontSize: 44,
    fontWeight: FontWeight.w700,
    fontFeatures: _tabular,
  );

  static TextStyle display({Color? color}) => _display.copyWith(color: color);

  static final _title = GoogleFonts.inter(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    fontFeatures: _tabular,
  );

  static TextStyle title({Color? color}) => _title.copyWith(color: color);

  static final _body = GoogleFonts.inter(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    fontFeatures: _tabular,
  );

  static TextStyle body({Color? color}) => _body.copyWith(color: color);
}
