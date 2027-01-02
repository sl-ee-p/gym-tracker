// Plan 15 on screen: the chip that makes a set complete the last one, its row
// under that set, and the two as one in "last time".

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/feature_settings.dart';
import 'package:gym_app/models/user_profile.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/exercise_sets_card.dart';
import 'package:gym_app/widgets/last_session_line.dart';
import 'package:gym_app/widgets/set_input_form.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../helpers/tappable.dart';

class _Workouts extends WorkoutProvider {
  @override
  Future<({double? weight, int? reps})> mostLoggedOf(
    int exerciseId, {
    int? except,
  }) async => (weight: 100.0, reps: 20);
}

ExerciseSet _set(
  int number,
  double weight,
  int? reps, {
  bool part = false,
  bool warmup = false,
}) => ExerciseSet(
  id: number,
  workoutSessionId: 1,
  exerciseId: 1,
  setNumber: number,
  weight: weight,
  reps: reps,
  timestamp: DateTime(2026),
  continuesSet: part,
  isWarmup: warmup,
);

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final it = lookupAppLocalizations(const Locale('it'));
  final bench = Exercise(id: 1, name: 'Bench Press', categoryId: 1);
  tearDown(AppLocale.reset);

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    String language = 'en',
    FeatureSettings settings = const FeatureSettings(),
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        key: UniqueKey(),
        providers: [
          ChangeNotifierProvider(
            create: (_) => UserProvider()
              ..setProfileForTesting(
                UserProfile(name: 'Sam', createdDate: DateTime(2026)),
                settings: settings,
              ),
          ),
          ChangeNotifierProvider<WorkoutProvider>(create: (_) => _Workouts()),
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
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('the chip', () {
    late List<({bool warmup, bool part})> logged;
    setUp(() => logged = []);

    Widget form({ExerciseSet? last}) => SetInputForm(
      exercise: bench,
      lastSet: last,
      suggestionBuilder: (fill) =>
          TextButton(onPressed: () => fill(100, 6), child: const Text('Use')),
      onSetAdded: (_, _, _, _, warmup, _, _, part) =>
          logged.add((warmup: warmup, part: part)),
    );
    Finder chip(AppLocalizations l10n) =>
        find.widgetWithText(FilterChip, l10n.setContinues);

    Future<void> add(WidgetTester tester) async {
      await tester.enterText(find.byType(TextFormField).at(0), '80');
      await tester.enterText(find.byType(TextFormField).at(1), '3');
      await tester.tap(find.widgetWithText(FilledButton, en.setAdd));
      await tester.pumpAndSettle();
    }

    testWidgets('once there is a set to complete; for one set only', (
      tester,
    ) async {
      await show(tester, form());
      expect(chip(en), findsNothing);

      await show(tester, form(last: _set(1, 100, 3)));
      await tester.tap(chip(en));
      await add(tester);
      await add(tester);
      expect(logged, [
        (warmup: false, part: true),
        (warmup: false, part: false),
      ]);
    });

    testWidgets('a set is that or a warm-up', (tester) async {
      await show(tester, form(last: _set(1, 100, 3)));
      final warmup = find.widgetWithText(FilterChip, en.setWarmup);
      await tester.tap(chip(en));
      await tester.tap(warmup);
      await tester.pump();
      await add(tester);
      await tester.tap(warmup);
      await tester.tap(chip(en));
      await tester.pump();
      await add(tester);
      expect(logged, [
        (warmup: true, part: false),
        (warmup: false, part: true),
      ]);
    });

    testWidgets('Clear takes it off', (tester) async {
      await show(tester, form(last: _set(1, 100, 3)));
      await tester.tap(chip(en));
      await tester.tap(find.text(en.commonClear));
      await tester.pump();
      await add(tester);
      expect(logged.single.part, isFalse);
    });

    testWidgets('the coach’s target is a whole set', (tester) async {
      await show(tester, form(last: _set(1, 100, 3)));
      await tester.tap(chip(en));
      await tester.tap(find.text('Use'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, en.setAdd));
      await tester.pumpAndSettle();
      expect(logged.single.part, isFalse);
    });

    testWidgets('has a switch of its own', (tester) async {
      await show(
        tester,
        form(last: _set(1, 100, 3)),
        settings: const FeatureSettings().withValue(
          WorkoutSettings.continuesSet,
          false,
        ),
      );
      expect(chip(en), findsNothing);
    });

    testWidgets('Italian', (tester) async {
      final handle = tester.ensureSemantics();
      await show(tester, form(last: _set(1, 100, 3)), language: 'it');
      expect(chip(it), findsOneWidget);
      expectButtonsArePressable(tester);
      handle.dispose();
    });
  });

  group('the rows', () {
    final sets = [
      _set(1, 60, 8, warmup: true),
      _set(2, 100, 3),
      _set(3, 80, 3, part: true),
      _set(4, 60, 4, part: true),
      _set(5, 90, 6),
    ];
    Widget card({
      List<ExerciseSet>? of,
      int? planned,
      void Function(ExerciseSet)? onDelete,
    }) => ExerciseSetsCard(
      exercise: bench,
      sets: of ?? sets,
      isActiveWorkout: true,
      plannedSets: planned,
      onDeleteSet: onDelete,
    );

    testWidgets('a “+” and the reps so far; the numbers go on', (tester) async {
      await show(tester, card());
      expect(find.text('W'), findsOneWidget);
      expect(find.text('+'), findsNWidgets(2));
      expect(find.text(en.setPartOfReps(2, 6)), findsOneWidget);
      expect(find.text(en.setPartOfReps(2, 10)), findsOneWidget);
      // The 90 kg: stored as the fifth.
      final row = find.ancestor(
        of: find.text('90 kg'),
        matching: find.byType(Row),
      );
      expect(
        find.descendant(of: row.first, matching: find.text('3')),
        findsOneWidget,
      );
      // The warm-up is in this count, as it was.
      expect(find.text(en.workoutSetCount(3)), findsOneWidget);
    });

    testWidgets('planned sets count it once', (tester) async {
      await show(tester, card(planned: 4));
      expect(find.text(en.setsPlannedProgress(2, 4)), findsOneWidget);
    });

    testWidgets('without reps it only says what it completes', (tester) async {
      await show(
        tester,
        card(of: [_set(1, 100, null), _set(2, 80, null, part: true)]),
      );
      expect(find.text(en.setPartOf(1)), findsOneWidget);
    });

    testWidgets('deleting one asks about it, not about its set', (
      tester,
    ) async {
      final deleted = <int?>[];
      await show(tester, card(onDelete: (set) => deleted.add(set.id)));
      await tester.tap(find.byTooltip(en.setsSetOptions).at(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text(en.commonDelete));
      await tester.pumpAndSettle();
      expect(find.text(en.setsDeletePartBody(2)), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, en.commonDelete));
      await tester.pumpAndSettle();
      expect(deleted, [3]);
    });

    testWidgets('Italian fits a 360 dp phone', (tester) async {
      await show(tester, card(), language: 'it');
      expect(find.text(it.setPartOfReps(2, 10)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('last time', () {
    final sessions = [
      (
        date: DateTime(2026, 12, 30),
        sets: [_set(1, 100, 3), _set(2, 80, 3, part: true), _set(3, 90, 6)],
      ),
    ];

    testWidgets('the two are one, and a tap takes the first', (tester) async {
      final used = <int?>[];
      await show(
        tester,
        LastSessionLine(
          exercise: bench,
          sessions: sessions,
          nextSet: 2,
          onUse: (set) => used.add(set.id),
        ),
      );
      final chips = tester.widgetList<ActionChip>(find.byType(ActionChip));
      expect(chips, hasLength(2));
      // The next set stands out: the 90 kg, not the 80.
      expect(chips.first.backgroundColor, isNull);
      expect(chips.last.backgroundColor, isNotNull);
      await tester.tap(find.text('100 kg × 3 + 80 kg × 3'));
      expect(used, [1]);

      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      expect(find.text('100 kg × 3 + 80 kg × 3'), findsNWidgets(2));
    });

    testWidgets('on one line too', (tester) async {
      await show(
        tester,
        LastSessionLine(
          exercise: bench,
          sessions: sessions,
          nextSet: 1,
          onUse: (_) {},
        ),
        settings: const FeatureSettings().withValue(
          WorkoutSettings.lastTime,
          LastTimeView.line,
        ),
      );
      expect(find.text('100 kg × 3 + 80 kg × 3'), findsOneWidget);
    });
  });
}
