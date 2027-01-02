# Data safety: what PlateLog keeps, where, and how to undo

Built in plan 2 (`docs/plans/02-data-safety.md`, 1.8.0, schema v16). Everything stays on the phone: nothing here uses the network.

## Copies the app keeps

| What | Where | Written | Kept |
|---|---|---|---|
| Latest automatic backup (`platelog_auto_backup.json` + `.csv`) | `Download/PlateLog/` | After every finished workout (Settings → Automatic backup), and by Settings → Backups → Back up now | One, overwritten every time (same name, so a sync tool can find it). After a reinstall Android keeps the old install's file and numbers ours (`… (1).json`); that one is then overwritten |
| Dated automatic backups (`platelog_<yyyy-MM-dd>.json`) | `Download/PlateLog/auto/` | With every automatic backup, one per day (a later one that day replaces it) | The newest 7, plus the newest of each of the last 8 ISO weeks that have one. Weeks are counted among the weeks with a backup, not back from today, so a long break never empties the folder |
| Safety copy before a restore (`platelog_pre_restore_<time>.json`) | `Download/PlateLog/` | Before every restore | All (never deleted by the app) |
| Database snapshots (`<time>-pre-<reason>.db`) | The app's private storage (`<app support>/snapshots/`) | Before a restore, Clear All Data, an exercise merge, a coach reset, a clean-up, an Undo, and a schema upgrade | The newest 3, plus the ones Undo still needs |
| Manual exports: JSON, CSV, PDF, or everything in one `.zip` (since 1.43.0) | `Download/PlateLog/` | Settings → Export | All |
| Archive of body photos (`platelog_photos_<time>.platelog`, since 1.44.0) | `Download/PlateLog/` | Body → Photos → Make an archive | All |

