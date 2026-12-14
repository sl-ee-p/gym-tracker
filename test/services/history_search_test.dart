// Plan 3 H4: History's search and filters run in SQL, a page at a time.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/l10n/data_labels.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/services/workout_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late Database db;
  final repo = WorkoutRepository();
  late int pullCategory;
  late int pushCategory;
  late int lat;
  late int row;
  late int curl;
  late int press;
  late int pushNamed;
  late int pullUnnamed;
  late int pressOld;

  Future<int> workout(
    DateTime date, {
    String? name,
    String? notes,
    int? templateId,
    bool done = true,
  }) => db.insert('workout_sessions', {
    'date': date.toIso8601String(),
    'name': name,
    'notes': notes,
    'templateId': templateId,
    'isCompleted': done ? 1 : 0,
  });

  Future<void> sets(
    int workoutId,
    int exerciseId,
    int n, {
    bool record = false,
  }) async {
    for (var i = 0; i < n; i++) {
      await db.insert('exercise_sets', {
        'workoutSessionId': workoutId,
        'exerciseId': exerciseId,
        'setNumber': i + 1,
        'weight': 50.0,
        'reps': 8,
        'isPersonalRecord': record && i == 0 ? 1 : 0,
        'timestamp': DateTime(2026, 12, 1, 18, i).toIso8601String(),
      });
    }
  }

  Future<List<int>> ids(
    HistoryQuery q, {
    int limit = 50,
    int offset = 0,
  }) async => [
    for (final w in await repo.searchWorkouts(q, limit: limit, offset: offset))
      w.id!,
  ];

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('gym_app_history_search');
    db = await DatabaseHelper().openDatabaseAt(
      p.join(tempDir.path, 'gym_tracker.db'),
    );
    DatabaseHelper.setDatabaseForTesting(db);
    await db.delete('exercises');
    await db.delete('exercise_categories');
    pullCategory = await db.insert('exercise_categories', {
      'name': 'Pull',
      'colorValue': 1,
    });
    pushCategory = await db.insert('exercise_categories', {
      'name': 'Push',
      'colorValue': 2,
    });
    final exercises = ExerciseRepository();
    lat = await exercises.insertExercise(
      Exercise(
        name: 'Lat Pulley',
        categoryId: pullCategory,
        muscleGroups: ['Lats', 'Biceps'],
      ),
    );
    row = await exercises.insertExercise(
      Exercise(
        name: 'Low Row',
        categoryId: pullCategory,
        muscleGroups: ['Back'],
      ),
    );
    curl = await exercises.insertExercise(
      Exercise(
        name: 'Bayesian Curls',
        categoryId: pullCategory,
        muscleGroups: ['Biceps'],
      ),
    );
    press = await exercises.insertExercise(
      Exercise(
        name: 'Chest Press',
        categoryId: pushCategory,
        muscleGroups: ['Chest', 'Triceps'],
      ),
    );
    final template = await db.insert('workout_templates', {
      'name': 'Pull Revised',
      'exerciseIds': '$lat,$row,$curl',
      'createdDate': DateTime(2026, 11, 1).toIso8601String(),
    });

    pushNamed = await workout(
      DateTime(2026, 12, 10, 18),
      name: 'Heavy day',
      notes: 'shoulder felt 100% fine',
    );
    await sets(pushNamed, press, 3, record: true);
    pullUnnamed = await workout(DateTime(2026, 12, 8, 18));
    await sets(pullUnnamed, lat, 3);
    await sets(pullUnnamed, row, 3);
    final fromTemplate = await workout(
      DateTime(2026, 11, 20, 18),
      templateId: template,
    );
    await sets(fromTemplate, curl, 2);
    pressOld = await workout(DateTime(2026, 10, 1, 18));
    await sets(pressOld, press, 2);
    await workout(DateTime(2026, 12, 12, 18), name: 'Running', done: false); // not finished
  });

  tearDown(() async {
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    tempDir.deleteSync(recursive: true);
  });

  test('no filters: every finished workout, newest first', () async {
    expect((await ids(const HistoryQuery())).length, 4);
    expect((await ids(const HistoryQuery())).first, pushNamed);
  });

  test('text matches name, notes, exercise, category and muscle', () async {
    expect(await ids(const HistoryQuery(text: 'heavy')), [pushNamed]);
    expect(await ids(const HistoryQuery(text: 'felt 100%')), [pushNamed]);
    expect(await ids(const HistoryQuery(text: '0%')), [
      pushNamed,
    ], reason: '% is literal');
    expect(await ids(const HistoryQuery(text: 'low row')), [pullUnnamed]);
    expect(await ids(const HistoryQuery(text: 'push')), [pushNamed, pressOld]);
    expect(await ids(const HistoryQuery(text: 'triceps')), [
      pushNamed,
      pressOld,
    ]);
    expect(await ids(const HistoryQuery(text: 'squat')), isEmpty);
  });

  test('a template name finds its workouts and the ones covering it', () async {
    // "Revised" is only in the template's name: the one started from it,
    // and the unnamed one with 2 of its 3 exercises.
    final found = await ids(const HistoryQuery(text: 'revised'));
    expect(found, [pullUnnamed, found.last]);
    expect(found, hasLength(2));
  });

  test('an Italian search also finds the stored English name', () async {
    final it = lookupAppLocalizations(const Locale('it'));
    final terms = storedNamesMatching(it, 'petto');
    expect(terms, ['Chest']);
    expect(await ids(HistoryQuery(text: 'petto', extraTerms: terms)), [
      pushNamed,
      pressOld,
    ]);
  });

  test('filters narrow, together', () async {
    expect(await ids(HistoryQuery(exerciseId: press)), [pushNamed, pressOld]);
    expect(
      await ids(HistoryQuery(categoryId: pullCategory)).then((l) => l.length),
      2,
    );
    expect(await ids(HistoryQuery(from: DateTime(2026, 11, 1))), hasLength(3));
    expect(await ids(const HistoryQuery(recordsOnly: true)), [pushNamed]);
    expect(
      await ids(HistoryQuery(exerciseId: press, from: DateTime(2026, 11, 1))),
      [pushNamed],
    );
  });

  test('pages and month counts', () async {
    expect(await ids(const HistoryQuery(), limit: 2), [pushNamed, pullUnnamed]);
    expect(
      (await ids(const HistoryQuery(), limit: 2, offset: 2)).last,
      pressOld,
    );
    expect(await repo.countWorkoutsByMonth(const HistoryQuery()), {
      '2026-12': 2,
      '2026-11': 1,
      '2026-10': 1,
    });
    expect(await repo.countWorkoutsByMonth(HistoryQuery(exerciseId: press)), {
      '2026-12': 1,
      '2026-10': 1,
    });
  });
}
