// The chart of one exercise: it finds its way back after the data was
// replaced or edited under it, and shows a lift logged by reps alone. Real
// SQLite.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/analytics.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/l10n/enum_labels.dart';
import 'package:gym_app/screens/progress/exercise_progress_tab.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/loading_indicator.dart';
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
  final en = lookupAppLocalizations(const Locale('en'));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('gym_app_progress_tab');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<(ProgressProvider, int)> open(
    WidgetTester tester,
    String exercise, {
    double? weight,
  }) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final user = UserProvider();
    final exercises = ExerciseProvider();
    final progress = ProgressProvider();
    late int id;
    await tester.runAsync(() async {
      id =
          (await db.query(
                'exercises',
                where: 'name = ?',
                whereArgs: [exercise],
              )).single['id']!
              as int;
      for (var day = 1; day <= 3; day++) {
        final date = DateTime(2026, 12, day, 18).toIso8601String();
        final workout = await db.insert('workout_sessions', {
          'date': date,
          'isCompleted': 1,
        });
        await db.insert('exercise_sets', {
          'workoutSessionId': workout,
          'exerciseId': id,
          'setNumber': 1,
          'weight': weight,
          'reps': 10 + day,
          'timestamp': date,
        });
      }
      await user.initialize();
      await exercises.initialize();
      await progress.initialize(savedDateRange: 'all');
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProvider(create: (_) => WorkoutProvider()),
          ChangeNotifierProvider(
            create: (_) =>
                CoachProvider()..update(unit: 'kg', defaultBarWeightKg: 20),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ExerciseProgressTab()),
        ),
      ),
    );
    await settle(tester);
    return (progress, id);
  }

  testWidgets('the data replaced under it: the chart comes back', (
    tester,
  ) async {
    final (progress, id) = await open(tester, 'Bench Press', weight: 60);
    expect(find.text(en.progressRecentSessions), findsOneWidget);
    // A restore, a clear.
    await tester.runAsync(() => progress.initialize(savedDateRange: 'all'));
    await settle(tester);
    expect(find.byType(LoadingIndicator), findsNothing);
    expect(find.text(en.progressRecentSessions), findsOneWidget);
    expect(progress.loadedExerciseId, id);

    // A workout moved, deleted or put back: the same exercise, at once.
    await tester.runAsync(progress.reload);
    expect(progress.loadedExerciseId, id);
    await settle(tester);
    expect(find.text(en.progressRecentSessions), findsOneWidget);
  });

  testWidgets('crunches show their reps', (tester) async {
    await open(tester, 'Crunches');
    expect(find.text(en.progressNoData), findsNothing);
    final reps = ExerciseMetric.totalReps.localizedLabel(en);
    expect(find.text(reps), findsWidgets);
    // The most of a session, and each of them in the list.
    expect(find.text(en.commonRepCount(13)), findsNWidgets(2));
    expect(find.text(en.commonRepCount(11)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
