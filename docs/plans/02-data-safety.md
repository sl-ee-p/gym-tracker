# Plan 2: data safety

**Goal:** after this plan, no single tap, bad migration or bad workout can destroy the owner's history with no way back.

**Version:** 1.8.0 (+35). **Schema:** v16 (`exercises.archivedAt`; plan 4 took v15 first).

**Status (2026-12-14):** S1–S5 built on `feature/data-safety`, S6 docs done. The device pass is still to do (see the progress log). How it works as built: `docs/DATA_SAFETY.md`.

## What happens today (checked 2026-12-13)
- **Auto-backup** (`lib/services/backup_service.dart`) writes `platelog_auto_backup.json` and `.csv` to Downloads/PlateLog after each finished workout, and **overwrites the same file every time** (`ExportService` contract). Suppose a mistake happens: a mass delete, a bad restore, or a migration bug that shows up later. The next finished workout then replaces the only good copy.
- **Restore** is careful: `validateBackup` checks the format and schema version and shows the counts, and `importAllTables` runs in one transaction. But it **replaces everything** and there is no undo: the data from just before the restore is gone.
- **Deleting an exercise** (`ExerciseRepository.deleteExercise`) removes only the row. Its sets stay in the database, orphaned, and show as "Deleted exercise" in history. Records, charts and the coach lose them. The dialog says "cannot be undone" but doesn't say how many sets are involved.
- **Migrations** run in place, and nothing copies the database file first.
- **Coach state in SharedPreferences** (deload weeks, training block, review dismissals) is not part of backups (COACH_V2 open questions 12 and 16).
- The manifest has no `android:allowBackup` or `dataExtractionRules`, so Android's own device backup takes everything with the platform defaults. The privacy policy already says the app takes part in it, so this is fine as it is. It just isn't spelled out.

