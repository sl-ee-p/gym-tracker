// Plan 2 S3: Delete on an exercise with sets archives it, saying how many
// sets stay; the Archived filter lists it and Unarchive brings it back.
// Real SQLite, Italian on a 360 dp phone.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/screens/exercises_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  late int benchId;
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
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

    await tester.tap(find.text(it.exercisesFilterArchived));
    await tester.pumpAndSettle();
    expect(find.text('Panca piana'), findsOneWidget);

    await tester.tap(find.byTooltip(it.exercisesOptions));
    await tester.pumpAndSettle();
    expect(find.text(it.commonDelete), findsNothing);
    await tester.tap(find.text(it.exercisesUnarchive));
    await settle(tester, () => exercises.archivedExercises.isEmpty);
    expect(find.text(it.exercisesNoneArchived), findsOneWidget);
    final row = await tester.runAsync(
        () => ExerciseRepository().getExerciseById(benchId));
    expect(row!.isArchived, isFalse);
  });
}
