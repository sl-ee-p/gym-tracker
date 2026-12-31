// The Body screen's data: taps, days and entries that must not get lost
// between what is on screen and what is stored. Real SQLite through
// sqflite_common_ffi.

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/body/adaptive_energy.dart';
import 'package:gym_app/food/macros.dart';
import 'package:gym_app/models/body_measurement.dart';
import 'package:gym_app/models/daily_habits.dart';
import 'package:gym_app/models/food.dart';
import 'package:gym_app/models/habit_definition.dart';
import 'package:gym_app/models/weight_entry.dart';
import 'package:gym_app/providers/body_provider.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/food_repository.dart';
import 'package:gym_app/services/habit_repository.dart';
import 'package:gym_app/services/measurement_repository.dart';
import 'package:gym_app/services/weight_repository.dart';
import 'package:gym_app/utils/app_date.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late Directory dir;
  late BodyProvider body;
  late DateTime clock;
  final water = HabitDefinition.ofCore(Habit.water);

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
    await body.changeHabit(water, 1);
    // At every point of the reading.
    for (var turns = 0; turns < 40; turns++) {
      final before = body.today[Habit.water];
      final reading = body.refresh();
      for (var i = 0; i < turns; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      final tap = body.changeHabit(water, turns.isEven ? 1 : -1);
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
    await body.changeHabit(water, 3);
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

  test('a day before is changed, with the rest of that day', () async {
    final repository = HabitRepository();
    await repository.save(
      const DailyHabits(
        day: '2026-12-28',
        values: {Habit.water: 6, Habit.steps: 7000},
        energy: 3,
      ),
    );
    await body.ensureLoaded();
    final yesterday = DateTime(2026, 12, 28, 9);
    final sleep = HabitDefinition.ofCore(Habit.sleep);
    await body.setHabit(sleep, 7.5, day: yesterday);
    await body.changeHabit(water, 1, day: yesterday);
    await body.setEnergy(5, day: yesterday);
    final stored = await repository.getDay('2026-12-28');
    expect(stored.values, {
      Habit.water: 7,
      Habit.sleep: 7.5,
      Habit.steps: 7000,
    });
    expect(stored.energy, 5);
    expect(body.today.isEmpty, isTrue);
  });

  test('a day further back than is loaded is read before it is changed, and '
      'stays read', () async {
    final repository = HabitRepository();
    await repository.save(
      const DailyHabits(day: '2026-06-01', values: {Habit.steps: 7000}),
    );
    await body.ensureLoaded();
    final june = DateTime(2026, 6);
    expect(body.hasDiaryOf(june), isFalse);
    await body.reachBack(june);
    expect(body.hasDiaryOf(june), isTrue);
    await body.changeHabit(water, 1, day: june);
    await body.refresh();
    expect(body.habitsOn(june)[Habit.water], 1);
    // The row is written whole: the steps would be gone otherwise.
    expect((await repository.getDay('2026-06-01'))[Habit.steps], 7000);
    expect(body.firstDayOf(water), june);
  });

  test('concurrent reachBack and unloaded edits keep existing columns',
      () async {
    final repository = HabitRepository();
    await repository.save(
      const DailyHabits(
        day: '2026-05-01',
        values: {Habit.water: 6, Habit.steps: 9000},
      ),
    );
    await body.ensureLoaded();
    final may = DateTime(2026, 5);
    expect(body.hasDiaryOf(may), isFalse);

    // Second reachBack before the first finishes must wait until DB data is
    // loaded rather than seeing hasDiaryOf == true prematurely.
    final first = body.reachBack(may);
    expect(body.hasDiaryOf(may), isFalse);
    final second = body.reachBack(may);
    await Future.wait([first, second]);
    expect(body.hasDiaryOf(may), isTrue);
    expect(body.habitsOn(may)[Habit.steps], 9000);

    // Editing energy on an unloaded older day loads it first instead of
    // overwriting existing columns with zeros.
    final april = DateTime(2026, 4, 15);
    await repository.save(
      const DailyHabits(
        day: '2026-04-15',
        values: {Habit.sleep: 7.5, Habit.steps: 8500},
      ),
    );
    expect(body.hasDiaryOf(april), isFalse);
    await body.setEnergy(4, day: april);
    final stored = await repository.getDay('2026-04-15');
    expect(stored[Habit.sleep], 7.5);
    expect(stored[Habit.steps], 8500);
    expect(stored.energy, 4);
  });

  test('an edit reads its own part again, and what it overtakes is dropped',
      () async {
    await body.ensureLoaded();
    final girths = body.measurements, dates = body.workoutDates;
    final trend = body.weightTrend, definitions = body.allHabitDefinitions;
    await body.logWeight(80);
    expect(body.weightTrend, isNot(same(trend)));
    expect(body.latest(MeasurementType.waist), isNull);
    await body.logMeasurement(MeasurementType.waist, 84);
    expect(body.latest(MeasurementType.waist)!.value, 84);
    await body.reachBack(DateTime(2026, 5));
    expect(identical(body.workoutDates, dates), isTrue);
    expect(identical(body.allHabitDefinitions, definitions), isTrue);
    expect(identical(body.measurements, girths), isFalse);

    // Everything is being read, slowly, while two edits come in.
    final all = body.refresh();
    await Future.wait([
      body.logMeasurement(MeasurementType.waist, 85),
      body.logWeight(81),
      all,
    ]);
    expect(body.latest(MeasurementType.waist)!.value, 85);
    expect(body.weighIns.single.weight, 81);
  });

  test('the energy is estimated once for what is logged', () async {
    final weights = WeightRepository();
    for (var i = 1; i <= 40; i++) {
      final day = DateTime(2026, 12, 28 - i, 7);
      await weights.insertWeightEntry(WeightEntry(weight: 80, date: day));
      await FoodRepository().saveEntry(
        FoodEntry(
          day: DailyHabits.keyOf(day),
          name: 'All of it',
          macros: const Macros(kcal: 2400, protein: 1, carbs: 1, fat: 1),
        ),
      );
    }
    await body.ensureLoaded();
    EnergyEstimate ask({double prior = 2500}) => body
        .energyOverTime(
      prior: prior,
      basal: 1700,
      monday: epochDay(DateTime(2026, 12, 28)),
    ).now!;
    final first = ask();
    expect(first.maintenance, closeTo(2400, 1));
    expect(identical(ask(), first), isTrue);
    expect(identical(ask(prior: 2600), first), isFalse);
    ask();
    await body.logWeight(80);
    expect(identical(ask(), first), isFalse);
    expect(ask().maintenance, first.maintenance);
  });

  test('the first question loads everything, whatever it asks for', () async {
    await WeightRepository().insertWeightEntry(
      WeightEntry(weight: 80, date: DateTime(2026, 12, 29, 7)),
    );
    await body.reachBack(DateTime(2026, 5));
    expect(body.isLoaded, isTrue);
    expect(body.weighIns, hasLength(1));
  });

  test('after a part that failed, everything is read', () async {
    await body.ensureLoaded();
    final db = await DatabaseHelper().database;
    await db.insert('weight_entries', {
      'weight': 80.0,
      'date': DateTime(2026, 12, 28, 7).toIso8601String(),
    });
    await db.execute('ALTER TABLE body_measurements RENAME TO elsewhere');
    await body.reload();
    expect(body.weighIns, isEmpty);
    await db.execute('ALTER TABLE elsewhere RENAME TO body_measurements');
    await body.logMeasurement(MeasurementType.waist, 84);
    expect(body.weighIns, hasLength(1));
    expect(body.latest(MeasurementType.waist)!.value, 84);
  });

  test('a finished workout reads the workouts, a weigh-in the weights',
      () async {
    body.update(historyVersion: 1, weighInVersion: 1);
    await body.ensureLoaded();
    final db = await DatabaseHelper().database;
    await db.insert('workout_sessions', {
      'date': DateTime(2026, 12, 29, 18).toIso8601String(),
      'isCompleted': 1,
    });
    await db.insert('weight_entries', {
      'weight': 80.0,
      'date': DateTime(2026, 12, 29, 7).toIso8601String(),
    });
    body.update(historyVersion: 2, weighInVersion: 1);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(body.workoutDays, {epochDay(DateTime(2026, 12, 29))});
    expect(body.weighIns, isEmpty);
    body.update(historyVersion: 2, weighInVersion: 2);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(body.weighIns, hasLength(1));
  });

  test('a habit taken off the list gives up its place beside the figure',
      () async {
    await body.ensureLoaded();
    HabitDefinition steps() =>
        body.allHabitDefinitions.firstWhere((h) => h.core == Habit.steps);
    expect(steps().isPinned, isTrue);
    await body.removeHabit(steps());
    expect((steps().isArchived, steps().isPinned), (true, false));
  });

  test('girths are saved all together or not at all', () async {
    final db = await DatabaseHelper().database;
    await db.execute(
      'CREATE TRIGGER no_neck BEFORE INSERT ON body_measurements '
      "WHEN NEW.type = 'neck' BEGIN SELECT RAISE(ABORT, 'disk full'); END",
    );
    await expectLater(
      body.logMeasurements({
        MeasurementType.waist: 84,
        MeasurementType.neck: 38,
      }),
      throwsA(anything),
    );
    expect(await MeasurementRepository().getAll(), isEmpty);
  });

  test('an older day that can’t be read isn’t asked for by every build',
      () async {
    await body.ensureLoaded();
    final may = DateTime(2026, 5);
    final db = await DatabaseHelper().database;
    await db.execute('ALTER TABLE daily_habits RENAME TO elsewhere');
    // The Today panel: every notify is followed by a build, and every build
    // asks.
    var builds = 0;
    void build() {
      builds++;
      if (builds < 50) body.keepDiaryOf(may);
    }

    body.addListener(() => Timer.run(build));
    build();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(builds, 2);
    expect(body.hasDiaryOf(may), isFalse);

    // Asked for by hand, it is tried again, and so are the builds after.
    await db.execute('ALTER TABLE elsewhere RENAME TO daily_habits');
    await body.reachBack(may);
    expect(body.hasDiaryOf(may), isTrue);
  });

  test('a day on screen that midnight takes out of the diary is read again',
      () async {
    await HabitRepository().save(
      const DailyHabits(day: '2026-11-25', values: {Habit.water: 6}),
    );
    await body.ensureLoaded();
    final first = DateTime(2026, 11, 25);
    expect(body.hasDiaryOf(first), isTrue);
    clock = DateTime(2026, 12, 30, 0, 5);
    await body.refresh();
    expect(body.hasDiaryOf(first), isFalse);
    body.keepDiaryOf(first);
    // Builds while it is being read start nothing of their own.
    body.keepDiaryOf(first);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(body.hasDiaryOf(first), isTrue);
    expect(body.habitsOn(first)[Habit.water], 6);
  });

  test(
    'a habit of one’s own is logged, also while all is read again',
    () async {
      await body.ensureLoaded();
      await body.saveHabit(
        const HabitDefinition(
          name: 'Read',
          kind: HabitKind.count,
          target: 20,
          step: 5,
          sortOrder: 9,
        ),
      );
      final read = body.habits.last;
      expect(read.name, 'Read');
      for (var turns = 0; turns < 20; turns++) {
        final before = body.valueOn(read, clock);
        final reading = body.refresh();
        for (var i = 0; i < turns; i++) {
          await Future<void>.delayed(Duration.zero);
        }
        final tap = body.changeHabit(read, 5);
        await reading;
        await tap;
        expect(body.valueOn(read, clock), before + 5);
      }
      expect((await HabitRepository().getLogsSince('2026-12-01')).single, (
        day: '2026-12-29',
        habitId: read.id!,
        value: 100.0,
      ));
    },
  );

  test('only three fit beside the figure', () async {
    await body.ensureLoaded();
    await body.saveHabit(
      HabitDefinition.ofPreset(
        HabitPreset.creatine,
        sortOrder: 5,
      ).copyWith(isPinned: true),
    );
    expect(
      [
        for (final h in body.habits)
          if (h.isPinned) h.key,
      ],
      ['water', 'sleep', 'creatine'],
    );
  });

  test('a removed habit keeps its days; one never logged is gone', () async {
    await body.ensureLoaded();
    for (final preset in [HabitPreset.creatine, HabitPreset.mobility]) {
      await body.saveHabit(HabitDefinition.ofPreset(preset, sortOrder: 5));
    }
    HabitDefinition of(HabitPreset preset) =>
        body.allHabitDefinitions.firstWhere((h) => h.preset == preset);
    await body.setHabit(of(HabitPreset.creatine), 1);
    await body.removeHabit(of(HabitPreset.creatine));
    await body.removeHabit(of(HabitPreset.mobility));
    await body.removeHabit(water);
    expect([for (final h in body.habits) h.key], ['sleep', 'steps']);
    expect(
      [
        for (final h in body.allHabitDefinitions)
          if (h.isArchived) h.key,
      ],
      ['water', 'creatine'],
    );
    final back = of(HabitPreset.creatine).copyWith(archivedAt: () => null);
    await body.saveHabit(back);
    expect(body.valueOn(back, clock), 1);
    await body.deleteHabit(back);
    expect(await HabitRepository().getLogsSince('2026-01-01'), isEmpty);
  });

  test('the weigh-in ticks itself', () async {
    await body.ensureLoaded();
    await body.saveHabit(
      HabitDefinition.ofPreset(HabitPreset.weighIn, sortOrder: 5),
    );
    final habit = body.habits.last;
    expect(body.valueOn(habit, clock), 0);
    await body.setHabit(habit, 1);
    expect(body.valueOn(habit, clock), 0);
    await body.logWeight(80);
    expect(body.valueOn(habit, clock), 1);
    expect(body.valueOn(habit, DateTime(2026, 12, 28)), 0);
  });
}
