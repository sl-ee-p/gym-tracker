// The set form: what the message after a set offers (the rest, or the next
// exercise inside a superset), and that nothing fills the fields but a tap.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/user_profile.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/utils/weight_format.dart';
import 'package:gym_app/widgets/set_input_form.dart';
import 'package:gym_app/l10n/app_localizations.dart';

class _SilentAlerts implements RestTimerAlerts {
  @override
  void haptic() {}

  @override
  Future<void> chime() async {}

  @override
  void dispose() {}
}

void main() {
  final exercise = Exercise(id: 1, name: 'Bench Press', categoryId: 1);

  Widget host(Widget child) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: ChangeNotifierProvider<UserProvider>(
      create: (_) => UserProvider(),
      child: Scaffold(body: child),
    ),
  );

  Future<void> fillAndSubmit(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).at(0), '100');
    await tester.enterText(find.byType(TextFormField).at(1), '5');
    await tester.tap(find.widgetWithText(FilledButton, 'Add Set'));
    await tester.pump();
  }

  group('the keyboard key', () {
    Future<List<(double?, int?)>> pump(WidgetTester tester) async {
      final logged = <(double?, int?)>[];
      await tester.pumpWidget(
        host(
          SetInputForm(
            exercise: exercise,
            onSetAdded: (weight, reps, _, _, _, _, _, _) =>
                logged.add((weight, reps)),
          ),
        ),
      );
      return logged;
    }

    bool focused(WidgetTester tester, int field) => tester
        .state<EditableTextState>(find.byType(EditableText).at(field))
        .widget
        .focusNode
        .hasFocus;

    testWidgets('goes from the weight to the reps, then logs the set', (
      tester,
    ) async {
      final logged = await pump(tester);
      await tester.enterText(find.byType(TextFormField).at(0), '100');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(focused(tester, 1), isTrue);
      expect(logged, isEmpty);
      await tester.enterText(find.byType(TextFormField).at(1), '5');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(logged, [(100.0, 5)]);
      expect(focused(tester, 0) || focused(tester, 1), isFalse);
    });

    testWidgets('logs nothing while the weight is missing', (tester) async {
      final logged = await pump(tester);
      await tester.enterText(find.byType(TextFormField).at(1), '5');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(logged, isEmpty);
      expect(find.text('Required'), findsOneWidget);
    });
  });

  group('SetInputForm post-set SnackBar', () {
    testWidgets(
      'shows "Start Rest Timer" when isLastInGroup defaults to true',
      (tester) async {
        await tester.pumpWidget(
          host(
            SetInputForm(
              exercise: exercise,
              onSetAdded: (
                weight,
                reps,
                duration,
                notes,
                isWarmup,
                partialReps,
                rpe,
                _,
              ) {},
              onRestTimerRequested: () {},
            ),
          ),
        );

        await fillAndSubmit(tester);

        expect(find.text('Start Rest Timer'), findsOneWidget);
        expect(find.text('Quick Rest (20s)'), findsNothing);
      },
    );

    // Plan 13, A4.
    Future<List<String>> pumpInGroup(
      WidgetTester tester, {
      required bool last,
      bool rest = true,
      bool resting = false,
      bool offerNext = false,
      RestTimerController? timer,
    }) async {
      final done = <String>[];
      final form = SetInputForm(
        exercise: exercise,
        onSetAdded: (_, _, _, _, _, _, _, _) {},
        undoLastSet: () =>
            () => done.add('undo'),
        onRestTimerRequested: rest ? () => done.add('rest') : null,
        isRestTimerActive: () => resting,
        isLastInGroup: last,
        next: (name: 'Leg Curl', open: () => done.add('next')),
        offerNext: offerNext,
        quickRest: rest ? const Duration(seconds: 20) : null,
      );
      await tester.pumpWidget(
        host(
          timer == null
              ? form
              : ChangeNotifierProvider.value(value: timer, child: form),
        ),
      );
      return done;
    }

    testWidgets('inside a superset: Undo and the next exercise, no rest', (
      tester,
    ) async {
      final done = await pumpInGroup(tester, last: false);
      await fillAndSubmit(tester);
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);
      expect(find.text('Start Rest Timer'), findsNothing);
      expect(done, isEmpty);
      await tester.tap(find.text('Next: Leg Curl'));
      await tester.pumpAndSettle();
      expect(done, ['next']);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('after its last exercise: the rest', (tester) async {
      final done = await pumpInGroup(tester, last: true);
      await fillAndSubmit(tester);
      await tester.pumpAndSettle();
      expect(find.text('Next: Leg Curl'), findsNothing);
      await tester.tap(find.text('Start Rest Timer'));
      expect(done, ['rest']);
    });

    for (final (why, rest, resting) in [
      ('resting already', true, true),
      ('a workout logged after the fact', false, false),
    ]) {
      testWidgets('after its last exercise, $why: the first one again', (
        tester,
      ) async {
        await pumpInGroup(tester, last: true, rest: rest, resting: resting);
        await fillAndSubmit(tester);
        await tester.pumpAndSettle();
        expect(find.text('Start Rest Timer'), findsNothing);
        expect(find.text('Next: Leg Curl'), findsOneWidget);
      });
    }

    testWidgets('the form offers the next exercise and the short rest only '
        'after a set of its own', (tester) async {
      final timer = RestTimerController(alerts: _SilentAlerts());
      addTearDown(timer.dispose);
      await pumpInGroup(tester, last: false, timer: timer);
      expect(find.text('Next: Leg Curl'), findsNothing);
      expect(find.text('Quick Rest (20s)'), findsNothing);

      final done = await pumpInGroup(
        tester,
        last: false,
        offerNext: true,
        timer: timer,
      );
      await tester.tap(find.text('Quick Rest (20s)'));
      await tester.pump();
      expect(timer.isRunning, isTrue);
      expect(timer.totalDuration, const Duration(seconds: 20));
      // Not twice.
      expect(
        tester
            .widget<ActionChip>(
              find.widgetWithText(ActionChip, 'Quick Rest (20s)'),
            )
            .onPressed,
        isNull,
      );
      timer.stop();
      await tester.tap(find.text('Next: Leg Curl'));
      expect(done, ['next']);

      // After the last one the full rest is the one to take.
      await pumpInGroup(tester, last: true, offerNext: true, timer: timer);
      expect(find.text('Quick Rest (20s)'), findsNothing);
      expect(find.text('Next: Leg Curl'), findsOneWidget);
    });

    testWidgets('offers no rest action while a rest is already running', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          SetInputForm(
            exercise: exercise,
            onSetAdded: (
              weight,
              reps,
              duration,
              notes,
              isWarmup,
              partialReps,
              rpe,
              _,
            ) {},
            onRestTimerRequested: () {},
            isRestTimerActive: () => true,
          ),
        ),
      );

      await fillAndSubmit(tester);

      expect(find.text('Start Rest Timer'), findsNothing);
      expect(find.text('Set added successfully!'), findsOneWidget);
    });

    // Roadmap P4-M4.
    for (final resting in [false, true]) {
      testWidgets('offers Undo${resting ? ' alone' : ' beside the rest'}', (
        tester,
      ) async {
        var added = 0;
        final undone = <int>[];
        await tester.pumpWidget(
          host(
            SetInputForm(
              exercise: exercise,
              onSetAdded: (_, _, _, _, _, _, _, _) {
                added++;
              },
              undoLastSet: () {
                final set = added;
                return () => undone.add(set);
              },
              onRestTimerRequested: () {},
              isRestTimerActive: () => resting,
            ),
          ),
        );

        await fillAndSubmit(tester);
        await tester.pumpAndSettle();
        expect(
          find.text('Start Rest Timer'),
          resting ? findsNothing : findsOneWidget,
        );
        // Another set before it is gone: its offer replaces the first one.
        await fillAndSubmit(tester);
        await tester.pumpAndSettle();
        expect(find.text('Undo'), findsOneWidget);
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(undone, [2]);
        expect(find.byType(SnackBar), findsNothing);
      });
    }

    testWidgets('the "Start Rest Timer" SnackBar goes away by itself', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          SetInputForm(
            exercise: exercise,
            onSetAdded: (
              weight,
              reps,
              duration,
              notes,
              isWarmup,
              partialReps,
              rpe,
              _,
            ) {},
            onRestTimerRequested: () {},
            isRestTimerActive: () => false,
          ),
        ),
      );

      await fillAndSubmit(tester);
      await tester.pumpAndSettle(); // entrance; the countdown starts after
      expect(find.text('Start Rest Timer'), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Start Rest Timer'), findsNothing);
    });
  });

  // Roadmap P4-M3.
  group('steps and "Same as last"', () {
    Future<List<(double?, int?, String?)>> pump(
      WidgetTester tester, {
      Exercise? lift,
      ExerciseSet? last,
      ExerciseSet? lastTime,
      double? step,
      String unit = 'kg',
      Widget Function(FillSet fill)? suggestion,
    }) async {
      final logged = <(double?, int?, String?)>[];
      final user = UserProvider()
        ..setProfileForTesting(
          UserProfile(name: 'A', createdDate: DateTime(2026), weightUnit: unit),
        );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ChangeNotifierProvider.value(
            value: user,
            child: Scaffold(
              body: SetInputForm(
                exercise: lift ?? exercise,
                lastSet: last,
                lastTime: lastTime,
                suggestionBuilder: suggestion,
                weightStep: (_, _) => step,
                onSetAdded: (weight, reps, _, notes, _, _, _, _) =>
                    logged.add((weight, reps, notes)),
              ),
            ),
          ),
        ),
      );
      return logged;
    }

    ExerciseSet set(double weight, int reps) => ExerciseSet(
      workoutSessionId: 1,
      exerciseId: 1,
      setNumber: 1,
      weight: weight,
      reps: reps,
      timestamp: DateTime(2026),
    );

    String text(WidgetTester tester, int field) => tester
        .widget<EditableText>(find.byType(EditableText).at(field))
        .controller
        .text;

    bool enabled(WidgetTester tester, String tooltip) =>
        tester
            .widget<IconButton>(
              find.ancestor(
                of: find.byTooltip(tooltip),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed !=
        null;

    testWidgets('nothing is filled in, and with nothing to count from the '
        'buttons are off', (tester) async {
      await pump(tester);
      expect(text(tester, 0) + text(tester, 1), isEmpty);
      expect(find.textContaining('Same as last'), findsNothing);
      for (final tooltip in [
        'Weight: 2.5 kg less',
        'Weight: 2.5 kg more',
        'Reps: 1 rep less',
        'Reps: 1 rep more',
      ]) {
        expect(enabled(tester, tooltip), isFalse, reason: tooltip);
      }
      await tester.enterText(find.byType(TextFormField).at(0), '60');
      await tester.pump();
      expect(enabled(tester, 'Weight: 2.5 kg more'), isTrue);
      await tester.tap(find.byTooltip('Weight: 2.5 kg more'));
      expect(text(tester, 0), '62.5');
    });

    testWidgets('the last set stays out of the fields until a tap: its '
        'weight alone from the chip, a step from it from the buttons', (
      tester,
    ) async {
      final logged = await pump(tester, last: set(100, 8));
      expect(text(tester, 0) + text(tester, 1), isEmpty);

      await tester.tap(find.text('Same as last: 100 kg'));
      await tester.pump();
      expect(text(tester, 0), '100');
      expect(text(tester, 1), isEmpty);

      await tester.tap(find.byTooltip('Reps: 1 rep less'));
      await tester.pump();
      expect(text(tester, 1), '7');
      await tester.tap(find.byTooltip('Reps: 1 rep less'));
      await tester.pump();
      expect(text(tester, 1), '6');

      await tester.tap(find.widgetWithText(FilledButton, 'Add Set'));
      await tester.pump();
      expect(logged, [(100.0, 6, null)]);
      // Empty again, and the next tap counts from the last set again.
      expect(text(tester, 0) + text(tester, 1), isEmpty);
      await tester.tap(find.byTooltip('Weight: 2.5 kg less'));
      expect(text(tester, 0), '97.5');
    });

    // Plan 13, A4.
    testWidgets("before the first set, last time's weight is a tap away", (
      tester,
    ) async {
      await pump(tester, lastTime: set(102.5, 8));
      expect(text(tester, 0) + text(tester, 1), isEmpty);
      // Nothing to count from yet: only a tap brings it in.
      expect(enabled(tester, 'Weight: 2.5 kg more'), isFalse);
      await tester.tap(find.text('Last time: 102.5 kg'));
      await tester.pump();
      expect(text(tester, 0), '102.5');
      expect(text(tester, 1), isEmpty);

      // From the first set on, today's own.
      await pump(tester, last: set(100, 8), lastTime: set(102.5, 8));
      expect(find.textContaining('Last time'), findsNothing);
      expect(find.text('Same as last: 100 kg'), findsOneWidget);
    });

    testWidgets("last time's weight in pounds, with help, or none at all", (
      tester,
    ) async {
      await pump(tester, lastTime: set(100 / lbsPerKg, 8), unit: 'lbs');
      await tester.tap(find.text('Last time: 100 lbs'));
      expect(text(tester, 0), '100');

      await pump(
        tester,
        lift: exercise.copyWith(loadType: LoadType.assisted),
        lastTime: set(25, 8),
      );
      await tester.tap(find.text('Last time: BW − 25 kg'));
      expect(text(tester, 0), '25');

      await pump(
        tester,
        lift: exercise.copyWith(isWeightBased: false),
        lastTime: set(100, 8),
      );
      expect(find.textContaining('Last time'), findsNothing);
    });

    testWidgets('a set of last time fills what the lift takes, and is no '
        'warm-up', (tester) async {
      late FillSet fill;
      Widget keep(FillSet f) {
        fill = f;
        return const SizedBox.shrink();
      }

      await pump(tester, suggestion: keep);
      await tester.tap(find.text('Warm-up'));
      await tester.pump();
      fill(60, 8);
      await tester.pump();
      expect(text(tester, 0), '60');
      expect(text(tester, 1), '8');
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Warm-up'))
            .selected,
        isFalse,
      );

      await pump(
        tester,
        lift: exercise.copyWith(isRepsBased: false, isTimeBased: true),
        suggestion: keep,
      );
      fill(20, null, duration: const Duration(seconds: 95));
      await tester.pump();
      expect([for (var i = 0; i < 3; i++) text(tester, i)], ['20', '1', '35']);
    });

    testWidgets("the step is the lift's own", (tester) async {
      await pump(tester, last: set(16, 10), step: 2);
      expect(find.text('±2 kg'), findsOneWidget);
      await tester.tap(find.byTooltip('Weight: 2 kg more'));
      expect(text(tester, 0), '18');
    });

    testWidgets('in pounds', (tester) async {
      await pump(tester, last: set(100 / lbsPerKg, 8), unit: 'lbs');
      expect(find.text('Same as last: 100 lbs'), findsOneWidget);
      await tester.tap(find.byTooltip('Weight: 5 lbs more'));
      expect(text(tester, 0), '105');
    });

    testWidgets('never under what a set can hold', (tester) async {
      await pump(tester, last: set(2.5, 1));
      expect(enabled(tester, 'Weight: 2.5 kg less'), isFalse);
      expect(enabled(tester, 'Reps: 1 rep less'), isFalse);

      // Nothing added, or no help, is a set too.
      await pump(
        tester,
        lift: exercise.copyWith(loadType: LoadType.assisted),
        last: set(2.5, 1),
      );
      await tester.tap(find.byTooltip('Assistance: 2.5 kg less'));
      await tester.pump();
      expect(text(tester, 0), '0');
      expect(enabled(tester, 'Assistance: 2.5 kg less'), isFalse);
    });

    testWidgets('a lift without weight has no weight to repeat', (
      tester,
    ) async {
      await pump(
        tester,
        lift: exercise.copyWith(isWeightBased: false),
        last: set(100, 8),
      );
      expect(find.textContaining('Same as last'), findsNothing);
      expect(find.byTooltip('Weight: 2.5 kg more'), findsNothing);
      await tester.tap(find.byTooltip('Reps: 1 rep more'));
      expect(text(tester, 0), '9');
    });

    testWidgets('the notes open when asked for, and close after the set', (
      tester,
    ) async {
      final logged = await pump(tester);
      expect(find.text('Notes (optional)'), findsNothing);
      await tester.tap(find.text('Note'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(2))
            .focusNode
            .hasFocus,
        isTrue,
      );
      await tester.enterText(find.byType(TextFormField).at(2), 'slow');
      await fillAndSubmit(tester);
      expect(logged, [(100.0, 5, 'slow')]);
      expect(find.text('Notes (optional)'), findsNothing);
      expect(find.text('Note'), findsOneWidget);
    });
  });

  group('SetInputForm partial reps and RPE', () {
    Widget hostWith({
      required bool partials,
      required bool rpe,
      required void Function(int? partialReps, double? rpe) onAdded,
    }) {
      final userProvider = UserProvider()
        ..setProfileForTesting(
          UserProfile(
            name: 'Sam',
            createdDate: DateTime(2025, 1, 1),
            partialRepsEnabled: partials,
            rpeEnabled: rpe,
          ),
        );
      return MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ChangeNotifierProvider<UserProvider>.value(
          value: userProvider,
          child: Scaffold(
            body: SingleChildScrollView(
              child: SetInputForm(
                exercise: exercise,
                onSetAdded: (
                  weight,
                  reps,
                  duration,
                  notes,
                  isWarmup,
                  partialReps,
                  rpe,
                  _,
                ) => onAdded(partialReps, rpe),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('hides both inputs when the settings are off', (tester) async {
      int? loggedPartials = -1;
      await tester.pumpWidget(
        hostWith(
          partials: false,
          rpe: false,
          onAdded: (partialReps, rpe) => loggedPartials = partialReps,
        ),
      );

      expect(find.widgetWithText(TextFormField, 'Part.'), findsNothing);
      expect(find.widgetWithText(ActionChip, 'RPE'), findsNothing);

      await fillAndSubmit(tester);
      expect(loggedPartials, isNull);
    });

    testWidgets('logs typed partials and the picked RPE when enabled', (
      tester,
    ) async {
      int? loggedPartials;
      double? loggedRpe;
      await tester.pumpWidget(
        hostWith(
          partials: true,
          rpe: true,
          onAdded: (partialReps, rpe) {
            loggedPartials = partialReps;
            loggedRpe = rpe;
          },
        ),
      );

      await tester.tap(find.widgetWithText(ActionChip, 'RPE'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '8.5'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ActionChip, 'RPE 8.5'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Part.'),
        '3',
      );
      await fillAndSubmit(tester);

      expect(loggedPartials, 3);
      expect(loggedRpe, 8.5);
    });

    testWidgets('treats 0 partials as none', (tester) async {
      int? loggedPartials = -1;
      await tester.pumpWidget(
        hostWith(
          partials: true,
          rpe: false,
          onAdded: (partialReps, rpe) => loggedPartials = partialReps,
        ),
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Part.'),
        '0',
      );
      await fillAndSubmit(tester);

      expect(loggedPartials, isNull);
    });
  });

  group('SetInputForm saving', () {
    String weight(WidgetTester tester) => tester
        .widget<TextFormField>(find.byType(TextFormField).at(0))
        .controller!
        .text;

    testWidgets('a second tap while a set is saving adds nothing', (
      tester,
    ) async {
      final saving = Completer<void>();
      var calls = 0;
      await tester.pumpWidget(
        host(
          SetInputForm(
            exercise: exercise,
            onSetAdded: (_, _, _, _, _, _, _, _) {
              calls++;
              return saving.future;
            },
          ),
        ),
      );

      await fillAndSubmit(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Add Set'));
      await tester.pump();
      expect(calls, 1);
      expect(find.text('Set added successfully!'), findsNothing);

      saving.complete();
      await tester.pumpAndSettle();
      expect(find.text('Set added successfully!'), findsOneWidget);
      expect(weight(tester), isEmpty);
    });

    testWidgets('a set that could not be saved stays in the form', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          SetInputForm(
            exercise: exercise,
            onSetAdded: (_, _, _, _, _, _, _, _) async =>
                throw StateError('disk full'),
          ),
        ),
      );

      await fillAndSubmit(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('disk full'), findsOneWidget);
      expect(find.text('Set added successfully!'), findsNothing);
      expect(weight(tester), '100');
    });
  });
}
