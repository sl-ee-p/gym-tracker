// A warm-up row used a rounded border with a different left side, which
// Flutter refuses to paint (an assertion in debug, a blank row).

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/widgets/exercise_sets_card.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('a warm-up row paints next to a working set', (tester) async {
    final t = DateTime(2026, 12, 12, 18);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => UserProvider(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExerciseSetsCard(
                exercise: Exercise(id: 1, name: 'Chest Press', categoryId: 1),
                sets: [
                  ExerciseSet(
                    id: 1,
                    workoutSessionId: 1,
                    exerciseId: 1,
                    setNumber: 1,
                    weight: 40,
                    reps: 10,
                    timestamp: t,
                    isWarmup: true,
                  ),
                  ExerciseSet(
                    id: 2,
                    workoutSessionId: 1,
                    exerciseId: 1,
                    setNumber: 2,
                    weight: 95,
                    reps: 8,
                    timestamp: t,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('40'), findsWidgets);
    expect(find.textContaining('95'), findsWidgets);
  });

  // P1-M7: an assisted or bodyweight set reads as the load, like History
  // and Details' totals ("BW − 25 kg"), not as a plain weight.
  testWidgets('assisted and bodyweight sets show the load', (tester) async {
    final en = lookupAppLocalizations(const Locale('en'));
    final t = DateTime(2026, 12, 16, 9);
    ExerciseSet set(int id, double kg) => ExerciseSet(
      id: id,
      workoutSessionId: 1,
      exerciseId: id,
      setNumber: 1,
      weight: kg,
      reps: 8,
      timestamp: t,
    );
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => UserProvider(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  ExerciseSetsCard(
                    exercise: Exercise(
                      id: 1,
                      name: 'Dips',
                      categoryId: 1,
                      loadType: LoadType.assisted,
                    ),
                    sets: [set(1, 25)],
                  ),
                  ExerciseSetsCard(
                    exercise: Exercise(
                      id: 2,
                      name: 'Pull-ups',
                      categoryId: 1,
                      loadType: LoadType.bodyweight,
                    ),
                    sets: [set(2, 0.1)],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text(en.coachLoadAssisted('25 kg')), findsOneWidget);
    expect(find.text(en.coachLoadBody), findsOneWidget);
  });

  testWidgets('a template exercise counts working sets against the plan', (
    tester,
  ) async {
    final t = DateTime(2026, 12, 12, 18);
    ExerciseSet set(int id, {bool warmup = false}) => ExerciseSet(
      id: id,
      workoutSessionId: 1,
      exerciseId: 1,
      setNumber: id,
      weight: 60,
      reps: 8,
      timestamp: t,
      isWarmup: warmup,
    );
    Future<void> pump(List<ExerciseSet> sets, int? planned) =>
        tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => UserProvider(),
            child: MaterialApp(
              locale: const Locale('it'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: ExerciseSetsCard(
                    exercise: Exercise(
                      id: 1,
                      name: 'Lat Machine',
                      categoryId: 1,
                    ),
                    sets: sets,
                    isActiveWorkout: true,
                    plannedSets: planned,
                  ),
                ),
              ),
            ),
          ),
        );
    final it = lookupAppLocalizations(const Locale('it'));

    await pump(const [], 3);
    expect(find.text(it.setsPlannedProgress(0, 3)), findsOneWidget);

    await pump([set(1, warmup: true), set(2), set(3)], 3);
    expect(find.text('2 di 3 serie'), findsOneWidget);

    await pump([set(1), set(2)], null);
    expect(find.text(it.workoutSetCount(2)), findsOneWidget);
  });
}
