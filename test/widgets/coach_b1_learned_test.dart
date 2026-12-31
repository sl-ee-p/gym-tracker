// B1 · What the coach learned (F13):
// 1. Learned calibration figures in CoachText & CoachWhySheet (present when
//    calibrated, absent below threshold, signs & rounding in EN and IT).
// 2. Shared ConfidenceMark on CoachCard (shown on active states, hidden on
//    noData/unsupported).
// 3. NextWorkoutCard rows opening their template-order-adjusted Why sheet.
// 4. Bodyweight / assisted lifts without a body weight offering "Log weight"
//    on CoachCard and in CoachWhySheet.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/confidence.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/weekly_review.dart';
import 'package:gym_app/coach/workout_context.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/weight_tracking_screen.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/coach/coach_card.dart';
import 'package:gym_app/widgets/coach/coach_tab.dart';
import 'package:gym_app/widgets/coach/coach_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/tappable.dart';

class _FakeService extends CoachService {
  _FakeService({
    required this.reports,
    this.confidences = const {},
    this.sessions = const [],
    this.contexts = const ContextHistory(
      muscleGroups: {},
      past: {},
      setCounts: {},
      calibration: ContextCalibration(),
    ),
    this.readiness = const ReadinessCalibration(belief: 1, lowDays: 0),
  });

  final Map<int, CoachReport> reports;
  final Map<int, Confidence> confidences;
  final List<TrainedSession> sessions;
  final ContextHistory contexts;
  final ReadinessCalibration readiness;

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async => CoachAnalysis(
    report: reports[exercise.id]!,
    history: _history,
    confidence:
        confidences[exercise.id] ??
        const Confidence(ConfidenceLevel.high, [
          ConfidenceReason(
            ConfidenceReasonCode.steadyHistory,
            sessions: 14,
            weeks: 12,
          ),
        ]),
  );

  @override
  Future<List<TrainedSession>> recentSessions({DateTime? now}) async =>
      sessions;

  @override
  Future<List<WeekRecord>> recentRecords({DateTime? now}) async => const [];

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => const [];

  @override
  Future<ContextHistory> contextHistory({
    List<DeloadWindow> deloadWeeks = const [],
  }) async => contexts;

  @override
  Future<ReadinessCalibration> readinessCalibration({
    List<DeloadWindow> deloadWeeks = const [],
  }) async => readiness;
}

/// Its reports wait for [_gate].
class _SlowService extends _FakeService {
  _SlowService(this._gate, {required super.reports, super.sessions});
  final Future<void> _gate;

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async {
    await _gate;
    return super.analyse(
      exercise,
      unit: unit,
      defaultBarWeightKg: defaultBarWeightKg,
      now: now,
      deloadWeeks: deloadWeeks,
      asOf: asOf,
    );
  }
}

class _Workouts extends WorkoutProvider {
  _Workouts(this._templates);
  final List<WorkoutTemplate> _templates;

  @override
  List<WorkoutTemplate> get templates => _templates;

  @override
  bool get hasActiveWorkout => false;
}

class _Exercises extends ExerciseProvider {
  _Exercises(this._exercises);
  final List<Exercise> _exercises;

  @override
  List<Exercise> get exercises => _exercises;
}

final _history = [
  for (final kg in [57.5, 60.0, 62.5])
    CoachExposure(
      date: DateTime(2026, 12, 1),
      sets: [CoachSet(weightKg: kg, reps: 8)],
    ),
];

final _row = Exercise(
  id: 3,
  name: 'Seated Row',
  categoryId: 1,
  muscleGroups: ['Back', 'Biceps'],
);
final _curl = Exercise(
  id: 4,
  name: 'Hammer Curl',
  categoryId: 1,
  muscleGroups: ['Biceps'],
);
final _pullUp = Exercise(
  id: 5,
  name: 'Pull-ups',
  categoryId: 1,
  muscleGroups: ['Back', 'Biceps'],
  loadType: LoadType.bodyweight,
);
final _assistedDip = Exercise(
  id: 6,
  name: 'Assisted Dip',
  categoryId: 1,
  muscleGroups: ['Chest', 'Triceps'],
  loadType: LoadType.assisted,
);
final _plank = Exercise(
  id: 7,
  name: 'Plank',
  categoryId: 1,
  isWeightBased: false,
  isRepsBased: false,
  isTimeBased: true,
);
final _newLift = Exercise(
  id: 8,
  name: 'Pec Fly',
  categoryId: 1,
  muscleGroups: ['Chest'],
);

