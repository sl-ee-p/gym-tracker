// The last session above the set fields (roadmap P4-M2).

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/l10n_format.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/last_session_line.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _User extends UserProvider {
  _User(this.weightUnit);

  @override
  final String weightUnit;
}

class _Workouts extends WorkoutProvider {
  List<PastSession> sessions = const [];
  bool fails = false;
  int reads = 0;
  int version = 0;
  DateTime? start;

  @override
  int get historyVersion => version;

  @override
  DateTime? get backfillStart => start;

  @override
  Future<List<PastSession>> lastSessions(int exerciseId) async {
    reads++;
    if (fails) throw StateError('no database');
    return sessions;
  }

  void changed({bool history = true}) {
    if (history) version++;
    notifyListeners();
  }
}

ExerciseSet _set(
  double? weight,
  int? reps, {
  double? rpe,
  int? partials,
  Duration? duration,
}) => ExerciseSet(
  workoutSessionId: 1,
  exerciseId: 1,
  setNumber: 1,
  weight: weight,
  reps: reps,
  rpe: rpe,
  partialReps: partials,
  duration: duration,
  timestamp: DateTime(2026),
);

DateTime _daysAgo(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - days, 18);
}

void main() {
  late _Workouts workouts;

  setUp(() => workouts = _Workouts());
  tearDown(AppLocale.reset);

  Future<void> show(
    WidgetTester tester, {
    Exercise? exercise,
    int nextSet = 1,
    String unit = 'kg',
    String language = 'en',
  }) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<UserProvider>(create: (_) => _User(unit)),
          ChangeNotifierProvider<WorkoutProvider>.value(value: workouts),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            AppLocale.update(Localizations.localeOf(context));
            return child!;
          },
          home: Scaffold(
            body: LastSessionLine(
              exercise:
                  exercise ?? Exercise(id: 1, name: 'Bench', categoryId: 1),
              nextSet: nextSet,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  FontWeight? weightOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.fontWeight;

  testWidgets('says when, and the set to match stands out', (tester) async {
    workouts.sessions = [
      (date: _daysAgo(3), sets: [_set(60, 8), _set(57.5, 7, partials: 2)]),
    ];
    await show(tester, nextSet: 2);
    expect(find.text('Last time · 3 days ago'), findsOneWidget);
    expect(weightOf(tester, '60 kg × 8'), FontWeight.w400);
    expect(weightOf(tester, '57.5 kg × 7 +2'), FontWeight.w700);
  });

  testWidgets('today and yesterday have their words, in Italian too', (
    tester,
  ) async {
    workouts.sessions = [
      (date: _daysAgo(1), sets: [_set(57.5, 7)]),
    ];
    await show(tester, language: 'it');
    expect(find.text('Ultima volta · ieri'), findsOneWidget);
    expect(find.text('57,5 kg × 7'), findsOneWidget);

    workouts
      ..sessions = [
        (date: _daysAgo(0), sets: [_set(60, 7)]),
      ]
      ..changed();
    await tester.pumpAndSettle();
    expect(find.text('Ultima volta · oggi'), findsOneWidget);
  });

  testWidgets('pounds, bodyweight, assisted, reps alone, timed', (
    tester,
  ) async {
    Future<void> expectText(
      Exercise exercise,
      ExerciseSet set,
      String text, {
      String unit = 'kg',
    }) async {
      workouts.sessions = [
        (date: _daysAgo(2), sets: [set]),
      ];
      await tester.pumpWidget(const SizedBox());
      await show(tester, exercise: exercise, unit: unit);
      expect(find.text(text), findsOneWidget, reason: text);
    }

    Exercise lift({
      LoadType load = LoadType.external,
      bool weight = true,
      bool reps = true,
      bool time = false,
    }) => Exercise(
      id: 1,
      name: 'Lift',
      categoryId: 1,
      loadType: load,
      isWeightBased: weight,
      isRepsBased: reps,
      isTimeBased: time,
    );
    await expectText(lift(), _set(45.359237, 5), '100 lbs × 5', unit: 'lbs');
    final body = lift(load: LoadType.bodyweight);
    await expectText(body, _set(10, 6), 'BW + 10 kg × 6');
    await expectText(body, _set(0, 12), 'BW × 12');
    await expectText(
      lift(load: LoadType.assisted),
      _set(25, 8),
      'BW − 25 kg × 8',
    );
    await expectText(lift(weight: false), _set(null, 20), '20 reps');
    await expectText(
      lift(weight: false, reps: false, time: true),
      _set(null, null, duration: const Duration(seconds: 75)),
      '1:15',
    );
    await expectText(
      lift(reps: false, time: true),
      _set(20, null, duration: const Duration(seconds: 45)),
      '20 kg, 0:45',
    );
  });

  testWidgets('never done, or not readable: nothing', (tester) async {
    await show(tester);
    expect(find.byType(InkWell), findsNothing);
    workouts
      ..fails = true
      ..changed();
    await tester.pump();
    expect(find.byType(InkWell), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap shows the last three, with the effort', (tester) async {
    workouts.sessions = [
      (date: _daysAgo(3), sets: [_set(60, 8, rpe: 9.5)]),
      (date: _daysAgo(6), sets: [_set(55, 8)]),
      (date: _daysAgo(9), sets: [_set(50, 8)]),
    ];
    await show(
      tester,
      exercise: Exercise(
        id: 1,
        name: 'One-arm Row',
        categoryId: 1,
        repsBothSides: true,
      ),
    );
    expect(find.text('One-arm Row'), findsNothing);
    await tester.tap(find.byType(LastSessionLine));
    await tester.pumpAndSettle();
    expect(find.text('One-arm Row'), findsOneWidget);
    expect(find.text('Reps count both sides'), findsOneWidget);
    expect(find.text('60 kg × 8 @9.5'), findsOneWidget);
    expect(find.text('55 kg × 8'), findsOneWidget);
    expect(find.text(L10nFormat.dayMonthYear(_daysAgo(9))), findsOneWidget);
  });

  testWidgets('read once, and again only when a finished workout changed', (
    tester,
  ) async {
    workouts.sessions = [
      (date: _daysAgo(3), sets: [_set(60, 8)]),
    ];
    await show(tester);
    // A set logged today.
    workouts.changed(history: false);
    await tester.pump();
    expect(workouts.reads, 1);

    workouts
      ..sessions = [
        (date: _daysAgo(3), sets: [_set(62.5, 8)]),
      ]
      ..changed();
    await tester.pumpAndSettle();
    expect(workouts.reads, 2);
    expect(find.text('62.5 kg × 8'), findsOneWidget);
  });

  testWidgets('a workout logged after the fact gets the date', (tester) async {
    workouts
      ..start = DateTime(2026, 11, 20)
      ..sessions = [
        (date: DateTime(2026, 11, 17, 18), sets: [_set(60, 8)]),
      ];
    await show(tester);
    expect(find.text('Last time · 17 Nov 2026'), findsOneWidget);
  });

  testWidgets('five sets wrap on a narrow phone, a finger can hit it', (
    tester,
  ) async {
    workouts.sessions = [
      (
        date: _daysAgo(142),
        sets: [for (var i = 0; i < 5; i++) _set(102.5, 12)],
      ),
    ];
    await show(tester, language: 'it');
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(InkWell)).height,
      greaterThanOrEqualTo(48),
    );
    workouts
      ..sessions = [
        (date: _daysAgo(2), sets: [_set(60, 8)]),
      ]
      ..changed();
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(InkWell)).height,
      greaterThanOrEqualTo(48),
    );
  });
}
