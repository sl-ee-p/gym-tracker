// The Coach tab (docs/COACH.md § 11): the off state, the next-workout card
// (no templates, loading, a pick with first-set targets, a failed start) and
// the lift board's order. Providers are subclasses with canned data, and the
// coach service is a fake, so nothing touches SQLite.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/confidence.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/weekly_review.dart';
import 'package:gym_app/coach/workout_context.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/coach/coach_tab.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _levels = {
  1: ConfidenceLevel.high,
  2: ConfidenceLevel.low,
  3: ConfidenceLevel.moderate,
  4: ConfidenceLevel.low,
  5: ConfidenceLevel.low,
};

class _FakeService extends CoachService {
  _FakeService(this.reports, this.sessions, this.contexts);

  final Map<int, CoachReport> reports;
  final Future<List<TrainedSession>> sessions;
  final ContextHistory contexts;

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
    confidence: Confidence(_levels[exercise.id]!, const []),
  );

  @override
  Future<List<TrainedSession>> recentSessions({DateTime? now}) => sessions;

  @override
  Future<List<WeekRecord>> recentRecords({DateTime? now}) async => const [];

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => const [];

  @override
  Future<ContextHistory> contextHistory({
    List<DeloadWindow> deloadWeeks = const [],
  }) async => contexts;
}

class _Workouts extends WorkoutProvider {
  _Workouts(this._list);

  final List<WorkoutTemplate> _list;
  int? started;

  @override
  List<WorkoutTemplate> get templates => _list;

  @override
  bool get hasActiveWorkout => false;

  @override
  Future<void> startWorkoutFromTemplate(int templateId) async {
    started = templateId;
    throw Exception('database is locked');
  }
}

class _Exercises extends ExerciseProvider {
  _Exercises(this._list);

  final List<Exercise> _list;

  @override
  List<Exercise> get exercises => _list;
}

final _press = Exercise(
  id: 1,
  name: 'Chest Press',
  categoryId: 1,
  muscleGroups: ['Chest'],
);
final _fly = Exercise(
  id: 2,
  name: 'Pec Fly',
  categoryId: 1,
  muscleGroups: ['Chest'],
);
final _row = Exercise(
  id: 3,
  name: 'Seated Row',
  categoryId: 1,
  muscleGroups: ['Back'],
);
final _curl = Exercise(
  id: 4,
  name: 'Hammer Curl',
  categoryId: 1,
  muscleGroups: ['Biceps'],
);
final _plank = Exercise(
  id: 5,
  name: 'Plank',
  categoryId: 1,
  isWeightBased: false,
  isTimeBased: true,
  isRepsBased: false,
);

WorkoutTemplate _template(int id, String name, List<int> ids) =>
    WorkoutTemplate(
      id: id,
      name: name,
      exerciseIds: ids,
      createdDate: DateTime(2026, 1, 1),
    );

DateTime _daysAgo(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - days, 9);
}

CoachSuggestion _suggest(
  double weight, {
  List<CoachReason> reasons = const [],
}) => CoachSuggestion(
  action: CoachAction.repeat,
  weight: weight,
  weightKg: weight,
  repsMin: 6,
  repsMax: 8,
  reasons: reasons,
);

CoachReport _report(
  CoachStatus status, {
  CoachSuggestion? suggestion,
  DeloadAdvice? deload,
  double? change,
  int? basis,
}) => CoachReport(
  basisWorkoutId: basis,
  status: status,
  range: const RepRange(6, 8, learned: true),
  step: 2.5,
  unit: 'kg',
  exposures: 6,
  suggestion: suggestion,
  deload: deload,
  changePercent: change,
);

