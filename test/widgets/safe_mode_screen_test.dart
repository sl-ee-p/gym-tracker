// Plan 2 S2: when the database can't be opened, the app shows safe mode
// instead of an empty-looking app. Italian on a 360 dp phone.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/screens/safe_mode_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final it = lookupAppLocalizations(const Locale('it'));

  Future<int> pump(WidgetTester tester, DatabaseOpenFailure failure) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    var retries = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('it'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: SafeModeScreen(failure: failure, onRetry: () => retries++),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text(it.commonRetry));
    return retries;
  }

  testWidgets('a failed upgrade: data put back, error shown, retry',
      (tester) async {
    final retries = await pump(
      tester,
      DatabaseOpenFailure(StateError('no such column: archivedAt'),
          path: '/x/gym_tracker.db', snapshot: '/x/snap.db'),
    );
    expect(find.text(it.safeModeTitle), findsOneWidget);
    expect(find.text(it.safeModeBody), findsOneWidget);
    expect(find.textContaining('no such column'), findsOneWidget);
    expect(find.text(it.safeModeExport), findsOneWidget);
    expect(retries, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unreadable file says it was left as it is', (tester) async {
    await pump(
      tester,
      const DatabaseOpenFailure('file is not a database',
          path: '/x/gym_tracker.db'),
    );
    expect(find.text(it.safeModeBodyOpen), findsOneWidget);
    expect(find.text(it.safeModeBody), findsNothing);
  });
}
