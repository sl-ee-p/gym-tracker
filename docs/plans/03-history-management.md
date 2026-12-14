# Plan 3: history management

**Goal:** you can fix a past workout (delete it, rename it, change its date or notes), log one you forgot, and find things in history.

**Version:** 1.9.0 (+36; plan 2 took 1.8.0). **Schema:** none (`workout_sessions` already has `date`, `name`, `notes`, `duration`, `isCompleted`).

**Status (2026-12-14):** H1–H4 built on `feature/history` (branched from `feature/data-safety`, so it carries plan 2 too). H5 docs done; the device pass is still to do.

## What happens today (checked 2026-12-13)
- **Workout History** (`workout_history_screen.dart`) lists workouts with Repeat and a refresh button. There is no search, no filter and no delete.
- **Workout Details** (`workout_detail_screen.dart`) lets you edit a set (`showEditSetDialog`) and repeat the workout, but **you can't delete the workout, rename it, or change its date or notes**. A workout logged by mistake can only be removed by cancelling it while it is still running.
- **85 of the owner's 86 workouts have no name.** That makes history and the template matching harder to read (COACH_V2 open question 9).
- **You can't log a workout after the fact.** `startWorkout` always uses now.

## H1: edit and delete a past workout (medium)
- Workout Details app bar ⋮ menu with:
  - **Rename.** The dialog suggests a name, see H2.
  - **Change date and time.** A date picker, then a time picker. Sets keep their order, and their timestamps shift by the same offset.
  - **Notes.**
  - **Delete workout.** Confirm with the counts ("12 sets, 3 records").
- **Delete** reuses `WorkoutRepository.deleteWorkout`, which already removes sets, groups, readiness and feedback. After it: recompute PR flags for the affected exercises (a deleted record set promotes the next one), refresh the providers, re-render the home widget, and show a snackbar with **Undo**. Undo re-inserts the rows held in memory, in one transaction, with their original ids.
- **Changing the date** also recomputes PRs, because "earlier" changed.
- **Tests:**
  - Repository: delete then undo is byte-identical.
  - PR recompute after a delete and after a date move.
  - A widget test of the menu in IT.
- **Device:** on the debug phone, delete the N2 leftover test workout this way. That is a real use.

## H2: automatic workout names (medium)
- An unnamed workout **shows** a derived name and never stores it. Rules, in order:
  1. The template it matches. Use the N3 rule: by name, or at least half its exercises (min 2).
  2. The category most of its sets belong to: "Pull", "Push", "Legs", shown through `data_labels.dart`, so PPL stays English in IT as the owner chose.
  3. The top two muscle groups ("Chest · Triceps").
- History, Workout Details, the PDF and the weekly review's "Repeat the Nov 30 workout" all use it ("Repeat Push (30 Nov)").
- Rename (H1) stores a real name, which then wins.
- **Pure function** in `lib/utils/workout_naming.dart`. Tests run on synthetic sessions, and a replay over the owner's backup (`~/scratch/plan3/names.md`, kept out of the repo) shows how many get each rule.

## H3: log a past workout (medium)
- History → FAB "Log a past workout": pick the date and time, then the normal workout screen opens in a **backfill mode**.
- **In backfill mode:**
  - No rest timer, no rest notification, no readiness card.
  - The coach row shows the session plan as it was on that date. `analyze` gets the history before that date, which is the same as the backtest's cut-off.
  - Set timestamps run from the chosen start time.
- **Finish** asks for the duration (default 60 min). Auto-backup runs as usual.
- **Risk:** `WorkoutProvider` assumes the active workout is "now" in several places (the elapsed clock, the rest timer, `AppDate` defaults). Add an `asOf` field to the active workout and grep every `DateTime.now()` in the workout path. Only the ones that stamp data change.
- **Tests:** provider: backfill stamps its sets on the chosen date, records are computed in date order, and the coach plan uses the cut-off history.

## H4: search and filter history (medium)
- **A search field in History:**
  - It matches the workout name (stored or derived), notes, and the names of the exercises in it.
  - A filter row: exercise, category, date range (the existing `ProgressDateRange` chips), "with records" only.
  - Results are grouped by month, with a count per month.
- Do the query in SQL (a join on `exercise_sets` → `exercises`), with paging of 50. History is loaded whole today, which is fine at 86 workouts but not at 1,000.
- **Tests:** the repository query, and a widget test of a filter in IT.

## H5: wrap-up (low)
- docs, 1.9.0+36, HANDOFF, then a device pass in EN + IT: delete + undo, a date change that moves a record, a backfilled workout from last week and its coach row, a search by exercise, and the derived names in History.

