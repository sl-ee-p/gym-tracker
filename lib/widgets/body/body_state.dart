import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../body/adaptive_energy.dart';
import '../../body/body_math.dart';
import '../../body/body_region.dart';
import '../../body/body_shape.dart';
import '../../body/habit_math.dart';
import '../../body/muscle_recovery.dart';
import '../../body/training_plan.dart';
import '../../body/weight_trend.dart';
import '../../coach/today_plan.dart';
import '../../food/macros.dart';
import '../../food/protein_meals.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/workout_title.dart';
import '../../models/body_measurement.dart';
import '../../models/body_settings.dart';
import '../../models/daily_habits.dart';
import '../../models/exercise.dart';
import '../../models/habit_definition.dart';
import '../../providers/body_provider.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/workout_provider.dart';
import '../../utils/app_date.dart';
import '../../utils/body_regions.dart';
import '../../utils/workout_naming.dart';

/// One lift of today's list: what is planned and what is done.
typedef TodayLift = ({Exercise exercise, int planned, int done});

/// Today's workout as the Body screen lists it.
class TodayWorkout {
  const TodayWorkout({
    required this.title,
    required this.lifts,
    this.templateId,
    this.isRunning = false,
    this.isDone = false,
  });

  /// The workout's or the template's name.
  final String title;
  final List<TodayLift> lifts;

  /// The template to start, when none is running yet.
  final int? templateId;
  final bool isRunning;

  /// Finished today.
  final bool isDone;

  int get planned => lifts.fold(0, (sum, lift) => sum + lift.planned);

  /// Sets beyond the plan of a lift don't stand in for another's.
  int get done => lifts.fold(
    0,
    (sum, lift) => sum + (lift.done > lift.planned ? lift.planned : lift.done),
  );

  /// Every set done, those beyond the plan too.
  int get performed => lifts.fold(0, (sum, lift) => sum + lift.done);

  /// The count as shown: "2 of 3", or just the sets done once they pass a
  /// finished plan.
  String count(AppLocalizations l10n, String Function(int, int) of) =>
      done == planned && performed > planned
      ? l10n.bodySetsDone(performed)
      : of(done, planned);
}

/// Everything the Body screen shows, worked out from the providers on every
/// build (the maths is cheap), so it can't disagree with the rest of the app.
class BodyState {
  BodyState._({
    required this.settings,
    required this.now,
    required this.shape,
    required this.weightKg,
    required this.trendKg,
    required this.weeklyKg,
    required this.habits,
    required this.eaten,
    required this._workoutOf,
    required this.isRestDay,
    required this.activeWeeks,
    required this.isExperienced,
    required this.library,
    required this.lastDone,
    required this._sets,
    required this._work,
    required this._body,
    required this._trainedDays,
  });

  final BodySettings settings;
  final DateTime now;
  final BodyShape shape;

  /// The latest weigh-in; null when there is none.
  final double? weightKg;

  /// The weight without the daily ups and downs; null without a weigh-in.
  final double? trendKg;

  /// How much it changes in a week; null with too few recent weigh-ins.
  final double? weeklyKg;
  final DailyHabits habits;

  /// What was eaten today.
  final Macros eaten;

  /// Null with nothing running, done today or to suggest. Worked out when it
  /// is first asked for: not every sheet over the page shows it.
  late final TodayWorkout? workout = _workoutOf();
  final TodayWorkout? Function() _workoutOf;

  /// The week's workouts are done and none was started today.
  final bool isRestDay;

  /// Weeks in a row, counted back from today, with a workout.
  final int activeWeeks;

  /// A year of logged training or more.
  final bool isExperienced;
  final Map<int, Exercise> library;

  /// When each exercise was last done, within the loaded weeks.
  final Map<int, DateTime> lastDone;
  final Map<GlowPeriod, Map<BodyRegion, SetCount>> _sets;

  /// The last fortnight's workouts, today's running one included.
  final List<MuscleWork> _work;
  final BodyProvider _body;

  /// The days with a workout, today's running one included (`epochDay`).
  final Set<int> _trainedDays;

  /// The habits in use, in order; [pinnedHabits] are the ones beside the
  /// figure.
  late final List<HabitDefinition> habitList = _body.habits;
  late final List<HabitDefinition> pinnedHabits = habitList
      .where((habit) => habit.isPinned)
      .take(HabitDefinition.maxPinned)
      .toList();

