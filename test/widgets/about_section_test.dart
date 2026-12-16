// P1-M6: Settings → About shows the version with the commit the build came
// from, or "dev" when the build had no GIT_SHA define.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/app_version.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/screens/settings/about_section.dart';

void main() {
  Future<void> pump(WidgetTester tester, {String? version}) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(child: AboutSection(version: version)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the commit from the define', (tester) async {
    await pump(tester, version: versionLabel(sha: '0123456789abcdef'));
    expect(find.text('$appVersion+$appBuildNumber · 0123456'), findsOneWidget);
  });

  testWidgets('shows dev in a build without the define', (tester) async {
    await pump(tester);
    expect(find.text('$appVersion+$appBuildNumber · dev'), findsOneWidget);
  });
}
