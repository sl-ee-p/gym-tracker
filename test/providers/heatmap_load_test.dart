// The figures of Home's heatmap card: read when something changed, not each
// time Home comes up, and shown all at once.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/providers/progress_provider.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late Database db;
  late ProgressProvider progress;
  late int told;
  const library = ['the exercises'];

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('heatmap_load');
    db = await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db'));
    DatabaseHelper.setDatabaseForTesting(db);
    progress = ProgressProvider();
    told = 0;
    progress.addListener(() => told++);
  });

  tearDown(() async {
    progress.dispose();
    DatabaseHelper.setDatabaseForTesting(null);
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<void> train() => db.insert('workout_sessions', {
    'date': DateTime.now().toIso8601String(),
    'isCompleted': 1,
  });

  Future<void> comeUp({int history = 1, Object of = library}) =>
      progress.ensureHeatmapData(history: history, library: of);

  test('it is read once, until the workouts or the exercises change', () async {
    await train();
    await comeUp();
    expect((progress.workoutsThisWeek, told), (1, 1));
    expect(progress.workoutDates, hasLength(1));
    await comeUp();
    expect(told, 1);
    await train();
    await comeUp(history: 2);
    expect((progress.workoutsThisWeek, told), (2, 2));
    await comeUp(history: 2, of: const ['renamed']);
    expect(told, 3);
  });

  test('what startup read counts, what somebody asked for does not', () async {
    await progress.initialize();
    progress.heatmapIsOf(history: 1, library: library);
    told = 0;
    await comeUp();
    expect(told, 0);
    await progress.loadHeatmapData();
    await comeUp();
    expect(told, 2);
  });

  test('one that failed is tried again, and keeps what was there', () async {
    await train();
    await comeUp();
    await db.execute('ALTER TABLE exercise_sets RENAME TO elsewhere');
    await train();
    await comeUp(history: 2);
    expect(progress.workoutsThisWeek, 2);
    told = 0;
    await comeUp(history: 2);
    expect(told, 1);
    await db.execute('ALTER TABLE elsewhere RENAME TO exercise_sets');
    await comeUp(history: 2);
    await comeUp(history: 2);
    expect(told, 2);
  });

  test('who waits for one that was overtaken gets the newer figures',
      () async {
    final first = progress.loadHeatmapData().then(
      (_) => progress.workoutsThisWeek,
    );
    await train();
    final second = progress.loadHeatmapData();
    expect(await first, 1);
    await second;
    expect(told, 1);
  });
}
