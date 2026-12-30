// Plan 3 H4: History in Italian: month headers with counts, a search by a
// translated muscle group, and the records filter. Real SQLite, 360 dp.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/workout_history_screen.dart';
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
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_history_screen');
    db = await DatabaseHelper()
        .openDatabaseAt(p.join(tempDir.path, 'gym_tracker.db'));
    DatabaseHelper.setDatabaseForTesting(db);
    final category = (await db.query('exercise_categories')).first['id'] as int;
    final repo = ExerciseRepository();
    final press = await repo.insertExercise(Exercise(
        name: 'Zz Chest Press', categoryId: category, muscleGroups: ['Chest']));
    final row = await repo.insertExercise(Exercise(
        name: 'Zz Low Row', categoryId: category, muscleGroups: ['Back']));
    Future<void> workout(DateTime date, int exercise, {bool record = false}) async {
      final id = await db.insert('workout_sessions', {
        'date': date.toIso8601String(),
        'name': exercise == press ? 'Spinta' : 'Tirata',
        // P1-M7: with a duration the stats row overflowed at 360 dp.
        'duration': 3,
        'isCompleted': 1,
      });
      await db.insert('exercise_sets', {
        'workoutSessionId': id,
        'exerciseId': exercise,
        'setNumber': 1,
        'weight': 50.0,
        'reps': 8,
        'isPersonalRecord': record ? 1 : 0,
        'timestamp': date.toIso8601String(),
      });
    }

    await workout(DateTime(2026, 12, 10, 18), press, record: true);
    await workout(DateTime(2026, 12, 8, 18), row);
    await workout(DateTime(2026, 11, 20, 18), row);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      // Advances the fake clock too, for the search's debounce.
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  bool shows(String text) => find.text(text).evaluate().isNotEmpty;

  Future<WorkoutProvider> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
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
        ChangeNotifierProvider.value(
          value: CoachProvider()
            ..update(unit: 'kg', defaultBarWeightKg: 20, enabled: true),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('it'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // As the app does: dates format in the app's language.
        builder: (context, child) {
          AppLocale.update(Localizations.localeOf(context));
          return child!;
        },
        home: const WorkoutHistoryScreen(),
      ),
    ));
    return workouts;
  }

  testWidgets('a list that cannot be read says so, and tries again', (
    tester,
  ) async {
    await tester.runAsync(
      () => db.execute('ALTER TABLE exercise_sets RENAME TO away'),
    );
    await pump(tester);
    await settle(tester, () => shows(it.historyLoadError));
    expect(find.text(it.historyLoadError), findsOneWidget);
    await tester.runAsync(
      () => db.execute('ALTER TABLE away RENAME TO exercise_sets'),
    );
    await tester.tap(find.text(it.commonRetry));
    await settle(tester, () => shows('Spinta'));
    expect(find.text('Tirata'), findsNWidgets(2));
    expect(find.text(it.historyLoadError), findsNothing);
  });

  testWidgets('months, search and the records filter', (tester) async {
    await pump(tester);
    await settle(tester, () => shows('Spinta'));

    expect(find.text(it.historyMonthHeader('dicembre 2026', 2)), findsOneWidget);
    expect(find.text(it.historyMonthHeader('novembre 2026', 1)), findsOneWidget);
    expect(find.text('Tirata'), findsNWidgets(2));

    await tester.enterText(find.byType(TextField), 'petto');
    await settle(tester,
        () => shows(it.historyMonthHeader('dicembre 2026', 1)) && shows('Spinta'));
    expect(find.text('Spinta'), findsOneWidget);
    expect(find.text(it.historyMonthHeader('dicembre 2026', 1)), findsOneWidget);

    await tester.tap(find.byTooltip(it.historyClearSearch));
    await settle(tester, () => find.text('Tirata').evaluate().length == 2);
    await tester.tap(find.text(it.historyFilterRecords));
    await settle(tester,
        () => shows(it.historyMonthHeader('dicembre 2026', 1)) && shows('Spinta'));
    expect(find.text('Tirata'), findsNothing);
    expect(find.text('Spinta'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'squat');
    await settle(tester, () => shows(it.historyNoMatches));
    await tester.tap(find.text(it.exercisesClearFilters));
    await settle(tester, () => find.text('Tirata').evaluate().length == 2);
    expect(find.text('Spinta'), findsOneWidget);

    // Category filter can be set and cleared back to All.
    await tester.tap(find.text(it.historyFilterCategory));
    await tester.pumpAndSettle();
    await tester.tap(find.text(it.categoryPull));
    await settle(tester, () => shows(it.historyNoMatches));
    expect(find.text('Spinta'), findsNothing);
    expect(find.text('Tirata'), findsNothing);

    await tester.tap(find.text(it.categoryPull));
    await tester.pumpAndSettle();
    await tester.tap(find.text(it.exercisesFilterAll));
    await settle(tester, () => find.text('Tirata').evaluate().length == 2);
    expect(find.text('Spinta'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a change deep in the list shows without losing the place',
      (tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 40; i++) {
        await db.insert('workout_sessions', {
          'date': DateTime(2026, 9, 1 + i, 18).toIso8601String(),
          'name': 'Vecchia $i',
          'duration': 30,
          'isCompleted': 1,
        });
      }
    });
    final workouts = await pump(tester);
    await settle(tester, () => shows('Spinta'));
    for (var i = 0; i < 30 && !shows('Vecchia 5'); i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      // A page loading at the bottom takes real time.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(find.text('Vecchia 5'), findsOneWidget);

    await tester.runAsync(() async {
      await db.update('workout_sessions', {'name': 'Rinominata'},
          where: 'name = ?', whereArgs: ['Vecchia 5']);
      await workouts.loadWorkoutHistory();
    });
    await settle(tester, () => shows('Rinominata'));
    expect(find.text('Rinominata'), findsOneWidget);
    expect(find.text('Vecchia 5'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
