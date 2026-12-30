import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/hex_color_picker.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'contrast is WCAG’s: 21 for black on white, 1 for a colour on itself',
    () {
      expect(AppTheme.contrast(Colors.black, Colors.white), closeTo(21, .001));
      expect(AppTheme.contrast(Colors.white, Colors.black), closeTo(21, .001));
      expect(AppTheme.contrast(Colors.teal, Colors.teal), 1);
    },
  );

  for (final highlight in <Color?>[
    null,
    ...presetColors,
    const Color(0xFF000000),
    const Color(0xFFFFFFFF),
    const Color(0xFFFFEB3B),
    const Color(0xFF00FF00),
    // Each just readable on the page, light or dark, and not on a card.
    const Color(0xFF0064FF),
    const Color(0xFF0078FF),
  ]) {
    final name = highlight == null ? 'the copper' : formatHexColor(highlight);
    test('$name as highlight can be read, light and dark', () {
      for (final theme in [
        AppTheme.light(highlight: highlight),
        AppTheme.dark(highlight: highlight),
      ]) {
        final scheme = theme.colorScheme;
        final on =
            '${scheme.brightness.name}: ${formatHexColor(scheme.secondary)}';
        expect(
          AppTheme.contrast(scheme.secondary, scheme.surface),
          greaterThanOrEqualTo(4.5),
          reason: '$on on the page',
        );
        expect(
          AppTheme.contrast(scheme.secondary, scheme.surfaceContainerLow),
          greaterThanOrEqualTo(4.5),
          reason: '$on on a card',
        );
        expect(
          AppTheme.contrast(scheme.onSecondary, scheme.secondary),
          greaterThanOrEqualTo(4.5),
          reason: 'the text on $on',
        );
      }
    });
  }

  test('a highlight that can be read stays the one picked', () {
    const orange = Color(0xFFE8590C);
    expect(AppTheme.dark(highlight: orange).colorScheme.secondary, orange);
    const navy = Color(0xFF1D3557);
    expect(AppTheme.light(highlight: navy).colorScheme.secondary, navy);
    expect(AppTheme.dark(highlight: navy).colorScheme.secondary, isNot(navy));
  });
}
