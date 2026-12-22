# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

PlateLog (Dart package `gym_app`, Android application ID `com.slp.platelog`) is a Flutter workout-tracking app (SQLite-backed, offline-first, Android only: there is no `ios/` folder and iOS was never set up). It tracks exercises, workout sessions/sets, body weight, progress charts/analytics, and includes an Android home-screen heatmap widget and rest-timer notifications.

## Commands

- Install deps: `flutter pub get`
- Run app: `flutter run`
- Static analysis: `flutter analyze`
- Run full test suite: `flutter test`
- Run a single test file: `flutter test test/path/to/file_test.dart`
- Build Android release (Play upload), only when the owner asks: `tool/build_release.sh` (clean `main`, runs `tool/release_check.sh`, stamps the commit into About, records the hashes in `docs/RELEASES.md`); `tool/build_release.sh tag` after the release gates pass. A bare `flutter build appbundle --release` works but shows "dev" in About and leaves no record.
- Release checks alone: `tool/release_check.sh`. The permission allowlist is in `tool/check_release_manifest.py`; CI runs it on the merged release manifest.
- Regenerate icons: edit and run `tool/make_icon.py` (needs Pillow + numpy), then `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`. `assets/icon/play_store_512.png` is the Play Store listing icon.

CI (`.github/workflows/ci.yml`, Flutter pinned to 3.50.3) runs on every push: `flutter analyze --fatal-infos` and `flutter test`; the coach guard (below); the release-manifest permission check; and `flutter build apk --debug`, kept as the `platelog-debug-apk` artifact for 7 days. Analyze must stay at zero issues, infos included. Still run `flutter analyze` and `flutter test` locally before considering a change done. There is no mocking library in the project; data-layer tests use real SQLite via `sqflite_common_ffi` instead of mocking the database.

- **Coach guard:** `test/fixtures/synthetic_history.json` is a made-up backup written by `tool/make_synthetic_history.dart` (seeded, no personal data; it restores in the app like any backup). CI regenerates it and runs `tool/coach_backtest.dart` and `--sets` on it; the output must match `test/fixtures/synthetic_backtest.md` and `synthetic_backtest_sets.md` byte for byte. A change that moves the coach on purpose regenerates them in the same commit (commands in `ci.yml`). The real-data baselines live on the dev box only.
- **Imports:** Flutter 3.50 deprecates `package:flutter/material.dart`; import `package:material_ui/material_ui.dart` (a hosted fork of the Material library, in `pubspec.yaml`). Its types are not the legacy library's, so a dependency built on the legacy library (`fl_chart`, `flutter_body_atlas`, `google_fonts`) doesn't see the app's `Theme`; today none of them needs it on Android. Check that again before adding a UI package (`docs/plans/07-code-health.md`, Q1).
- **Widget tests:** `test/flutter_test_config.dart` preloads every Inter weight before any test, because the first google_fonts load ends with a late "system fonts changed" frame that fails whichever test triggered it. Add a weight there if the theme starts using a new one.
- **Formatting:** much of the code is not `dart format`ted, and a format-on-save editor or hook reflows a whole file. In a file that isn't formatted already (`dart format -o none --set-exit-if-changed <file>`), change only the lines you mean to (an exact-text patch), so diffs stay reviewable. Every text file is LF (`.gitattributes`).

## Architecture

### Layering

UI (`screens/`, `widgets/`, `dialogs/`) → Provider (`ChangeNotifier` state) → Repository (`services/*_repository.dart`) → `DatabaseHelper` (`lib/services/database_helper.dart`, sqflite) → SQLite.

