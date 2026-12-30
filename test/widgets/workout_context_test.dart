// The same lift done first and done third in the workout (docs/COACH.md
// § 19): the row's target, its reason and the Why sheet, and that it follows
// the sets of the running workout without reading the history again.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/progression_engine.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/workout_context.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/coach/coach_suggestion_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workout = 50;
final _press = Exercise(
  id: 1,
  name: 'Chest Press',
  categoryId: 1,
  muscleGroups: ['Chest', 'Triceps'],
);
const _muscles = {
  1: ['Chest', 'Triceps'],
  2: ['Chest', 'Triceps'],
  3: ['Quadriceps'],
};

/// 85 → 87.5 → 90 kg at the top of the range: 92.5 kg next.
final _history = [
  for (final (i, kg) in [85.0, 87.5, 90.0].indexed)
    CoachExposure(
      date: DateTime.now().subtract(Duration(days: 21 - 7 * i)),
      sets: [
        CoachSet(weightKg: kg, reps: 8),
        CoachSet(weightKg: kg, reps: 7),
      ],
      workoutSessionId: i,
    ),
];

class _CountingEngine extends ProgressionEngine {
  _CountingEngine();

  int shifted = 0;

  @override
  CoachReport withContext(
    CoachReport report,
    ContextAdjustment adjustment, {
    required List<CoachExposure> history,
    CoachEquipment equipment = const CoachEquipment.stack(),
  }) {
    shifted++;
    return super.withContext(
      report,
      adjustment,
      history: history,
      equipment: equipment,
    );
  }
}

class _FakeService extends CoachService {
  _FakeService({required this.then, this.shifts = true});

  /// The sets for the same muscles before the lift in its past workouts.
  final int then;
  final bool shifts;
  var analysed = 0;
  var read = 0;

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async {
    analysed++;
    return CoachAnalysis(
      report: const ProgressionEngine().analyze(
        _history,
        now: DateTime.now(),
        unit: unit,
      ),
      history: _history,
    );
  }

  @override
  Future<ContextHistory> contextHistory({
    List<DeloadWindow> deloadWeeks = const [],
  }) async {
    read++;
    return ContextHistory(
      muscleGroups: _muscles,
      past: {
        1: {
          for (final e in _history)
            e.workoutSessionId!: WorkoutContext(
              position: 1,
              sameMuscleSets: then,
              weightedSets: then.toDouble(),
            ),
        },
      },
      setCounts: const {},
      calibration: ContextCalibration(
        changePerSet: shifts ? -0.01 : 0,
        shifts: shifts,
      ),
    );
  }

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => const [];

  @override
  Future<ReadinessCalibration> readinessCalibration({
    List<DeloadWindow> deloadWeeks = const [],
  }) async =>
      model.calibrate(const []);

  @override
  Future<ReadinessCheckIn?> readinessFor(int workoutId) async => null;

  @override
  Future<CoachRating?> ratingFor(int workoutId, int exerciseId) async => null;
}

/// [exercises] logged a minute apart in the running workout.
List<ExerciseSet> _logged(List<int> exercises, {bool warmup = false}) => [
  for (final (i, id) in exercises.indexed)
    ExerciseSet(
      id: i + 1,
      workoutSessionId: _workout,
      exerciseId: id,
      setNumber: i + 1,
      weight: 60,
      reps: 8,
      isWarmup: warmup,
      timestamp: DateTime(2026, 12, 23, 18, i),
    ),
];

void _update(
  CoachProvider coach,
  List<ExerciseSet> sets, {
  List<Exercise> exercises = const [],
}) => coach.update(
  unit: 'kg',
  defaultBarWeightKg: 20,
  historyVersion: 1,
  weighInVersion: 1,
  activeWorkoutId: _workout,
  activeSets: sets,
  exercises: exercises,
);

