// Plan 5 B1: the "looks like a bodyweight lift" card and the exercise
// form's load type selector. Real SQLite, Italian on a 360 dp phone.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/screens/exercise_form_screen.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/body/body_assets.dart';
import 'package:gym_app/widgets/bodyweight_hint_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late int pullUpsId;
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_bw_hint');
    db = await DatabaseHelper()
        .openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db'));
    DatabaseHelper.setDatabaseForTesting(db);
    final category = (await db.query('exercise_categories')).first['id'] as int;
    pullUpsId = await ExerciseRepository()
        .insertExercise(Exercise(name: 'Trazioni', categoryId: category));
    final workoutId = await db.insert('workout_sessions', {
      'date': DateTime(2026, 12, 1, 18).toIso8601String(),
      'isCompleted': 1,
    });
    for (var i = 1; i <= 3; i++) {
      await db.insert('exercise_sets', {
        'workoutSessionId': workoutId,
        'exerciseId': pullUpsId,
        'setNumber': i,
        'weight': 0.1,
        'reps': 8,
        'timestamp': DateTime(2026, 12, 1, 18, i).toIso8601String(),
      });
    }
  });

  tearDown(() async {
    BodyAssets.reset();
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<ExerciseProvider> pumpCard(
    WidgetTester tester, [
    List<SingleChildWidget> others = const [],
  ]) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final exercises = ExerciseProvider();
    await tester.runAsync(exercises.initialize);
    await tester.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider.value(value: exercises), ...others],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('it'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Consumer<ExerciseProvider>(
            builder: (context, provider, _) {
              final exercise = provider.getExerciseById(pullUpsId)!;
              return ListView(children: [
                BodyweightHintCard(
                  key: ValueKey(exercise.loadType),
                  exercise: exercise,
                ),
              ]);
            },
          ),
        ),
      ),
    ));
    return exercises;
  }

  final card = find.byKey(const ValueKey('bodyweightHintCard'));

  testWidgets('mark as bodyweight, keeping the logged weights',
      (tester) async {
    final exercises = await pumpCard(tester);
    await settle(tester, () => card.evaluate().isNotEmpty);
    expect(find.text(it.bodyweightHintTitle), findsOneWidget);
    expect(find.text(it.bodyweightHintBody(3)), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('bodyweightMark')));
    await tester.pumpAndSettle();
    expect(find.text(it.bodyweightHintDialogTitle('Trazioni')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bodyweightKeepWeights')));
    await settle(tester, () =>
        exercises.getExerciseById(pullUpsId)!.loadType == LoadType.bodyweight);

    expect(card, findsNothing);
    expect(find.text(it.bodyweightHintDone(0)), findsOneWidget);
    expect((await tester.runAsync(() => db.query('exercise_sets')))!
        .map((s) => s['weight']), everyElement(0.1));
  });

  testWidgets('the records change with it, and the app hears of them',
      (tester) async {
    // 0.2 kg was a record over 0.1; at body weight they are the same load.
    await tester.runAsync(() => db.update(
        'exercise_sets', {'weight': 0.2, 'reps': 7, 'isPersonalRecord': 1},
        where: 'setNumber = 2'));
    final workouts = WorkoutProvider(), progress = ProgressProvider();
    await tester.runAsync(workouts.initialize);
    final before = workouts.historyVersion;
    final exercises = await pumpCard(tester, [
      ChangeNotifierProvider.value(value: workouts),
      ChangeNotifierProvider.value(value: progress),
    ]);
    await settle(tester, () => card.evaluate().isNotEmpty);
    await tester.tap(find.byKey(const ValueKey('bodyweightMark')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bodyweightKeepWeights')));
    await settle(tester, () => workouts.historyVersion > before);
    expect(exercises.getExerciseById(pullUpsId)!.loadType,
        LoadType.bodyweight);
    final sets = (await tester.runAsync(
        () => db.query('exercise_sets', orderBy: 'setNumber')))!;
    expect([for (final s in sets) s['isPersonalRecord']], [0, 0, 0]);
    expect(workouts.historyVersion, greaterThan(before));
  });

  testWidgets('Not now hides the card for good', (tester) async {
    await pumpCard(tester);
    await settle(tester, () => card.evaluate().isNotEmpty);
    await tester.tap(find.text(it.bodyweightHintNotNow));
    await settle(tester, () => card.evaluate().isEmpty);
    expect(card, findsNothing);
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    expect(prefs.getStringList(BodyweightHintCard.dismissedKey),
        ['$pullUpsId']);

    // A fresh card for the same exercise stays hidden.
    await tester.pumpWidget(const SizedBox());
    await pumpCard(tester);
    await settle(tester, () => false);
    expect(card, findsNothing);
  });

  testWidgets('the exercise form saves the chosen load type',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final exercises = ExerciseProvider();
    await tester.runAsync(exercises.initialize);
    final user = UserProvider();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: exercises),
        ChangeNotifierProvider.value(value: user),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('it'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ExerciseFormScreen(
          exercise: exercises.getExerciseById(pullUpsId),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final selector = find.byKey(const ValueKey('loadTypeSelector'));
    await tester.ensureVisible(selector);
    await tester.pumpAndSettle();
    expect(find.text(it.loadTypeExternalBody), findsOneWidget);
    await tester.tap(find.text(it.loadTypeAssisted));
    await tester.pumpAndSettle();
    expect(find.text(it.loadTypeAssistedBody), findsOneWidget);
    expect(tester.takeException(), isNull);

    final save = find.text(it.exerciseFormSaveChanges);
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await settle(tester, () =>
        exercises.getExerciseById(pullUpsId)!.loadType == LoadType.assisted);
    expect(exercises.getExerciseById(pullUpsId)!.loadType, LoadType.assisted);
  });
}