CoachReport _report(
  CoachStatus status, {
  CoachSuggestion? suggestion,
  LoadType loadType = LoadType.external,
  int? basis,
}) => CoachReport(
  status: status,
  range: const RepRange(6, 8, learned: true),
  step: 2.5,
  unit: 'kg',
  exposures: status == CoachStatus.noData ? 0 : 8,
  suggestion: suggestion,
  loadType: loadType,
  basisWorkoutId: basis,
);

const _suggest60 = CoachSuggestion(
  action: CoachAction.repeat,
  weight: 60,
  weightKg: 60,
  repsMin: 6,
  repsMax: 8,
  reasons: [CoachReason(CoachReasonCode.climbingReps, reps: 7, target: 8)],
);

const _suggest16 = CoachSuggestion(
  action: CoachAction.repeat,
  weight: 16,
  weightKg: 16,
  repsMin: 6,
  repsMax: 8,
  reasons: [CoachReason(CoachReasonCode.climbingReps, reps: 7, target: 8)],
);

// find.byTooltip only knows the legacy library's Tooltip.
Finder _confidenceMark(String label) =>
    find.byWidgetPredicate((w) => w is Tooltip && w.message == label);

Widget _app({
  required Widget home,
  required Locale locale,
  required CoachProvider coach,
  WorkoutProvider? workouts,
  ExerciseProvider? exercises,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => UserProvider()),
      ChangeNotifierProvider(create: (_) => ProgressProvider()),
      ChangeNotifierProvider.value(value: coach),
      if (workouts != null) ChangeNotifierProvider.value(value: workouts),
      if (exercises != null) ChangeNotifierProvider.value(value: exercises),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        AppLocale.update(Localizations.localeOf(context));
        return child!;
      },
      home: home,
    ),
  );
}