  double habitValue(HabitDefinition habit, [DateTime? day]) =>
      _body.valueOn(habit, day ?? now);

  /// What [habit] asks for on [day]: water can ask for more with a workout.
  double habitTarget(HabitDefinition habit, [DateTime? day]) =>
      habit.core == Habit.water &&
          settings.waterTrainingExtra &&
          _trainedDays.contains(epochDay(day ?? now))
      ? habit.target + trainingWaterMl / BodySettings.defaultGlassMl
      : habit.target;

  /// Half a litre.
  static const trainingWaterMl = 500.0;

  /// 0 to 1.
  double habitProgress(HabitDefinition habit, [DateTime? day]) {
    final part = habitValue(habit, day) / habitTarget(habit, day);
    // Ounces and odd glasses don't add up to the last digit.
    return part >= .995 ? 1 : part.clamp(0, 1);
  }

  /// What a tap adds to [habit].
  double habitStep(HabitDefinition habit) =>
      habit.core == Habit.water ? settings.waterStep : habit.step;

  bool _isDoneOn(HabitDefinition habit, int day) =>
      habitProgress(habit, addDays(now, day - epochDay(now))) >= 1;

  /// The days [habit] was done this week, Monday to today.
  int habitThisWeek(HabitDefinition habit) => doneThisWeek(
    (day) => _isDoneOn(habit, day),
    monday: epochDay(startOfWeek(now)),
    today: epochDay(now),
  );

  /// The days [habit] was done out of the last thirty.
  ({int done, int days}) habitRecently(HabitDefinition habit) => recentDays(
    (day) => _isDoneOn(habit, day),
    today: epochDay(now),
    since: switch (_body.firstDayOf(habit)) {
      final first? => epochDay(first),
      null => null,
    },
  );

  /// How much [habit] counts today, 0 to 1: a day off costs nothing once the
  /// week's goal is reached without it.
  double habitCredit(HabitDefinition habit) {
    final progress = habitProgress(habit);
    if (progress >= 1) return 1;
    return habitThisWeek(habit) >= habit.weeklyTarget ? 1 : progress;
  }

  Map<BodyRegion, SetCount> setsIn(GlowPeriod period) => _sets[period]!;

  /// The sets that count for each region ([SetCount.effective]).
  Map<BodyRegion, double> effectiveIn(GlowPeriod period) => {
    for (final MapEntry(key: region, value: count) in setsIn(period).entries)
      region: count.effective,
  };

  /// The glow of every region, for the figure: the work of [period], or what
  /// is left of its tiredness when that is null.
  List<double> heat(GlowPeriod? period) => [
    for (final region in BodyRegion.values)
      period == null
          ? _tiredness(region)
          : period.heat(setsIn(period)[region]?.effective ?? 0),
  ];

  /// Red is only what its sheet calls still recovering.
  double _tiredness(BodyRegion region) {
    final left = fatigue(region);
    return RecoveryStage.of(left) == RecoveryStage.recovered ? 0 : left;
  }

  /// How tired [region] still is, 0 to 1.
  double fatigue(BodyRegion region) => MuscleRecovery.fatigue(
    region,
    _work,
    now: now,
    isSlow:
        habits.energy != null && habits.energy! <= 2 ||
        habits[Habit.sleep] > 0 && habits[Habit.sleep] < 6,
  );

  /// When [region] was last worked, within the last fortnight.
  DateTime? lastWorked(BodyRegion region) =>
      MuscleRecovery.lastWorked(region, _work);

  bool get isMinor => settings.isMinorIn(now.year);

  /// Whether sex, height, weight and age are all known.
  bool get isComplete =>
      settings.sex != null &&
      BodyShape.acceptsHeight(settings.heightCm) &&
      BodyShape.acceptsWeight(weightKg) &&
      settings.ageIn(now.year) != null;

  ForecastGoal get forecastGoal => switch (settings.goal) {
    BodyGoal.muscle => ForecastGoal.muscle,
    BodyGoal.leaner => ForecastGoal.leaner,
    BodyGoal.strength || BodyGoal.health => ForecastGoal.steady,
  };

  /// Twelve weeks of eating for the goal, by the best idea there is of what
  /// the lifter uses. Never previews fat loss for under-18 users.
  BodyShape get inTwelveWeeks => forecast(
    shape,
    goal: isMinor && forecastGoal == ForecastGoal.leaner
        ? ForecastGoal.steady
        : forecastGoal,
    experienced: isExperienced,
    maintenance: maintenance,
    intake: maintenance == null ? null : _targetFor(maintenance!).toDouble(),
  );

