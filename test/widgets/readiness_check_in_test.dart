// The readiness check-in (docs/COACH.md § 14) at the top of a workout, and
// what it does to the coach row: a low day starts one step lighter and
// says why, unless the lifter's low days have gone fine. Plus "Reset what
// the coach learned" from the Why sheet.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/workout_context.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/services/device_storage.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/coach/coach_suggestion_row.dart';
import 'package:gym_app/widgets/coach/readiness_check_in_card.dart';
import 'package:gym_app/widgets/set_input_form.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeService extends CoachService {
  _FakeService({
    this.stored,
    this.calibration = const ReadinessCalibration(belief: 1, lowDays: 0),
    this.ratings = 0,
    this.feedbackCount = 0,
  });

  /// The check-in "in the database".
  ReadinessCheckIn? stored;
  ReadinessCalibration calibration;
  int ratings;
  final int feedbackCount;
  int? resetExercise;
  bool resetCalled = false;
  Exception? resetError;

  @override
  Future<ReadinessCheckIn?> readinessFor(int workoutId) async => stored;

  @override
  Future<void> saveReadiness(int workoutId, ReadinessCheckIn checkIn) async =>
      stored = checkIn;

  @override
  Future<ReadinessCalibration> readinessCalibration({
    List<DeloadWindow> deloadWeeks = const [],
  }) async => calibration;

  @override
  Future<int> ratingCount({int? exerciseId}) async => ratings;

  @override
  Future<int> resetLearned({int? exerciseId}) async {
    if (resetError case final error?) throw error;
    resetCalled = true;
    resetExercise = exerciseId;
    final n = ratings;
    ratings = 0;
    return n;
  }

  @override
  Future<CoachRating?> ratingFor(int workoutId, int exerciseId) async => null;

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async => CoachAnalysis(
    report: CoachReport(
      status: CoachStatus.progressing,
      range: const RepRange(6, 8, learned: true),
      step: 2.5,
      unit: 'kg',
      exposures: 8,
      feedbackCount: feedbackCount,
      suggestion: const CoachSuggestion(
        action: CoachAction.repeat,
        weight: 92.5,
        weightKg: 92.5,
        repsMin: 8,
        repsMax: 8,
      ),
    ),
    history: _history,
  );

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
}

class _AskingUser extends UserProvider {
  _AskingUser(this.asks);
  final bool asks;

  @override
  bool get readinessPrompt => asks;
}

/// What the Body screen knows of today, without a database.
class _FakeBody extends BodyProvider {
  _FakeBody({double sleep = 0, int? energy})
    : _today = DailyHabits(
        day: '2026-12-01',
        values: {Habit.sleep: sleep},
        energy: energy,
      );

  DailyHabits _today;

  @override
  bool get isLoaded => true;

  @override
  Future<void> ensureLoaded() async {}

  @override
  DailyHabits get today => _today;

  @override
  Future<void> setEnergy(int level, {DateTime? day}) async {
    _today = _today.withEnergy(level);
    notifyListeners();
  }
}

final _exercise = Exercise(id: 7, name: 'Chest Press', categoryId: 1);

/// 90 then 92.5 kg: the grid one step below 92.5 is 90.
final _history = [
  for (var i = 0; i < 4; i++)
    CoachExposure(
      date: DateTime(2026, 11, 1 + 7 * i),
      sets: const [
        CoachSet(weightKg: 90, reps: 8),
        CoachSet(weightKg: 92.5, reps: 8),
        CoachSet(weightKg: 92.5, reps: 7),
      ],
    ),
];

