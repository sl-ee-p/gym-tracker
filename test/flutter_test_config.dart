import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Runs before every test file. The app's text uses Inter, bundled in
/// assets/google_fonts/ and loaded by google_fonts on first use. Since
/// Flutter 3.50 that first load ends with a late "system fonts changed"
/// frame callback, which fails whichever widget test happened to trigger it
/// ("An animation is still running after the widget tree was disposed").
/// So every weight the app uses is loaded here, before any test runs.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final weight in [
    FontWeight.w400,
    FontWeight.w500,
    FontWeight.w600,
    FontWeight.w700,
  ]) {
    GoogleFonts.inter(fontWeight: weight);
  }
  await GoogleFonts.pendingFonts();
  // Let the font-change message and the frame it schedules go by.
  await Future<void>.delayed(Duration.zero);
  await testMain();
}
