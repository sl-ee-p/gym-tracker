// The Coach card's states, fed by a fake CoachService so each test pins one
// CoachReport: loading, empty, unsupported, baseline, progressing (with the
// "Why?" sheet) and a stall with a deload suggestion.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/confidence.dart';
import 'package:gym_app/coach/readiness.dart';
import 'package:gym_app/coach/workout_context.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/services/coach_service.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/coach/coach_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeService extends CoachService {
  _FakeService(this.result, this.confidence);
  final Future<CoachReport> result;
  final Confidence confidence;

  @override
  Future<CoachAnalysis> analyse(
    Exercise exercise, {
    required String unit,
    required double defaultBarWeightKg,
    DateTime? now,
    List<DeloadWindow> deloadWeeks = const [],
    DateTime? asOf,
  }) async => CoachAnalysis(report: await result, confidence: confidence);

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

final _exercise = Exercise(id: 1, name: 'Chest Press', categoryId: 1);
final _day = DateTime(2026, 10, 1);

List<CoachTrendPoint> _trend(List<double> values) => [
  for (var i = 0; i < values.length; i++)
    CoachTrendPoint(
      date: _day.add(Duration(days: 7 * i)),
      valueKg: values[i],
      averageKg: values[i],
    ),
];

CoachReport _report(
  CoachStatus status, {
  CoachSuggestion? suggestion,
  DeloadAdvice? deload,
  int exposures = 6,
  bool learned = true,
  int feedbackCount = 0,
  double changePercent = 0.031,
  int? changeDays,
  LoadType loadType = LoadType.external,
}) => CoachReport(
  status: status,
  range: RepRange(6, 8, learned: learned),
  step: 2.5,
  unit: 'kg',
  exposures: exposures,
  suggestion: suggestion,
  deload: deload,
  trend: _trend([108, 110, 111, 112.5, 114]),
  changePercent: changePercent,
  changeDays: changeDays,
  loadType: loadType,
  lastTopSet: const CoachSet(weightKg: 90, reps: 8),
  stalledSessions: 5,
  feedbackCount: feedbackCount,
);

const _high = Confidence(ConfidenceLevel.high, [
  ConfidenceReason(ConfidenceReasonCode.steadyHistory, sessions: 14, weeks: 12),
]);

