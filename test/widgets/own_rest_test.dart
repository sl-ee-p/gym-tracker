// The rest timer and an exercise's own rest (plan 13, G1): the sheet opens on
// it, "Keep 02:45 for Squat" sets it, and it never becomes what the timer
// opens on for the other exercises.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/rest_timer_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _SilentAlerts implements RestTimerAlerts {
  @override
  Future<void> chime() async {}
  @override
  void haptic() {}
  @override
  void dispose() {}
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  Future<(RestTimerController, ValueNotifier<Exercise?>)> open(
    WidgetTester tester, {
    int? own,
    String name = 'Squat',
    bool withExercise = true,
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = const Size(1080, 2340); // 360 x 780 dp
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final timer = RestTimerController(alerts: _SilentAlerts());
    addTearDown(timer.dispose);
    final exercise = ValueNotifier<Exercise?>(
      withExercise
          ? Exercise(id: 1, name: name, categoryId: 1, restSeconds: own)
          : null,
    );
    addTearDown(exercise.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: timer),
            ChangeNotifierProvider(create: (_) => UserProvider()),
          ],
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: SingleChildScrollView(
                child: ValueListenableBuilder(
                  valueListenable: exercise,
                  builder: (_, e, _) => RestTimerWidget(
                    exercise: e,
                    // As the workout screen does, through the provider.
                    onKeep: e == null
                        ? null
                        : (rest) => exercise.value = e.copyWith(
                            restSeconds: rest.inSeconds,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (timer, exercise);
  }

  Finder big(String time) =>
      find.descendant(of: find.byType(FittedBox), matching: find.text(time));

  testWidgets(
    'opens on the own rest, and starting it stays with the exercise',
    (tester) async {
      final (timer, _) = await open(tester, own: 165);
      final usual = timer.lastUsedDuration;
      expect(usual, isNot(const Duration(seconds: 165)));
      expect(big('02:45'), findsOneWidget);
      expect(find.text(en.restOwnFor('Squat')), findsOneWidget);
      await tester.tap(find.text(en.restStart));
      await tester.pump();
      expect(timer.totalDuration, const Duration(seconds: 165));
      expect(timer.lastUsedDuration, usual);

      // "Change time" comes back to it.
      timer.stop();
      await tester.pumpAndSettle();
      expect(big('02:45'), findsOneWidget);
    },
  );

  testWidgets('another time is remembered as before, and can be kept', (
    tester,
  ) async {
    final (timer, exercise) = await open(tester);
    await tester.tap(find.text('03:00'));
    await tester.pumpAndSettle();
    expect(find.text(en.restKeepFor('03:00', 'Squat')), findsOneWidget);
    final before = tester.getSize(find.byType(RestTimerWidget));
    await tester.tap(find.text(en.restKeepFor('03:00', 'Squat')));
    await tester.pumpAndSettle();
    expect(exercise.value!.restSeconds, 180);
    expect(find.text(en.restOwnFor('Squat')), findsOneWidget);
    // The button under the finger doesn't move.
    expect(tester.getSize(find.byType(RestTimerWidget)), before);

    await tester.tap(find.text('02:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.restStart));
    await tester.pump();
    expect(timer.lastUsedDuration, const Duration(minutes: 2));
    timer.stop();
    await tester.pumpAndSettle();
  });

  testWidgets('a rest out of the timer\'s limits is brought inside them', (
    tester,
  ) async {
    await open(tester, own: 5);
    expect(big('00:15'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without an exercise there is nothing to keep', (tester) async {
    await open(tester, withExercise: false);
    expect(find.textContaining('Keep'), findsNothing);
  });

  testWidgets('a long name fits in Italian on a 360 dp phone', (tester) async {
    await open(
      tester,
      name: 'Alzate laterali ai cavi con busto inclinato in avanti',
      locale: const Locale('it'),
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Usa sempre'), findsOneWidget);
  });
}
