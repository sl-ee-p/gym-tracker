// The deload-week banner on the Coach tab (docs/COACH.md § 13): the
// suggestion when 3 of the 6 main lifts are stalled, starting a week (the
// reports re-plan, the strip shows it), ending it, "Not now", a week found
// in the history (no "End"), the quiet weekly review, and Italian. The clock
// is pinned to Friday 11 Dec 2026.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/weekly_review.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/coach_review_store.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/coach/coach_tab.dart';
import 'package:gym_app/widgets/coach/coach_today.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 12, 11, 18);

class _FakeService extends CoachService {
  _FakeService({this.detected = const []});

  final List<DeloadWindow> detected;

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async {
    final inWeek = deloadWeeks.any((w) => w.contains(_now));
    final stalled = exercise.id! <= 3;
    return CoachAnalysis(
      report: CoachReport(
        status: inWeek
            ? CoachStatus.deloading
            : stalled
            ? CoachStatus.stalled
            : CoachStatus.holding,
        range: const RepRange(6, 8, learned: true),
        step: 2.5,
        unit: 'kg',
        exposures: 8,
        stalledSessions: stalled ? 5 : 0,
        suggestion: CoachSuggestion(
          action: inWeek ? CoachAction.deload : CoachAction.repeat,
          weight: inWeek ? 45 : 50,
          weightKg: inWeek ? 45 : 50,
          repsMin: 6,
          repsMax: inWeek ? 6 : 8,
          reasons: const [],
        ),
      ),
    );
  }

  @override
  Future<List<TrainedSession>> recentSessions({DateTime? now}) async => [
    for (final monday in [16, 23, 30])
      TrainedSession(
        date: DateTime(2026, 11, monday, 18),
        name: null,
        workingSets: {for (var id = 1; id <= 6; id++) id: 3},
        workoutId: monday,
      ),
    TrainedSession(
      date: DateTime(2026, 12, 7, 18),
      name: null,
      workingSets: {for (var id = 1; id <= 6; id++) id: 3},
      workoutId: 7,
    ),
  ];

  @override
  Future<List<WeekRecord>> recentRecords({DateTime? now}) async => const [];

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => detected;
}

class _Workouts extends WorkoutProvider {
  @override
  List<WorkoutTemplate> get templates => const [];

  @override
  bool get hasActiveWorkout => false;
}

final _names = [
  'Chest Press',
  'Low Row',
  'Leg Press',
  'Lat Machine',
  'Leg Curl',
  'Calf Raises',
];

class _Exercises extends ExerciseProvider {
  @override
  List<Exercise> get exercises => [
    for (var i = 0; i < _names.length; i++)
      Exercise(
        id: i + 1,
        name: _names[i],
        categoryId: 1,
        muscleGroups: ['G$i'],
      ),
  ];
}

Future<void> _pump(
  WidgetTester tester, {
  List<DeloadWindow> detected = const [],
  Locale? locale,
}) async {
  tester.view.physicalSize = const Size(1080, 6000);
  tester.view.devicePixelRatio = 2.7;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<WorkoutProvider>(create: (_) => _Workouts()),
        ChangeNotifierProvider<ExerciseProvider>(create: (_) => _Exercises()),
        ChangeNotifierProvider(
          create: (_) =>
              CoachProvider(service: _FakeService(detected: detected))
                ..update(unit: 'kg', defaultBarWeightKg: 20),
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
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CoachToday.clock = () => _now;
  });
  tearDown(() => CoachToday.clock = DateTime.now);

  testWidgets('three stalled main lifts: the suggestion, then a running week', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('3 of your 6 main lifts have stalled'), findsOneWidget);
    expect(
      find.textContaining('Chest Press, Low Row, Leg Press.'),
      findsOneWidget,
    );
    // The review leaves the deload to the banner.
    expect(find.textContaining('due a deload'), findsNothing);

    await tester.tap(find.text('Start deload week'));
    await tester.pumpAndSettle();
    expect(find.text('Deload week'), findsOneWidget);
    expect(
      find.textContaining('Normal progression resumes on Fri, Dec 18.'),
      findsOneWidget,
    );
    expect(find.text('3 of your 6 main lifts have stalled'), findsNothing);
    // The strip: 7 deload days and the day after.
    expect(find.text('11'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
    // Every report re-planned as a deload.
    expect(find.text('45 kg × 6'), findsWidgets);
    expect(await CoachReviewStore().plannedDeloadWeeks(), [
      DeloadWindow(DateTime(2026, 12, 11), DateTime(2026, 12, 18)),
    ]);

    await tester.tap(find.text('End deload week'));
    await tester.pumpAndSettle();
    expect(find.text('End the deload week today?'), findsOneWidget);
    await tester.tap(find.text('End it'));
    await tester.pumpAndSettle();
    expect(find.text('Deload week'), findsNothing);
  });

  testWidgets('"Not now" hides the suggestion for the week', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('3 of your 6 main lifts have stalled'), findsNothing);
    expect(await CoachReviewStore().dismissed(DateTime(2026, 12, 7)), {
      CoachToday.deloadWeekKey,
    });
  });

  testWidgets('a week found in the history runs without "End"', (tester) async {
    await _pump(
      tester,
      detected: [DeloadWindow(DateTime(2026, 12, 7), DateTime(2026, 12, 14))],
    );
    expect(find.text('Deload week'), findsOneWidget);
    expect(find.text('End deload week'), findsNothing);
    // The review doesn't push volume during a deload week.
    expect(find.textContaining('is behind this week'), findsNothing);
    expect(find.text('Nothing to adjust this week.'), findsOneWidget);
  });

  testWidgets('Italian', (tester) async {
    await _pump(tester, locale: const Locale('it'));
    expect(
      find.text('3 dei tuoi 6 esercizi principali sono in stallo'),
      findsOneWidget,
    );
    await tester.tap(find.text('Inizia la settimana di scarico'));
    await tester.pumpAndSettle();
    expect(find.text('Settimana di scarico'), findsOneWidget);
    expect(find.textContaining('riprende ven 18 dic'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
