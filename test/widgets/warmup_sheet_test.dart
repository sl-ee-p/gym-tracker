// The warm-up sheet: every set of the ramp has a tick, and only the ticked
// ones are logged (plan 13, A4).

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/user_profile.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/utils/weight_format.dart';
import 'package:gym_app/widgets/warmup_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../helpers/tappable.dart';

void main() {
  tearDown(AppLocale.reset);

  late List<({double weightKg, int reps})>? sets;

  Future<AppLocalizations> open(
    WidgetTester tester, {
    double workingKg = 100,
    String unit = 'kg',
    String language = 'en',
  }) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    sets = null;
    await tester.pumpWidget(
      ChangeNotifierProvider<UserProvider>(
        create: (_) => UserProvider()
          ..setProfileForTesting(
            UserProfile(
              name: 'Sam',
              createdDate: DateTime(2026),
              weightUnit: unit,
            ),
          ),
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            AppLocale.update(Localizations.localeOf(context));
            return child!;
          },
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async => sets = await showWarmupSheet(
                  context,
                  exercise: Exercise(
                    id: 1,
                    name: 'Bench Press',
                    categoryId: 1,
                    usesPlateCalculator: true,
                  ),
                  initialWorkingWeightKg: workingKg,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    return lookupAppLocalizations(Locale(language));
  }

  int ticked(WidgetTester tester) => tester
      .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
      .where((tile) => tile.value == true)
      .length;

  testWidgets('all ticked at first; an unticked one is not logged, and the '
      'next time it is ticked again', (tester) async {
    final l10n = await open(tester);
    final all = ticked(tester);
    expect(all, greaterThan(2));
    expect(find.byType(CheckboxListTile), findsNWidgets(all));
    // The empty bar.
    expect(find.text('20 kg × 10'), findsOneWidget);

    await tester.tap(find.text('20 kg × 10'));
    await tester.pump();
    expect(ticked(tester), all - 1);
    await tester.tap(find.text(l10n.warmupLogCount(all - 1)));
    await tester.pumpAndSettle();
    expect(sets, hasLength(all - 1));
    expect(sets!.any((set) => set.weightKg == 20), isFalse);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(ticked(tester), all);
  });

  testWidgets('a tick put back is logged in its place', (tester) async {
    final l10n = await open(tester);
    final all = ticked(tester);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('20 kg × 10'));
      await tester.pump();
    }
    await tester.tap(find.text(l10n.warmupLogCount(all)));
    await tester.pumpAndSettle();
    expect(sets!.first, (weightKg: 20.0, reps: 10));
    expect(sets, hasLength(all));
  });

  testWidgets('none ticked: nothing to log; in Italian, on a small phone', (
    tester,
  ) async {
    final l10n = await open(tester, language: 'it');
    final semantics = tester.ensureSemantics();
    for (final tile in find.byType(CheckboxListTile).evaluate().toList()) {
      expect(tile.size!.height, greaterThanOrEqualTo(48));
      await tester.tap(find.byWidget(tile.widget));
      await tester.pump();
    }
    expect(ticked(tester), 0);
    final button = find.ancestor(
      of: find.text(l10n.warmupLog),
      matching: find.byWidgetPredicate((w) => w is FilledButton),
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expectButtonsArePressable(tester);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('pounds go back as kilograms', (tester) async {
    final l10n = await open(tester, workingKg: 225 / lbsPerKg, unit: 'lbs');
    final all = ticked(tester);
    final first = tester
        .widget<Text>(
          find
              .descendant(
                of: find.byType(CheckboxListTile).first,
                matching: find.textContaining('lbs'),
              )
              .first,
        )
        .data!;
    await tester.tap(find.text(first));
    await tester.pump();
    await tester.tap(find.text(l10n.warmupLogCount(all - 1)));
    await tester.pumpAndSettle();
    expect(sets, hasLength(all - 1));
    expect(
      sets!.map((set) => set.weightKg * lbsPerKg),
      everyElement(greaterThan(45.5)),
      reason: 'the bar, 45 lbs, was left out',
    );
  });
}