  /// The weight in twelve weeks if the last three go on; null under 18, and
  /// with too few weigh-ins.
  double? get inTwelveWeeksAsNow => isMinor || weeklyKg == null
      ? null
      : trendKg! + changeAtThisPace(weeklyKg!, weeks: 12);

  /// kcal a day that keep the weight: from the logs, else from the formula.
  double? get maintenance =>
      energyEstimate?.maintenance ?? energy?.maintenance.toDouble();

  int _targetFor(double maintenance) => EnergyNeeds.targetFor(
    maintenance,
    sex: shape.sex,
    basal: energy!.basal.toDouble(),
    goal: forecastGoal,
    bmi: shape.bodyMassIndex,
  );

  /// Whether the logs may say what the lifter uses.
  bool get _canEstimate =>
      energy != null && settings.adaptiveEnergy && !settings.hideCalories;

  /// What the lifter uses by their own logs, as of this Monday; null when
  /// they don't say, or aren't to be asked.
  EnergyEstimate? get energyEstimate => _energy.now;

  /// The estimates of the Mondays before, up to half a year.
  List<EnergyEstimate> get energyWeeksSoFar => _energy.weeks;

  late final EnergyHistory _energy = !_canEstimate
      ? (weeks: const [], now: null)
      : _body.energyOverTime(
          prior: energy!.maintenance.toDouble(),
          basal: energy!.basal.toDouble(),
          monday: epochDay(startOfWeek(now)),
        );

  /// How much of what an estimate needs is there; null when it isn't wanted.
  EnergyProgress? get energySoFar => !_canEstimate
      ? null
      : energyProgress(
          eaten: _body.dailyKcal,
          trend: _body.weightTrend,
          basal: energy!.basal.toDouble(),
          today: epochDay(now),
          monday: epochDay(startOfWeek(now)) + 7,
        );

  /// The day's kcal by [energyEstimate], when it is worth a change: at least
  /// 50 from the present target.
  int? get betterKcal {
    final estimate = energyEstimate;
    if (estimate == null) return null;
    final target = _targetFor(estimate.maintenance);
    return (target - macroTargets!.kcal).abs() >= 50 ? target : null;
  }

  /// Steps a day over the two weeks before this one, for the formula: they
  /// change it on Mondays only. Null with fewer than seven days of them.
  double? get _dailySteps {
    final monday = startOfWeek(now);
    final days = [
      for (var i = 1; i <= 14; i++)
        if (_body.habitsOn(addDays(monday, -i))[Habit.steps] case final steps
            when steps > 0)
          steps,
    ];
    return days.length < 7 ? null : days.reduce((a, b) => a + b) / days.length;
  }

  late final EnergyNeeds? energy = !isComplete || isMinor
      ? null
      : EnergyNeeds.estimate(
          sex: shape.sex,
          heightCm: shape.heightCm,
          weightKg: shape.weightKg,
          age: settings.ageIn(now.year)!,
          trainingDays: settings.trainingDays,
          goal: forecastGoal,
          protein: proteinNeed,
          dailySteps: _dailySteps,
        );

  /// The lifter's own targets, else the suggested ones; null when neither is
  /// there. The macro tracker as a whole is for adults ([isMinor]).
  MacroTargets? get macroTargets {
    if (isMinor) return null;
    if (settings.macroTargets case final own?) return own;
    final needs = energy;
    return needs == null ? null : MacroTargets.suggested(needs);
  }

  /// [macroTargets] on [day]: with more carbs or fewer, when the lifter wants
  /// them to follow the workouts. [asTraining] asks as if it had one, or not.
  MacroTargets? macroTargetsOn(DateTime day, {bool? asTraining}) {
    final targets = macroTargets;
    return targets == null || !settings.macroCycling
        ? targets
        : targets.cycled(
            isTraining: asTraining ?? trainedOn(day),
            trainingDays: settings.trainingDays,
            floor: leastKcal,
          );
  }

  /// No suggestion goes under it: what the body uses at rest, and what is
  /// thought safe without a doctor.
  int get leastKcal =>
      math.max(EnergyNeeds.least(shape.sex), energy?.basal ?? 0);

  bool trainedOn(DateTime day) => _trainedDays.contains(epochDay(day));

