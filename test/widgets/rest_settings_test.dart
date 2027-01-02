// Plan 14, M3: the page that sets the rest timer, and what each setting does
// in the timer's sheet, at the end of a rest and in the message after a set.
// Starting by itself is in workout_undo_set_test.dart, with a real workout.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/main.dart' show applyRestNotificationAction;
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/feature_settings.dart';
import 'package:gym_app/models/user_profile.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/customize_rest_screen.dart';
import 'package:gym_app/services/notification_service.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/rest_timer_widget.dart';
import 'package:gym_app/widgets/set_input_form.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/tappable.dart';

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}

  @override
  Future<void> chime() async {}

  @override
  void dispose() {}
}

class _Workouts extends WorkoutProvider {
  @override
  Future<({double? weight, int? reps})> mostLoggedOf(
    int exerciseId, {
    int? except,
  }) async => (weight: 100.0, reps: 20);
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final it = lookupAppLocalizations(const Locale('it'));
  late UserProvider user;
  late RestTimerController timer;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    user = UserProvider();
    timer = RestTimerController(alerts: _SilentAlerts());
  });
  tearDown(() {
    timer.dispose();
    AppLocale.reset();
  });

  Future<void> show(
    WidgetTester tester,
    Widget home, {
    String language = 'en',
    FeatureSettings settings = const FeatureSettings(),
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    user.setProfileForTesting(
      UserProfile(name: 'Sam', createdDate: DateTime(2026)),
      settings: settings,
    );
    await tester.pumpWidget(
      MultiProvider(
        key: UniqueKey(),
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: timer),
          ChangeNotifierProvider<WorkoutProvider>(create: (_) => _Workouts()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            AppLocale.update(Localizations.localeOf(context));
            return child!;
          },
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  FeatureSettings only<T>(Setting<T> setting, T value) =>
      const FeatureSettings().withValue(setting, value);

  group('the page', () {
    testWidgets('every choice sets its own, and Reset all of them', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await show(tester, const CustomizeRestScreen(), language: 'it');
      expectButtonsArePressable(tester);
      for (final (title, to, setting, value) in [
        (
          it.settingRestAfterSet,
          it.settingRestStart,
          RestSettings.afterSet,
          RestAfterSet.start,
        ),
        (
          it.settingRestSuperset,
          it.settingSeconds(45),
          RestSettings.superset,
          45.0,
        ),
        (
          it.settingStepButtons,
          it.settingRestStepsValue(5, 15),
          RestSettings.steps,
          RestSteps.s5and15,
        ),
        (
          it.settingRestEnd,
          it.settingRestEndVibration,
          RestSettings.end,
          RestEnd.vibration,
        ),
      ]) {
        await tester.ensureVisible(find.text(title));
        await tester.pumpAndSettle();
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(RadioListTile<int>, to));
        await tester.pumpAndSettle();
        expect(user.settings(setting as Setting<Object?>), value);
      }
      await tester.ensureVisible(find.text(it.settingRestOngoing));
      await tester.pumpAndSettle();
      await tester.tap(find.text(it.settingRestOngoing));
      await tester.pumpAndSettle();
      expect(user.settings(RestSettings.ongoing), isFalse);

      await tester.tap(find.byTooltip(it.commonReset));
      await tester.pumpAndSettle();
      expect(user.settings.isDefault(RestSettings.all), isTrue);
      handle.dispose();
    });

    testWidgets('times: out, in, in order, from three to eight', (
      tester,
    ) async {
      await show(tester, const CustomizeRestScreen());
      expect(
        find.text('00:30 · 01:00 · 01:30 · 02:00 · 03:00 · 05:00'),
        findsOneWidget,
      );
      await tester.tap(find.text(en.settingRestPresets));
      await tester.pumpAndSettle();
      Finder chip(String time) => find.widgetWithText(ActionChip, time);
      bool enabled(Finder button) =>
          tester.widget<ButtonStyleButton>(button).enabled;
      Finder add(String time) =>
          find.widgetWithText(FilledButton, en.settingRestPresetAdd(time));

      // 01:30 is there already.
      expect(enabled(add('01:30')), isFalse);
      for (final time in ['00:30', '01:00', '03:00']) {
        await tester.tap(chip(time));
        await tester.pump();
      }
      // Three are left, and stay.
      await tester.tap(chip('05:00'));
      await tester.pump();
      expect(chip('05:00'), findsOneWidget);

      await tester.tap(find.text('−15 s'));
      await tester.pump();
      for (final time in ['01:15', '02:15', '03:15', '04:15', '05:15']) {
        await tester.tap(add(time));
        await tester.pump();
        await tester.tap(find.text('+60 s'));
        await tester.pump();
      }
      expect(enabled(add('06:15')), isFalse, reason: 'eight');
      expect(
        [
          for (final chip in tester.widgetList<ActionChip>(
            find.byType(ActionChip),
          ))
            (chip.label as Text).data,
        ],
        [
          '01:15', '01:30', '02:00', '02:15', //
          '03:15', '04:15', '05:00', '05:15',
        ],
      );
      await tester.tap(find.text(en.commonSave));
      await tester.pumpAndSettle();
      expect(user.settings(RestSettings.presets), [
        75, 90, 120, 135, 195, 255, 300, 315, //
      ]);
    });

    testWidgets('times: Cancel changes nothing, the ends are the timer’s', (
      tester,
    ) async {
      await show(tester, const CustomizeRestScreen(), language: 'it');
      await tester.tap(find.text(it.settingRestPresets));
      await tester.pumpAndSettle();
      await tester.tap(find.text('−60 s'));
      await tester.pump();
      await tester.tap(find.text('−60 s'));
      await tester.pump();
      expect(find.text(it.settingRestPresetAdd('00:15')), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, '−15 s'))
            .enabled,
        isFalse,
      );
      await tester.tap(find.widgetWithText(ActionChip, '00:30'));
      await tester.tap(find.text(it.commonCancel));
      await tester.pumpAndSettle();
      expect(user.settings.isDefault(RestSettings.all), isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('the sheet', () {
    const sheet = Scaffold(
      body: Padding(
        padding: EdgeInsets.all(24),
        child: SingleChildScrollView(child: RestTimerWidget()),
      ),
    );

    testWidgets('the times and the buttons are the lifter’s', (tester) async {
      await show(
        tester,
        sheet,
        settings: only(
          RestSettings.steps,
          RestSteps.s5and15,
        ).withValue(RestSettings.presets, [45, 75, 600]),
      );
      expect(
        [
          for (final chip in tester.widgetList<ChoiceChip>(
            find.byType(ChoiceChip),
          ))
            (chip.label as Text).data,
        ],
        ['00:45', '01:15', '10:00'],
      );
      await tester.tap(find.byTooltip('+5s'));
      await tester.pump();
      expect(find.text('01:35'), findsOneWidget);
      await tester.tap(find.byTooltip('-5s'));
      await tester.pump();
      await tester.tap(find.text('00:45'));
      await tester.pump();
      await tester.tap(find.text(en.restStart));
      await tester.pump();
      expect(timer.totalDuration, const Duration(seconds: 45));

      for (final label in ['-15s', '-5s', '+5s', '+15s']) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('+15s'));
      await tester.pump();
      expect(timer.totalDuration.inSeconds, closeTo(60, 1));
      timer.stop();
      await tester.pumpAndSettle();
    });

    testWidgets('opens the page, in Italian too', (tester) async {
      await show(tester, sheet, language: 'it');
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip(it.customiseRestMenu));
      await tester.pumpAndSettle();
      expect(find.byType(CustomizeRestScreen), findsOneWidget);
    });
  });

  testWidgets('the notification’s buttons move the rest by as much as they '
      'say', (tester) async {
    timer.start(const Duration(minutes: 2));
    applyRestNotificationAction(
      timer,
      NotificationService.restMoreActionId,
      step: 30,
    );
    expect(timer.remaining.inSeconds, closeTo(150, 1));
    applyRestNotificationAction(
      timer,
      NotificationService.restLessActionId,
      step: 5,
    );
    expect(timer.remaining.inSeconds, closeTo(145, 1));
    timer.stop();
    await tester.pumpAndSettle();
  });

  test(
    'the end of a rest: automatic follows the switch, a choice does not',
    () {
      void profile({required bool sound, required RestEnd end}) =>
          user.setProfileForTesting(
            UserProfile(
              name: 'Sam',
              createdDate: DateTime(2026),
              notificationSoundEnabled: sound,
            ),
            settings: only(RestSettings.end, end),
          );
      for (final (end, sound, sounds, vibrates) in [
        // As before there was a choice.
        (RestEnd.automatic, true, true, true),
        (RestEnd.automatic, false, false, true),
        (RestEnd.both, false, true, true),
        (RestEnd.sound, false, true, false),
        (RestEnd.vibration, true, false, true),
        (RestEnd.silent, true, false, false),
      ]) {
        profile(sound: sound, end: end);
        expect(user.restSounds, sounds, reason: '$end, $sound');
        expect(user.restVibrates, vibrates, reason: '$end, $sound');
      }
    },
  );

  testWidgets('the message after a set stays as long as asked', (tester) async {
    for (final (time, seconds) in [
      (MessageTime.normal, 4),
      (MessageTime.short, 2),
      (MessageTime.long, 8),
    ]) {
      await show(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: SetInputForm(
              exercise: Exercise(id: 1, name: 'Bench Press', categoryId: 1),
              lastSet: ExerciseSet(
                id: 1,
                workoutSessionId: 1,
                exerciseId: 1,
                setNumber: 1,
                weight: 60,
                reps: 8,
                timestamp: DateTime(2026),
              ),
              undoLastSet: () => () {},
              onSetAdded: (_, _, _, _, _, _, _, _) {},
            ),
          ),
        ),
        settings: only(WorkoutSettings.messageTime, time),
      );
      await tester.enterText(find.byType(TextFormField).at(0), '60');
      await tester.enterText(find.byType(TextFormField).at(1), '8');
      await tester.tap(find.widgetWithText(FilledButton, en.setAdd));
      await tester.pump();
      await tester.pump();
      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).duration,
        Duration(seconds: seconds),
      );
      await tester.pumpAndSettle();
    }
  });
}