- `DatabaseHelper` is a singleton owning generic CRUD, schema creation/migration, and full-data export/clear. Table-specific repositories (`WorkoutRepository`, `ExerciseRepository`, `WeightRepository`, `WorkoutTemplateRepository`, `MeasurementRepository`) wrap it and encode domain rules that don't belong in the generic layer (e.g. refusing to delete a category still referenced by exercises, cascading set deletes on workout delete — since real FK enforcement is deliberately off).
- Four `ChangeNotifier` providers are registered in `main.dart`'s root `MultiProvider`: `UserProvider` (profile/settings/theme), `ExerciseProvider` (library + categories), `WorkoutProvider` (active workout + history + templates), `ProgressProvider` (charts/analytics/heatmap data). `RestTimerController` is also root-registered (not "Provider"-suffixed by convention, since it owns behavior/a ticker rather than loaded data) so the rest timer survives tab navigation.
- App startup (`lib/main.dart`): `AppInitializer` awaits `UserProvider.initialize()` first (the other providers need its persisted date range/settings), then loads `ExerciseProvider`/`WorkoutProvider`/`ProgressProvider` in parallel, fires notification init and the home-widget refresh unawaited, then removes the native splash screen.

### Database migrations (`lib/services/database_helper.dart`)

Schema is versioned (`_databaseVersion`); `_onUpgrade` uses a chain of non-exclusive `if (oldVersion < N)` blocks so a device several versions behind replays every intermediate `_upgradeToVN`. Each `_upgradeToVN` is append-only and must never be edited after shipping — `_createTables` always reflects the current fresh-install schema. Foreign keys are never enforced (`PRAGMA foreign_keys` stays off), so cascading deletes are handled explicitly in the repository layer. `test/database_migration_test.dart` freezes each prior schema version as literal SQL and must never be edited to match later schema changes — see the doc comment at the top of `database_helper.dart` for the exact checklist to follow when bumping the schema version. The same goes for `test/fixtures/schema_v8.sql` and `schema_v10.sql`, the shipped schemas that `test/upgrade_chain_test.dart` fills with a whole history and upgrades to the current one.

`test/performance/long_history_test.dart` holds the time budgets on five years of history (`docs/quality-bar.md`). When one fails, look for the query that grew before raising it.

### Native platform integration

- Android home-screen widget: `HomeWidgetService` (`lib/services/home_widget_service.dart`) renders the app's own heatmap painter off-tree to a PNG (`home_widget` package) and pushes it plus theme colors to `HeatmapWidgetProvider.kt` (`android/app/src/main/kotlin/com/slp/platelog/HeatmapWidgetProvider.kt`), which tints a native card around the bitmap. There is no iOS equivalent.
- Rest timer notifications: `NotificationService` (`lib/services/notification_service.dart`) schedules an OS alarm for when the app is backgrounded and shows an ongoing, controllable notification (Pause/Resume/±15s). Background button taps run on a separate isolate with no app memory access and forward the action id via `IsolateNameServer`/`SendPort` back to the live isolate, where `main.dart` maps it onto `RestTimerController` calls. The same service schedules the weekly workout/weigh-in reminders (`syncReminders`, driven by `UserProvider`) as repeating wall-clock notifications, which is why `flutter_timezone` sets `tz.local` at init.
- Personal records ("New best") use the rep rule in `lib/utils/personal_records.dart`: a set is a record if no earlier non-warm-up set had both ≥ weight and ≥ reps. The v8 migration has a frozen copy of that rule for its backfill; change the live rule there, never the migration.

### Constraints worth knowing before touching dependencies or Android build config

- `flutter_body_atlas` (muscle map) sets the Flutter/Dart SDK floor (`flutter: ">=3.38.0"`, `sdk: ^3.13.2` in `pubspec.yaml`) — this is what pulled the whole Android toolchain forward (AGP, compileSdk, Kotlin/Java 17). Don't lower it without checking that package's requirement.
- `android/build.gradle` forces every subproject's `compileSdk` up to a floor via an `afterEvaluate` hook, because `media_store_plus` hardcodes an old `compileSdkVersion`. `targetSdk` is 36 (Google Play's floor), which enforces edge-to-edge on Android 15+: pushed screens pass `SystemNavBarSpacer` as `bottomNavigationBar` so content clears the system nav bar, and bottom sheets must pad by `MediaQuery.paddingOf(context).bottom` (or use `SafeArea`). Tab screens are covered by the shell's `NavigationBar`.
- Release builds are signed with the upload key from `android/key.properties` + `android/app/upload-keystore.jks` (both gitignored; never commit them). Without those files the build silently falls back to debug signing, which Play rejects.