  /// Fat needs no protein, so the fat-free mass counts when it was measured,
  /// not guessed from the waist.
  ProteinNeed get proteinNeed => switch (settings.goal) {
    BodyGoal.leaner when !isLeanEnough =>
      composition != null &&
              (shape.bodyFatSource == BodyFatSource.logged ||
                  shape.bodyFatSource == BodyFatSource.tape)
          ? ProteinNeed.ofLean(composition!.leanKg)
          : const ProteinNeed.perKg(2),
    BodyGoal.health => const ProteinNeed.perKg(1.6),
    _ => const ProteinNeed.perKg(1.8),
  };

  /// Grams; from the weight alone while the rest of the profile is missing.
  int get proteinTarget =>
      macroTargets?.protein ??
      (weightKg == null
          ? 100
          : proteinNeed.gramsFor(
              heightCm: shape.heightCm,
              weightKg: shape.weightKg,
            ));

  /// The protein that makes a meal count; null without a weight.
  int? get proteinPerMeal => weightKg == null
      ? null
      : proteinAMeal(heightCm: shape.heightCm, weightKg: shape.weightKg);

  int get fiberTarget => macroTargets?.fiber ?? MacroTargets.leastFiber;

  double get proteinProgress => (eaten.protein / proteinTarget).clamp(0, 1);

  /// How far what was [eaten] on [day] is along each macro's target, 0 to 1.
  Map<Macro, double> macroProgress(Macros eaten, DateTime day) => {
    Macro.protein: (eaten.protein / proteinTarget).clamp(0, 1),
    if (macroTargetsOn(day) case final targets?)
      for (final macro in const [Macro.carbs, Macro.fat])
        macro: targets[macro] == 0
            ? 0
            : (eaten[macro] / targets[macro]).clamp(0, 1),
  };

  /// The change a week in percent of the weight; not for under 18s.
  double? get weeklyPercent => isMinor || weeklyKg == null || trendKg == null
      ? null
      : weeklyKg! / trendKg! * 100;

  /// Eating less is not for someone already slim: their goal keeps the
  /// weight where it is.
  bool get isLeanEnough =>
      settings.goal == BodyGoal.leaner &&
      isComplete &&
      shape.bodyMassIndex < 21;

  /// Fat and the rest, by the best body fat there is; null for under 18s,
  /// and while the body fat is only a guess.
  BodyComposition? get composition =>
      isMinor ||
          !BodyShape.acceptsHeight(settings.heightCm) ||
          !BodyShape.acceptsWeight(weightKg) ||
          shape.bodyFatSource == BodyFatSource.guess
      ? null
      : BodyComposition(
          weightKg: trendKg ?? weightKg!,
          fatPercent: shape.bodyFat,
          heightCm: shape.heightCm,
          sex: shape.sex,
        );

  DayScore get score => DayScore(
    setsDone: workout?.done ?? 0,
    setsPlanned: workout?.planned ?? 0,
    habits: [
      for (final habit in habitList) habitCredit(habit),
      // No protein target under 18.
      if (!isMinor) proteinProgress,
    ],
    isRestDay: isRestDay,
  );

  static const _girthTypes = {
    BodyGirth.neck: [MeasurementType.neck],
    BodyGirth.chest: [MeasurementType.chest],
    BodyGirth.waist: [MeasurementType.waist],
    BodyGirth.hips: [MeasurementType.hips],
    BodyGirth.arm: [MeasurementType.leftArm, MeasurementType.rightArm],
    BodyGirth.thigh: [MeasurementType.leftThigh, MeasurementType.rightThigh],
    BodyGirth.calf: [MeasurementType.calves],
  };

  /// The measurement types a girth is read from: the figure is symmetric, so
  /// left and right are averaged.
  static List<MeasurementType> typesOf(BodyGirth girth) => _girthTypes[girth]!;

  /// The lifter's current shape, reading [BodyProvider] when present so the
  /// figure matches the Body screen and shares its [BodyAssets] cache.
  static BodyShape shapeOf(BuildContext context) {
    final user = context.watch<UserProvider>();
    final body = context.watch<BodyProvider?>();
    final settings = user.body;
    return BodyShape.resolve(
      sex: settings.sex ?? BodySex.male,
      heightCm: settings.heightCm,
      weightKg: user.currentWeight,
      girths: body == null
          ? const {}
          : {
              for (final girth in BodyGirth.values)
                girth: ?_girth(body, girth),
            },
      bodyFatPercent: body?.latest(MeasurementType.bodyFat)?.value,
    );
  }

