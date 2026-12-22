# Data safety: what PlateLog keeps, where, and how to undo

Built in plan 2 (`docs/plans/02-data-safety.md`, 1.8.0, schema v16). Everything stays on the phone: nothing here uses the network.

## Copies the app keeps

| What | Where | Written | Kept |
|---|---|---|---|
| Latest automatic backup (`platelog_auto_backup.json` + `.csv`) | `Download/PlateLog/` | After every finished workout (Settings → Automatic backup), and by Settings → Backups → Back up now | One, overwritten every time (same name, so a sync tool can find it) |
| Dated automatic backups (`platelog_<yyyy-MM-dd>.json`) | `Download/PlateLog/auto/` | With every automatic backup, one per day (a later one that day replaces it) | The newest 7, plus the newest of each of the last 8 ISO weeks that have one. Weeks are counted among the weeks with a backup, not back from today, so a long break never empties the folder |
| Safety copy before a restore (`platelog_pre_restore_<time>.json`) | `Download/PlateLog/` | Before every restore | All (never deleted by the app) |
| Database snapshots (`<time>-pre-<reason>.db`) | The app's private storage (`<app support>/snapshots/`) | Before a restore, Clear All Data, an Undo, and a schema upgrade | The newest 3, plus the one Undo still needs |
| Manual exports | `Download/PlateLog/` | Settings → Export | All |

- The dated backups are listed in **Settings → Backups** with their counts, and each one can be restored from there. The app remembers which ones it wrote (MediaStore can't list a folder), so a copy deleted in the Files app shows "no longer there" when restored, and copies written by an earlier install aren't listed. Restore those with Settings → Restore from backup.
- **Shrink guard.** If a new backup holds under half the workouts of the previous one (and that one had at least 10), the app keeps every dated copy, writes the new one under its own name (`platelog_<date>_<HHmm>.json`) instead of replacing today's, and says so once. The next backup compares with the shrunk one, so pruning resumes after that.
- Every JSON export also carries the coach's per-device state under `"prefs"`: the weekly-review dismissals, the deload weeks and the training block. Only those three keys, from a whitelist. A restore sets them from the backup, and leaves the phone's own alone for a backup made before 1.8.0.
- Every JSON export carries an `"integrity"` block (since 1.15.0): the app version and commit that wrote it, the number of rows in each table, and a SHA-256 of the tables. Older versions of the app ignore it.

## Checked after writing

Since 1.16.0 every JSON backup is read back right after it is written (the latest file, the dated copy, a manual export, the safety copy). It passes only if the phone's storage returns exactly what was handed to it and a restore would accept it.

- **Settings → Backups** shows the last check: "Last verified backup", when and what it holds, or in red why it failed. A manual JSON export counts too; the safety copy doesn't, since its data is about to be replaced.
- **A failure is always said**: in a message after the workout, after Back up now or after the export. "Last backup" keeps the time of the last one that passed.
- A dated copy that fails isn't listed and prunes nothing, so the older ones stay. If it had overwritten a copy from earlier the same day, that one leaves the list too.
- A restore doesn't start unless its safety copy reads back as written. The one exception is data the app itself would refuse to restore: the copy is still faithful, and that is when a good backup is needed.
- Storage gets 30 seconds per file; no answer by then is a failure.

The CSV files aren't read back: they can't be restored.

## What a restore checks first

Before anything is replaced, `BackupInspector` reads the file:

- **Refused**, with a message naming the data: a file cut short, a missing table (for the version that wrote it), a different number of rows than were saved, missing or invalid values, repeated entries.
- **Restored after a warning** in the dialog: sets whose exercise isn't in the file (see "Sets with no exercise"), other rows that point at something missing, a file changed after PlateLog wrote it.

A backup from before 1.15.0 has no counts or checksum, so only its contents are checked, and nothing is said about it.

## Trial restore

Since 1.17.0 a restore first loads the backup into a separate, temporary database, with the same steps as the real one, and checks that every row arrived and the database is sound. If anything goes wrong there, the restore stops: no safety copy is written and the data stays as it was. The temporary database is deleted either way.

**Settings → Backups → Test restore** does the same with the newest daily copy, without restoring anything, and shows when a test last passed.

## Undo

- **Undo the last restore** and **Undo "Clear All Data"** are offered in Settings → Backups for 7 days. Undo swaps the snapshot taken just before back in, with the coach keys from before. What was there is snapshotted first (in the private snapshots folder, for a developer; the app has no way back to it). The confirmation says how many finished workouts logged since then will go.
- **Clear All Data** also clears the coach keys (training block, deload weeks, review dismissals), so an empty history doesn't show an old block.
- **Archive instead of delete.** Deleting an exercise that has sets archives it: it leaves the library, the pickers and the Coach board, while history, records and charts keep its name. The Archived filter (next to All on the Exercises screen, once something is archived) has Unarchive. An exercise with no sets is still really deleted.
- **Merge** (Exercises → ⋮ → Merge into…) moves one exercise's sets, superset groups, coach ratings and template entries into another, recomputes records, and deletes the first. It can't be undone in the app, only by restoring a backup, and the confirmation says so.

## When an upgrade fails

Before a schema upgrade the database is copied aside through SQLite (`VACUUM INTO`, or a checkpoint and a copy on Android 10 and older), so commits a killed process left in the `-wal` file are in the copy too (since 1.10.3). If the upgrade throws, the copy is put back, and the app opens a safe-mode screen instead of starting: it explains that nothing was lost, shows the error (with a Copy button), and can export the database to Downloads (the main file plus its `-wal` and `-shm`, under the same name, so they open together). Putting a copy back, here and in Undo, writes a sibling file first, then renames it over the database, so a kill mid-way leaves the old file or the new one, never half of one. Retry tries again (an app update is usually the fix). A file that can't be opened at all gets the same screen, saying it was left as it is.

## Sets with no exercise

Earlier versions really deleted exercises, leaving their sets behind as "Deleted exercise". The v16 upgrade, and every restore, give each such exercise id an archived exercise named `Deleted exercise #<id>`, so the history has a stable name to rename, unarchive or merge.

## Android's own backup

The manifest sets no `allowBackup` or `dataExtractionRules`, so Android's device backup takes the database and the preferences with the platform defaults. The privacy policy already describes this.