Future<void> _pump(
  WidgetTester tester,
  _FakeService service, {
  bool asks = true,
  bool hasSets = false,
  Locale? locale,
  _FakeBody? body,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<UserProvider>(create: (_) => _AskingUser(asks)),
        if (body != null)
          ChangeNotifierProvider<BodyProvider>.value(value: body),
        ChangeNotifierProvider(
          create: (_) =>
              CoachProvider(service: service)
                ..update(unit: 'kg', defaultBarWeightKg: 20),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                ReadinessCheckInCard(workoutId: 1, hasSets: hasSets),
                SetInputForm(
                  exercise: _exercise,
                  onSetAdded: (_, _, _, _, _, _, _, _) {},
                  suggestionBuilder: (apply) => CoachSuggestionRow(
                    exercise: _exercise,
                    workoutId: 1,
                    workingSets: const <ExerciseSet>[],
                    apply: apply,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

Future<void> _answer(WidgetTester tester, List<String> answers) async {
  for (final a in answers) {
    await tester.tap(find.text(a));
    await tester.pump();
  }
}

FilledButton _save(WidgetTester tester) => tester.widget<FilledButton>(
  find.ancestor(of: find.text('Save'), matching: find.byType(FilledButton)),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('switched off in Settings: no check-in', (tester) async {
    await _pump(tester, _FakeService(), asks: false);
    expect(find.text('How do you feel today?'), findsNothing);
    expect(find.text('92.5 kg × 8'), findsOneWidget);
  });

  testWidgets('Save needs all three answers; a low day goes lighter', (
    tester,
  ) async {
    final service = _FakeService();
    await _pump(tester, service);
    expect(find.text('How do you feel today?'), findsOneWidget);
    expect(_save(tester).onPressed, isNull);

    await _answer(tester, ['Poorly', 'A bit']);
    expect(_save(tester).onPressed, isNull);
    await _answer(tester, ['Low']);
    expect(_save(tester).onPressed, isNotNull);
    // Changing an answer: Low → OK leaves sleep as the one bad answer.
    await tester.tap(find.text('OK').last);
    await tester.pump();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('How do you feel today?'), findsNothing);
    expect(service.stored!.sleep, 1);
    expect(service.stored!.soreness, 2);
    expect(service.stored!.energy, 2);
    expect(find.text('90 kg × 8'), findsOneWidget);
    expect(
      find.text('Slept badly, so start one step lighter.'),
      findsOneWidget,
    );
  });

  testWidgets('sleep and energy come from the day’s habits, to be changed or '
      'saved', (tester) async {
    final service = _FakeService();
    final body = _FakeBody(sleep: 5.5, energy: 5);
    await _pump(tester, service, body: body);
    expect(find.textContaining('is filled in'), findsOneWidget);
    // Nothing is saved, or lighter, before the lifter says so.
    expect(service.stored, isNull);
    expect(find.text('92.5 kg × 8'), findsOneWidget);
    expect(_save(tester).onPressed, isNull);
    await _answer(tester, ['Fresh']);
    await tester.tap(find.text('OK').last);
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final stored = service.stored!;
    expect((stored.sleep, stored.soreness, stored.energy), (1, 3, 2));
    // What was said there stays.
    expect(body.today.energy, 5);
  });

  testWidgets('the check-in’s energy is kept for the day that has none', (
    tester,
  ) async {
    final body = _FakeBody();
    await _pump(tester, _FakeService(), body: body);
    expect(find.textContaining('is filled in'), findsNothing);
    await _answer(tester, ['Well', 'Fresh', 'High']);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(body.today.energy, 4);
  });

  testWidgets('a good day leaves the plan as it is', (tester) async {
    await _pump(tester, _FakeService());
    await _answer(tester, ['Well', 'Fresh', 'High']);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('92.5 kg × 8'), findsOneWidget);
    expect(find.textContaining('lighter'), findsNothing);
  });

  testWidgets('Skip hides it; the plan stays', (tester) async {
    final service = _FakeService();
    await _pump(tester, service);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('How do you feel today?'), findsNothing);
    expect(find.text('92.5 kg × 8'), findsOneWidget);
    expect(service.stored, isNull);
  });

  testWidgets('not once the workout has a set', (tester) async {
    await _pump(tester, _FakeService(), hasSets: true);
    expect(find.text('How do you feel today?'), findsNothing);
  });

  testWidgets('a saved check-in (after a restart): no card, still lighter', (
    tester,
  ) async {
    await _pump(
      tester,
      _FakeService(
        stored: ReadinessCheckIn(
          date: DateTime(2026, 12, 11),
          sleep: 1,
          soreness: 1,
          energy: 2,
        ),
      ),
    );
    expect(find.text('How do you feel today?'), findsNothing);
    expect(find.text('90 kg × 8'), findsOneWidget);
    expect(
      find.text('A rough day, so start one step lighter.'),
      findsOneWidget,
    );
  });

  testWidgets('low days that went fine: the plan stays, and says so', (
    tester,
  ) async {
    await _pump(
      tester,
      _FakeService(
        calibration: const ReadinessCalibration(belief: -0.6, lowDays: 4),
        stored: ReadinessCheckIn(
          date: DateTime(2026, 12, 11),
          sleep: 2,
          soreness: 2,
          energy: 1,
        ),
      ),
    );
    expect(find.text('92.5 kg × 8'), findsOneWidget);
    expect(
      find.text(
        'Not your best day, but your low days usually go fine (4 so far), '
        'so the plan stays.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Italian', (tester) async {
    await _pump(tester, _FakeService(), locale: const Locale('it'));
    expect(find.text('Come ti senti oggi?'), findsOneWidget);
    await _answer(tester, ['Male', 'Un po\'', 'Normale']);
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();
    expect(
      find.text('Hai dormito male, quindi parti un passo più leggero.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a reset that fails says why, and that nothing changed', (
    tester,
  ) async {
    final service = _FakeService(ratings: 3, feedbackCount: 3)
      ..resetError = const StorageFull(needed: 5 << 20, free: 1 << 20);
    await _pump(tester, service, asks: false);
    await tester.tap(find.text('Why?'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Reset what the coach learned'));
    await tester.tap(find.text('Reset what the coach learned'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(find.textContaining('5 MB needed, 1 MB free'), findsOneWidget);
    expect(service.ratings, 3);
  });

  testWidgets('Why → Reset what the coach learned, with a confirm', (
    tester,
  ) async {
    final service = _FakeService(ratings: 3, feedbackCount: 3);
    await _pump(tester, service, asks: false);
    await tester.tap(find.text('Why?'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Reset what the coach learned'));
    await tester.tap(find.text('Reset what the coach learned'));
    await tester.pumpAndSettle();

    expect(find.text('Reset what the coach learned?'), findsOneWidget);
    expect(
      find.textContaining('Your 3 ratings of the suggestions for Chest Press'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(service.resetCalled, isFalse);

    await tester.tap(find.text('Why?'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Reset what the coach learned'));
    await tester.tap(find.text('Reset what the coach learned'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(service.resetCalled, isTrue);
    expect(service.resetExercise, 7);
    expect(find.text('The coach starts fresh.'), findsOneWidget);
  });

  testWidgets('no ratings: no reset button in the Why sheet', (tester) async {
    await _pump(tester, _FakeService(), asks: false);
    await tester.tap(find.text('Why?'));
    await tester.pumpAndSettle();
    expect(find.text('Reset what the coach learned'), findsNothing);
  });
}