## Progress log (2026-12-14, `feature/history`)
- **H1 (done):** Workout Details has a ⋮ menu: Rename (an empty name clears it, and the field's hint is the derived name), Change date and time (date picker, then time picker; the future is refused), Notes, Delete.
  - `WorkoutRepository.captureWorkout` / `deleteWorkoutKeepingRows` / `restoreWorkoutRows`: the rows of all five tables, put back with their ids in one transaction. The test checks every table is identical after delete + Undo.
  - `moveWorkout` shifts the sets' timestamps, the check-in's and the ratings' dates by the same offset and recomputes records.
  - After a delete or a move every provider reloads (which re-renders the home widget). The Undo snackbar lasts 8 s.
  - The one-field dialog went into `lib/dialogs/text_input_dialog.dart`: a controller disposed when the dialog's future completed crashed the closing animation.
- **H2 (done):** `lib/utils/workout_naming.dart` (pure) returns a `WorkoutTitle` kind; `lib/l10n/workout_title.dart` localises it and builds the namer from the providers.
  - The N3 rule is now `TodayPlanner.sessionMatchesTemplate`; of several matching templates the one sharing the most exercises wins.
  - "The category most of its sets belong to" is read as **strictly more working sets than any other category**; a tie falls through to the muscle groups (top two by working sets, ties by first seen).
  - Used in History, Home's recent list, Workout Details, the PDF and the weekly review ("Repeat Push (Dec 3)"; the date alone when there's nothing to go by).
  - **Replay on the owner's 10 Dec backup** (`tool/workout_names.dart` → `~/scratch/plan3/names.md`): of 86 workouts, 1 stored ("My Workout"), 24 template (Pull Revised), 59 category (42 Push, 16 Legs, 1 Arms), 2 muscles, 0 untitled.
- **H4 (done):** a search field and filters (exercise, with records, category, dates) in History, results by month with a count each.
  - `WorkoutRepository.searchWorkouts` / `countWorkoutsByMonth`, 50 at a time as the list scrolls.
  - The text matches the stored name, notes, exercise names, category names and muscle groups (which also covers the derived names), and a template's name: the workouts started from it plus unnamed ones covering it by the N3 rule.
  - An Italian query also matches the stored English names of default categories and muscle groups (`storedNamesMatching` in `data_labels.dart`: "petto" finds "Chest"). LIKE is case-insensitive for ASCII only.
  - The list reloads when a finished workout changes (a signature of id, name, date and notes), not on every set of a running one.
  - The "With records" chip sits second: at the end of the row it was off screen on a 360 dp phone.
- **H3 (done):** History → Log a past workout (date, then time, default 18:00; refused while a workout runs or in the future). `WorkoutProvider.startBackfill`; `isBackfill` is remembered across restarts in SharedPreferences (`backfill_workout_id`), since there is no column for it.
  - Sets are stamped 1 min after the start, then 2 min after the latest set. Records are recomputed for the exercise after every backfilled set (a set may land before later history), so a later set can lose its flag.
  - No clock (the header says "Logging 5 Dec 2026, 18:00"), no Rest timer button, rest chips, rest offers or check-in.
  - The coach row plans from history before the date only: `CoachService.analyse(asOf:)` cuts the progress rows, the ratings and the prior. `CoachProvider` keeps past analyses under their own key and gets the backfill workout id and date from the ProxyProvider in `main.dart`, so the Coach tab and a live workout are unaffected. `nextSet` uses the same cut-off history (open question 3).
  - Finish asks how long it took (default 60 min). The automatic backup runs as usual.
- **Checks:** analyze 0 issues; full suite green (806). The five real-data backtest reports are byte-identical (`~/scratch/plan7/guard.sh`).
- **Device pass: not done.** The phone at 192.168.0.4 still needs a new adb pairing code. To do: delete + Undo on the N2 leftover test workout (a real use), a date change that moves a record, a backfilled workout from last week and its coach row, a search by exercise and by an Italian muscle name, the derived names in History, EN + IT.

## Open questions (defaults applied)
1. Should Undo for a deleted workout last longer than the snackbar (a "Recently deleted" list)? Default: snackbar only. Plan 2's snapshots and dated backups cover the rest.
2. Should derived names be stored on Finish? Default: **no**, display only, so a better rule later renames old workouts too.
3. In backfill mode, should the coach row also offer `nextSet` mid-workout? Default: yes, with the same cut-off history. It is useful when copying sets from a paper log.