Future<CoachProvider> _pump(
  WidgetTester tester,
  _FakeService service, {
  List<ExerciseSet> sets = const [],
  Locale locale = const Locale('en'),
}) async {
  // 360 dp wide, like a small phone.
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final coach = CoachProvider(service: service);
  addTearDown(coach.dispose);
  _update(coach, sets);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider.value(value: coach),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: CoachSuggestionRow(
              exercise: _press,
              workoutId: _workout,
              workingSets: [
                for (final s in sets)
                  if (s.exerciseId == 1 && !s.isWarmup) s,
              ],
              apply: (_, _) {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return coach;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const lighterEn =
      'One step lighter: 6 sets for the same muscles before this today, 0 in '
      'the session it builds on.';
  const lighterIt =
      'Un passo più leggero: 6 serie per gli stessi muscoli prima di questo '
      'esercizio oggi, 0 nella sessione su cui si basa.';
  const heavierEn =
      'One step heavier: no sets for the same muscles before this today, 6 in '
      'the session it builds on.';
  const heavierIt =
      'Un passo più pesante: nessuna serie per gli stessi muscoli prima di '
      'questo esercizio oggi, 6 nella sessione su cui si basa.';
  final six = List.filled(6, 2);

  for (final (locale, lighter, heavier) in [
    (const Locale('en'), lighterEn, heavierEn),
    (const Locale('it'), lighterIt, heavierIt),
  ]) {
    group('$locale', () {
      testWidgets('first, as last time: the plan as it is', (tester) async {
        await _pump(tester, _FakeService(then: 0), locale: locale);
        expect(find.text('92.5 kg × 6–8'), findsOneWidget);
        expect(find.text(lighter), findsNothing);
      });

      testWidgets('third after the same muscles: a step lighter, and why', (
        tester,
      ) async {
        await _pump(
          tester,
          _FakeService(then: 0),
          sets: _logged(six),
          locale: locale,
        );
        expect(find.text('90 kg × 6–8'), findsOneWidget);
        expect(find.text(lighter), findsOneWidget);
        await tester.tap(
          find.text(locale.languageCode == 'it' ? 'Perché?' : 'Why?'),
        );
        await tester.pumpAndSettle();
        expect(find.text(lighter), findsNWidgets(2), reason: 'the Why sheet');
        expect(tester.takeException(), isNull);
      });

      testWidgets('first when it used to come third: a step heavier', (
        tester,
      ) async {
        await _pump(tester, _FakeService(then: 6), locale: locale);
        expect(find.text('95 kg × 6–8'), findsOneWidget);
        expect(find.text(heavier), findsOneWidget);
      });
    });
  }

  testWidgets('too little history: only the Why sheet mentions it', (
    tester,
  ) async {
    await _pump(
      tester,
      _FakeService(then: 0, shifts: false),
      sets: _logged(six),
    );
    expect(find.text('92.5 kg × 6–8'), findsOneWidget);
    const ignored =
        '6 sets for the same muscles before this today, 0 in the session it '
        "builds on. That doesn't call for another weight, so the plan stays.";
    expect(find.text(ignored), findsNothing);
    await tester.tap(find.text('Why?'));
    await tester.pumpAndSettle();
    expect(find.text(ignored), findsOneWidget);
  });

  test(
    'follows the sets logged, undone and warmed up, without a reload',
    () async {
      final service = _FakeService(then: 0);
      final coach = CoachProvider(service: service);
      addTearDown(coach.dispose);
      _update(coach, const []);
      double? target() =>
          coach.sessionReportFor(_press, _workout)?.suggestion?.weight;
      target();
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
        target();
      }
      expect(coach.contextLoaded, isTrue);
      expect(target(), 92.5);

      _update(coach, _logged(six));
      expect(target(), 90);
      _update(coach, _logged(six, warmup: true));
      expect(target(), 92.5, reason: 'warm-ups never count');
      _update(coach, _logged(List.filled(6, 3)));
      expect(target(), 92.5, reason: 'legs');
      _update(coach, _logged([1, ...six]));
      expect(
        target(),
        92.5,
        reason: 'it came first; what follows is no matter',
      );
      _update(coach, _logged([...six, 1, 2, 2]).reversed.toList());
      expect(
        target(),
        90,
        reason: 'fixed once it has started, in logged order',
      );
      _update(coach, _logged([2]));
      expect(target(), 92.5, reason: 'the sets were deleted');

      // Another workout's plan knows nothing of this one.
      _update(coach, _logged(six));
      expect(
        coach.sessionReportFor(_press, _workout + 1)!.suggestion!.weight,
        92.5,
      );
      expect(coach.reportFor(_press)!.suggestion!.weight, 92.5);

      await Future<void>.delayed(Duration.zero);
      expect((service.analysed, service.read), (1, 1));
    },
  );

  test('is worked out once for all who ask in a build', () async {
    final engine = _CountingEngine();
    final service = _FakeService(then: 0)..engine = engine;
    final coach = CoachProvider(service: service);
    addTearDown(coach.dispose);
    double? target() =>
        coach.sessionReportFor(_press, _workout)?.suggestion?.weight;
    _update(coach, const []);
    for (var i = 0; i < 20; i++) {
      target();
      await Future<void>.delayed(Duration.zero);
    }
    engine.shifted = 0;
    _update(coach, _logged(six));
    expect([for (var i = 0; i < 6; i++) target()], everyElement(90));
    expect(engine.shifted, 1);
    // The same sets again: another part of the workout said something.
    _update(coach, _logged(six));
    expect(target(), 90);
    expect(engine.shifted, 1);
    _update(coach, _logged([...six, 2]));
    expect(target(), 90);
    expect(engine.shifted, 2);
  });

  test('an edit of the muscle groups reads the history again', () async {
    final service = _FakeService(then: 0);
    final coach = CoachProvider(service: service);
    addTearDown(coach.dispose);
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        coach.sessionReportFor(_press, _workout);
        await Future<void>.delayed(Duration.zero);
      }
    }

    _update(coach, const [], exercises: [_press]);
    await settle();
    // A filtered list is no edit, nor is the same exercise again.
    _update(coach, const [], exercises: const []);
    _update(coach, const [], exercises: [_press.copyWith(name: 'Press')]);
    await settle();
    expect(service.read, 1);
    _update(
      coach,
      const [],
      exercises: [
        _press.copyWith(muscleGroups: ['Chest']),
      ],
    );
    await settle();
    expect(service.read, 2);
  });
}