  static double? _girth(BodyProvider body, BodyGirth girth) {
    final values = [
      for (final type in typesOf(girth))
        if (body.latest(type) case final entry?) entry.value,
    ];
    return values.isEmpty
        ? null
        : values.reduce((a, b) => a + b) / values.length;
  }

  static BodyState of(BuildContext context) => _of(
    context,
    body: context.watch<BodyProvider>(),
    user: context.watch<UserProvider>(),
    workouts: context.watch<WorkoutProvider>(),
    exercises: context.watch<ExerciseProvider>().exercises,
    namer: workoutNamerOf(context),
  );

  /// As it is now, outside a build: nothing is listened to.
  static BodyState read(BuildContext context) {
    final workouts = context.read<WorkoutProvider>();
    final library = context.read<ExerciseProvider>();
    return _of(
      context,
      body: context.read<BodyProvider>(),
      user: context.read<UserProvider>(),
      workouts: workouts,
      exercises: library.exercises,
      namer: workoutNamerFor(
        templates: workouts.templates,
        exercises: library.exercises,
        categories: library.categories,
      ),
    );
  }

  static BodyState _of(
    BuildContext context, {
    required BodyProvider body,
    required UserProvider user,
    required WorkoutProvider workouts,
    required List<Exercise> exercises,
    required WorkoutNamer namer,
  }) {
    final l10n = AppLocalizations.of(context);
    final now = BodyProvider.now();
    final settings = user.body;

    final library = {
      for (final e in exercises)
        if (e.id != null) e.id!: e,
    };

    // A workout logged for a past day isn't today's.
    final running = workouts.hasActiveWorkout && !workouts.isBackfill;
    // One left open for days isn't either: its sets count on the day they were
    // done. A workout across midnight still counts whole.
    final recent =
        running &&
        (isSameDay(workouts.activeWorkout!.date, now) ||
            now.difference(workouts.activeWorkout!.date).inHours < 12);
    Map<int, int> activeWithin(int days) {
      final counts = <int, int>{};
      if (!running) return counts;
      for (final set in workouts.currentSets) {
        if (!set.countsAsSet) continue;
        if (!recent && daysBetween(set.timestamp, now) >= days) continue;
        counts[set.exerciseId] = (counts[set.exerciseId] ?? 0) + 1;
      }
      return counts;
    }

    final active = activeWithin(1);
    final training = recent || active.isNotEmpty;

    final sets = <GlowPeriod, Map<BodyRegion, SetCount>>{};
    for (final period in GlowPeriod.values) {
      final byExercise = activeWithin(period.days);
      for (final session in body.sessions) {
        final age = daysBetween(session.date, now);
        if (age < 0 || age >= period.days) continue;
        session.workingSets.forEach(
          (id, count) => byExercise[id] = (byExercise[id] ?? 0) + count,
        );
      }
      sets[period] = setCountsPerRegion(byExercise, library);
    }
    MuscleWork workOf(DateTime at, Map<int, int> byExercise) => (
      at: at,
      sets: {
        for (final MapEntry(key: region, value: count) in setCountsPerRegion(
          byExercise,
          library,
        ).entries)
          region: count.effective,
      },
    );

    final lastDone = <int, DateTime>{};
    for (final session in body.sessions) {
      for (final id in session.exerciseIds) {
        lastDone[id] = session.date;
      }
    }

    final today = [
      for (final session in body.sessions)
        if (isSameDay(session.date, now)) session,
    ];
    final monday = startOfWeek(now);
    final thisWeek = body.sessions
        .where((s) => !s.date.isBefore(monday))
        .length;
    final first = body.firstWorkout;

    return BodyState._(
      settings: settings,
      now: now,
      shape: BodyShape.resolve(
        sex: settings.sex ?? BodySex.male,
        heightCm: settings.heightCm,
        weightKg: user.currentWeight,
        girths: {
          for (final girth in BodyGirth.values) girth: ?_girth(body, girth),
        },
        bodyFatPercent: body.latest(MeasurementType.bodyFat)?.value,
      ),
      weightKg: user.currentWeight,
      trendKg: body.weightTrend.lastOrNull?.kg,
      weeklyKg: weeklyRate(body.weightTrend, today: epochDay(now)),
      habits: body.today,
      eaten: body.macrosOn(now),
      workoutOf: () => _workout(
        l10n: l10n,
        namer: namer,
        body: body,
        workouts: workouts,
        library: library,
        running: running,
        active: active,
        today: today,
        rotation: user.templateRotation,
        now: now,
      ),
      // Nor with a workout open, however old: it is on the page as running.
      isRestDay:
          !running && today.isEmpty && thisWeek >= user.weeklyWorkoutGoal,
      activeWeeks: _activeWeeks(
        body.workoutDays,
        epochDay(now),
        running: training,
      ),
      isExperienced: first != null && daysBetween(first, now) >= 365,
      library: library,
      lastDone: lastDone,
      sets: sets,
      work: [
        for (final session in body.sessions)
          if (!session.date.isAfter(now) && daysBetween(session.date, now) < 14)
            workOf(session.date, session.workingSets),
        if (active.isNotEmpty) workOf(now, active),
      ],
      body: body,
      trainedDays: training
          ? {...body.workoutDays, epochDay(now)}
          : body.workoutDays,
    );
  }