final _reports = {
  1: _report(
    CoachStatus.progressing,
    suggestion: _suggest(92.5),
    change: 0.031,
  ),
  2: _report(CoachStatus.noData),
  3: _report(
    CoachStatus.stalled,
    suggestion: _suggest(60),
    deload: const DeloadAdvice(
      weight: 52.5,
      weightKg: 52.5,
      reps: 8,
      sessions: 1,
      trigger: CoachReason(CoachReasonCode.stalled, sessions: 5),
    ),
    change: -0.02,
  ),
  4: _report(
    CoachStatus.holding,
    basis: 9,
    suggestion: _suggest(
      16,
      reasons: const [
        CoachReason(CoachReasonCode.welcomeBack, days: 21, percent: 10),
      ],
    ),
  ),
};

/// For the load grid of a target the order moves.
final _history = [
  for (final kg in [57.5, 60.0, 62.5])
    CoachExposure(
      date: DateTime(2026, 12),
      sets: [CoachSet(weightKg: kg, reps: 8)],
    ),
];

/// The curl came first in the workout its plan builds on, and three rows
/// before it cost more than a step.
const _curlFirst = ContextHistory(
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
  calibration: ContextCalibration(changePerSet: -0.05, shifts: true),
);
const _sameOrder = ContextHistory(
  muscleGroups: {},
  past: {},
  setCounts: {},
  calibration: ContextCalibration(),
);

// find.byTooltip only knows the legacy library's Tooltip.
Finder _confidenceMark(String label) =>
    find.byWidgetPredicate((w) => w is Tooltip && w.message == label);

