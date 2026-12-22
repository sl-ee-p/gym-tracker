// The weekly review card (docs/COACH.md § 12) on the Coach tab: tiles, new
// bests, a volume nudge and its action, dismissing for the week, the
// no-history state, the deload nudge and Italian. The clock is pinned to
// Friday 11 Dec 2026, so the week starts on Monday 7 Dec.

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

class _FakeService extends CoachService {
  _FakeService(this.reports, this.sessions, this.records);

  final Map<int, CoachReport> reports;
  final List<TrainedSession> sessions;
  final List<WeekRecord> records;

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async => CoachAnalysis(report: reports[exercise.id]!);

  @override
  Future<List<TrainedSession>> recentSessions({DateTime? now}) async =>
      sessions;

  @override
  Future<List<WeekRecord>> recentRecords({DateTime? now}) async => records;

  @override
  Future<List<DeloadWindow>> detectedDeloadWeeks() async => const [];
}

class _Workouts extends WorkoutProvider {
  int? duplicated;

  @override
  List<WorkoutTemplate> get templates => const [];

  @override
  bool get hasActiveWorkout => false;

  @override
  Future<void> duplicateWorkout(int sourceWorkoutSessionId) async {
    duplicated = sourceWorkoutSessionId;
    throw Exception('stay on the tab');
  }
}

class _Exercises extends ExerciseProvider {
  @override
  List<Exercise> get exercises => _library;
}

final _library = [
  Exercise(id: 1, name: 'Chest Press', categoryId: 1, muscleGroups: ['Chest']),
  Exercise(
    id: 2,
    name: 'Triceps Pushdown',
    categoryId: 1,
    muscleGroups: ['Triceps'],
  ),
  Exercise(id: 3, name: 'Low Row', categoryId: 1, muscleGroups: ['Back']),
  Exercise(
    id: 4,
    name: 'Bayesian Curls',
    categoryId: 1,
    muscleGroups: ['Biceps'],
  ),
];

var _id = 100;

TrainedSession _s(DateTime day, Map<int, int> sets) => TrainedSession(
  date: DateTime(day.year, day.month, day.day, 18),
  name: null,
  workingSets: sets,
  workoutId: _id++,
);

/// Push on Monday and Thursday, Pull on Tuesday and Friday, for the four
/// weeks before this one; this week only a Pull on Tuesday 8 Dec.
List<TrainedSession> _history() {
  final out = <TrainedSession>[];
  for (final monday in [
    DateTime(2026, 11, 9),
    DateTime(2026, 11, 16),
    DateTime(2026, 11, 23),
    DateTime(2026, 11, 30),
  ]) {
    DateTime day(int i) => DateTime(monday.year, monday.month, monday.day + i);
    out
      ..add(_s(day(0), {1: 8, 2: 6}))
      ..add(_s(day(1), {3: 8, 4: 6}))
      ..add(_s(day(3), {1: 8, 2: 6}))
      ..add(_s(day(4), {3: 8, 4: 6}));
  }
  return out..add(_s(DateTime(2026, 12, 8), {3: 8, 4: 6}));
}

CoachReport _report(CoachStatus status, {DeloadAdvice? deload}) => CoachReport(
  status: status,
  range: const RepRange(6, 8, learned: true),
  step: 2.5,
  unit: 'kg',
  exposures: 6,
  stalledSessions: deload == null ? 0 : 5,
  deload: deload,
  suggestion: const CoachSuggestion(
    action: CoachAction.repeat,
    weight: 50,
    weightKg: 50,
    repsMin: 6,
    repsMax: 8,
    reasons: [],
  ),
);

final _holding = {
  for (final e in _library) e.id!: _report(CoachStatus.holding),
};

