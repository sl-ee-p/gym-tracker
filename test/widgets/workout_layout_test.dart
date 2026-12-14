// Plan 1 V2 items 1 and 2: on a 360 × 640 phone, the readiness check-in
// doesn't push the first set form off screen, and the end of the list can
// scroll clear of the floating Rest Timer button. Real SQLite, Italian.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/workout_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/coach/readiness_check_in_card.dart';
import 'package:gym_app/widgets/set_input_form.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}

  @override
  Future<void> chime() async {}

  @override
  void dispose() {}
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_workout_layout');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('360 × 640: the set form shows under the check-in, and the '
      'list ends clear of the Rest Timer button', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final workouts = WorkoutProvider();
    final progress = ProgressProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await user.updateReadinessPrompt(true);
      await Future.wait([
        exercises.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
      await workouts.startWorkout();
      await workouts.addExerciseToWorkout(exercises.exercises.first.id!);
    });
    final coach = CoachProvider()
      ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: true);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProvider.value(value: coach),
          ChangeNotifierProvider(
            create: (_) => RestTimerController(alerts: _SilentAlerts()),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('it'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            AppLocale.update(Localizations.localeOf(context));
            return child!;
          },
          home: const WorkoutScreen(),
        ),
      ),
    );
    final form = find.byType(SetInputForm);
    // The check-in card shows once the coach has loaded the workout's
    // (missing) check-in.
    await settle(
      tester,
      () =>
          form.evaluate().isNotEmpty &&
          coach.readinessLoaded(workouts.activeWorkout!.id!),
    );
    expect(form, findsOneWidget);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(
      tester.getRect(form).top,
      lessThan(screen.height),
      reason: 'the set form starts on screen, above the check-in card',
    );
    final list = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text(it.readinessTitle),
      200,
      scrollable: list,
    );
    expect(find.text(it.readinessTitle), findsOneWidget);

    // Item 2: scrolled to the end, the last content clears the button.
    await tester.drag(list, const Offset(0, -3000));
    await tester.pumpAndSettle();
    final fab = tester.getRect(find.byType(FloatingActionButton));
    // The check-in card is the list's last item now.
    expect(
      tester.getRect(find.byType(ReadinessCheckInCard)).bottom,
      lessThanOrEqualTo(fab.top),
    );
  });
}
