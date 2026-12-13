# Plan 2: data safety

**Goal:** after this plan, no single tap, bad migration or bad workout can destroy the owner's history with no way back.

**Version:** 1.7.0. **Schema:** v15 (`exercises.archivedAt`).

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

## S3: archive exercises instead of orphaning their sets (high, schema v15)
- **v15:** `exercises.archivedAt TEXT NULL`. Add a new `_upgradeToV15` and a frozen migration test.
- **Delete on an exercise that has sets** becomes Archive: it disappears from the picker, the library and the Coach board, and its history, records and charts keep its name. The dialog says "Archive Bench Press? Its 214 sets stay in your history." An exercise with no sets is still really deleted.
- **Exercises → filter "Archived"** with Unarchive.
- **Existing orphans:** a one-time repair in v15 that, for each `exercise_sets.exerciseId` with no exercise row, creates an archived exercise named "Deleted exercise #<id>". History then shows a stable name, and the owner can rename it or merge it (S4). Count the owner's orphans first with the backup (`~/scratch/plan2/orphans.py`, personal data stays out of the repo).
- **Backups:** `archivedAt` travels in the JSON. Older backups import with null.
- **Tests:** archive / unarchive / delete-when-empty, the picker excludes archived ones, the v14 → v15 orphan repair, and an old backup restore.

## S4: merge two exercises (medium)
- Exercises → ⋮ → "Merge into…": pick the target. All sets, template entries, ratings (`coach_feedback`) and records move to the target. The source is deleted. PR flags are recomputed for the target with the live rule (`personal_records.dart`). It runs as one transaction, with a confirm that gives the counts.
- **Why:** duplicate names happen ("Lat Pulley" vs "Lat Pulldown"), and the coach is better with one long history than two short ones.
- **Tests:** counts move, PRs are recomputed, the coach sees one history, rollback on failure.

## S5: coach state in backups (medium)
- Add an optional `"prefs"` object to the JSON export: `coach_deload_weeks`, `coach_block`, `coach_review_dismissed`. Same `format`, schema unchanged. A missing `prefs` (older backups) restores as today. Never put the Pro entitlement in it (`docs/MONETIZATION.md` rule).
- **On restore:** replace these keys only if the backup has them. This answers open questions 12 and 16 (default in the plan: include them, since the owner restores to a new phone).
- **Tests:** a round trip with and without `prefs`, and a check that the Pro flag is never exported.

## S6: wrap-up (low)
- `docs/DATA_SAFETY.md` (what is kept, where, for how long, how to undo). Update the privacy policy only if the text changes: dated backups still go to Downloads/PlateLog, so it shouldn't need to. 1.7.0+N, HANDOFF, commit, push.
- **Device pass:** a restore then Undo, archive then unarchive, merge two exercises on a copy of the owner's data, the dated backups listed in the Files app.

## Open questions (defaults applied)
1. Retention 7 daily + 8 weekly. Default as written (about 15 files of about 1 MB each for the owner's data).
2. Should the CSV get dated copies too? Default: **no**. The JSON is the restorable one, and the CSV stays a single overwritten export.
3. Add explicit `android:dataExtractionRules`? Default: no change. The platform default already backs up the database and the prefs, and the policy describes it.
4. Should "Delete" offer a real delete of the sets as an advanced choice? Default: no. Archive only, and merge for clean-ups.