void _setPhone360(WidgetTester tester, {double textScale = 1.0}) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocale.reset();
  });

  tearDown(AppLocale.reset);

  group('CoachText calibration formatting (EN & IT)', () {
    CoachText textFor(Locale locale) {
      AppLocale.setInIsolate(locale);
      return CoachText(lookupAppLocalizations(locale), 'kg');
    }

    test('below threshold or uncalibrated returns null', () {
      final en = textFor(const Locale('en'));
      expect(
        en.contextLearned(
          const ContextCalibration(
            changePerSet: -0.009,
            certainty: 4.0,
            varied: 11,
            workouts: 11,
            shifts: false,
          ),
        ),
        isNull,
      );
      expect(
        en.contextLearned(
          const ContextCalibration(
            changePerSet: -0.009,
            certainty: 4.0,
            varied: 14,
            workouts: 0,
            shifts: true,
          ),
        ),
        isNull,
      );
      expect(
        en.contextLearned(
          const ContextCalibration(
            changePerSet: -0.0004,
            certainty: 4.0,
            varied: 14,
            workouts: 14,
            shifts: true,
          ),
        ),
        isNull,
      );
      expect(
        en.readinessLearned(
          const ReadinessCalibration(
            belief: 1,
            lowDays: 2,
            meanChange: null,
            measuredLowDays: 2,
          ),
        ),
        isNull,
      );
    });

    test('English decimals, signs, rounding and plurals', () {
      final en = textFor(const Locale('en'));
      expect(
        en.contextLearned(
          const ContextCalibration(
            changePerSet: -0.009,
            certainty: 4.4,
            varied: 14,
            workouts: 14,
            shifts: true,
          ),
        ),
        'Your sets after other work for the same muscles were 0.9% weaker '
        'per set, over 14 workouts.',
      );
      expect(
        en.contextLearned(
          const ContextCalibration(
            changePerSet: -0.0096,
            certainty: 4.4,
            varied: 12,
            workouts: 1,
            shifts: true,
          ),
        ),
        'Your sets after other work for the same muscles were 1% weaker '
        'per set, over 1 workout.',
      );
      expect(
        en.readinessLearned(
          const ReadinessCalibration(
            belief: 0.8,
            lowDays: 5,
            meanChange: -0.026,
            measuredLowDays: 5,
          ),
        ),
        'On low days you lifted 2.6% less, 5 check-ins.',
      );
      expect(
        en.readinessLearned(
          const ReadinessCalibration(
            belief: -0.5,
            lowDays: 4,
            meanChange: 0.014,
            measuredLowDays: 4,
          ),
        ),
        'On low days you lifted 1.4% more, 4 check-ins.',
      );
      expect(
        en.readinessLearned(
          const ReadinessCalibration(
            belief: 0.0,
            lowDays: 3,
            meanChange: -0.0004,
            measuredLowDays: 3,
          ),
        ),
        'On low days you lifted about the same, 3 check-ins.',
      );
      expect(
        en.readinessLearned(
          const ReadinessCalibration(
            belief: 0.8,
            lowDays: 3,
            meanChange: -0.03,
            measuredLowDays: 1,
          ),
        ),
        'On low days you lifted 3% less, 1 check-in.',
      );
    });

    test('Italian comma separator, signs, rounding and plurals', () {
      final it = textFor(const Locale('it'));
      expect(
        it.contextLearned(
          const ContextCalibration(
            changePerSet: -0.009,
            certainty: 4.4,
            varied: 14,
            workouts: 14,
            shifts: true,
          ),
        ),
        'Le tue serie dopo altro lavoro per gli stessi muscoli sono state '
        'più deboli del 0,9% a serie, su 14 allenamenti.',
      );
      expect(
        it.readinessLearned(
          const ReadinessCalibration(
            belief: 0.8,
            lowDays: 5,
            meanChange: -0.026,
            measuredLowDays: 5,
          ),
        ),
        'Nelle giornate no hai sollevato il 2,6% in meno, 5 check-in.',
      );
      expect(
        it.readinessLearned(
          const ReadinessCalibration(
            belief: -0.5,
            lowDays: 4,
            meanChange: 0.014,
            measuredLowDays: 4,
          ),
        ),
        'Nelle giornate no hai sollevato il 1,4% in più, 4 check-in.',
      );
      expect(
        it.readinessLearned(
          const ReadinessCalibration(
            belief: 0.0,
            lowDays: 3,
            meanChange: 0.0003,
            measuredLowDays: 3,
          ),
        ),
        'Nelle giornate no hai sollevato circa lo stesso, 3 check-in.',
      );
    });
  });

  group('CoachCard confidence mark, Why? learned numbers & Log weight', () {
    for (final (locale, whyLabel, highLabel, logWeightLabel, contextText, readinessText)
        in [
          (
            const Locale('en'),
            'Why?',
            'High confidence',
            'Log weight',
            'Your sets after other work for the same muscles were 0.9% weaker '
                'per set, over 14 workouts.',
            'On low days you lifted 2.6% less, 5 check-ins.',
          ),
          (
            const Locale('it'),
            'Perché?',
            'Affidabilità alta',
            'Registra peso',
            'Le tue serie dopo altro lavoro per gli stessi muscoli sono state '
                'più deboli del 0,9% a serie, su 14 allenamenti.',
            'Nelle giornate no hai sollevato il 2,6% in meno, 5 check-in.',
          ),
        ]) {
      testWidgets('360 dp $locale: confidence mark and learned Why? lines', (
        tester,
      ) async {
        _setPhone360(tester, textScale: 1.3);
        final service = _FakeService(
          reports: {
            3: _report(CoachStatus.progressing, suggestion: _suggest60),
          },
          contexts: const ContextHistory(
            muscleGroups: {},
            past: {},
            setCounts: {},
            calibration: ContextCalibration(
              changePerSet: -0.009,
              certainty: 4.4,
              varied: 14,
              workouts: 14,
              shifts: true,
            ),
          ),
          readiness: const ReadinessCalibration(
            belief: 0.8,
            lowDays: 5,
            meanChange: -0.026,
            measuredLowDays: 5,
          ),
        );
        final coach = CoachProvider(service: service)
          ..update(unit: 'kg', defaultBarWeightKg: 20);
        addTearDown(coach.dispose);

        await tester.pumpWidget(
          _app(
            locale: locale,
            coach: coach,
            home: Scaffold(
              body: SingleChildScrollView(child: CoachCard(exercise: _row)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(_confidenceMark(highLabel), findsOneWidget);
        expectButtonsArePressable(tester, reason: 'CoachCard $locale');

        await tester.tap(find.text(whyLabel));
        await tester.pumpAndSettle();
        expect(find.text(contextText), findsOneWidget);
        expect(find.text(readinessText), findsOneWidget);
        expectButtonsArePressable(tester, reason: 'CoachWhySheet $locale');
        expect(tester.takeException(), isNull);
      });

      testWidgets('360 dp $locale: bodyweight without weight offers Log weight',
          (tester) async {
        _setPhone360(tester);
        for (final lift in [_pullUp, _assistedDip]) {
          final service = _FakeService(
            reports: {
              lift.id!: _report(
                CoachStatus.unsupported,
                loadType: lift.loadType,
              ),
            },
          );
          final coach = CoachProvider(service: service)
            ..update(unit: 'kg', defaultBarWeightKg: 20);
          addTearDown(coach.dispose);

          await tester.pumpWidget(
            _app(
              locale: locale,
              coach: coach,
              home: Scaffold(
                body: SingleChildScrollView(child: CoachCard(exercise: lift)),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(_confidenceMark(highLabel), findsNothing);
          expect(find.text(logWeightLabel), findsOneWidget);
          expectButtonsArePressable(tester, reason: '${lift.name} $locale');
        }
      });
    }

    testWidgets('tapping Log weight on CoachCard opens WeightTrackingScreen', (
      tester,
    ) async {
      _setPhone360(tester);
      final coach = CoachProvider(
        service: _FakeService(
          reports: {
            5: _report(CoachStatus.unsupported, loadType: LoadType.bodyweight),
          },
        ),
      )..update(unit: 'kg', defaultBarWeightKg: 20);
      addTearDown(coach.dispose);

      await tester.pumpWidget(
        _app(
          locale: const Locale('en'),
          coach: coach,
          home: Scaffold(
            body: SingleChildScrollView(child: CoachCard(exercise: _pullUp)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Log weight'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(WeightTrackingScreen), findsOneWidget);
    });

    testWidgets('CoachCard shows Moderate and Low confidence marks too', (
      tester,
    ) async {
      _setPhone360(tester);
      for (final (level, label) in [
        (ConfidenceLevel.moderate, 'Moderate confidence'),
        (ConfidenceLevel.low, 'Low confidence'),
      ]) {
        final coach = CoachProvider(
          service: _FakeService(
            reports: {
              3: _report(CoachStatus.holding, suggestion: _suggest60),
            },
            confidences: {3: Confidence(level, const [])},
          ),
        )..update(unit: 'kg', defaultBarWeightKg: 20);
        addTearDown(coach.dispose);

        await tester.pumpWidget(
          _app(
            locale: const Locale('en'),
            coach: coach,
            home: Scaffold(
              body: SingleChildScrollView(child: CoachCard(exercise: _row)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(_confidenceMark(label), findsOneWidget);
      }
    });

    testWidgets('external unsupported lift does NOT offer Log weight', (
      tester,
    ) async {
      _setPhone360(tester);
      final coach = CoachProvider(
        service: _FakeService(
          reports: {3: _report(CoachStatus.unsupported)},
        ),
      )..update(unit: 'kg', defaultBarWeightKg: 20);
      addTearDown(coach.dispose);

      await tester.pumpWidget(
        _app(
          locale: const Locale('en'),
          coach: coach,
          home: Scaffold(
            body: SingleChildScrollView(child: CoachCard(exercise: _row)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Log weight'), findsNothing);
    });

    testWidgets('below-threshold calibrations show no numbers in Why?', (
      tester,
    ) async {
      _setPhone360(tester);
      final coach = CoachProvider(
        service: _FakeService(
          reports: {
            3: _report(CoachStatus.progressing, suggestion: _suggest60),
          },
          contexts: const ContextHistory(
            muscleGroups: {},
            past: {},
            setCounts: {},
            calibration: ContextCalibration(
              changePerSet: -0.009,
              certainty: 4.4,
              varied: 11,
              workouts: 11,
              shifts: false,
            ),
          ),
          readiness: const ReadinessCalibration(
            belief: 1,
            lowDays: 2,
            meanChange: null,
            measuredLowDays: 2,
          ),
        ),
      )..update(unit: 'kg', defaultBarWeightKg: 20);
      addTearDown(coach.dispose);

      await tester.pumpWidget(
        _app(
          locale: const Locale('en'),
          coach: coach,
          home: Scaffold(
            body: SingleChildScrollView(child: CoachCard(exercise: _row)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Why?'));
      await tester.pumpAndSettle();
      expect(find.textContaining('weaker per set'), findsNothing);
      expect(find.textContaining('On low days'), findsNothing);
    });
  });

  group('NextWorkoutCard rows open template-position Why?', () {
    const curlAfterRow = ContextHistory(
      muscleGroups: {
        3: ['Back', 'Biceps'],
        4: ['Biceps'],
      },
      past: {
        4: {9: WorkoutContext(position: 1)},
      },
      setCounts: {
        3: [3, 3, 3],
      },
      calibration: ContextCalibration(
        changePerSet: -0.05,
        certainty: 6,
        varied: 14,
        workouts: 14,
        shifts: true,
      ),
    );

    for (final (
      locale,
      targetLabel,
      shiftLine,
      learnedLine,
      logWeightLabel,
    )
        in [
          (
            const Locale('en'),
            '13.5 kg × 6–8',
            'One step lighter: 3 sets for the same muscles before this today, '
                '0 in the session it builds on.',
            'Your sets after other work for the same muscles were 5% weaker '
                'per set, over 14 workouts.',
            'Log weight',
          ),
          (
            const Locale('it'),
            '13,5 kg × 6–8',
            'Un passo più leggero: 3 serie per gli stessi muscoli prima di '
                'questo esercizio oggi, 0 nella sessione su cui si basa.',
            'Le tue serie dopo altro lavoro per gli stessi muscoli sono state '
                'più deboli del 5% a serie, su 14 allenamenti.',
            'Registra peso',
          ),
        ]) {
      testWidgets('360 dp $locale: tapping a row opens its order-adjusted Why?',
          (tester) async {
        _setPhone360(tester, textScale: 1.2);
        final service = _FakeService(
          reports: {
            3: _report(CoachStatus.progressing, suggestion: _suggest60),
            4: _report(CoachStatus.holding, suggestion: _suggest16, basis: 9),
            5: _report(CoachStatus.unsupported, loadType: LoadType.bodyweight),
            8: _report(CoachStatus.noData),
          },
          contexts: curlAfterRow,
          sessions: [
            TrainedSession(
              date: DateTime.now().subtract(const Duration(days: 3)),
              name: 'Pull',
              workingSets: const {3: 3, 4: 3},
            ),
          ],
        );
        final coach = CoachProvider(service: service)
          ..update(unit: 'kg', defaultBarWeightKg: 20);
        addTearDown(coach.dispose);

        await tester.pumpWidget(
          _app(
            locale: locale,
            coach: coach,
            workouts: _Workouts([
              WorkoutTemplate(
                id: 1,
                name: 'Pull',
                exerciseIds: const [3, 4, 5, 8, 7],
                createdDate: DateTime(2026, 1, 1),
              ),
            ]),
            exercises: _Exercises([_row, _curl, _pullUp, _newLift, _plank]),
            home: const CoachTab(),
          ),
        );
        await tester.pumpAndSettle();
        expectButtonsArePressable(tester, reason: 'NextWorkoutCard $locale');

        // Tap Hammer Curl in the Next workout card: opens Why? at its place
        // in the template (after 3 sets of Seated Row → 13.5 kg, shifted!).
        await tester.tap(find.text('Hammer Curl').first);
        await tester.pumpAndSettle();
        expect(find.text(targetLabel), findsNWidgets(2));
        expect(find.text(shiftLine), findsOneWidget);
        expect(find.text(learnedLine), findsOneWidget);
        expectButtonsArePressable(tester, reason: 'NextWorkout Why $locale');

        // Close sheet.
        Navigator.of(tester.element(find.text(shiftLine))).pop();
        await tester.pumpAndSettle();

        // Tap Pull-ups (missing body weight): opens Why? with Log weight CTA.
        await tester.tap(find.text('Pull-ups').first);
        await tester.pumpAndSettle();
        expect(find.text(logWeightLabel), findsOneWidget);
        expectButtonsArePressable(tester, reason: 'BW Why $locale');

        // Close sheet.
        Navigator.of(tester.element(find.text(logWeightLabel))).pop();
        await tester.pumpAndSettle();

      // Tapping noData (Pec Fly) or unsupported external (Plank) opens nothing.
      await tester.tap(find.text('Pec Fly').first);
      await tester.pumpAndSettle();
      expect(find.text(learnedLine), findsNothing);
      await tester.tap(find.text('Plank').first);
      await tester.pumpAndSettle();
      expect(find.text(learnedLine), findsNothing);
      expect(tester.takeException(), isNull);
    });
    }
  });

  testWidgets('the rows of the next workout are as high while their targets '
      'load, and a finger can hit them', (tester) async {
    _setPhone360(tester);
    final gate = Completer<void>();
    final coach = CoachProvider(
      service: _SlowService(
        gate.future,
        reports: {
          3: _report(CoachStatus.progressing, suggestion: _suggest60),
          4: _report(CoachStatus.holding, suggestion: _suggest16),
        },
        sessions: [
          TrainedSession(
            date: DateTime.now().subtract(const Duration(days: 3)),
            name: 'Pull',
            workingSets: const {3: 3, 4: 3},
          ),
        ],
      ),
    )..update(unit: 'kg', defaultBarWeightKg: 20);
    addTearDown(coach.dispose);
    await tester.pumpWidget(
      _app(
        locale: const Locale('en'),
        coach: coach,
        workouts: _Workouts([
          WorkoutTemplate(
            id: 1,
            name: 'Pull',
            exerciseIds: const [3, 4],
            createdDate: DateTime(2026, 1, 1),
          ),
        ]),
        exercises: _Exercises([_row, _curl]),
        home: const CoachTab(),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    double apart() =>
        tester.getCenter(find.text('Hammer Curl').first).dy -
        tester.getCenter(find.text('Seated Row').first).dy;
    expect(find.text('60 kg × 6–8'), findsNothing);
    final loading = apart();
    expect(loading, greaterThanOrEqualTo(48));
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('60 kg × 6–8'), findsWidgets);
    expect(apart(), loading);
  });

  test('CoachProvider.contextCalibration lazily loads and notifies', () async {
    const expected = ContextCalibration(
      changePerSet: -0.009,
      certainty: 4.4,
      varied: 14,
      workouts: 14,
      shifts: true,
    );
    final coach = CoachProvider(
      service: _FakeService(
        reports: const {},
        contexts: const ContextHistory(
          muscleGroups: {},
          past: {},
          setCounts: {},
          calibration: expected,
        ),
      ),
    )..update(unit: 'kg', defaultBarWeightKg: 20);
    addTearDown(coach.dispose);

    // First read kicks off the load.
    expect(coach.contextCalibration, isNull);
    for (var i = 0; i < 10 && coach.contextCalibration == null; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(coach.contextCalibration, same(expected));

    // When disabled, returns null.
    coach.update(unit: 'kg', defaultBarWeightKg: 20, enabled: false);
    expect(coach.contextCalibration, isNull);
  });
}