### Localisation and the coach

- Strings for new UI go into `lib/l10n/app_en.arb` **and** `lib/l10n/app_it.arb` (gen-l10n, `l10n.yaml`; `AppLocalizations.of(context)`); `test/l10n/arb_parity_test.dart` fails if a key or placeholder is missing from Italian. The language is `user_profiles.languageCode` (null = follow the system), applied via `MaterialApp.locale`. The whole app ships in English and Italian (N7 of `docs/COACH_V2.md`): no user-facing literal in Dart. Code without a `BuildContext` (notifications, the home-screen widget image, the PDF, number formatting) reads `AppLocale.l10n` / `AppLocale.decimalSeparator` (`lib/l10n/app_locale.dart`, kept in step by `MaterialApp.builder`; its `changes` notifier re-renders the widget and re-schedules reminders). Dates go through `L10nFormat` (intl), model enums through `lib/l10n/enum_labels.dart`. Stored text never changes: default muscle groups and categories are translated at display time by `lib/l10n/data_labels.dart` (keyed by the English name; custom ones show as typed), exercise names show as stored. Decimals display with the language's separator and parse either. `test/l10n/italian_smoke_test.dart` walks every tab in Italian on a 360 dp phone: keep it green when adding screens.
- The progressive-overload coach (`docs/COACH.md`) keeps its maths in `lib/coach/`, which is pure Dart with no Flutter imports, so `tool/coach_backtest.dart` can run it with `dart run`. The engine returns reason codes, never text. Its only stored state is the lifter's optional ratings (`coach_feedback`, schema v10), passed to `ProgressionEngine.analyze` like the history; with no ratings the rules are exactly the stateless ones, so `tool/coach_backtest.dart` output must not change. The Settings switch is `user_profiles.coachEnabled`, read through `CoachProvider.enabled`.
- The in-workout layer (`ProgressionEngine.nextSet`, `lib/coach/next_set.dart`, `docs/COACH.md` § 10) re-plans the next set from today's sets. It must never change `analyze`. `tool/coach_backtest.dart --sets` scores it set by set (`tool/coach_backtest_sets.dart`). Like every backtest report, its output holds personal data and goes outside the repo.
- The Coach tab (`lib/widgets/coach/coach_tab.dart`, `docs/COACH.md` §§ 11–13) replaced the Weight tab; body weight is logged from Progress → Body Weight. The weekly review's dismissals, the deload weeks and the training block the lifter started live in SharedPreferences (`CoachReviewStore`); since 1.8.0 every JSON export carries exactly those three keys under `"prefs"` (`BackupService.backedUpPrefs`, a whitelist: never add a purchase entitlement to it). Deload weeks found in the history cover a restore from an older backup; `analyze` without `deloadWeeks` must stay the per-lift rules exactly.
- The training goal (`docs/COACH.md` § 15, schema v13 `user_profiles.coachGoal`) only picks a `CoachConfig` (`CoachConfig.forGoal`); Balanced is the default config exactly, so the backtests don't move. A training block (`coach_block` in `CoachReviewStore`) is a few weeks whose last one is saved as a planned deload week, so § 13 runs it. `exercises.repsBothSides` (schema v14) marks lifts logged as the total of both sides; the goal's rep limits then apply per side.
- Templates (plan 4, `docs/plans/04-templates-and-programs.md`, schema v15): `workout_templates.setCounts` is a list parallel to `exerciseIds` (the same encoding as `exerciseGroupIds`), `sortOrder` is the list order (null = newest first), `workout_sessions.templateId` remembers the template a workout started from, and `user_profiles.templateRotation` switches the Coach tab's pick to list order. A template's set count only changes where the coach says "planned sets done", never a weight or a rep target.
- The readiness check-in (`docs/COACH.md` § 14, schema v12 `readiness`, switch `user_profiles.readinessPrompt`) only shifts the workout's session plan through `ProgressionEngine.withReadiness`, applied by `CoachProvider.sessionReportFor`; `analyze` never sees it.