## S1: rotating auto-backups (high)
- Keep the fixed `platelog_auto_backup.json` (the owner may sync or copy it by name), and also write a dated copy `PlateLog/auto/platelog_<yyyy-MM-dd>.json`, at most one per day (a later workout that day overwrites that day's file).
- **Retention:** the last 7 daily files plus one per ISO week for the last 8 weeks. Pruning lists the app's own MediaStore entries in `Download/PlateLog/auto/` and deletes the rest. MediaStore lets an app delete files it created without any extra permission, and before Android 10 this is a plain directory. Check `media_store_plus` for a list + delete API. If it has none, keep a small index of the files written in SharedPreferences and delete by name.
- **Never rotate after a suspicious backup:** if the new export has fewer than 50% of the previous one's workouts (and the previous had at least 10), write the fixed file but keep every dated copy, and show a one-time warning snackbar.
- **Settings → Backups:** last backup time, "Back up now", the list of dated copies with each one's counts, and "Restore this one".
- **Tests:** the retention policy as a pure function (dates in → files to delete out, around a year boundary and an ISO week 53), the shrink guard, and a SQLite round trip.
- **Device:** finish 3 workouts with the clock moved forward (adb `date` needs root, so mock the date instead: `BackupService.now` for tests, then simply check the files on the phone across 2 real days).

## S2: a safety snapshot before restore, clear and migrations (high)
- Before `importAllTables`, `clearAllData` or any `_onUpgrade`, copy the SQLite file to `<app support>/snapshots/pre-<reason>-<timestamp>.db`. This is a plain file copy. For the upgrade, take it in `onConfigure`/`onOpen` order: open the database read-only, read its version, then copy it before the real open. Keep the newest 3.
- **Settings → Backups → "Undo last restore"** (shown for 7 days after a restore): close the database, swap the snapshot in, reopen, reload the providers. This is the same reload path as Restore (`settings_screen.dart` already reloads the providers in startup order).
- **Migration failure:** if `_onUpgrade` throws, restore the snapshot and start a "safe mode" screen. It offers to export the old database file and report the error. Today a failed migration means a crash at startup.
- **Tests:** a snapshot is taken and pruned, undo after restore brings the old counts back, and a migration that fails on purpose (a test-only v99) leaves the old file intact.

## S3: archive exercises instead of orphaning their sets (high, schema v16)
- **v16:** `exercises.archivedAt TEXT NULL`. Add a new `_upgradeToV16` and a frozen migration test.
- **Delete on an exercise that has sets** becomes Archive: it disappears from the picker, the library and the Coach board, and its history, records and charts keep its name. The dialog says "Archive Bench Press? Its 214 sets stay in your history." An exercise with no sets is still really deleted.
- **Exercises → filter "Archived"** with Unarchive.
- **Existing orphans:** a one-time repair in v15 that, for each `exercise_sets.exerciseId` with no exercise row, creates an archived exercise named "Deleted exercise #<id>". History then shows a stable name, and the owner can rename it or merge it (S4). Count the owner's orphans first with the backup (`~/scratch/plan2/orphans.py`, personal data stays out of the repo).
- **Backups:** `archivedAt` travels in the JSON. Older backups import with null.
- **Tests:** archive / unarchive / delete-when-empty, the picker excludes archived ones, the v15 → v16 orphan repair, and an old backup restore.

## S4: merge two exercises (medium)
- Exercises → ⋮ → "Merge into…": pick the target. All sets, template entries, ratings (`coach_feedback`) and records move to the target. The source is deleted. PR flags are recomputed for the target with the live rule (`personal_records.dart`). It runs as one transaction, with a confirm that gives the counts.
- **Why:** duplicate names happen ("Lat Pulley" vs "Lat Pulldown"), and the coach is better with one long history than two short ones.
- **Tests:** counts move, PRs are recomputed, the coach sees one history, rollback on failure.

## S5: coach state in backups (medium)
- Add an optional `"prefs"` object to the JSON export: `coach_deload_weeks`, `coach_block`, `coach_review_dismissed`. Same `format`, schema unchanged. A missing `prefs` (older backups) restores as today. Never put the Pro entitlement in it (`docs/MONETIZATION.md` rule).
- **On restore:** replace these keys only if the backup has them. This answers open questions 12 and 16 (default in the plan: include them, since the owner restores to a new phone).
- **Tests:** a round trip with and without `prefs`, and a check that the Pro flag is never exported.

## S6: wrap-up (low)
- `docs/DATA_SAFETY.md` (what is kept, where, for how long, how to undo). Update the privacy policy only if the text changes: dated backups still go to Downloads/PlateLog, so it shouldn't need to. 1.8.0+35, HANDOFF, commit, push.
- **Device pass:** a restore then Undo, archive then unarchive, merge two exercises on a copy of the owner's data, the dated backups listed in the Files app.

## Progress log (2026-12-14, `feature/data-safety`)
- **S1 (done):** `lib/services/backup_rotation.dart` holds the rules as pure functions (`BackupRetention.toPrune`, `isoWeekKey`, `isSuspiciousShrink`). `BackupService.run` writes the fixed files, then the dated copy through a `BackupFileStore` (`Download/PlateLog/auto/` via new `ExportService` read/delete calls, a folder in tests). media_store_plus has no list call, so the copies written are indexed in SharedPreferences (`backup_auto_index`).
  - **Weekly retention counts weeks that have a backup**, not weeks back from today: after a long break the last copies stay. The daily rule keeps the newest 7 files, which is the newest 7 days with a backup.
  - **Shrink guard as built:** nothing is pruned, and today's earlier copy is kept by writing the new one as `platelog_<date>_<HHmm>.json`. The warning is a 10 s snackbar after the workout (or on Back up now).
  - **Settings → Backups** (`lib/screens/backups_screen.dart`): last backup, Back up now, the dated copies with counts and Restore. The restore dialog, safety copy and reload moved to `lib/screens/settings/restore_flow.dart`, shared with Restore from backup.
- **S2 (done):** `lib/services/db_snapshots.dart`. `VACUUM INTO` for an open database (a file copy on SQLite < 3.27, Android 10 and older), a plain copy before an upgrade. `DatabaseHelper.openWithSafetyNet` reads the version read-only, snapshots when an upgrade is due, and on failure puts the copy back and throws `DatabaseOpenFailure`. `AppInitializer` opens the database before the providers (which swallow their errors) and shows `SafeModeScreen`.
  - **Undo covers Clear All Data too**, not only a restore: same mechanism, one more string.
  - sqflite already runs `onUpgrade` in a transaction, so a throwing upgrade rolls back by itself; the put-back is the second line. The test is a test-only v99 whose upgrade deletes every workout and then throws.
  - Tests point `DbSnapshots.directoryOverride` at a temp folder (in `test/flutter_test_config.dart`, since there is no path_provider in tests).
- **S3 (done, schema v16):** `ExerciseProvider.exercises` still holds every exercise (history, charts and name lookups resolve); `activeExercises` feeds the pickers, the library and the Coach board. Archived lifts still count toward the weekly review's muscle volume. The Archived chip sits next to All and only appears once something is archived (at the end of the category row it was off screen). Archived rows offer only Unarchive. The orphan repair also runs after every restore (`ExerciseRepository.repairOrphanedSets`; the v16 upgrade has its own frozen copy). The owner's 10 Dec backup has **no orphans** (`~/scratch/plan2/orphans.py`).
- **S4 (done):** `ExerciseRepository.mergeExercises`, one transaction. Beyond the plan: a workout that has both gets the target's sets renumbered by time; superset rows and coach ratings are unique per (workout, exercise), so the target's row wins there; superset anchors (group ids are exercise ids, in workouts and templates) are relabelled where the source's row moves. A template that has both keeps the target's entry and its set count. After a merge every provider reloads.
- **S5 (done):** `BackupService.exportAll` adds `"prefs"` to every JSON export (manual, automatic, safety copy) from a whitelist of the three coach keys. A restore with `prefs` sets those keys and removes the ones it lacks; without `prefs` it leaves them. Undo after a restore puts the previous values back.
- **Checks:** analyze 0 issues; the full suite is green (781 tests). The five real-data backtest reports are byte-identical (`~/scratch/plan7/guard.sh`). The synthetic fixture was regenerated only because exercises now serialise `archivedAt: null`; both synthetic reports are unchanged (the fixture still says schema v15, which also exercises the older-backup path).
- **Device pass: not done.** On 14 Dec the phone answered on 192.168.0.4 (ports 33115, 35037) but adb reported it offline: it needs a new pairing code. To do on the phone: a restore then Undo, Clear then Undo, archive then unarchive, merge two exercises on a copy of the owner's data, the dated backups in the Files app across two days, the shrink warning, and the v15 → v16 upgrade over the installed 1.7.2+34.
- **Seen, not changed:** a new exercise can't take an archived one's name (the duplicate check covers every exercise, and its message doesn't mention the archive). Unarchiving is the way; a hint in that message would help.

## Open questions (defaults applied)
1. Retention 7 daily + 8 weekly. Default as written (about 15 files of about 1 MB each for the owner's data).
2. Should the CSV get dated copies too? Default: **no**. The JSON is the restorable one, and the CSV stays a single overwritten export.
3. Add explicit `android:dataExtractionRules`? Default: no change. The platform default already backs up the database and the prefs, and the policy describes it.
4. Should "Delete" offer a real delete of the sets as an advanced choice? Default: no. Archive only, and merge for clean-ups.
