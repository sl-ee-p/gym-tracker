// Plan 1 V2 item 6: the Progress range chip in Italian ("Tutto", 5 letters
// against English's 3) fits next to the title on a 360 dp phone. Built like
// ProgressScreen's AppBar.

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/utils/app_spacing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final it = lookupAppLocalizations(const Locale('it'));

  for (final scale in [1.0, 1.3]) {
    testWidgets('"${it.rangeAllShort}" fits at text scale $scale',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(360, 780),
            textScaler: TextScaler.linear(scale),
          ),
          child: Scaffold(
            appBar: AppBar(
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(it.navProgress),
                  const SizedBox(width: AppSpacing.sm),
                  Builder(
                    builder: (context) => Chip(
                      key: const ValueKey('rangeChip'),
                      label: Text(it.rangeAllShort),
                      labelStyle: Theme.of(context).textTheme.labelSmall,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(onPressed: () {}, icon: const Icon(Icons.date_range)),
              ],
            ),
          ),
        ),
      ));
      expect(tester.takeException(), isNull);
      final chip = tester.getRect(find.byKey(const ValueKey('rangeChip')));
      final action = tester.getRect(find.byIcon(Icons.date_range));
      expect(chip.right, lessThan(action.left));
      final label = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byKey(const ValueKey('rangeChip')),
          matching: find.text(it.rangeAllShort),
        ),
      );
      expect(label.didExceedMaxLines, isFalse);
      expect(label.size.width, greaterThan(0));
    });
  }
}