Future<_Workouts> _pump(
  WidgetTester tester, {
  List<TrainedSession>? sessions,
  Map<int, CoachReport>? reports,
  List<WeekRecord> records = const [],
  Locale? locale,
}) async {
  tester.view.physicalSize = const Size(1080, 6000);
  tester.view.devicePixelRatio = 2.7;
  addTearDown(tester.view.reset);
  final workouts = _Workouts();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<WorkoutProvider>.value(value: workouts),
        ChangeNotifierProvider<ExerciseProvider>(create: (_) => _Exercises()),
        ChangeNotifierProvider(
          create: (_) => CoachProvider(
            service: _FakeService(
              reports ?? _holding,
              sessions ?? _history(),
              records,
            ),
          )..update(unit: 'kg', defaultBarWeightKg: 20),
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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CoachToday.clock = () => DateTime(2026, 12, 11, 18);
  });
  tearDown(() => CoachToday.clock = DateTime.now);

  testWidgets('a new best on an assisted lift reads as assistance', (
    tester,
  ) async {
    await _pump(
      tester,
      records: [
        WeekRecord(
          date: DateTime(2026, 12, 8, 18),
          exerciseId: 3,
          exerciseName: 'Assisted Pull-up',
          weightKg: 25,
          reps: 8,
          loadType: LoadType.assisted,
        ),
      ],
    );
    expect(
      find.text('New best · Assisted Pull-up BW − 25 kg × 8'),
      findsOneWidget,
    );
  });

  testWidgets('tiles, a new best and a volume nudge that repeats a workout', (
    tester,
  ) async {
    final workouts = await _pump(
      tester,
      records: [
        WeekRecord(
          date: DateTime(2026, 12, 8, 18),
          exerciseId: 3,
          exerciseName: 'Low Row',
          weightKg: 92.5,
          reps: 8,
        ),
      ],
    );
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Week of Dec 7 · 3 days left'), findsOneWidget);
    expect(find.text('usually 4'), findsOneWidget);
    expect(find.text('New best · Low Row 92.5 kg × 8'), findsOneWidget);

    expect(find.text('Chest is behind this week'), findsOneWidget);
    expect(
      find.text('0 of your usual 16 sets so far\nAlso behind: Triceps'),
      findsOneWidget,
    );
    expect(find.text('Sets per muscle group'), findsOneWidget);
    expect(find.text('8 / 16'), findsOneWidget); // Back

    // The last Push was Thursday 3 Dec. Unnamed, and its exercises have no
    // category here, so it goes by its top muscle groups (plan 3, H2).
    await tester.tap(find.text('Repeat Chest · Triceps (Dec 3)'));
    await tester.pumpAndSettle();
    expect(workouts.duplicated, isNotNull);
    expect(find.text('Could not start the workout.'), findsOneWidget);
  });

  testWidgets('hide until next week: the whole nudge goes and is remembered', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Hide until next week'));
    await tester.pumpAndSettle();
    // Triceps was folded into the Chest nudge: it doesn't come straight back.
    expect(find.textContaining('is behind this week'), findsNothing);
    expect(find.text('Nothing to adjust this week.'), findsOneWidget);

    expect(await CoachReviewStore().dismissed(DateTime(2026, 12, 7)), {
      'volume:Chest',
      'volume:Triceps',
    });
  });

  testWidgets('without two trained weeks the review only counts', (
    tester,
  ) async {
    await _pump(
      tester,
      sessions: [
        _s(DateTime(2026, 12, 8), {3: 8}),
      ],
    );
    expect(find.textContaining('once you\'ve trained in two'), findsOneWidget);
    expect(find.text('usually 4'), findsNothing);
    expect(find.textContaining('is behind this week'), findsNothing);
  });

  testWidgets('says when the usual skips a deload week', (tester) async {
    final week = DeloadWindow(DateTime(2026, 11, 23), DateTime(2026, 11, 30));
    await CoachReviewStore().saveDeloadWeek(
      week,
      now: DateTime(2026, 12, 11, 18),
    );
    await _pump(tester);
    expect(
      find.text("A deload week isn't counted in your usual."),
      findsOneWidget,
    );

    await CoachReviewStore().removeDeloadWeek(week.start);
    await tester.pumpWidget(const SizedBox());
    await _pump(tester);
    expect(find.textContaining('counted in your usual'), findsNothing);
  });

  testWidgets('a deload due names the lift and opens it', (tester) async {
    await _pump(
      tester,
      reports: {
        ..._holding,
        3: _report(
          CoachStatus.stalled,
          deload: const DeloadAdvice(
            weight: 80,
            weightKg: 80,
            reps: 8,
            sessions: 1,
            trigger: CoachReason(CoachReasonCode.stalled, sessions: 5),
          ),
        ),
      },
    );
    expect(find.text('1 lift is due a deload'), findsOneWidget);
    expect(find.text('Low Row has stalled for 5 sessions'), findsOneWidget);
    expect(find.text('Open Low Row'), findsOneWidget);
  });

  testWidgets('Italian', (tester) async {
    await _pump(tester, locale: const Locale('it'));
    expect(find.text('Questa settimana'), findsOneWidget);
    expect(find.text('Settimana del 7 dic · ancora 3 giorni'), findsOneWidget);
    // Default muscle groups show in the app's language (stored as "Chest").
    expect(find.text('Petto è indietro questa settimana'), findsOneWidget);
    expect(find.text('Ripeti Petto · Tricipiti (3 dic)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