- The dated backups are listed in **Settings → Backups** with their counts, and each one can be restored from there. The app remembers which ones it wrote (MediaStore can't list a folder), so a copy deleted in the Files app, or one the app can't read any more after a reinstall, says so, with "Remove from the list" (since 1.43.0), and copies written by an earlier install aren't listed. Restore those with Settings → Restore from backup.
- **Shrink guard.** Each kind of data is counted by itself (since 1.43.0; before, only workouts). If a new backup holds under half as many of one kind as the previous one, and that one had enough of them (10 workouts, 50 foods eaten, 14 days with habits, 10 weigh-ins, 10 measurements), the app keeps every dated copy, writes the new one under its own name (`platelog_<date>_<HHmm>.json`) instead of replacing today's, and says once what shrank. A copy from before 1.43.0 has no count of foods, habits or measurements: that is unknown, not zero, so it never warns. The next backup compares with the shrunk one, so pruning resumes after that. An export a restore would refuse gets a name of its own the same way, and isn't listed.
- Every JSON export also carries the coach's per-device state under `"prefs"`: the weekly-review dismissals, the deload weeks and the training block, the pinned key lifts, the linear blocks of the last 180 days (since 1.45.0), and what the lifter set about the app's features (since 1.46.0, plan 14). Only those six keys, from a whitelist. A pin follows its exercise through a merge and its Undo, and a restore drops the pins of exercises it doesn't bring. A restore sets them from the backup, and leaves the phone's own alone for a backup made before 1.8.0. "Last backup" stays this phone's own too.
- Every JSON export carries an `"integrity"` block (since 1.15.0): the app version and commit that wrote it, the number of rows in each table, and a SHA-256 of the tables. Older versions of the app ignore it.

- **Everything in one zip** (since 1.43.0): the same JSON plus every CSV. Before it is reported as done, the JSON is checked like any other backup and the zip is opened again. Settings → Restore from backup takes the zip as it takes the JSON, with the same checks; a damaged or cut zip is refused with a message.
- **Share** (since 1.43.0) in the message after an export opens Android's own share sheet, which may read that one file. PlateLog itself still has no internet access: what happens next is up to the app chosen there.

## Encrypted backups

Since 1.44.0, off by default: Settings → Backups → Encrypted backups (`BackupEncryption`). With a passphrase set, the automatic backups, the dated copies, the safety copy and Export → Everything are `.platelog` files that nobody can read without it. The CSV beside the automatic backup isn't written. The CSV, zip and PDF exports stay readable: they are for other programs.

- **What it protects:** the files in Downloads, which other apps and sync tools can read. Not the database in the app's private storage, and the dialog says so.
- **The format** (`lib/crypto/sealed_file.dart`, `tool/sealed_file.py` is a second implementation): two readable lines, then the gzipped JSON in pieces of 1 MB through AES-256-GCM. The key is made from the passphrase with PBKDF2-HMAC-SHA256 (600,000 rounds), and each file has its own from that one with HKDF-SHA256. Each piece is numbered and the last one marked (the STREAM construction), so a change, a cut or a swap is noticed. Nothing in it is of our own making. `test/fixtures/sealed_v1.platelog` is frozen: every later version has to open it.
- **Why in Dart:** on the spare Redmi 25 MB took 4 s in Dart and 0.02 s in `javax.crypto`, over the limit of 3 s set for it. But gzip makes a backup about a tenth or less (five years of the performance test: 639 KB instead of some 18 MB), so encrypting it takes well under a second, and one implementation runs in the app, on its isolates and in the tests. Five years of workouts are backed up in 1.5 s on that phone, encrypted, against 4.8 s in plain JSON.
- **The passphrase isn't kept.** The key made from it is, locked by one of the Android Keystore (`KeyVault.kt`) that never leaves the phone, so the automatic backup doesn't have to ask. It is in no backup, export or diagnostics. On the same phone a restore needs no passphrase; on another, or after a reinstall, it does.
- **Without the key nothing is written.** Android can bring the settings to a new phone, but not the Keystore. The backup then fails and says why, rather than writing a file anyone can read.
- **Checked** like every backup, and opened once more before it is written, as nobody can look into the file.
- **The readable copies from before** are offered for deletion once the first encrypted one has passed: the automatic ones, not the files exported by hand or the copies made before a restore, which the app has no list of.
- **Changing the passphrase, or turning this off,** leaves the files made so far as they are, with the passphrase they were made with. A lost one can't be recovered.
- A wrong passphrase and a damaged file look the same to the cipher, so one text speaks of both. Versions before 1.44.0 refuse the file as not being a backup.

## Body photos

Photos taken on the Body screen (plan 9) have **no copy unless the lifter makes one**: JPEGs in the app's private folder (`body_photos/`), without the place or the phone they were taken with.

- They are in no backup, and Android's own cloud backup skips them (`backup_rules.xml`, `data_extraction_rules.xml`). The Photos tab says so. Uninstalling the app deletes them.
- **To another phone** (since 1.44.0, `PhotoArchive`): Photos → Make an archive puts all of them and their points in one encrypted file in `Download/PlateLog/`, always with a passphrase, never by itself and never under 18. Same format as the backups, with a zip of the pictures inside; it goes through files piece by piece, so a hundred photos aren't in memory together (86 MB took 31 s and 40 MB of memory on the spare Redmi).
- "Add from an archive" adds the photos that aren't there yet, told by picture, view and date. Nothing is replaced or deleted, and nothing changes at all unless the whole archive opens and every picture in it can be decoded. No name or size from the file is trusted.
- "Clear all data" leaves them alone and says so, since Undo couldn't bring them back. They are deleted one by one or all together in the Photos tab, after a warning.
- What is measured on them is an ordinary measurement and goes into backups like any other. So do the daily habits, the lifter's own foods and what was eaten (`daily_habits`, `foods`, `food_entries`, schema v18).

## Checked after writing

Since 1.16.0 every JSON backup is read back right after it is written (the latest file, the dated copy, a manual export, the safety copy). It passes only if the phone's storage returns exactly what was handed to it and a restore would accept it.

- **Settings → Backups** shows the last check: "Last verified backup", when and what it holds, or in red why it failed. A manual JSON export counts too; the safety copy doesn't, since its data is about to be replaced.
- **A failure is always said**: in a message after the workout, after Back up now or after the export. "Last backup" keeps the time of the last one that passed.
- A dated copy that fails isn't listed and prunes nothing, so the older ones stay. If it had overwritten a copy from earlier the same day, that one leaves the list too.
- A restore doesn't start unless its safety copy reads back as written. The one exception is data the app itself would refuse to restore: the copy is still faithful, and that is when a good backup is needed.
- Storage gets 30 seconds per file; no answer by then is a failure.

The CSV files aren't read back: they can't be restored.

A backup, an export, a trial restore and a change to all the data take turns (since 1.39.0): two at once would write the same files, the same trial database or the same journal.

## Seeing it all in one place

Settings → About → System health (since 1.19.0) shows the last backup and its check, how many of the dated copies on record are still in the folder, the last test restore, the safety copies in the app, a waiting Undo and the free storage. "Check" looks for damage and leftovers in the database and changes nothing; "Clean up" (below) appears next to what it can clear. "Copy diagnostics" copies the text shown on the screen: no exercise names, workouts or notes, and counts only when ticked. Nothing is sent.

## Clean up

Since 1.43.0 the data check offers to clear what points at nothing (`services/leftover_repair.dart`). A dialog says first what goes, by kind and number.

- **Goes:** superset entries, coach ratings and check-ins of a workout or exercise that is gone, entries of a habit that is gone, foods of a saved meal that is gone, and exercises that no longer exist in a template. A superset left with one exercise is none any more.
- **Stays:** every workout, set and weigh-in. A set without its exercise gets an archived one (see "Sets with no exercise").
- **Only shown, with where to go:** sets in the future, the same set number twice, more than one open workout, sets without their workout. The app can't know which is right.
- Not offered when the database itself is damaged.
- It takes a snapshot and can be undone for 7 days, like a merge. Undo brings the leftovers back too.

## What a restore checks first

Before anything is replaced, `BackupInspector` reads the file:

- **Refused**, with a message naming the data: a file cut short, a missing table (for the version that wrote it), a different number of rows than were saved, missing or invalid values, repeated entries.
- **Restored after a warning** in the dialog: sets whose exercise isn't in the file (see "Sets with no exercise"), other rows that point at something missing, a file changed after PlateLog wrote it.

A backup from before 1.15.0 has no counts or checksum, so only its contents are checked, and nothing is said about it.

## Trial restore

Since 1.17.0 a restore first loads the backup into a separate, temporary database, with the same steps as the real one, and checks that every row arrived and the database is sound. If anything goes wrong there, the restore stops: no safety copy is written and the data stays as it was. The temporary database is deleted either way.

**Settings → Backups → Test restore** does the same with the newest daily copy, without restoring anything, and shows when a test last passed.

## Undo

- **Undo the last restore**, **Clear All Data**, **exercise merge**, **coach reset** or **clean-up** is offered in Settings → Backups for 7 days (merge and reset since 1.18.0, clean-up since 1.43.0). Undo swaps the snapshot taken just before back in; for a restore and a clear, the coach keys from before too. What was there is snapshotted first (in the private snapshots folder, for a developer; the app has no way back to it). The confirmation says how many finished workouts logged since then will go.
- The card offers the latest change. Undoing it offers the one before, up to three deep, each within its own 7 days.
- **Clear All Data** also clears the coach keys (training block, deload weeks, review dismissals), so an empty history doesn't show an old block.
- **Archive instead of delete.** Deleting an exercise that has sets archives it: it leaves the library, the pickers and the Coach board, while history, records and charts keep its name. The Archived filter (next to All on the Exercises screen, once something is archived) has Unarchive. An exercise with no sets is still really deleted.
- **Merge** (Exercises → ⋮ → Merge into…) moves one exercise's sets, superset groups, coach ratings and template entries into another, recomputes records, and deletes the first. Undo takes it back, and the confirmation says so.

## If the app is killed half-way

Since 1.18.0 a restore, Clear All Data, a merge, a coach reset, a clean-up (since 1.43.0) and an Undo each leave a note (the journal, pref `data_journal`) before they change anything, and remove it last. If Android kills the app in between, the next start finds the note and finishes the job before any screen reads the data. The backup being restored is kept in the snapshots folder (`restoring.json`) until then, since the picked file may be out of reach by that time.

- If it can't be finished, or two starts in a row are cut short trying, everything goes back to how it was before the change.
- An error while the app is running takes everything back at once, and the message says nothing changed.
- Before any of them the phone must have free space for twice the database, plus the backup for a restore. Otherwise nothing starts, and the message says how much is needed. If the phone doesn't say how much is free, the change goes ahead.

## When an upgrade fails

Before a schema upgrade the database is copied aside through SQLite (`VACUUM INTO`, or a checkpoint and a copy on Android 10 and older), so commits a killed process left in the `-wal` file are in the copy too (since 1.10.3). If the upgrade throws, the copy is put back, and the app opens a safe-mode screen instead of starting: it explains that nothing was lost, shows the error (with a Copy button), and can export the database to Downloads (the main file plus its `-wal` and `-shm`, under the same name, so they open together). Putting a copy back, here and in Undo, writes a sibling file first, then renames it over the database, so a kill mid-way leaves the old file or the new one, never half of one. Retry tries again (an app update is usually the fix). A file that can't be opened at all gets the same screen, saying it was left as it is.

## Sets with no exercise

Earlier versions really deleted exercises, leaving their sets behind as "Deleted exercise". The v16 upgrade, and every restore, give each such exercise id an archived exercise named `Deleted exercise #<id>`, so the history has a stable name to rename, unarchive or merge.

## Exercises with no category

Until 1.21.0, Clear All Data brought the default exercises back pointing at category ids that no longer existed. They now get the new ids, and data already affected is repaired when the app opens and after a restore: a default exercise goes back to its category, any other to the first one.

## Android's own backup

The manifest sets no `allowBackup` (leaving Android's device backup on for the database and preferences), and sets `fullBackupContent` (`backup_rules.xml`) and `dataExtractionRules` (`data_extraction_rules.xml`) solely to exclude two folders from cloud backup: `app_flutter/body_photos/`, and the database snapshots (`files/snapshots/`), since up to three more copies of the database would push the app past the 25 MB Android allows, and then it backs up nothing. The privacy policy already describes Android's backup.