const _addWeight = CoachSuggestion(
  action: CoachAction.addWeight,
  weight: 92.5,
  weightKg: 92.5,
  repsMin: 6,
  repsMax: 8,
  reasons: [
    CoachReason(CoachReasonCode.hitTopOfRange, weight: 90, reps: 8, target: 8),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  Future<CoachReport> result, {
  bool enabled = true,
  Confidence confidence = _high,
  Locale? locale,
}) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(
          create: (_) =>
              CoachProvider(service: _FakeService(result, confidence))
                ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: enabled),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(child: CoachCard(exercise: _exercise)),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

void main() {
  // CoachProvider reads planned deload weeks from SharedPreferences.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('switched off in Settings: shows nothing', (tester) async {
    await _pump(
      tester,
      Future.value(_report(CoachStatus.progressing, suggestion: _addWeight)),
      enabled: false,
    );
    expect(find.text('Coach'), findsNothing);
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('shows a skeleton while the first report loads', (tester) async {
    final pending = Completer<CoachReport>();
    await _pump(tester, pending.future);
    expect(find.text('Coach'), findsOneWidget);
    expect(find.text('Next session'), findsNothing);
    pending.complete(_report(CoachStatus.progressing, suggestion: _addWeight));
    await tester.pumpAndSettle();
    expect(find.text('Next session'), findsOneWidget);
  });

  testWidgets('no history: empty state', (tester) async {
    await _pump(
      tester,
      Future.value(_report(CoachStatus.noData, exposures: 0)),
    );
    expect(find.text('No sessions yet'), findsOneWidget);
    expect(find.text('Why?'), findsNothing);
  });

  testWidgets('unsupported exercise explains itself', (tester) async {
    await _pump(tester, Future.value(_report(CoachStatus.unsupported)));
    expect(find.textContaining('weight × reps exercises'), findsOneWidget);
  });

  testWidgets('baseline shows progress and a suggestion', (tester) async {
    await _pump(
      tester,
      Future.value(
        _report(
          CoachStatus.baseline,
          exposures: 2,
          learned: false,
          suggestion: const CoachSuggestion(
            action: CoachAction.baseline,
            weight: 90,
            weightKg: 90,
            repsMin: 9,
            repsMax: 9,
            reasons: [
              CoachReason(
                CoachReasonCode.baselineSessions,
                sessions: 2,
                target: 3,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Building your baseline'), findsOneWidget);
    expect(find.textContaining('2 of 3 sessions logged'), findsOneWidget);
    expect(find.text('90 kg × 9'), findsOneWidget);
    expect(find.textContaining('until you have 3 sessions'), findsOneWidget);
  });

  testWidgets('progressing: 1RM, change, suggestion and the Why sheet', (
    tester,
  ) async {
    await _pump(
      tester,
      Future.value(_report(CoachStatus.progressing, suggestion: _addWeight)),
    );
    expect(find.text('Progressing'), findsOneWidget);
    expect(find.text('Estimated 1RM'), findsOneWidget);
    expect(find.text('114 kg'), findsOneWidget);
    expect(
      find.textContaining('+3% in 4 weeks', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('92.5 kg × 6–8'), findsOneWidget);
    expect(find.textContaining('Time to add weight'), findsOneWidget);

    await tester.ensureVisible(find.text('Why?'));
    await tester.tap(find.text('Why?'));
    await tester.pumpAndSettle();
    expect(find.text('Why this suggestion'), findsOneWidget);
    expect(find.textContaining('Weight step 2.5 kg'), findsOneWidget);
    expect(
      find.text('High confidence: 14 sessions in the last 12 weeks.'),
      findsOneWidget,
    );
    // No ratings yet: the sheet says how to give some.
    expect(find.text('What the coach learned'), findsOneWidget);
    expect(find.textContaining('rate the suggestion'), findsOneWidget);
    expect(find.text('Tuned to your ratings'), findsNothing);
  });

  testWidgets('the Why sheet names every reason of the level', (tester) async {
    const moderate = Confidence(ConfidenceLevel.moderate, [
      ConfidenceReason(
        ConfidenceReasonCode.fewSessions,
        sessions: 8,
        weeks: 12,
      ),
      ConfidenceReason(ConfidenceReasonCode.longGap, days: 20),
    ]);
    for (final (locale, why, line) in [
      (
        const Locale('en'),
        'Why?',
        'Moderate confidence: 8 sessions in the last 12 weeks; last trained '
            '20 days ago.',
      ),
      (
        const Locale('it'),
        'Perché?',
        'Affidabilità media: 8 sessioni nelle ultime 12 settimane; ultimo '
            'allenamento 20 giorni fa.',
      ),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        Future.value(_report(CoachStatus.progressing, suggestion: _addWeight)),
        confidence: moderate,
        locale: locale,
      );
      await tester.ensureVisible(find.text(why));
      await tester.tap(find.text(why));
      await tester.pumpAndSettle();
      expect(find.text(line), findsOneWidget);
    }
  });

  testWidgets('tuned by ratings: the card says so and the sheet explains', (
    tester,
  ) async {
    const tuned = CoachSuggestion(
      action: CoachAction.repeat,
      weight: 90,
      weightKg: 90,
      repsMin: 6,
      repsMax: 8,
      secondSetReps: 8,
      reasons: [
        CoachReason(
          CoachReasonCode.feedbackAdjusted,
          sessions: 4,
          reps: 3,
          direction: -1,
        ),
        CoachReason(CoachReasonCode.secondSetShort, reps: 7, target: 8),
      ],
    );
    await _pump(
      tester,
      Future.value(
        _report(CoachStatus.holding, suggestion: tuned, feedbackCount: 4),
      ),
    );
    expect(find.text('Tuned to your ratings'), findsOneWidget);
    // The headline stays the rule that decided the suggestion.
    expect(find.textContaining('set 2 needs 8 reps'), findsOneWidget);

    await tester.ensureVisible(find.text('Why?'));
    await tester.tap(find.text('Why?'));
    await tester.pumpAndSettle();
    expect(find.text('What the coach learned'), findsOneWidget);
    expect(
      find.textContaining('You rated 3 of your last 4 suggestions too hard'),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        '4 ratings of this exercise so far. Weight goes up '
        'more carefully',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a "too hard" last session is the headline', (tester) async {
    const held = CoachSuggestion(
      action: CoachAction.repeat,
      weight: 90,
      weightKg: 90,
      repsMin: 6,
      repsMax: 8,
      reasons: [
        CoachReason(
          CoachReasonCode.lastRating,
          weight: 90,
          reps: 8,
          direction: -1,
        ),
      ],
    );
    await _pump(
      tester,
      Future.value(
        _report(CoachStatus.holding, suggestion: held, feedbackCount: 1),
      ),
    );
    expect(
      find.text(
        'Last time you did 90 kg × 8, the top of your range, but rated it '
        'too hard. The weight stays the same until it feels right.',
      ),
      findsOneWidget,
    );
    expect(find.text('Tuned to your ratings'), findsOneWidget);
  });

  testWidgets('stalled: deload banner with the advice', (tester) async {
    await _pump(
      tester,
      Future.value(
        _report(
          CoachStatus.stalled,
          suggestion: const CoachSuggestion(
            action: CoachAction.repeat,
            weight: 90,
            weightKg: 90,
            repsMin: 8,
            repsMax: 8,
            secondSetReps: 7,
          ),
          deload: const DeloadAdvice(
            weight: 80,
            weightKg: 80,
            reps: 6,
            sessions: 1,
            trigger: CoachReason(CoachReasonCode.stalled, sessions: 5),
          ),
        ),
      ),
    );
    expect(find.text('Stalled'), findsOneWidget);
    expect(find.text('No progress for 5 sessions'), findsOneWidget);
    expect(
      find.textContaining('Deload suggested: 80 kg × 6 for 1 session'),
      findsOneWidget,
    );
    expect(find.text('Set 2: aim for 7+'), findsOneWidget);
  });

  group('the change says what it covers', () {
    for (final (percent, days, locale, text) in [
      (0.031, 10, 'en', '+3% in 10 days'),
      (0.031, 1, 'en', '+3% in 1 day'),
      (0.031, 20, 'en', '+3% in 20 days'),
      (0.031, 21, 'en', '+3% in 3 weeks'),
      (-0.05, 61, 'en', '−5% in 9 weeks'),
      (0.0, 28, 'en', 'Flat over 4 weeks'),
      (0.031, 10, 'it', '+3% in 10 giorni'),
      (0.0, 35, 'it', 'Invariato in 5 settimane'),
    ]) {
      testWidgets('$text ($days days)', (tester) async {
        await _pump(
          tester,
          Future.value(
            _report(
              CoachStatus.progressing,
              suggestion: _addWeight,
              changePercent: percent,
              changeDays: days,
            ),
          ),
          locale: Locale(locale),
        );
        expect(find.textContaining(text, findRichText: true), findsOneWidget);
      });
    }
  });

  testWidgets('a bodyweight lift shows its last top set as added load', (
    tester,
  ) async {
    await _pump(
      tester,
      Future.value(
        _report(
          CoachStatus.progressing,
          suggestion: _addWeight,
          loadType: LoadType.bodyweight,
        ),
      ),
    );
    expect(
      find.textContaining('BW + 90 kg × 8', findRichText: true),
      findsOneWidget,
    );
  });
}
