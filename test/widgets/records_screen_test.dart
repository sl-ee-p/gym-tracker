// Plan 13 D1: the page of every record and round total, in EN and IT on a
// 360 dp phone, with real SQLite.

import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/l10n_format.dart';
import 'package:gym_app/models/analytics.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/providers/workout_provider.dart';
import 'package:gym_app/screens/analytics/personal_records_card.dart';
import 'package:gym_app/screens/progress/exercise_progress_tab.dart';
import 'package:gym_app/screens/progress_screen.dart';
import 'package:gym_app/screens/records_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/workout_heatmap_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/tappable.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late Database db;
  late UserProvider user;
  late WorkoutProvider workouts;
  late ProgressProvider progress;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('records_screen');
    db = await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db'));
    DatabaseHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    dir.deleteSync(recursive: true);
    AppLocale.reset();
  });

  /// [count] workouts, one a day up to 20 Dec 2026, each with one record.
  Future<void> log(int count, {int exerciseId = 1}) async {
    for (var i = 0; i < count; i++) {
      final date = DateTime(2026, 12, 20 - (count - 1 - i), 18);
      final id = await db.insert('workout_sessions', {
        'date': date.toIso8601String(),
        'isCompleted': 1,
      });
      await db.insert('exercise_sets', {
        'workoutSessionId': id,
        'exerciseId': exerciseId,
        'setNumber': 1,
        'weight': 40.0 + i,
        'reps': 10,
        'isPersonalRecord': 1,
        'timestamp': date.toIso8601String(),
      });
    }
  }

  Future<void> settle(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<AppLocalizations> open(
    WidgetTester tester,
    String language, {
    Widget home = const RecordsScreen(),
    String unit = 'kg',
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    user = UserProvider();
    workouts = WorkoutProvider();
    progress = ProgressProvider();
    final exercises = ExerciseProvider();
    await tester.runAsync(() async {
      await user.initialize();
      await user.updateWeightUnit(unit);
      await exercises.initialize();
      await workouts.initialize();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: user),
          ChangeNotifierProvider.value(value: workouts),
          ChangeNotifierProvider.value(value: exercises),
          ChangeNotifierProvider.value(value: progress),
          ChangeNotifierProvider(create: (_) => CoachProvider()),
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
          home: home,
        ),
      ),
    );
    await settle(tester);
    return lookupAppLocalizations(Locale(language));
  }

  for (final language in ['en', 'it']) {
    testWidgets('records and totals by month, a tap opens the exercise, in '
        '$language', (tester) async {
      await tester.runAsync(() => log(25));
      final l10n = await open(tester, language);
      expect(tester.takeException(), isNull);
      expect(
        find.text(L10nFormat.monthYear(DateTime(2026, 12))),
        findsOneWidget,
      );
      expect(find.textContaining(l10n.achievementWorkouts(25)), findsOneWidget);
      expectButtonsArePressable(tester);
      // The month is read first and on its own, then its records.
      final month = L10nFormat.monthYear(DateTime(2026, 12));
      final read = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      expect(read, contains(month));
      expect(
        read.indexOf(month),
        lessThan(read.indexWhere((label) => label.contains('\u00A0kg'))),
      );
      final last = find.textContaining('64\u00A0kg\u00A0×\u00A010');
      expect(last, findsOneWidget);
      await tester.scrollUntilVisible(find.text(l10n.recordsNote), 400);
      await settle(tester, 2);
      expect(
        find.text(L10nFormat.monthYear(DateTime(2026, 11))),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.textContaining('40\u00A0kg\u00A0×\u00A010'));
      await settle(tester);
      final screen = tester.widget<ProgressScreen>(find.byType(ProgressScreen));
      expect(screen.initialExerciseId, 1);
    });
  }

  testWidgets('all of them, fifty at a time, each once', (tester) async {
    await tester.runAsync(() => log(120));
    final l10n = await open(tester, 'en');
    final seen = <String>{};
    void look() {
      for (final row in tester.widgetList<AchievementRow>(
        find.byType(AchievementRow, skipOffstage: false),
      )) {
        final a = row.achievement;
        final key = '${a.weightKg} ${a.workouts} ${a.sets} ${a.volume}';
        seen.add(key);
      }
    }

    DateTime? before;
    for (var i = 0; i < 80; i++) {
      look();
      if (find.text(l10n.recordsNote).evaluate().isNotEmpty) break;
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await settle(tester, 2);
      final dates = [
        for (final row in tester.widgetList<AchievementRow>(
          find.byType(AchievementRow),
        ))
          row.achievement.date,
      ];
      // A record a day: no total may run ahead of the ones not read yet.
      for (var i = 1; i < dates.length; i++) {
        expect(
          dates[i - 1].difference(dates[i]).inHours,
          inInclusiveRange(0, 25),
        );
      }
      final first = dates.first;
      if (before != null) expect(first.isAfter(before), isFalse);
      before = first;
    }
    look();
    // 120 records; 10, 25, 50 and 100 workouts; 100 sets; 10,000,
    // 50,000 and 100,000 of the 119,400 kg.
    expect(seen, hasLength(120 + 4 + 1 + 3));
  });

  testWidgets('a long name leaves the weight and the reps in sight', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await db.update('exercises', {
        'name': 'Pectoral Machine with Bent Elbows, Single Arm',
      }, where: 'id = 1');
      await log(1);
    });
    await open(tester, 'it');
    final line = tester.renderObject<RenderParagraph>(
      find.textContaining('40\u00A0kg\u00A0×\u00A010', findRichText: true).last,
    );
    expect(line.didExceedMaxLines, isFalse);
  });

  testWidgets('totals in pounds are round in pounds', (tester) async {
    await tester.runAsync(() => log(25));
    final l10n = await open(tester, 'en', unit: 'lbs');
    final total = l10n.milestoneVolume('10,000 lbs');
    await tester.scrollUntilVisible(find.textContaining(total), 300);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a workout deleted meanwhile takes its record and total away', (
    tester,
  ) async {
    await tester.runAsync(() => log(10));
    final l10n = await open(tester, 'en');
    final total = find.textContaining(l10n.achievementWorkouts(10));
    expect(total, findsOneWidget);
    expect(find.textContaining('49\u00A0kg'), findsOneWidget);
    await tester.runAsync(() async {
      final id =
          (await db.rawQuery('SELECT MAX(id) AS id FROM workout_sessions'))
                  .single['id']!
              as int;
      await workouts.deleteFromHistory(id);
    });
    await settle(tester);
    expect(total, findsNothing);
    expect(find.textContaining('49\u00A0kg'), findsNothing);
  });

  testWidgets('nothing yet, and a record whose exercise is gone', (
    tester,
  ) async {
    final l10n = await open(tester, 'it');
    expect(find.text(l10n.recordsEmpty), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => log(1, exerciseId: 9999));
    await open(tester, 'it');
    final row = tester.widget<AchievementRow>(find.byType(AchievementRow));
    expect(row.onTap, isNull);
    expect(find.textContaining(l10n.commonDeletedExercise), findsOneWidget);
  });

  testWidgets('the card in Analytics shows the latest and opens them all', (
    tester,
  ) async {
    final opened = <int>[];
    final l10n = await open(
      tester,
      'it',
      home: Scaffold(
        body: PersonalRecordsCard(
          weightUnit: 'kg',
          onOpenExercise: opened.add,
          records: [
            PersonalRecordEntry(
              exerciseId: 7,
              exerciseName: 'Squat',
              weightKg: 100,
              reps: 5,
              date: DateTime(2026, 12, 1),
            ),
          ],
        ),
      ),
    );
    expect(find.text(l10n.analyticsAllTime), findsOneWidget);
    expectButtonsArePressable(tester);
    await tester.tap(find.textContaining('Squat'));
    expect(opened, [7]);
    await tester.tap(find.text(l10n.recordsAll));
    await settle(tester);
    expect(find.byType(RecordsScreen), findsOneWidget);
  });

  group('the all-time best beside the visible one', () {
    for (final (type, old, lately, best) in [
      ('external', 100.0, 90.0, 'All-time: 100 kg'),
      ('bodyweight', 20.0, 10.0, 'All-time: BW + 20 kg'),
      ('assisted', 15.0, 25.0, 'All-time: BW − 15 kg'),
    ]) {
      testWidgets(type, (tester) async {
        await tester.runAsync(() async {
          await db.update('exercises', {'loadType': type}, where: 'id = 1');
          final now = DateTime.now();
          for (final (weight, days) in [(old, 200), (lately, 3)]) {
            final date = now.subtract(Duration(days: days)).toIso8601String();
            final id = await db.insert('workout_sessions', {
              'date': date,
              'isCompleted': 1,
            });
            await db.insert('exercise_sets', {
              'workoutSessionId': id,
              'exerciseId': 1,
              'setNumber': 1,
              'weight': weight,
              'reps': 5,
              'timestamp': date,
            });
          }
        });
        await open(
          tester,
          'en',
          home: const Scaffold(body: ExerciseProgressTab(initialExerciseId: 1)),
        );
        expect(find.text(best), findsNothing, reason: 'both are in the range');
        progress.setDateRange(
          DateTime.now().subtract(const Duration(days: 30)),
          DateTime.now(),
        );
        await tester.runAsync(() => progress.loadExerciseProgress(1));
        await settle(tester);
        expect(find.text(best), findsOneWidget);
      });
    }

    test('the least help, and no added load for a placeholder', () async {
      Future<Object?> best(String type) async =>
          (await WorkoutRepository().getExercisePersonalRecords(
            1,
            type: LoadType.fromStored(type),
          ))?['maxWeight'];
      final id = await db.insert('workout_sessions', {
        'date': '2026-12-01T18:00:00.000',
        'isCompleted': 1,
      });
      for (final weight in [.1, .5]) {
        await db.insert('exercise_sets', {
          'workoutSessionId': id,
          'exerciseId': 1,
          'setNumber': 1,
          'weight': weight,
          'reps': 5,
          'timestamp': '2026-12-01T18:00:00.000',
        });
      }
      expect(await best('bodyweight'), 0);
      expect(await best('assisted'), .1);
      expect(await best('external'), .5);
    });
  });
}
