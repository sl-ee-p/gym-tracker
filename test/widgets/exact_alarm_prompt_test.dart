// The exact alarm question: once per install, and only while a rest runs
// that Android may announce late.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/widgets/exact_alarm_prompt.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}

  @override
  Future<void> chime() async {}

  @override
  void dispose() {}
}

class _Phone implements RestTimerScheduler {
  _Phone(this.problem);

  RestAlertProblem? problem;
  final solved = <RestAlertProblem>[];

  @override
  Future<RestAlertProblem?> alertProblem() async => problem;

  @override
  Future<void> solveAlertProblem(RestAlertProblem problem) async =>
      solved.add(problem);

  @override
  Future<void> ensurePermissions() async {}

  @override
  Future<void> schedule(DateTime at) async {}

  @override
  Future<void> cancel() async {}

  @override
  Future<void> showOngoing({
    required bool running,
    required DateTime? endTime,
    required Duration remaining,
  }) async {}

  @override
  Future<void> hideOngoing() async {}
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<RestTimerController> launch(
    WidgetTester tester,
    _Phone phone, {
    Locale locale = const Locale('en'),
  }) async {
    final timer = RestTimerController(
      alerts: _SilentAlerts(),
      scheduler: phone,
    );
    addTearDown(timer.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: timer,
        child: MaterialApp(
          key: UniqueKey(),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ExactAlarmPrompt(child: Scaffold()),
        ),
      ),
    );
    // The Italian texts take a frame to load.
    await tester.pump();
    return timer;
  }

  Future<void> rest(WidgetTester tester, RestTimerController timer) async {
    timer.start(const Duration(minutes: 2));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  for (final locale in AppLocalizations.supportedLocales) {
    final l10n = lookupAppLocalizations(locale);

    testWidgets('$locale: asked at the first rest, then never again', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final phone = _Phone(RestAlertProblem.late);
      var timer = await launch(tester, phone, locale: locale);
      expect(find.byType(AlertDialog), findsNothing);
      await rest(tester, timer);
      expect(find.text(l10n.exactAlarmAskTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(l10n.coachNotNow));
      await tester.pump(const Duration(seconds: 1));
      expect(phone.solved, isEmpty);
      expect(timer.isRunning, isTrue);

      timer.stop();
      await rest(tester, timer);
      expect(find.byType(AlertDialog), findsNothing);
      timer.stop();

      // The next launch.
      timer = await launch(tester, phone, locale: locale);
      await rest(tester, timer);
      expect(find.byType(AlertDialog), findsNothing);
      timer.stop();
    });
  }

  testWidgets('the button opens the setting', (tester) async {
    final phone = _Phone(RestAlertProblem.late);
    final timer = await launch(tester, phone);
    await rest(tester, timer);
    await tester.tap(find.byType(FilledButton));
    await tester.pump(const Duration(seconds: 1));
    expect(phone.solved, [RestAlertProblem.late]);
    timer.stop();
  });

  testWidgets('not when alarms are allowed, and not yet while notifications '
      'are off', (tester) async {
    final phone = _Phone(null);
    final timer = await launch(tester, phone);
    await rest(tester, timer);
    expect(find.byType(AlertDialog), findsNothing);

    phone.problem = RestAlertProblem.blocked;
    timer.stop();
    await rest(tester, timer);
    expect(find.byType(AlertDialog), findsNothing);

    phone.problem = RestAlertProblem.late;
    timer.stop();
    await rest(tester, timer);
    expect(find.byType(AlertDialog), findsOneWidget);
    timer.stop();
  });
}