  /// Seven-day spans back from today, each with a workout. The current one
  /// may still be empty.
  static int _activeWeeks(
    Set<int> workoutDays,
    int today, {
    required bool running,
  }) {
    final weeks = {
      if (running) 0,
      for (final day in workoutDays)
        if (day <= today) (today - day) ~/ 7,
    };
    var count = weeks.contains(0) ? 1 : 0;
    for (var week = 1; weeks.contains(week); week++) {
      count++;
    }
    return count;
  }

  /// The running workout, else today's finished one, else the template to do
  /// next (the Coach tab's rule).
  static TodayWorkout? _workout({
    required AppLocalizations l10n,
    required WorkoutNamer namer,
    required BodyProvider body,
    required WorkoutProvider workouts,
    required Map<int, Exercise> library,
    required bool running,
    required Map<int, int> active,
    required List<TrainedSession> today,
    required bool rotation,
    required DateTime now,
  }) {
    final energy = body.today.energy;
    int planned(int id, int? count) {
      final usual = count ?? _usualSets(body.sessions, id) ?? 3;
      return setsForEnergy(usual, energy);
    }

    if (running) {
      final workout = workouts.activeWorkout!;
      return TodayWorkout(
        title: workout.name ?? l10n.homeWorkoutInProgress,
        isRunning: true,
        lifts: [
          for (final id in workouts.getCurrentWorkoutExercises())
            if (library[id] case final exercise?)
              (
                exercise: exercise,
                planned: planned(id, workouts.plannedSetsFor(id)),
                done: active[id] ?? 0,
              ),
        ],
      );
    }

    if (today.isNotEmpty) {
      final sets = <int, int>{};
      for (final session in today) {
        session.workingSets.forEach(
          (id, count) => sets[id] = (sets[id] ?? 0) + count,
        );
      }
      return TodayWorkout(
        title: workoutTitleText(
          l10n,
          namer.titleFor(
            name: today.last.name,
            workingSets: today.last.workingSets,
            templateId: today.last.templateId,
          ),
        ),
        isDone: true,
        lifts: [
          for (final MapEntry(key: id, value: count) in sets.entries)
            if (library[id] case final exercise?)
              (exercise: exercise, planned: count, done: count),
        ],
      );
    }

    final templates = [
      for (final t in workouts.templates)
        if (t.id != null)
          PlanTemplate(
            id: t.id!,
            name: t.name,
            exerciseIds: [
              for (final id in t.exerciseIds)
                if (library[id] case final e? when !e.isArchived) id,
            ],
            setCounts: {for (final id in t.exerciseIds) id: ?t.setCountFor(id)},
          ),
    ];
    final pick = const TodayPlanner().pick(
      templates: templates,
      sessions: body.sessions,
      muscleGroups: {for (final e in library.values) e.id!: e.muscleGroups},
      now: now,
      rotation: rotation,
    );
    if (pick == null) return null;
    final template = templates.firstWhere((t) => t.id == pick.templateId);
    return TodayWorkout(
      title: template.name,
      templateId: template.id,
      lifts: [
        for (final id in template.exerciseIds)
          (
            exercise: library[id]!,
            planned: planned(id, template.setCounts[id]),
            done: 0,
          ),
      ],
    );
  }

  /// The working sets the lifter did of an exercise the last few times.
  static int? _usualSets(List<TrainedSession> sessions, int id) {
    final counts = [
      for (final session in sessions.reversed) ?session.workingSets[id],
    ].take(4).toList();
    return counts.isEmpty
        ? null
        : (counts.reduce((a, b) => a + b) / counts.length).round();
  }
}
