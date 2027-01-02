-- The schema as shipped in version 20 (1.45.0 to 1.47.0). Frozen: never edit it.
CREATE TABLE user_profiles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        createdDate TEXT NOT NULL,
        currentWeight REAL,
        weightUnit TEXT NOT NULL DEFAULT 'kg',
        themeMode TEXT NOT NULL DEFAULT 'system',
        defaultBarWeightKg REAL NOT NULL DEFAULT 20.0,
        accentColorLight INTEGER,
        accentColorDark INTEGER,
        highlightColorLight INTEGER,
        highlightColorDark INTEGER,
        weeklyWorkoutGoal INTEGER NOT NULL DEFAULT 3,
        homeLayout TEXT,
        autoBackupEnabled INTEGER NOT NULL DEFAULT 1,
        lastBackupAt TEXT,
        progressDateRange TEXT,
        lastProgressExerciseId INTEGER,
        restTimerSeconds INTEGER,
        partialRepsEnabled INTEGER NOT NULL DEFAULT 0,
        rpeEnabled INTEGER NOT NULL DEFAULT 0,
        targetWeight REAL,
        targetWeightStart REAL,
        workoutReminderDays TEXT,
        workoutReminderMinutes INTEGER NOT NULL DEFAULT 1080,
        weighInReminderDays TEXT,
        weighInReminderMinutes INTEGER NOT NULL DEFAULT 450,
        notificationSoundEnabled INTEGER NOT NULL DEFAULT 1,
        coachEnabled INTEGER NOT NULL DEFAULT 1,
        languageCode TEXT,
        readinessPrompt INTEGER NOT NULL DEFAULT 0,
        coachGoal TEXT NOT NULL DEFAULT 'balanced',
        templateRotation INTEGER NOT NULL DEFAULT 0,
        sex TEXT,
        birthYear INTEGER,
        heightCm REAL,
        bodyGoal TEXT,
        trainingDays INTEGER,
        equipment TEXT,
        priorityMuscles TEXT,
        bodyLight TEXT,
        kcalGoal INTEGER,
        proteinGoal INTEGER,
        fatGoal INTEGER,
        waterUnit TEXT,
        waterGlassMl REAL,
        waterTrainingExtra INTEGER NOT NULL DEFAULT 0,
        hideCalories INTEGER NOT NULL DEFAULT 0,
        hideDayScore INTEGER NOT NULL DEFAULT 0,
        macroCycling INTEGER NOT NULL DEFAULT 0,
        adaptiveTdee INTEGER NOT NULL DEFAULT 1,
        habitReminderDays TEXT,
        habitReminderMinutes INTEGER NOT NULL DEFAULT 1260
      );
CREATE TABLE exercise_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        description TEXT,
        colorValue INTEGER NOT NULL
      );
CREATE TABLE exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        categoryId INTEGER NOT NULL,
        instructions TEXT,
        muscleGroups TEXT,
        isWeightBased INTEGER NOT NULL DEFAULT 1,
        isTimeBased INTEGER NOT NULL DEFAULT 0,
        isRepsBased INTEGER NOT NULL DEFAULT 1,
        isFavorite INTEGER NOT NULL DEFAULT 0,
        usesPlateCalculator INTEGER NOT NULL DEFAULT 0,
        barWeightKg REAL,
        repsBothSides INTEGER NOT NULL DEFAULT 0,
        archivedAt TEXT,
        loadType TEXT NOT NULL DEFAULT 'external',
        restSeconds INTEGER,
        repMin INTEGER,
        repMax INTEGER,
        targetRpe REAL,
        FOREIGN KEY (categoryId) REFERENCES exercise_categories (id)
      );
CREATE TABLE workout_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        name TEXT,
        categoryId INTEGER,
        notes TEXT,
        duration INTEGER,
        isCompleted INTEGER NOT NULL DEFAULT 0,
        templateId INTEGER,
        FOREIGN KEY (categoryId) REFERENCES exercise_categories (id)
      );
CREATE TABLE exercise_sets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        workoutSessionId INTEGER NOT NULL,
        exerciseId INTEGER NOT NULL,
        setNumber INTEGER NOT NULL,
        weight REAL,
        reps INTEGER,
        duration INTEGER,
        notes TEXT,
        timestamp TEXT NOT NULL,
        isWarmup INTEGER NOT NULL DEFAULT 0,
        isPersonalRecord INTEGER NOT NULL DEFAULT 0,
        partialReps INTEGER,
        rpe REAL,
        FOREIGN KEY (workoutSessionId) REFERENCES workout_sessions (id) ON DELETE CASCADE,
        FOREIGN KEY (exerciseId) REFERENCES exercises (id)
      );
CREATE TABLE weight_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        weight REAL NOT NULL,
        date TEXT NOT NULL,
        notes TEXT
      );
CREATE TABLE workout_templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        categoryId INTEGER,
        notes TEXT,
        exerciseIds TEXT,
        createdDate TEXT NOT NULL,
        exerciseGroupIds TEXT,
        setCounts TEXT,
        sortOrder INTEGER,
        FOREIGN KEY (categoryId) REFERENCES exercise_categories (id)
      );
