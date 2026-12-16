// Plan 2 S3: Delete on an exercise with sets archives it, saying how many
// sets stay; the Archived filter lists it and Unarchive brings it back.
// Real SQLite, Italian on a 360 dp phone.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/exercises_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late int benchId;
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_archive_screen');
    db = await DatabaseHelper()
        .openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db'));
    DatabaseHelper.setDatabaseForTesting(db);
    // Only this exercise, so it is the first row on screen.
    await db.delete('exercises');
    final category = (await db.query('exercise_categories')).first['id'] as int;
    benchId = await ExerciseRepository()
        .insertExercise(Exercise(name: 'Panca piana', categoryId: category));
    final workoutId = await db.insert('workout_sessions', {
      'date': DateTime(2026, 12, 1, 18).toIso8601String(),
      'isCompleted': 1,
    });
    for (var i = 1; i <= 214; i++) {
      await db.insert('exercise_sets', {
        'workoutSessionId': workoutId,
        'exerciseId': benchId,
        'setNumber': i,
        'weight': 80.0,
        'reps': 8,
        'timestamp': DateTime(2026, 12, 1, 18).toIso8601String(),
      });
    }
  });

  tearDown(() async {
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

  testWidgets('archive, find under Archived, unarchive', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final exercises = ExerciseProvider();
    await tester.runAsync(exercises.initialize);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: exercises,
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('it'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ExercisesScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(it.exercisesOptions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(it.commonDelete));
    await settle(tester,
        () => find.text(it.exercisesArchiveBody(214)).evaluate().isNotEmpty);
    expect(find.text(it.exercisesArchiveTitle('Panca piana')), findsOneWidget);
    expect(find.text(it.exercisesArchiveBody(214)), findsOneWidget);

    await tester.tap(find.text(it.exercisesArchive));
    await settle(tester, () => exercises.archivedExercises.isNotEmpty);
    expect(find.text(it.exercisesArchived('Panca piana')), findsOneWidget);
    expect(find.text(it.exercisesNoneYet), findsOneWidget);
    // P1-M7: the Undo SnackBar closes by itself. With an action and no
    // `persist: false`, Flutter keeps it up until it is dismissed.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text(it.exercisesArchived('Panca piana')), findsNothing);

    await tester.tap(find.text(it.exercisesFilterArchived));
    await tester.pumpAndSettle();
    expect(find.text('Panca piana'), findsOneWidget);

    await tester.tap(find.byTooltip(it.exercisesOptions));
    await tester.pumpAndSettle();
    expect(find.text(it.commonDelete), findsNothing);
    await tester.tap(find.text(it.exercisesUnarchive));
    await settle(tester, () => exercises.archivedExercises.isEmpty);
    expect(find.text(it.exercisesNoneArchived), findsOneWidget);
    // P1-M7: "All" leaves the Archived view (it used to count as selected
    // there already, so a tap only deselected it).
    await tester.tap(find.text(it.exercisesFilterAll));
    await tester.pumpAndSettle();
    expect(exercises.showArchived, isFalse);
    expect(find.text('Panca piana'), findsOneWidget);
    final row = await tester.runAsync(
        () => ExerciseRepository().getExerciseById(benchId));
    expect(row!.isArchived, isFalse);
  });

  testWidgets('merge into another exercise', (tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final category = (await tester.runAsync(
        () => db.query('exercise_categories')))!.first['id'] as int;
    await tester.runAsync(() => ExerciseRepository().insertExercise(
        Exercise(name: 'Zz panca duplicata', categoryId: category)));
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final workouts = WorkoutProvider();
    final progress = ProgressProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await Future.wait([
        exercises.initialize(),
        workouts.initialize(),
        progress.initialize(savedDateRange: user.progressDateRange),
      ]);
    });
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: user),
        ChangeNotifierProvider.value(value: exercises),
        ChangeNotifierProvider.value(value: workouts),
        ChangeNotifierProvider.value(value: progress),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('it'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const ExercisesScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    // Merge "Panca piana" (214 sets, first row) into the duplicate.
    await tester.tap(find.byTooltip(it.exercisesOptions).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(it.exercisesMergeInto));
    await tester.pumpAndSettle();
    expect(find.text(it.exercisesMergeIntoTitle('Panca piana')), findsOneWidget);
    await tester.tap(find.text('Zz panca duplicata').last);
    await settle(tester, () => find.text(it.exercisesMerge).evaluate().isNotEmpty);
    expect(
      find.text(it.exercisesMergeConfirmTitle('Panca piana', 'Zz panca duplicata')),
      findsOneWidget,
    );
    expect(find.textContaining(it.exercisesMergeMoves(214)), findsOneWidget);

    await tester.tap(find.text(it.exercisesMerge));
    await settle(tester, () => exercises.getExerciseById(benchId) == null);
    await settle(tester,
        () => find.text(it.exercisesMerged('Panca piana', 'Zz panca duplicata'))
            .evaluate().isNotEmpty);
    expect(find.text('Panca piana'), findsNothing);
    final moved = await tester.runAsync(() => db.rawQuery(
        'SELECT COUNT(*) AS n FROM exercise_sets WHERE exerciseId != ?',
        [benchId]));
    expect(moved!.single['n'], 214);
  });
}
