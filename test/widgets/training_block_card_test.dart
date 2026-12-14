// The training block card on the Coach tab (docs/COACH.md § 15): planning
// a block with a goal and a length, the running card with its week strip,
// the quiet deload advice while it runs, ending it, its deload week handed
// to the deload planner, and Italian. The clock is pinned to Friday 11 Dec
// 2026; the fake reports have 3 stalled main lifts.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_goal.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/today_plan.dart';
import 'package:gym_app/coach/training_block.dart';
import 'package:gym_app/coach/weekly_review.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/workout_template.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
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
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => const [];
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

class _User extends UserProvider {
  CoachGoal _goal = CoachGoal.balanced;

  @override
  CoachGoal get coachGoal => _goal;

  @override
  Future<void> updateCoachGoal(CoachGoal goal) async {
    _goal = goal;
    notifyListeners();
  }
}

Future<_User> _pump(WidgetTester tester, {Locale? locale}) async {
  tester.view.physicalSize = const Size(1080, 6000);
  tester.view.devicePixelRatio = 2.7;
  addTearDown(tester.view.reset);
  final user = _User();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<UserProvider>.value(value: user),
        ChangeNotifierProvider<WorkoutProvider>(create: (_) => _Workouts()),
        ChangeNotifierProvider<ExerciseProvider>(create: (_) => _Exercises()),
        ChangeNotifierProxyProvider<UserProvider, CoachProvider>(
          create: (_) => CoachProvider(service: _FakeService()),
          update: (_, user, coach) => coach!
            ..update(unit: 'kg', defaultBarWeightKg: 20, goal: user.coachGoal),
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
  return user;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CoachToday.clock = () => _now;
  });
  tearDown(() => CoachToday.clock = DateTime.now);

  testWidgets('plan a strength block: goal, length, running card', (
    tester,
  ) async {
    final user = await _pump(tester);
    expect(find.text('Training block'), findsOneWidget);
    expect(find.text('3 of your 6 main lifts have stalled'), findsOneWidget);

    await tester.tap(find.text('Plan a block'));
    await tester.pumpAndSettle();
    expect(find.text('Plan a training block'), findsOneWidget);
    // Five weeks by default.
    expect(
      find.text('Weeks 1–4: normal training. Week 5: deload, from Fri, Jan 8.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Strength'));
    await tester.tap(find.text('4 weeks'));
    await tester.pumpAndSettle();
    expect(
      find.text('Weeks 1–3: normal training. Week 4: deload, from Fri, Jan 1.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Start block'));
    await tester.pumpAndSettle();

    expect(user.coachGoal, CoachGoal.strength);
    expect(
      await CoachReviewStore().trainingBlock(),
      TrainingBlock(DateTime(2026, 12, 11), 4),
    );
    expect(await CoachReviewStore().plannedDeloadWeeks(), [
      DeloadWindow(DateTime(2027, 1, 1), DateTime(2027, 1, 8)),
    ]);
    expect(find.text('Strength block · week 1 of 4'), findsOneWidget);
    expect(find.text('Deload week from Fri, Jan 1.'), findsOneWidget);
    expect(find.text('Deload'), findsOneWidget);
    // The block ends in a deload week, so the advice stays quiet.
    expect(find.text('3 of your 6 main lifts have stalled'), findsNothing);
  });

  testWidgets('End block drops its deload week', (tester) async {
    final store = CoachReviewStore();
    final block = TrainingBlock(DateTime(2026, 12, 1), 5);
    await store.saveTrainingBlock(block);
    await store.saveDeloadWeek(block.deloadWeek);
    await _pump(tester);
    expect(find.text('Training block · week 2 of 5'), findsOneWidget);

    await tester.tap(find.text('End block'));
    await tester.pumpAndSettle();
    expect(find.text('End the training block?'), findsOneWidget);
    await tester.tap(find.text('End it'));
    await tester.pumpAndSettle();

    expect(await store.trainingBlock(), isNull);
    expect(await store.plannedDeloadWeeks(), isEmpty);
    expect(find.text('Plan a block'), findsOneWidget);
    expect(find.text('3 of your 6 main lifts have stalled'), findsOneWidget);
  });

  testWidgets('the last week runs as a deload week; the card steps aside', (
    tester,
  ) async {
    final store = CoachReviewStore();
    final block = TrainingBlock(DateTime(2026, 11, 13), 5);
    await store.saveTrainingBlock(block);
    await store.saveDeloadWeek(block.deloadWeek);
    await _pump(tester);
    expect(find.text('Deload week'), findsOneWidget);
    expect(find.text('End deload week'), findsOneWidget);
    expect(find.textContaining('week 5 of 5'), findsNothing);
    expect(find.text('Plan a block'), findsNothing);
    // Every report re-planned as a deload.
    expect(find.text('45 kg × 6'), findsWidgets);
  });

  testWidgets('Italian', (tester) async {
    await _pump(tester, locale: const Locale('it'));
    expect(find.text('Blocco di allenamento'), findsOneWidget);
    await tester.tap(find.text('Pianifica un blocco'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Massa'));
    await tester.tap(find.text('6 settimane'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Settimane 1–5: allenamento normale. Settimana 6: scarico, da ven 15 gen.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Inizia il blocco'));
    await tester.pumpAndSettle();
    expect(find.text('Blocco di massa · settimana 1 di 6'), findsOneWidget);
    expect(find.text('Scarico'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