CREATE TABLE workout_exercise_groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        workoutSessionId INTEGER NOT NULL,
        exerciseId INTEGER NOT NULL,
        groupId INTEGER NOT NULL,
        groupOrder INTEGER NOT NULL,
        FOREIGN KEY (workoutSessionId) REFERENCES workout_sessions (id),
        FOREIGN KEY (exerciseId) REFERENCES exercises (id)
      );
CREATE TABLE body_measurements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        value REAL NOT NULL,
        date TEXT NOT NULL,
        notes TEXT
      );
CREATE INDEX idx_exercise_sets_workout ON exercise_sets (workoutSessionId);
CREATE INDEX idx_exercise_sets_exercise ON exercise_sets (exerciseId);
CREATE INDEX idx_weight_entries_date ON weight_entries (date);
CREATE INDEX idx_workout_sessions_date ON workout_sessions (date);
CREATE INDEX idx_workout_templates_createdDate ON workout_templates (createdDate);
CREATE INDEX idx_workout_exercise_groups_workout ON workout_exercise_groups (workoutSessionId);
CREATE UNIQUE INDEX idx_workout_exercise_groups_unique ON workout_exercise_groups (workoutSessionId, exerciseId);
CREATE INDEX idx_body_measurements_type_date ON body_measurements (type, date);
CREATE TABLE coach_feedback (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        workoutSessionId INTEGER NOT NULL,
        exerciseId INTEGER NOT NULL,
        date TEXT NOT NULL,
        action TEXT NOT NULL,
        weightKg REAL NOT NULL,
        repsMin INTEGER NOT NULL,
        repsMax INTEGER NOT NULL,
        rating INTEGER NOT NULL,
        FOREIGN KEY (workoutSessionId) REFERENCES workout_sessions (id) ON DELETE CASCADE,
        FOREIGN KEY (exerciseId) REFERENCES exercises (id)
      );
CREATE UNIQUE INDEX idx_coach_feedback_unique ON coach_feedback (workoutSessionId, exerciseId);
CREATE TABLE readiness (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        workoutSessionId INTEGER NOT NULL,
        date TEXT NOT NULL,
        sleep INTEGER NOT NULL,
        soreness INTEGER NOT NULL,
        energy INTEGER NOT NULL,
        score INTEGER NOT NULL,
        FOREIGN KEY (workoutSessionId) REFERENCES workout_sessions (id) ON DELETE CASCADE
      );
CREATE UNIQUE INDEX idx_readiness_workout ON readiness (workoutSessionId);
CREATE TABLE daily_habits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day TEXT NOT NULL,
        water REAL,
        sleep REAL,
        steps REAL,
        energy INTEGER
      );
CREATE UNIQUE INDEX idx_daily_habits_day ON daily_habits (day);
CREATE TABLE foods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        perPortion INTEGER NOT NULL DEFAULT 0,
        kcal REAL NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL,
        fiber REAL NOT NULL DEFAULT 0
      );
CREATE TABLE food_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day TEXT NOT NULL,
        catalogKey TEXT,
        foodId INTEGER,
        name TEXT NOT NULL,
        amount REAL,
        perPortion INTEGER NOT NULL DEFAULT 0,
        kcal REAL NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL,
        fiber REAL NOT NULL DEFAULT 0,
        mealSlot TEXT
      );
CREATE INDEX idx_food_entries_day ON food_entries (day);
CREATE TABLE habit_definitions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        key TEXT,
        name TEXT NOT NULL,
        icon TEXT,
        kind TEXT NOT NULL,
        unit TEXT,
        target REAL NOT NULL,
        step REAL NOT NULL DEFAULT 1,
        weeklyTarget INTEGER NOT NULL DEFAULT 6,
        cue TEXT,
        pinned INTEGER NOT NULL DEFAULT 0,
        sortOrder INTEGER NOT NULL DEFAULT 0,
        archivedAt TEXT
      );
CREATE UNIQUE INDEX idx_habit_definitions_key ON habit_definitions (key);
CREATE TABLE habit_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day TEXT NOT NULL,
        habitId INTEGER NOT NULL,
        value REAL NOT NULL
      );
CREATE UNIQUE INDEX idx_habit_logs_day ON habit_logs (day, habitId);
CREATE INDEX idx_habit_logs_habit ON habit_logs (habitId, day);
CREATE TABLE meal_templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        sortOrder INTEGER NOT NULL DEFAULT 0
      );
CREATE TABLE meal_template_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        templateId INTEGER NOT NULL,
        catalogKey TEXT,
        foodId INTEGER,
        name TEXT NOT NULL,
        amount REAL,
        perPortion INTEGER NOT NULL DEFAULT 0,
        kcal REAL NOT NULL,
        protein REAL NOT NULL,
        carbs REAL NOT NULL,
        fat REAL NOT NULL,
        fiber REAL NOT NULL DEFAULT 0,
        sortOrder INTEGER NOT NULL DEFAULT 0
      );
CREATE INDEX idx_meal_template_items_template ON meal_template_items (templateId);

