import 'dart:math';

// The coach row inside the real SetInputForm: "Use" is the only thing that
// fills the fields, "Not now" hides the row, and a stall offers a deload
// that switches the target when started.

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/workout_context.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/feature_settings.dart';
import 'package:gym_app/models/user_profile.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/coach/coach_suggestion_row.dart';
import 'package:gym_app/widgets/rest_chip.dart';
import 'package:gym_app/widgets/set_input_form.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeService extends CoachService {
  _FakeService(this.report, {this.stored, this.history = const []});
  final CoachReport report;
  final List<CoachExposure> history;

  /// The rating "in the database".
  CoachRating? stored;
  CoachFeedback? saved;

  @override
  Future<CoachRating?> ratingFor(int workoutId, int exerciseId) async => stored;

  @override
  Future<void> rate({
    required int workoutId,
    required int exerciseId,
    required CoachFeedback feedback,
  }) async {
    saved = feedback;
    stored = feedback.rating;
  }

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async => CoachAnalysis(report: report, history: history);

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => const [];

  @override
  Future<ContextHistory> contextHistory({
    List<DeloadWindow> deloadWeeks = const [],
  }) async => const ContextHistory(
    muscleGroups: {},
    past: {},
    setCounts: {},
    calibration: ContextCalibration(),
  );

  @override
  Future<ReadinessCalibration> readinessCalibration({
    List<DeloadWindow> deloadWeeks = const [],
  }) async => const ReadinessCalibration(belief: 1, lowDays: 0);
}

final _exercise = Exercise(id: 7, name: 'Chest Press', categoryId: 1);

/// Four sessions of 90 × 8 then 92.5 × 8, 7, 6: the lifter loses a rep per
/// set and usually does four sets.
final _history = [
  for (var i = 0; i < 4; i++)
    CoachExposure(
      date: DateTime(2026, 11, 1 + 7 * i),
      sets: const [
        CoachSet(weightKg: 90, reps: 8),
        CoachSet(weightKg: 92.5, reps: 8),
        CoachSet(weightKg: 92.5, reps: 7),
        CoachSet(weightKg: 92.5, reps: 6),
      ],
    ),
];

class _RpeUser extends UserProvider {
  @override
  bool get rpeEnabled => true;
}

class _SilentAlerts implements RestTimerAlerts {
  @override
  Future<void> chime() async {}
  @override
  void haptic() {}
  @override
  void dispose() {}
}

CoachReport _report({
  DeloadAdvice? deload,
  CoachAction action = CoachAction.repeat,
  double weight = 92.5,
  LoadType loadType = LoadType.external,
}) => CoachReport(
  loadType: loadType,
  status: deload == null ? CoachStatus.progressing : CoachStatus.stalled,
  range: const RepRange(6, 8, learned: true),
  step: 2.5,
  unit: 'kg',
  exposures: 8,
  deload: deload,
  suggestion: CoachSuggestion(
    action: action,
    weight: weight,
    weightKg: weight,
    repsMin: 8,
    repsMax: 8,
    secondSetReps: 7,
  ),
);

const _deload = DeloadAdvice(
  weight: 82.5,
  weightKg: 82.5,
  reps: 6,
  sessions: 1,
  trigger: CoachReason(CoachReasonCode.stalled, sessions: 5),
);

ExerciseSet _set(double weight, int reps, {double? rpe}) => ExerciseSet(
  workoutSessionId: 1,
  exerciseId: 7,
  setNumber: 1,
  weight: weight,
  reps: reps,
  timestamp: DateTime(2026, 12, 10),
  rpe: rpe,
);