Future<_Workouts> _pump(
  WidgetTester tester, {
  bool enabled = true,
  List<WorkoutTemplate>? templates,
  Future<List<TrainedSession>>? sessions,
  Locale? locale,
  ContextHistory contexts = _sameOrder,
}) async {
  final workouts = _Workouts(
    templates ??
        [
          _template(10, 'Push', [1, 2, 5]),
          _template(11, 'Pull', [3, 4]),
        ],
  );
  // Tall enough for the whole tab: ListView builds lazily.
  tester.view.physicalSize = const Size(1080, 6000);
  tester.view.devicePixelRatio = 2.7;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<WorkoutProvider>.value(value: workouts),
        ChangeNotifierProvider<ExerciseProvider>(
          create: (_) => _Exercises([_press, _fly, _row, _curl, _plank]),
        ),
        ChangeNotifierProvider(
          create: (_) => CoachProvider(
            service: _FakeService(
              _reports,
              sessions ??
                  Future.value([
                    TrainedSession(
                      date: _daysAgo(5),
                      name: 'Pull',
                      workingSets: {
                        for (final id in [3, 4]) id: 3,
                      },
                    ),
                    TrainedSession(
                      date: _daysAgo(2),
                      name: 'Push',
                      workingSets: {
                        for (final id in [1, 2]) id: 3,
                      },
                    ),
                    TrainedSession(
                      date: _daysAgo(1),
                      name: 'Extra',
                      workingSets: {
                        for (final id in [5]) id: 3,
                      },
                    ),
                  ]),
              contexts,
            ),
          )..update(unit: 'kg', defaultBarWeightKg: 20, enabled: enabled),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CoachTab(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return workouts;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('coach off: the tab stays and points to Settings', (
    tester,
  ) async {
    await _pump(tester, enabled: false);
    expect(find.text('Coach is off'), findsOneWidget);
    expect(find.text('Open Settings'), findsOneWidget);
    expect(find.text('Next workout'), findsNothing);
  });

  testWidgets('no templates: explains and links to them', (tester) async {
    await _pump(tester, templates: []);
    expect(find.text('No templates yet'), findsOneWidget);
    expect(find.text('Open templates'), findsOneWidget);
  });

  testWidgets('picks the template done longest ago with first-set targets', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Pull'), findsOneWidget);
    expect(find.text('Last done 5 days ago'), findsOneWidget);
    expect(find.text('Start workout'), findsOneWidget);
    // Both Pull lifts are listed with their session targets.
    expect(find.text('60 kg × 6–8'), findsNWidgets(2)); // card + board
    expect(find.text('16 kg × 6–8'), findsNWidgets(2)); // card + board
  });

  for (final (locale, note) in [
    (const Locale('en'), 'These weights assume this order of exercises.'),
    (
      const Locale('it'),
      "Questi pesi presuppongono quest'ordine degli esercizi.",
    ),
  ]) {
    testWidgets('a target moved by the template order says so: $locale', (
      tester,
    ) async {
      await _pump(tester, locale: locale);
      expect(find.text(note), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, locale: locale, contexts: _curlFirst);
      expect(find.text(note), findsOneWidget);
      // The card plans the curl after the rows; the board knows no order.
      expect(find.text('13.5 kg × 6–8'), findsOneWidget);
      expect(find.text('16 kg × 6–8'), findsOneWidget);
    });
  }

  testWidgets('lists unsupported and new exercises without a target', (
    tester,
  ) async {
    await _pump(
      tester,
      templates: [
        _template(10, 'Push', [1, 2, 5]),
      ],
    );
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('92.5 kg × 6–8'), findsNWidgets(2)); // card + board
    expect(find.text('No target yet'), findsNWidgets(2)); // Pec Fly, Plank
  });

  testWidgets('a failed start says so and stays on the tab', (tester) async {
    final workouts = await _pump(tester);
    await tester.tap(find.text('Start workout'));
    await tester.pumpAndSettle();
    expect(workouts.started, 11);
    expect(find.text('Could not start the workout.'), findsOneWidget);
  });

  testWidgets('lift board: what needs attention first, untracked lifts out', (
    tester,
  ) async {
    await _pump(tester);
    final board = find.text('Your lifts');
    await tester.scrollUntilVisible(board, 200);
    double top(String name) => tester.getTopLeft(find.text(name).last).dy;
    // Seated Row (deload due), Hammer Curl (back from a break), Chest Press
    // (progressing). Pec Fly has no data and Plank isn't weight × reps.
    expect(top('Seated Row'), lessThan(top('Hammer Curl')));
    expect(top('Hammer Curl'), lessThan(top('Chest Press')));
    expect(find.text('Deload due'), findsOneWidget);
    expect(find.text('Back from a break'), findsOneWidget);
    expect(find.text('52.5 kg × 8'), findsNothing);
    expect(find.text('+3%'), findsOneWidget);
    expect(find.text('−2%'), findsOneWidget);
    expect(find.text('Pec Fly'), findsNothing);
    expect(find.text('Plank'), findsNothing);
    // One confidence marker per lift with a target, read out as its level.
    double mark(String label) => tester.getTopLeft(_confidenceMark(label)).dy;
    expect(mark('Moderate confidence'), greaterThan(top('Seated Row')));
    expect(mark('Moderate confidence'), lessThan(mark('Low confidence')));
    expect(mark('Low confidence'), lessThan(mark('High confidence')));
    final semantics = tester.ensureSemantics();
    expect(
      find.bySemanticsLabel(RegExp('Moderate confidence')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('loading: placeholders, then the pick', (tester) async {
    final sessions = Completer<List<TrainedSession>>();
    await _pump(tester, sessions: sessions.future);
    expect(find.text('Start workout'), findsNothing);
    expect(find.text('Your lifts'), findsOneWidget);
    sessions.complete([]);
    await tester.pumpAndSettle();
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('Not done in the last 8 weeks'), findsOneWidget);
    expect(
      find.text('Lifts you train with weight and reps show up here.'),
      findsOneWidget,
    );
  });

  testWidgets('Italian', (tester) async {
    await _pump(tester, locale: const Locale('it'));
    expect(find.text('Prossimo allenamento'), findsOneWidget);
    expect(find.text('Ultima volta 5 giorni fa'), findsOneWidget);
    expect(find.text('Inizia allenamento'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('I tuoi esercizi'), 200);
    expect(find.text('Scarico consigliato'), findsOneWidget);
    expect(_confidenceMark('Affidabilità media'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
