import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_light.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/food/macros.dart';
import 'package:gym_app/models/body_settings.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/habit_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory dir;
  late HabitRepository habits;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('habits');
    DatabaseHelper.setDatabaseForTesting(
      await DatabaseHelper().openDatabaseAt(p.join(dir.path, 'a.db')),
    );
    habits = HabitRepository();
  });

  tearDown(() async {
    await (await DatabaseHelper().database).close();
    DatabaseHelper.setDatabaseForTesting(null);
    dir.deleteSync(recursive: true);
  });

  test('a day is saved over itself, and days come back in order', () async {
    final today = DailyHabits.keyOf(DateTime(2026, 12, 28));
    expect(today, '2026-12-28');
    expect((await habits.getDay(today)).isEmpty, isTrue);

    var day = DailyHabits(day: today);
    day = day.changed(Habit.sleep, .5).changed(Habit.sleep, .5);
    day = day.changed(Habit.water, 1).withEnergy(4);
    await habits.save(day);
    day = day.changed(Habit.water, 1);
    await habits.save(day);
    await habits.save(
      const DailyHabits(day: '2026-12-03', values: {Habit.steps: 5200}),
    );

    final read = await habits.getDay(today);
    expect(read[Habit.water], 2);
    expect(read[Habit.sleep], 1);
    expect(read.energy, 4);
    final since = await habits.getSince('2026-12-01');
    expect([for (final d in since) d.day], ['2026-12-03', '2026-12-28']);
    expect(await habits.getSince('2026-12-29'), isEmpty);
  });

  test('habits stay in range, and progress stops at the target', () {
    const empty = DailyHabits(day: '2026-01-01');
    expect(empty.changed(Habit.water, -1)[Habit.water], 0);
    expect(empty.changed(Habit.sleep, 99)[Habit.sleep], 24);
    expect(empty.changed(Habit.water, 12).progress(Habit.water), 1);
    expect(empty.changed(Habit.steps, 4000).progress(Habit.steps), .5);
    expect(empty.withEnergy(9).energy, 5);
  });

  test('a backup carries the habits and the body profile', () async {
    await habits.save(
      const DailyHabits(day: '2026-12-28', values: {Habit.water: 5}, energy: 2),
    );
    final backup = await DatabaseHelper().exportAllTables();
    await DatabaseHelper().clearAllData();
    expect((await habits.getDay('2026-12-28')).isEmpty, isTrue);
    await DatabaseHelper().importAllTables(backup);
    final day = await habits.getDay('2026-12-28');
    expect(day[Habit.water], 5);
    expect(day.energy, 2);
  });

  test('body settings survive storage, and unknown values fall back', () {
    const settings = BodySettings(
      sex: BodySex.female,
      birthYear: 1994,
      heightCm: 168,
      goal: BodyGoal.strength,
      trainingDays: 5,
      equipment: Equipment.dumbbells,
      priorities: {BodyRegion.glutes, BodyRegion.lats},
      light: BodyLight.night,
      macroTargets: MacroTargets(kcal: 2300, protein: 150, fat: 70),
    );
    final read = BodySettings.fromMap(settings.toMap());
    expect(read.toMap(), settings.toMap());
    expect(read.priorities, settings.priorities);
    expect(read.macroTargets!.carbs, 268);

    final odd = BodySettings.fromMap({
      'sex': '?',
      'bodyGoal': 'fly',
      'trainingDays': 40,
      'priorityMuscles': 'lats,wings',
      'kcalGoal': 2000,
    });
    expect(odd.sex, isNull);
    expect(odd.goal, BodyGoal.health);
    expect(odd.trainingDays, 6);
    expect(odd.priorities, {BodyRegion.lats});
    expect(odd.macroTargets, isNull);
  });

  test('someone turning 18 this year still counts as under 18', () {
    const born2008 = BodySettings(birthYear: 2008);
    expect(born2008.isMinorIn(2026), isTrue);
    expect(born2008.isMinorIn(2027), isFalse);
    expect(const BodySettings(birthYear: 2016).isMinorIn(2026), isTrue);
    expect(const BodySettings(birthYear: 2030).isMinorIn(2026), isFalse);
    expect(const BodySettings().isMinorIn(2026), isFalse);
    expect(const BodySettings(birthYear: 1800).ageIn(2026), isNull);
    expect(const BodySettings(birthYear: 1800).isMinorIn(2026), isFalse);
  });
}
