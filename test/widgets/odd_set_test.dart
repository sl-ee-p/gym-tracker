// "Is that right?" before a set far over everything logged of the lift is
// saved: from the set form and from the set editor (plan 13, A7).

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/dialogs/edit_set_dialog.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/models/user_profile.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/utils/weight_format.dart';
import 'package:gym_app/widgets/set_input_form.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _Workouts extends WorkoutProvider {
  ({double? weight, int? reps}) most = (weight: 100, reps: 10);
  bool fails = false;
  final except = <int?>[];

  @override
  Future<({double? weight, int? reps})> mostLoggedOf(
    int exerciseId, {
    int? except,
  }) async {
    this.except.add(except);
    if (fails) throw StateError('no database');
    return most;
  }
}

void main() {
  final bench = Exercise(id: 1, name: 'Bench Press', categoryId: 1);
  late _Workouts workouts;
  late List<(double?, int?)> logged;
  late AppLocalizations l10n;

  setUp(() {
    workouts = _Workouts();
    logged = [];
  });
  tearDown(AppLocale.reset);

  Future<void> pump(
    WidgetTester tester,
    Widget Function(BuildContext context) body, {
    String unit = 'kg',
    String language = 'en',
  }) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    l10n = lookupAppLocalizations(Locale(language));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<UserProvider>(
            create: (_) => UserProvider()
              ..setProfileForTesting(
                UserProfile(
                  name: 'Sam',
                  createdDate: DateTime(2026),
                  weightUnit: unit,
                ),
              ),
          ),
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
          home: Scaffold(body: Builder(builder: body)),
        ),
      ),
    );
  }

  Future<void> form(
    WidgetTester tester, {
    Exercise? lift,
    String unit = 'kg',
    String language = 'en',
  }) => pump(
    tester,
    (_) => SetInputForm(
      exercise: lift ?? bench,
      onSetAdded: (weight, reps, _, _, _, _, _, _) => logged.add((weight, reps)),
    ),
    unit: unit,
    language: language,
  );

  Future<void> submit(WidgetTester tester, String weight, String reps) async {
    await tester.enterText(find.byType(TextFormField).at(0), weight);
    await tester.enterText(find.byType(TextFormField).at(1), reps);
    await tester.tap(find.widgetWithText(FilledButton, l10n.setAdd));
    await tester.pumpAndSettle();
  }

  String text(WidgetTester tester, int field) => tester
      .widget<EditableText>(find.byType(EditableText).at(field))
      .controller
      .text;

  testWidgets('a set like the others is saved without a word', (tester) async {
    await form(tester);
    await submit(tester, '105', '12');
    expect(find.byType(AlertDialog), findsNothing);
    expect(logged, [(105.0, 12)]);
  });

  testWidgets('a slip can be corrected: nothing is saved, nothing is lost', (
    tester,
  ) async {
    await form(tester);
    await submit(tester, '1000', '8');
    expect(find.text('Is that right?'), findsOneWidget);
    expect(find.text('1000 kg'), findsOneWidget);
    expect(
      find.text('The most on this exercise so far: 100 kg'),
      findsOneWidget,
    );
    // Only the number in doubt.
    expect(find.text('8 reps'), findsNothing);
    expect(logged, isEmpty);

    await tester.tap(find.text('Correct it'));
    await tester.pumpAndSettle();
    expect(logged, isEmpty);
    expect((text(tester, 0), text(tester, 1)), ('1000', '8'));
    await submit(tester, '100', '8');
    expect(logged, [(100.0, 8)]);
  });

  testWidgets('a yes saves it, asked once; Back does not', (tester) async {
    await form(tester, language: 'it');
    await submit(tester, '60', '88');
    expect(find.text('88 rip.'), findsOneWidget);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pop();
    await tester.pumpAndSettle();
    expect(logged, isEmpty);

    await tester.tap(find.widgetWithText(FilledButton, l10n.setAdd));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();
    expect(logged, [(60.0, 88)]);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('over 500 kg on a lift never done, in pounds', (tester) async {
    workouts.most = (weight: null, reps: null);
    await form(tester, unit: 'lbs');
    await submit(tester, '1100', '5');
    expect(find.byType(AlertDialog), findsNothing, reason: 'under 500 kg');
    await submit(tester, '2250', '5');
    expect(find.text('2250 lbs'), findsOneWidget);
    expect(find.textContaining('The most on'), findsNothing);
  });

  testWidgets('an assisted lift says it its own way', (tester) async {
    workouts.most = (weight: 25, reps: 10);
    await form(tester, lift: bench.copyWith(loadType: LoadType.assisted));
    await submit(tester, '250', '8');
    expect(find.text('BW − 250 kg'), findsOneWidget);
    expect(find.textContaining('BW − 25 kg'), findsOneWidget);
  });

  testWidgets('a history that can’t be read keeps no set from being saved', (
    tester,
  ) async {
    workouts.fails = true;
    await form(tester);
    await submit(tester, '1000', '8');
    expect(logged, [(1000.0, 8)]);
  });

  group('the set editor', () {
    ExerciseSet set(double weight) => ExerciseSet(
      id: 5,
      workoutSessionId: 1,
      exerciseId: 1,
      setNumber: 1,
      weight: weight,
      reps: 5,
      timestamp: DateTime(2026, 12, 30, 18),
    );
    ExerciseSet? edited;

    Future<void> edit(
      WidgetTester tester,
      ExerciseSet set, {
      String? weight,
      String? reps,
      String unit = 'kg',
    }) async {
      edited = null;
      await pump(
        tester,
        (context) => TextButton(
          onPressed: () async => edited = await showEditSetDialog(
            context,
            exercise: bench,
            set: set,
            among: [set],
          ),
          child: const Text('open'),
        ),
        unit: unit,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      if (weight != null) await tester.enterText(fields.at(0), weight);
      if (reps != null) await tester.enterText(fields.at(1), reps);
      await tester.ensureVisible(find.text(l10n.commonSave));
      await tester.tap(find.text(l10n.commonSave));
      await tester.pumpAndSettle();
    }

    testWidgets('asks too, measured without the set itself', (tester) async {
      await edit(tester, set(100), weight: '1000');
      expect(find.text('Is that right?'), findsOneWidget);
      expect(workouts.except, [5]);
      expect(edited, isNull);
      await tester.tap(find.text('Correct it'));
      await tester.pumpAndSettle();
      expect(edited, isNull);
      await tester.enterText(find.byType(TextFormField).at(0), '110');
      await tester.tap(find.text(l10n.commonSave));
      await tester.pumpAndSettle();
      expect(edited!.weight, 110);
    });

    testWidgets('asks nothing about what was there before', (tester) async {
      // Logged by mistake, or before the app asked: only the reps change.
      await edit(tester, set(1000 / lbsPerKg * 10), reps: '6', unit: 'lbs');
      expect(find.text('Is that right?'), findsNothing);
      expect(edited!.reps, 6);
    });
  });
}