### Data safety (plan 2, `docs/DATA_SAFETY.md`)

- Every JSON export goes through `BackupService.exportAll` (tables + `"prefs"` + `"integrity"`), and the app's wholesale changes through `BackupService.restoreUndoable` / `clearUndoable` / `mergeUndoable` / `resetCoachUndoable`, which snapshot the database first (`DbSnapshots`) so Settings → Backups can undo for 7 days. `BackupService.restore` alone is the bare import (tests, and the inside of the undoable one). A clear also clears the backed-up prefs (Undo puts them back), and all three drop the backfill mark.
- After the database is replaced, reload with `providerReloader(context)`, read **before** the first `await` (`lib/screens/settings/restore_flow.dart`), so the reload runs even if the screen is gone; it also resets `CoachProvider`'s per-workout caches.
- Anything that starts a workout from a list of exercise ids (a template, a repeat, the restart rebuild) skips archived exercises.
- The database opens through `DatabaseHelper.openWithSafetyNet`: a snapshot before any upgrade, put back if it throws, then `DatabaseOpenFailure` and the safe-mode screen. Keep `upgradeFaultForTesting` as the last line of `_onUpgrade`.
- A backup file is read only through `BackupService.readBackup` / `readBackupBytes`, which run `BackupInspector` (`lib/services/backup_inspector.dart`, pure Dart): errors refuse the file, warnings show in the restore dialog. A schema change also updates its `columns`, `tableSince` and `uniqueKeys` (`backup_inspector_test.dart` compares them with the real schema). Never make it stricter on files already out there: every version since v1 must still load.
- A JSON backup is written only through `BackupService` (`run`, `exportToDownloads`, `writeSafetyCopy`), which reads it back and throws or returns a `BackupFailure` (`lib/services/backup_verification.dart`; `backupFailureText` localises it). Never call `ExportService.exportToDownloads` for one. The last check is the pref `backup_last_verified`, which no backup carries. The MediaStore plugin never answers when it throws on the Android side, so storage calls go through `storageTimeout`.
- A restore is tried out first: `confirmAndRestore` runs `BackupService.trialRestore`, which loads the backup into `DatabaseHelper.withTrialDatabase` through the same `_load` as `restore`. Anything a restore does to the tables goes in `_load` and takes the database as an argument (`into:` / `on:`); a repository call without it would write to the lifter's data during a trial (`trial_restore_test.dart` compares the live file byte for byte).
- Those changes and `undo` run on a journal (`BackupService._change` → `_complete`, `lib/services/data_journal.dart`): written before the data changes, closed last, and picked up by `resumeInterrupted` in `main.dart` before any provider reads. Every step in `_complete` must be safe to run twice, take what it needs from `DataChange.arguments` (JSON values), and be followed by a `ChangeStage`; `interrupted_change_test.dart` kills and fails every operation at every stage. Never leave the journal open while the app keeps running. A new wholesale change is a new `ChangeOperation`, not its own snapshot code.
- `DatabaseConsistency.check(db)` (`lib/services/database_consistency.dart`, read-only) is the stand-in for foreign keys: orphans, template ids, one active workout, future or duplicate sets. Reuse it rather than writing another orphan query; a new check also needs its text in `system_health_screen.dart`. Stored record flags follow `recordRuleVersion` (`lib/metrics/metrics.dart`): bump it when the record rule changes and `WorkoutRepository.ensureRecordRuleCurrent` redoes them once at startup.
- Settings → System health (`lib/services/system_health.dart`): `SystemHealth.diagnostics` is text the lifter may send to someone, so it never holds names, notes, file names, sample ids or error details, and counts only when ticked. Each value is read on its own and is null when unknown.
- Exercises with sets are archived (`exercises.archivedAt`, schema v16), never deleted: `ExerciseProvider.exercises` holds every exercise so names resolve; anything the lifter picks from uses `activeExercises`. A restore repairs sets whose exercise row is missing (`ExerciseRepository.repairOrphanedSets`).
- Tests: `DbSnapshots` writes to a temp folder (set in `test/flutter_test_config.dart`); backups take a `BackupFileStore` (`BackupService.store` for the dated copies, `rootStore` for the rest; `test/helpers/folder_backup_store.dart`, with `FaultyStore` for storage that loses or cuts files).

