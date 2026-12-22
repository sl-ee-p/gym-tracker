// Plan 3 H1: Workout Details' menu renames a workout, and deletes it with
// an Undo that puts it back. Real providers and SQLite, Italian, 360 dp.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/workout_session.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/workout_detail_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/utils/weight_format.dart';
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
  late WorkoutSession workout;
  final it = lookupAppLocalizations(const Locale('it'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_detail_menu');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    final exercise = (await db.query('exercises', limit: 1)).single;
    workout = WorkoutSession(
      date: DateTime(2026, 12, 1, 18),
      isCompleted: true,
      duration: const Duration(minutes: 50),
    );
    workout = workout.copyWith(
      id: await db.insert('workout_sessions', workout.toMap()..remove('id')),
    );
    for (var i = 1; i <= 3; i++) {
      await db.insert('exercise_sets', {
        'workoutSessionId': workout.id,
        'exerciseId': exercise['id'],
        'setNumber': i,
        'weight': 60.0 + i,
        'reps': 8,
        'timestamp': DateTime(2026, 12, 1, 18, i).toIso8601String(),
      });
    }
    await WorkoutRepository().recalculateAllPersonalRecords();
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
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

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
    await tester.pumpWidget(
      MultiProvider(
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
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => WorkoutDetailScreen(workout: workout),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(
      tester,
      () => find.byTooltip(it.detailOptions).evaluate().isNotEmpty,
    );
    return workouts;
  }

  Future<void> openMenu(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip(it.detailOptions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  testWidgets('rename stores the name and shows it', (tester) async {
    final workouts = await pump(tester);
    await openMenu(tester, it.detailRename);
    await tester.enterText(find.byType(TextField), '  Spinta pesante ');
    await tester.tap(find.text(it.commonSave));
    await settle(
      tester,
      () => workouts.workoutHistory.any((w) => w.name == 'Spinta pesante'),
    );
    expect(find.text('Spinta pesante'), findsOneWidget);
    final row = await tester.runAsync(() => db.query('workout_sessions'));
    expect(row!.single['name'], 'Spinta pesante');
  });

  testWidgets('delete with counts, then Undo', (tester) async {
    final workouts = await pump(tester);
    await openMenu(tester, it.detailDelete);
    await settle(tester,
        () => find.text(it.detailDeleteTitle).evaluate().isNotEmpty);
    expect(find.text(it.detailDeleteBody(3, 2)), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, it.commonDelete));
    await settle(
      tester,
      () => find.text(it.detailDeleted).evaluate().isNotEmpty,
    );
    expect(find.text('open'), findsOneWidget, reason: 'Details closed');
    expect(workouts.workoutHistory, isEmpty);

    await tester.tap(find.text(it.backupsUndo));
    await settle(tester, () => workouts.workoutHistory.isNotEmpty);
    final sets = await tester.runAsync(() => db.query('exercise_sets'));
    expect(sets, hasLength(3));
    expect(workouts.workoutHistory.single.id, workout.id);
  });

  testWidgets('a failed delete says so and keeps the page', (tester) async {
    await tester.runAsync(
      () => db.execute(
        'CREATE TRIGGER refuse BEFORE DELETE ON workout_sessions '
        "BEGIN SELECT RAISE(ABORT, 'refused'); END",
      ),
    );
    final workouts = await pump(tester);
    await openMenu(tester, it.detailDelete);
    await settle(tester,
        () => find.text(it.detailDeleteTitle).evaluate().isNotEmpty);
    await tester.tap(find.widgetWithText(FilledButton, it.commonDelete));
    await settle(
      tester,
      () => find.textContaining('refused').evaluate().isNotEmpty,
    );
    expect(find.textContaining('refused'), findsOneWidget);
    expect(find.byTooltip(it.detailOptions), findsOneWidget);
    expect(workouts.workoutHistory, hasLength(1));
  });

  testWidgets('exercises show in the order they were done', (tester) async {
    final names = (await tester.runAsync(() async {
      final rows = await db.query('exercises', orderBy: 'id', limit: 2);
      await db.delete('exercise_sets');
      for (final (i, row) in rows.reversed.indexed) {
        await db.insert('exercise_sets', {
          'workoutSessionId': workout.id,
          'exerciseId': row['id'],
          'setNumber': 1,
          'weight': 40.0,
          'reps': 8,
          'timestamp': DateTime(2026, 12, 1, 18, i).toIso8601String(),
        });
      }
      return [for (final row in rows.reversed) row['name'] as String];
    }))!;
    await pump(tester);
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top(names.first), lessThan(top(names.last)));
  });

  // P1-M7: the Undo SnackBar goes after its 8 s, not when dismissed.
  testWidgets('the delete SnackBar closes by itself', (tester) async {
    await pump(tester);
    await openMenu(tester, it.detailDelete);
    await settle(tester,
        () => find.text(it.detailDeleteTitle).evaluate().isNotEmpty);
    await tester.tap(find.widgetWithText(FilledButton, it.commonDelete));
    await settle(
      tester,
      () => find.text(it.detailDeleted).evaluate().isNotEmpty,
    );
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(find.text(it.detailDeleted), findsNothing);
  });

  // Audit A3: an assisted lift's logged weight is help, not load, so it
  // adds nothing to the workout's volume (as in Analytics).
  testWidgets('volume leaves the assisted lift out', (tester) async {
    await tester.runAsync(() async {
      final category =
          (await db.query('exercise_categories', limit: 1)).single['id'];
      final dip = await db.insert('exercises', {
        'name': 'Assisted Dip',
        'categoryId': category,
        'loadType': 'assisted',
      });
      await db.insert('exercise_sets', {
        'workoutSessionId': workout.id,
        'exerciseId': dip,
        'setNumber': 1,
        'weight': 30.0,
        'reps': 8,
        'timestamp': DateTime(2026, 12, 1, 18, 10).toIso8601String(),
      });
    });
    await pump(tester);
    // (61 + 62 + 63) × 8 from the external lift only; with the dip it
    // would have been 1728.
    expect(find.text(formatWeight(1488, unit: 'kg')), findsOneWidget);
    expect(find.text(formatWeight(1728, unit: 'kg')), findsNothing);
  });
}
