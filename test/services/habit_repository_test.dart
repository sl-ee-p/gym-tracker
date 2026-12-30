import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/body_light.dart';
import 'package:gym_app/body/body_region.dart';
import 'package:gym_app/body/body_shape.dart';
import 'package:gym_app/food/macros.dart';
import 'package:gym_app/models/body_settings.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/models/habit_definition.dart';
import 'package:gym_app/models/reminder_schedule.dart';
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
    day = day.withValue(Habit.sleep, 1);
    day = day.withValue(Habit.water, 1).withEnergy(4);
    await habits.save(day);
    day = day.withValue(Habit.water, 2);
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

  test('habits stay in range, without rounding errors', () {
    final water = HabitDefinition.ofCore(Habit.water);
    final sleep = HabitDefinition.ofCore(Habit.sleep);
    expect(water.clean(-1), 0);
    expect(sleep.clean(99), 24);
    var hours = 0.0;
    for (var i = 0; i < 14; i++) {
      hours = sleep.clean(hours + .1);
    }
    expect(hours, 1.4);
    expect(const HabitDefinition(kind: HabitKind.check, target: 1).clean(3), 1);
    expect(const DailyHabits(day: '2026-01-01').withEnergy(9).energy, 5);
  });

  test('without rows, water, sleep and steps are as they come', () async {
    final all = allHabits(await habits.getDefinitions());
    expect([for (final h in all) h.core], Habit.values);
    expect([for (final h in all) h.target], [8, 8, 8000]);
    expect(all.every((h) => h.isPinned && h.weeklyTarget == 6), isTrue);
  });

  test(
    'a definition survives storage; a changed one takes its place',
    () async {
      final sleep = HabitDefinition.ofCore(Habit.sleep);
      final read = HabitDefinition(
        name: 'Read',
        icon: 'book',
        kind: HabitKind.count,
        unit: 'pages',
        target: 20,
        step: 5,
        weeklyTarget: 5,
        cue: 'In bed',
        sortOrder: 3,
        archivedAt: DateTime(2026, 12, 1),
      );
      await habits.saveDefinitions([sleep.copyWith(target: 7.5), read]);
      final all = allHabits(await habits.getDefinitions());
      expect([for (final h in all) h.key], ['water', 'sleep', 'steps', null]);
      expect(all[1].target, 7.5);
      expect(all.last.toMap(), read.toMap());
      // A second tap on what has a row by now doesn't make another.
      await habits.saveDefinitions([sleep.copyWith(target: 9)]);
      expect((await habits.getDefinitions()).where((h) => h.core != null), [
        isA<HabitDefinition>().having((h) => h.target, 'target', 9),
      ]);

      expect(
        HabitDefinition.fromMap({
          'id': 1,
          'name': 'Odd',
          'kind': 'fly',
          'target': 0,
          'weeklyTarget': 12,
        }).weeklyTarget,
        7,
      );
    },
  );

  test('what was done is one value a day; the habit takes it along', () async {
    await habits.saveDefinitions([
      const HabitDefinition(name: 'Read', kind: HabitKind.check, target: 1),
    ]);
    final id = (await habits.getDefinitions()).single.id!;
    for (final (day, value) in [
      ('2026-12-28', 1.0),
      ('2026-12-28', 2.0),
      ('2026-12-20', 1.0),
      ('2026-12-29', 1.0),
      ('2026-12-29', 0.0),
    ]) {
      await habits.saveLog((day: day, habitId: id, value: value));
    }
    expect(await habits.getLogsSince('2026-12-21'), [
      (day: '2026-12-28', habitId: id, value: 2.0),
    ]);
    await habits.save(
      const DailyHabits(day: '2026-12-02', values: {Habit.steps: 5200}),
    );
    await habits.save(
      const DailyHabits(day: '2026-12-03', values: {Habit.water: 1}),
    );
    expect(await habits.getFirstDays(), {
      Habit.water: '2026-12-03',
      Habit.steps: '2026-12-02',
      id: '2026-12-20',
    });
    await habits.deleteDefinition(id);
    expect(await habits.getLogsSince('2026-01-01'), isEmpty);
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
      waterUnit: WaterUnit.litre,
      glassMl: 330,
      waterTrainingExtra: true,
      hideCalories: true,
      hideDayScore: true,
      macroCycling: true,
      adaptiveEnergy: false,
      habitReminder: ReminderSchedule(days: {1, 5}, minutesOfDay: 1200),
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
      'waterUnit': 'bucket',
      'waterGlassMl': 0,
    });
    expect((odd.waterUnit, odd.glassMl), (WaterUnit.glass, 250));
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

  test('the habits and the food as spreadsheets', () async {
    final db = await DatabaseHelper().database;
    await habits.save(
      const DailyHabits(
        day: '2026-12-28',
        values: {Habit.water: 5.28, Habit.sleep: 7.5, Habit.steps: 5200},
        energy: 4,
      ),
    );
    await habits.saveDefinitions([
      HabitDefinition.ofPreset(HabitPreset.mobility, sortOrder: 3),
      const HabitDefinition(
        name: 'Read, a lot',
        kind: HabitKind.count,
        target: 20,
        unit: 'pages',
      ),
    ]);
    for (final habit in await habits.getDefinitions()) {
      await habits.saveLog((day: '2026-12-27', habitId: habit.id!, value: 15));
    }
    final lines = (await DatabaseHelper().exportHabitsAsCsv()).trim().split(
      '\n',
    );
    expect(lines.first, 'day,habit,value,unit');
    expect(
      lines.skip(1),
      unorderedEquals([
        '2026-12-27,mobility,15,min',
        '2026-12-27,"Read, a lot",15,pages',
        // In ml, whatever the app shows it in.
        '2026-12-28,water,1320,ml',
        '2026-12-28,sleep,7.5,h',
        '2026-12-28,steps,5200,',
        '2026-12-28,energy,4,1-5',
      ]),
    );

    const food = {'day': '2026-12-28', 'protein': 1.25, 'carbs': 2, 'fat': 0};
    await db.insert('food_entries', {
      ...food,
      'name': 'Oats',
      'amount': 80,
      'kcal': 303.2,
      'fiber': 8.08,
      'mealSlot': 'breakfast',
    });
    await db.insert('food_entries', {...food, 'name': '', 'kcal': 900});
    expect((await DatabaseHelper().exportFoodAsCsv()).trim().split('\n'), [
      'day,meal,name,amount,unit,kcal,proteinG,carbsG,fatG,fiberG',
      '2026-12-28,breakfast,Oats,80,g,303.2,1.25,2,0,8.08',
      '2026-12-28,,,,,900,1.25,2,0,0',
    ]);
  });
}
