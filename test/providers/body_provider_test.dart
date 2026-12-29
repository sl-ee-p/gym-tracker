// The Body screen's data: taps, days and entries that must not get lost
// between what is on screen and what is stored. Real SQLite through
// sqflite_common_ffi.

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/body_measurement.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/models/weight_entry.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/habit_repository.dart';
import 'package:gym_app/services/measurement_repository.dart';
import 'package:gym_app/services/weight_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory dir;
  late BodyProvider body;
  late DateTime clock;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('body_provider');
    DatabaseHelper.setDatabaseForTesting(
      await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db')),
    );
    clock = DateTime(2026, 12, 29, 23, 50);
    BodyProvider.clock = () => clock;
    body = BodyProvider();
  });

  tearDown(() async {
    BodyProvider.clock = DateTime.now;
    body.dispose();
    await (await DatabaseHelper().database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    dir.deleteSync(recursive: true);
  });

  test('a habit tapped while everything is read again stays', () async {
    await HabitRepository().save(
      const DailyHabits(day: '2026-12-28', values: {Habit.water: 6}),
    );
    await body.ensureLoaded();
    await body.changeHabit(Habit.water, 1);
    // At every point of the reading.
    for (var turns = 0; turns < 40; turns++) {
      final before = body.today[Habit.water];
      final reading = body.refresh();
      for (var i = 0; i < turns; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      final tap = body.changeHabit(Habit.water, turns.isEven ? 1 : -1);
      await reading;
      expect(body.today[Habit.water], before + (turns.isEven ? 1 : -1));
      await tap;
    }
    expect(body.habitsOn(DateTime(2026, 12, 28))[Habit.water], 6);
    final stored = await HabitRepository().getDay('2026-12-29');
    expect(stored[Habit.water], body.today[Habit.water]);
  });

  test("today's weigh-in and girths are corrected, not doubled", () async {
    // Before anything is loaded, and past an entry dated ahead.
    final weights = WeightRepository();
    await weights.insertWeightEntry(
      WeightEntry(weight: 80, date: DateTime(2026, 12, 29, 7), notes: 'fasted'),
    );
    await weights.insertWeightEntry(
      WeightEntry(weight: 90, date: DateTime(2027, 1, 5)),
    );
    await body.logWeight(81);
    await body.logWeight(82);
    expect([for (final e in body.weighIns) e.weight], [82, 90]);
    expect(body.weighIns.first.notes, 'fasted');

    final girths = MeasurementRepository();
    await girths.insertMeasurement(
      BodyMeasurement(
        type: MeasurementType.waist,
        value: 85,
        date: DateTime(2026, 12, 29, 7),
      ),
    );
    await girths.insertMeasurement(
      BodyMeasurement(
        type: MeasurementType.waist,
        value: 70,
        date: DateTime(2027, 1, 5),
      ),
    );
    await body.logMeasurement(MeasurementType.waist, 84);
    expect([for (final e in body.measurements) e.value], [84, 70]);
  });

  test('back in the app after midnight, today is a new day', () async {
    body.update(historyVersion: 1, weighInVersion: 1);
    await body.ensureLoaded();
    await body.changeHabit(Habit.water, 3);
    var told = 0;
    body.addListener(() => told++);
    body.checkDayRollover();
    await pumpEventQueue();
    expect(told, 0);

    clock = DateTime(2026, 12, 30, 8);
    final read = Completer<void>();
    body.addListener(read.complete);
    body.checkDayRollover();
    await read.future;
    expect(body.today.isEmpty, isTrue);
    expect(body.habitsOn(DateTime(2026, 12, 29))[Habit.water], 3);
  });
}