Future<void> _pump(
  WidgetTester tester,
  CoachReport report, {
  int logged = 0,
  List<ExerciseSet>? sets,
  bool enabled = true,
  _FakeService? service,
  Future<void> Function(ExerciseSet, double?)? onSetRpe,
  UserProvider? user,
  RestTimerController? timer,
  Locale? locale,
  bool dark = false,
  Exercise? exercise,
  void Function(double)? onWarmup,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  // A second _pump in one test starts over, providers included.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => user ?? UserProvider()),
        if (timer != null) ChangeNotifierProvider.value(value: timer),
        ChangeNotifierProvider(
          create: (_) =>
              CoachProvider(service: service ?? _FakeService(report))
                ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: enabled),
        ),
      ],
      child: MaterialApp(
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: SetInputForm(
              exercise: exercise ?? _exercise,
              onSetAdded: (_, _, _, _, _, _, _, _) {},
              suggestionBuilder: (apply) => CoachSuggestionRow(
                exercise: exercise ?? _exercise,
                workoutId: 1,
                workingSets:
                    sets ?? [for (var i = 0; i < logged; i++) _set(92.5, 8)],
                onSetRpe: onSetRpe,
                onWarmup: onWarmup,
                apply: apply,
              ),
              footer: CoachRatingRow(
                exercise: exercise ?? _exercise,
                workoutId: 1,
                workingSetsLogged: sets?.length ?? logged,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

String _field(WidgetTester tester, int index) => tester
    .widget<TextFormField>(find.byType(TextFormField).at(index))
    .controller!
    .text;

void main() {
  // CoachProvider reads planned deload weeks from SharedPreferences.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('switched off in Settings: no row', (tester) async {
    await _pump(tester, _report(), enabled: false);
    expect(find.text('Use'), findsNothing);
    expect(find.textContaining('Coach'), findsNothing);
  });

  testWidgets('fields stay empty until Use is tapped', (tester) async {
    await _pump(tester, _report());
    expect(find.text('Coach · top set'), findsOneWidget);
    expect(find.text('92.5 kg × 8'), findsOneWidget);
    expect(_field(tester, 0), isEmpty);
    expect(_field(tester, 1), isEmpty);

    await tester.tap(find.text('Use'));
    await tester.pump();
    expect(_field(tester, 0), '92.5');
    expect(_field(tester, 1), '8');
  });

  testWidgets('second set gets the set-2 target', (tester) async {
    await _pump(tester, _report(), logged: 1);
    expect(find.text('Coach · set 2'), findsOneWidget);
    expect(find.text('92.5 kg × 7'), findsOneWidget);
  });

  testWidgets('Not now hides the row for this workout', (tester) async {
    await _pump(tester, _report());
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('92.5 kg × 8'), findsNothing);
    expect(find.text('Use'), findsNothing);
  });

  group("the lifter's own targets (plan 13, G1)", () {
    final own = Exercise(
      id: 7,
      name: 'Chest Press',
      categoryId: 1,
      restSeconds: 200,
      targetRpe: 8,
    );

    testWidgets('their rest is the one the chip starts', (tester) async {
      final timer = RestTimerController(alerts: _SilentAlerts());
      addTearDown(timer.dispose);
      await _pump(
        tester,
        _report(),
        sets: [_set(92.5, 8)],
        service: _FakeService(_report(), history: _history),
        timer: timer,
        exercise: own,
      );
      await tester.tap(find.text('Rest 3:20'));
      await tester.pump();
      expect(timer.totalDuration, const Duration(seconds: 200));
      timer.stop();

      await tester.tap(find.text('Why?'));
      await tester.pumpAndSettle();
      expect(
        find.text('Your own rest for this exercise: 3:20.'),
        findsOneWidget,
      );
      expect(find.textContaining('Suggested rest'), findsNothing);
    });

    testWidgets('the effort stands beside the target, not on a deload', (
      tester,
    ) async {
      await _pump(tester, _report(), exercise: own, user: _RpeUser());
      expect(find.text('92.5 kg × 8 at RPE 8'), findsOneWidget);
      await _pump(
        tester,
        _report(),
        exercise: own,
        user: _RpeUser(),
        locale: const Locale('it'),
      );
      expect(find.textContaining('kg × 8 a RPE 8'), findsOneWidget);
      await _pump(
        tester,
        _report(action: CoachAction.deload),
        exercise: own,
        user: _RpeUser(),
      );
      expect(find.text('92.5 kg × 8'), findsOneWidget);
      // Nor for who rates no sets.
      await _pump(tester, _report(), exercise: own);
      expect(find.text('92.5 kg × 8'), findsOneWidget);
    });
  });

  testWidgets('stall: Start deload switches the target', (tester) async {
    await _pump(tester, _report(deload: _deload));
    expect(find.text('No progress for 5 sessions'), findsOneWidget);

    await tester.tap(find.text('Start deload'));
    await tester.pumpAndSettle();
    expect(find.text('No progress for 5 sessions'), findsNothing);
    expect(find.text('Coach · deload'), findsOneWidget);
    expect(find.text('82.5 kg × 6'), findsOneWidget);

    await tester.tap(find.text('Use'));
    await tester.pump();
    expect(_field(tester, 0), '82.5');
    expect(_field(tester, 1), '6');
  });

  testWidgets('stall: Not now on the banner keeps the normal target', (
    tester,
  ) async {
    await _pump(tester, _report(deload: _deload));
    await tester.tap(find.text('Not now').first);
    await tester.pumpAndSettle();
    expect(find.text('No progress for 5 sessions'), findsNothing);
    expect(find.text('92.5 kg × 8'), findsOneWidget);
  });

  group('rating', () {
    testWidgets('not asked before the first working set', (tester) async {
      await _pump(tester, _report());
      expect(find.text('How did 92.5 kg × 8 feel?'), findsNothing);
    });

    testWidgets('asked after a set; the answer is saved and can be changed', (
      tester,
    ) async {
      final service = _FakeService(_report());
      await _pump(tester, _report(), logged: 1, service: service);
      expect(find.text('How did 92.5 kg × 8 feel?'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Rate 92.5 kg × 8 as too hard'),
        findsOneWidget,
      );

      await tester.tap(find.text('Too hard'));
      await tester.pumpAndSettle();
      expect(service.stored, CoachRating.tooHard);
      expect(service.saved!.weightKg, 92.5);
      expect(service.saved!.repsMin, 8);
      expect(service.saved!.action, CoachAction.repeat);
      expect(find.textContaining('Noted: too hard'), findsOneWidget);
      expect(find.text('About right'), findsNothing);

      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('About right'));
      await tester.pumpAndSettle();
      expect(service.stored, CoachRating.right);
      expect(find.textContaining('Noted: about right'), findsOneWidget);
    });

    testWidgets('a saved answer shows after a rebuild', (tester) async {
      final service = _FakeService(_report(), stored: CoachRating.tooEasy);
      await _pump(tester, _report(), logged: 2, service: service);
      expect(find.textContaining('Noted: too easy'), findsOneWidget);
    });

    testWidgets('deload sessions are not rated', (tester) async {
      await _pump(tester, _report(action: CoachAction.deload), logged: 1);
      expect(find.text('Coach · deload'), findsOneWidget);
      expect(find.textContaining('feel?'), findsNothing);
    });

    testWidgets('Not now hides the question too', (tester) async {
      await _pump(tester, _report(), logged: 1);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.textContaining('feel?'), findsNothing);
    });
  });

  group('live next set', () {
    _FakeService live() => _FakeService(_report(), history: _history);

    testWidgets('re-plans after each set; Use fills the new target', (
      tester,
    ) async {
      final service = live();
      await _pump(tester, _report(), sets: [_set(92.5, 8)], service: service);
      expect(find.text('Coach · set 2'), findsOneWidget);
      expect(find.text('92.5 kg × 7+'), findsOneWidget);
      expect(find.text('Set 1 went to plan, so keep going.'), findsOneWidget);
      expect(_field(tester, 0), isEmpty);

      // The owner's example: 8 planned, 5 done. Never 92.5 × 8 again.
      await _pump(tester, _report(), sets: [_set(92.5, 5)], service: service);
      expect(find.text('90 kg × 5–8'), findsOneWidget);
      expect(find.text('Set 1 got 5 of 8, so go lighter.'), findsOneWidget);
      expect(find.text('92.5 kg × 7+'), findsNothing);

      await tester.tap(find.text('Use'));
      await tester.pump();
      expect(_field(tester, 0), '90');
      expect(_field(tester, 1), '5');
    });

    testWidgets('after the usual sets, the extra set is optional', (
      tester,
    ) async {
      await _pump(
        tester,
        _report(),
        sets: [_set(92.5, 8), _set(92.5, 7), _set(92.5, 6), _set(92.5, 6)],
        service: live(),
      );
      expect(find.text('Coach · set 5 (optional)'), findsOneWidget);
      expect(find.text('92.5 kg × 5+'), findsOneWidget);
    });

    testWidgets('without history the session target stays', (tester) async {
      await _pump(tester, _report(), logged: 1);
      expect(find.text('Coach · set 2'), findsOneWidget);
      expect(find.text('92.5 kg × 7'), findsOneWidget);
      expect(find.textContaining('Rest'), findsNothing);
    });

    testWidgets('the rest chip starts the timer without changing its default', (
      tester,
    ) async {
      final timer = RestTimerController(alerts: _SilentAlerts());
      addTearDown(timer.dispose);
      await _pump(
        tester,
        _report(),
        sets: [_set(92.5, 5)],
        service: live(),
        timer: timer,
      );
      // A step down on a compound lift: the long rest.
      await tester.tap(find.text('Rest 3:00'));
      await tester.pump();
      expect(timer.isRunning, isTrue);
      expect(timer.totalDuration, const Duration(minutes: 3));
      expect(timer.lastUsedDuration, RestTimerController.defaultDuration);
      // While resting, the chip can't restart it.
      final chip = tester.widget<ActionChip>(
        find.ancestor(
          of: find.text('Rest 3:00'),
          matching: find.byType(ActionChip),
        ),
      );
      expect(chip.onPressed, isNull);
      timer.stop();
    });

    for (final dark in [false, true]) {
      testWidgets('the disabled rest chip stays readable '
          '(${dark ? 'dark' : 'light'}, ≥ 3:1)', (tester) async {
        final timer = RestTimerController(alerts: _SilentAlerts());
        addTearDown(timer.dispose);
        await _pump(
          tester,
          _report(),
          sets: [_set(92.5, 5)],
          service: live(),
          timer: timer,
          dark: dark,
        );
        timer.start(const Duration(minutes: 1));
        await tester.pump();
        final label = find.text('Rest 3:00');
        final chip = find.ancestor(
          of: label,
          matching: find.byType(ActionChip),
        );
        expect(tester.widget<ActionChip>(chip).onPressed, isNull);
        // The semantics label wraps the paragraph.
        RenderParagraph? paragraph;
        void visit(RenderObject o) {
          if (o is RenderParagraph) paragraph ??= o;
          o.visitChildren(visit);
        }

        visit(tester.renderObject(label));
        final text = paragraph!.text.style!;
        final scheme = (dark ? AppTheme.dark() : AppTheme.light()).colorScheme;
        final background = tester.widget<ActionChip>(chip).disabledColor!;
        // The chip sits on the card's surface; its fill is opaque.
        expect(background.a, 1.0);
        expect(_contrast(text.color!, background), greaterThanOrEqualTo(3.0));
        expect(background, scheme.surfaceContainerHighest);
        timer.stop();
      });
    }

    testWidgets('no RPE chip while RPE logging is off', (tester) async {
      await _pump(
        tester,
        _report(),
        sets: [_set(92.5, 8)],
        service: live(),
        onSetRpe: (_, _) async {},
      );
      expect(find.text('Set 1 RPE'), findsNothing);
    });

    testWidgets('RPE chip saves the RPE of the set just logged', (
      tester,
    ) async {
      (ExerciseSet, double?)? saved;
      final last = _set(92.5, 7);
      await _pump(
        tester,
        _report(),
        sets: [_set(92.5, 8), last],
        service: live(),
        user: _RpeUser(),
        onSetRpe: (set, rpe) async => saved = (set, rpe),
      );
      await tester.tap(find.text('Set 2 RPE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('9.5'));
      await tester.pumpAndSettle();
      expect(saved?.$1, same(last));
      expect(saved?.$2, 9.5);

      await _pump(
        tester,
        _report(),
        sets: [_set(92.5, 8), _set(92.5, 7, rpe: 9.5)],
        service: live(),
        user: _RpeUser(),
        onSetRpe: (set, rpe) async => saved = (set, rpe),
      );
      expect(find.text('Set 2 · RPE 9.5'), findsOneWidget);
    });

    testWidgets('Why opens on the live set with the fatigue numbers', (
      tester,
    ) async {
      await _pump(tester, _report(), sets: [_set(92.5, 5)], service: live());
      await tester.tap(find.text('Why?'));
      await tester.pumpAndSettle();
      expect(find.text('Why this set'), findsOneWidget);
      // The confidence is the session target's; it is there live too.
      expect(find.textContaining('Low confidence:'), findsOneWidget);
      expect(find.text('2.5 kg lighter, to 90 kg.'), findsOneWidget);
      expect(
        find.text(
          'Not enough history yet, so the coach assumes you lose about 1 '
          'rep per set.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('You usually do 4 working sets on this lift.'),
        findsOneWidget,
      );
      expect(find.textContaining('Suggested rest: 3:00'), findsOneWidget);
      expect(find.text("Today's plan"), findsOneWidget);
    });

    testWidgets('Italian', (tester) async {
      await _pump(
        tester,
        _report(),
        sets: [_set(92.5, 5)],
        service: live(),
        locale: const Locale('it'),
      );
      expect(find.text('Coach · serie 2'), findsOneWidget);
      expect(
        find.text('La serie 1 ha fatto 5 su 8, quindi alleggerisci.'),
        findsOneWidget,
      );
      expect(find.text('Recupero 3:00'), findsOneWidget);
    });
  });

  testWidgets('the three ratings share a line on a 393 dp phone, in Italian', (
    tester,
  ) async {
    await _pump(tester, _report(), logged: 1, locale: const Locale('it'));
    // Less the workout list's 16 dp on each side, which isn't here.
    tester.view.physicalSize = const Size(361 * 2.5, 2400);
    await tester.pumpAndSettle();
    double top(String label) => tester.getTopLeft(find.text(label)).dy;
    expect(top('Giusto'), top('Troppo facile'));
    expect(top('Troppo difficile'), top('Troppo facile'));
  });

  group('plates per side', () {
    final bench = Exercise(
      id: 7,
      name: 'Bench Press',
      categoryId: 1,
      usesPlateCalculator: true,
    );

    testWidgets('under the target of a plate-loaded lift', (tester) async {
      await _pump(tester, _report(), exercise: bench);
      expect(find.text('25 + 10 + 1.25 per side'), findsOneWidget);
    });

    testWidgets('repeated plates are counted', (tester) async {
      await _pump(tester, _report(weight: 140), exercise: bench);
      expect(find.text('2 × 25 + 10 per side'), findsOneWidget);
    });

    testWidgets('just the bar, with nothing to warm up with', (tester) async {
      await _pump(
        tester,
        _report(weight: 20),
        exercise: bench,
        onWarmup: (_) {},
      );
      expect(find.text('Empty bar'), findsOneWidget);
      expect(find.text('Warm-up sets'), findsNothing);
    });

    testWidgets('not when the plates cannot make the weight', (tester) async {
      await _pump(tester, _report(weight: 93), exercise: bench);
      expect(find.textContaining('per side'), findsNothing);
    });

    testWidgets('not without the plate switch, nor on a bodyweight lift', (
      tester,
    ) async {
      await _pump(tester, _report());
      expect(find.textContaining('per side'), findsNothing);
      await _pump(
        tester,
        _report(loadType: LoadType.bodyweight),
        exercise: bench.copyWith(loadType: LoadType.bodyweight),
      );
      expect(find.textContaining('per side'), findsNothing);
    });

    testWidgets('Italian', (tester) async {
      await _pump(
        tester,
        _report(),
        exercise: bench,
        onWarmup: (_) {},
        locale: const Locale('it'),
      );
      expect(find.textContaining(' per lato'), findsOneWidget);
      expect(find.text('Serie di riscaldamento'), findsOneWidget);
    });
  });

  group('warm-up chip', () {
    testWidgets('hands over the target before the first set', (tester) async {
      double? asked;
      await _pump(tester, _report(), onWarmup: (kg) => asked = kg);
      await tester.tap(find.text('Warm-up sets'));
      expect(asked, 92.5);
    });

    testWidgets('gone once a set is in, and in a deload', (tester) async {
      await _pump(tester, _report(), logged: 1, onWarmup: (_) {});
      expect(find.text('Warm-up sets'), findsNothing);
      await _pump(tester, _report(deload: _deload), onWarmup: (_) {});
      await tester.tap(find.text('Start deload'));
      await tester.pumpAndSettle();
      expect(find.text('Warm-up sets'), findsNothing);
    });

    testWidgets('not offered without a handler', (tester) async {
      await _pump(tester, _report());
      expect(find.text('Warm-up sets'), findsNothing);
    });
  });

  group('the lifter’s own row (plan 14, M2)', () {
    final bench = Exercise(
      id: 7,
      name: 'Bench Press',
      categoryId: 1,
      usesPlateCalculator: true,
    );

    UserProvider having(Map<Setting<Object?>, Object?> changes) {
      var settings = const FeatureSettings();
      changes.forEach((setting, value) {
        settings = settings.withValue<Object?>(setting, value);
      });
      return UserProvider()..setProfileForTesting(
        UserProfile(name: 'Sam', createdDate: DateTime(2026)),
        settings: settings,
      );
    }

    final plates = find.textContaining('per side');
    final warmup = find.text('Warm-up sets');
    final rest = find.byType(RestChip);
    final target = find.textContaining('92.5 kg × 8');
    final offer = find.text('No progress for 5 sessions');
    final question = find.textContaining('feel?');

    /// Before the first set, then after one: what shows only then.
    Future<void> before(
      WidgetTester tester,
      Map<Setting<Object?>, Object?> changes, {
      DeloadAdvice? deload,
    }) => _pump(
      tester,
      _report(deload: deload),
      service: _FakeService(_report(deload: deload), history: _history),
      exercise: bench,
      onWarmup: (_) {},
      user: having(changes),
    );
    Future<void> after(
      WidgetTester tester,
      Map<Setting<Object?>, Object?> changes,
    ) async {
      final timer = RestTimerController(alerts: _SilentAlerts());
      addTearDown(timer.dispose);
      await _pump(
        tester,
        _report(),
        logged: 1,
        service: _FakeService(_report(), history: _history),
        exercise: bench,
        timer: timer,
        user: having(changes),
      );
    }

    /// The reason under the live target: the row's text after the plates.
    List<String> lines(WidgetTester tester) => [
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find.descendant(
            of: find.byType(CoachSuggestionRow),
            matching: find.byType(AnimatedSwitcher),
          ),
          matching: find.byType(Text),
        ),
      ))
        text.data!,
    ];

    testWidgets('each part can go alone', (tester) async {
      await before(tester, {});
      expect(plates, findsOneWidget);
      expect(warmup, findsOneWidget);
      await before(tester, {WorkoutSettings.coachPlates: false});
      expect(plates, findsNothing);
      expect(warmup, findsOneWidget);
      await before(tester, {WorkoutSettings.coachWarmup: false});
      expect(plates, findsOneWidget);
      expect(warmup, findsNothing);

      await after(tester, {});
      final all = lines(tester);
      expect(all, hasLength(4));
      expect(rest, findsOneWidget);
      expect(question, findsOneWidget);
      await after(tester, {WorkoutSettings.coachReason: false});
      expect(lines(tester), all.take(3));
      expect(rest, findsOneWidget);
      await after(tester, {WorkoutSettings.coachRest: false});
      expect(lines(tester), all);
      expect(rest, findsNothing);
      await after(tester, {WorkoutSettings.coachRating: false});
      expect(question, findsNothing);
      expect(rest, findsOneWidget);
    });

    testWidgets('the target alone still fills the form', (tester) async {
      final only = {WorkoutSettings.coachRow: CoachRow.target};
      await before(tester, only);
      expect(target, findsOneWidget);
      expect(plates, findsNothing);
      expect(warmup, findsNothing);
      await tester.tap(find.text('Use'));
      await tester.pump();
      expect(_field(tester, 0), '92.5');

      await after(tester, only);
      expect(lines(tester), hasLength(2));
      expect(rest, findsNothing);
      // A question, not a detail: it has a switch of its own.
      expect(question, findsOneWidget);
    });

    testWidgets('without the offer a stall keeps the normal target', (
      tester,
    ) async {
      await before(tester, {}, deload: _deload);
      expect(offer, findsOneWidget);
      await before(tester, {
        WorkoutSettings.deloadOffer: false,
      }, deload: _deload);
      expect(offer, findsNothing);
      expect(target, findsOneWidget);
    });

    testWidgets('off: no target, no offer, no question', (tester) async {
      const off = {WorkoutSettings.coachRow: CoachRow.off};
      await before(tester, off, deload: _deload);
      expect(offer, findsNothing);
      expect(target, findsNothing);
      expect(find.text('Use'), findsNothing);
      await after(tester, off);
      expect(question, findsNothing);
      expect(find.text('Use'), findsNothing);
    });
  });
}

/// WCAG contrast ratio of two opaque colours.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}