### History (plan 3, `docs/plans/03-history-management.md`)

- Unnamed workouts **show** a derived name, never stored: `lib/utils/workout_naming.dart` (pure rules, reusing `TodayPlanner.sessionMatchesTemplate`) and `lib/l10n/workout_title.dart` (`workoutDisplayName`, `workoutNamerOf`). Use it wherever a workout's name is shown.
- History searches in SQL (`WorkoutRepository.searchWorkouts`, paged); it doesn't read `WorkoutProvider.workoutHistory`.
- A workout logged after the fact is the active workout with `WorkoutProvider.isBackfill` (the id is in SharedPreferences, `backfill_workout_id`). Its sets are stamped from `backfillStart`, never `DateTime.now()`, and the coach plans for it with `asOf` (history before its date). Anything new on the workout screen that times, notifies or reads "now" must check `isBackfill`.

### Bodyweight and assisted lifts (plan 5, `docs/plans/05-bodyweight-lifts.md`)

- `exercises.loadType` (schema v17, `LoadType` in `lib/models/exercise.dart`): `external`, `bodyweight` (the logged weight is added load; under 1 kg reads as none) or `assisted` (the logged weight is the assistance, more is easier). Show a logged weight with `formatLoad` (`lib/l10n/load_format.dart`: "BW + 10 kg", "BW − 25 kg"), never `formatWeight`, wherever the exercise can be bodyweight or assisted.
- The coach runs these on effective load through `BodyLoad` (`lib/coach/body_load.dart`, `docs/COACH.md` § 16): `CoachAnalysis.report` is in logged numbers, `engineReport` and `history` in effective load; anything that feeds the engine (readiness shift, `nextSet`, ratings) goes through the engine side and back. External lifts never touch it, so the coach guard can't move.
- Records on an assisted lift compare on the negated weight (less help is the harder set); volume counts bodyweight and assisted lifts by sets everywhere. The shared calculations live in `lib/metrics/metrics.dart` (pure Dart, `docs/CALCULATIONS.md`): `volumeWeightSql` in SQL (Analytics, the workouts CSV) and `setVolume` / `ExerciseSet.volumeFor(loadType)` in Dart (History, Workout Details, the PDF). Never sum `ExerciseSet.volume` for a total, and never write a calculation a second time. `test/services/metrics_golden_test.dart` pins every derived figure on the synthetic history: a change that moves a number on purpose regenerates `test/fixtures/metrics_golden.json` (`UPDATE_GOLDENS=1`) in the same commit.

## Existing documentation

- `docs/roadmap-2026-12.md` is the plan of record (phases P1–P4, status in section H). `docs/quality-bar.md` is the gate for every milestone and release; `docs/device-checks.md` is the one device checklist (smoke set + groups).
- `docs/plans/` holds the improvement plans written after 1.6.2: `README.md` is the index, the recommended order and the rules every plan follows (schema numbering, the coach guard, where personal data lives). Each plan has its milestones, a progress log and open questions.
- `docs/COACH.md` is the coach's rules as built; `docs/COACH_V2.md` the finished coach v2 plan (N0–N9).
- `docs/FLUTTER_UPGRADE.md` covers the 3.50 upgrade and the Kotlin/plugin watch.
- `docs/CALCULATIONS.md` defines every number the app shows (volume, e1RM, records, effective load) and lists the known divergences.
- `docs/DATA_SAFETY.md` is what the app keeps, where, for how long, and how to undo.
- `HANDOFF.md` is the state at the end of the last working session.

## Conventions

- snake_case file names, lowerCamelCase methods, PascalCase types; relative imports within `lib/`.
- Errors are surfaced via `debugPrint` + `SnackBar`, not exceptions bubbling to a global handler.
