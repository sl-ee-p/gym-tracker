# PlateLog roadmap, December 2026

Written 2026-12-15 against `fix/audit` @ `56db4c3` (1.10.2+39, schema v17). It is the plan of record from now on. Plans 1–8 in `docs/plans/` stay as the history of how the app got here.

Labels used below:
- **Confirmed:** checked on 15 Dec, in the code or by running a command.
- **Reported:** taken from the docs, HANDOFF or notes, not re-checked.
- **Assumption:** stated, together with what changes if it is wrong.

## A. Current state

### A1. Git (confirmed)
- `fix/audit` @ `56db4c3` is checked out, clean, and identical to origin.
- The work branches form one linear stack. Each branch is a fast-forward of the one before it. Nothing diverges, so fast-forwarding `main` to `fix/audit` brings in everything with no conflicts.

| Branch | Version | Schema | Commits over main |
|---|---|---|---|
| `main` | 1.7.2+34 | v15 | 0 |
| `feature/data-safety` | 1.8.0+35 | v16 | 7 |
| `feature/history` | 1.9.0+36 | v16 | 12 |
| `feature/bodyweight` | 1.10.0+37 | v17 | 17 |
| `fix/polish` | 1.10.1+38 | v17 | 24 |
| `docs/audit-2026-12` | 1.10.1+38 | v17 | 25 |
| `fix/audit` | 1.10.2+39 | v17 | 32 |

- `feature/templates` and `chore/code-health` are already in `main`. They are stale refs.
- `feature/pro-unlock` is local only and was never pushed:
  - 12 commits on a 1.0.0-era base (schema v8), 104 commits behind `main`;
  - it contains Play Billing, which conflicts with the no-monetisation principle.
- The local `gh-pages` is one commit behind origin (a Quattrino policy). There are no git tags.

### A2. Release state
- **Confirmed:** the dev box has release AABs 1.0.0+10, 1.0.0+11, 1.1.0+16 and 1.2.1+18 (13 Nov), and nothing newer.
  - An AAB carries no commit id.
  - 1.2.1+18 was presumably built from `main` near `c79b4b8`, at schema v10. That can't be proven, because the tree may have had uncommitted changes.
- **Confirmed:** the owner's own phone exported a backup on 9 Dec with `schemaVersion: 10`. It runs 1.2.x, so its next update will run seven migrations, v11 to v17, on real data.
- **Reported** (plan 6, 13 Dec): 1.0.0+8 is on internal or closed testing. The later AABs were "never uploaded beyond that".
- **Discrepancy:** the brief says PlateLog is published on Google Play, but the repo records no production rollout. **Assumption:** Play holds a build of 1.2.1+18 or earlier on some track. P1-M1 replaces this assumption with the Play Console facts.
  - Either way, nothing built since 13 Nov has been released: coach v2, Italian, plans 2–5 and the audit.

### A3. Quality signals (run on 15 Dec on `fix/audit`)
- **Confirmed:**
  - `flutter analyze --fatal-infos`: no issues.
  - `flutter test`: 873 / 873 green, in 91 test files.
  - CI on `56db4c3`: all three jobs green.
  - Real-data coach guard (`~/scratch/plan7/guard.sh`): 5 / 5 byte-identical.
- **Confirmed:** ARB parity is enforced by a test (986 keys in each language).
- **Confirmed:** `src/main/AndroidManifest.xml` asks for these permissions, and has no INTERNET:
  - `WRITE_EXTERNAL_STORAGE` (maxSdk 28)
  - `POST_NOTIFICATIONS`
  - `SCHEDULE_EXACT_ALARM`
  - `RECEIVE_BOOT_COMPLETED`
  - `VIBRATE`

  `GoogleFonts` runtime fetching is off.
- **Reported:** the merged release manifest was last checked for +18. It has not been checked for 1.10.x.
- **Reported:** the last real-phone pass was plan 7, on 1.7.2+34 (13 Dec). Plan 1 V1 and plans 2, 3, 5 and 8 have had no device pass.

### A4. The audit, checked against the code
- **A1–A17 are fixed** in code, with tests (confirmed):
  - A1: the timer is stopped in `workout_screen.dart` at :594, :704 and :730.
  - A2: archived exercises are filtered in `workout_provider.dart` at :165, :285 and :1051.
  - A3: `volumeFor` is used in History, Details, the PDF and the CSV.
  - A4: `clearUndoable` clears the coach prefs and the backfill mark.
  - A5: `providerReloader`.
- **Improvements not done:**
  - I1 (confirmed): `duplicateWorkout` copies exercise ids only, with no groups and no `templateId`.
  - I2 (confirmed): the weekly review's "usual" includes deload weeks (`weekly_review.dart:252`).
  - I3 and I4: per the audit.
  - I5 (confirmed): the duplicate-name message has no archive hint.

### A5. New findings from this inspection
| # | Finding | Status | Goes to |
|---|---|---|---|
| N1 | The pre-upgrade snapshot (`DbSnapshots.ofClosedFile`) copies only the main DB file. Android kills apps without closing the DB, so recent commits can still be in `-wal`. If the upgrade then fails, the put-back deletes `-wal` and restores the stale copy, and those commits are lost. | Confirmed by a test (P1-M4), fixed in 1.10.3 | P1-M4 |
| N2 | The put-back (`replaceWithFile`, the failed-upgrade path) deletes the files first, then copies. A kill mid-copy leaves a partial file. | Plausible | P1-M4 |
| N3 | The safe-mode "export database" reads only the main file (`safe_mode_screen.dart:43`). | Confirmed | P1-M4 |
| N4 | The running rest timer isn't persisted, and `stop()` does nothing when idle (`rest_timer_controller.dart:116, :305`). So after the process dies mid-rest, Finish doesn't cancel the OS "Rest done" alarm. Restore, Clear and Undo don't stop a running rest either. | Plausible / confirmed | P1-M4 |
| N5 | `repsBothSides` is read only by the coach. On Progress and Analytics, e1RM is null for those lifts (16 total reps is over the 12-rep cap), and the rep-range bands put them in "endurance". | Confirmed | P2-M3 |
| N6 | Progress → Exercise "N sets" counts warm-ups (`progress_provider.dart:139`). | Confirmed | P2-M3 |
| N7 | Epley is implemented three times: `models/analytics.dart:122` (capped), `coach/readiness.dart:182` (uncapped) and `coach/next_set.dart` (inverse). | Confirmed | P2-M1 (documented; the coach copies stay) |
| N8 | `validateBackup` checks only the format, the version and that `tables` is a map. A missing table counts as 0 rows, and the import empties that table. Nothing reads a written backup back. | Confirmed | P2-M5/M6 |
| N9 | Restore runs orphan repair, the PR recompute, prefs and the Undo record after the import transaction. A kill there leaves stale record flags and no Undo. | Confirmed | P2-M8 |
| N10 | Merge (and the coach reset) takes no snapshot and has no Undo. Restore, Clear, Undo and the bodyweight rewrite do take one. | Confirmed | P2-M8 |
| N11 | The live privacy policy describes Play Billing and "PlateLog Pro", which no build has. `COACH.md` still has a "Free vs Pro" section. | Confirmed | P1-M8 |
| N12 | No release provenance: no tags, no SHA in the build, no AAB hash log. | Confirmed | P1-M1/M6 |

### A6. Discrepancies with the brief
- **"Published on Google Play":** not on record. See A2.
- **"Schema v17":** true only on the unmerged stack. `main` is at v15, and the owner's phone at v10.
- **"873 tests, 5/5 reports unchanged, zero high findings":** all confirmed by re-running them today.
- **"Audit fixed":** true for A1–A17. N1–N4 are new residual gaps. I1–I5 are open.
- **"Snapshots before destructive actions":** not before a merge or a coach reset (N10).
- **"No Internet permission":** true in the main manifest. The merged release manifest hasn't been re-checked since +18.
- **Monetisation:** an unmerged billing branch and a live policy text still exist. Both are to be retired.

### A7. Biggest technical risks
1. The first real upgrade of the owner's data (v10 → v17, seven migrations) depends on a safety net with a WAL gap (N1, N2).
2. A month of unreleased work (plans 2, 3 and 5, plus the audit) has never run on a phone.
3. There's no way to prove which commit a Play build came from.
4. "Backup succeeded" means "written", not "verified" (N8).
5. Calculation rules are spread across code: A3 already happened once, and N5 and N6 are still open.
6. The CI coach guard covers session and next-set reports only. The weekly review, deload detection, readiness and bodyweight have no whole-history regression report in CI.
7. Process-death paths: the timer and interrupted restores.
8. One test device (Android 16). The oldest supported version, Android 11 (API 30), can only be checked on an emulator.

## B. The four phases
| Phase | Goal | Outcome | Depends on |
|---|---|---|---|
| **P1 Trust and release integrity** | Release what exists, verified, from one branch | A tagged release on the owner's phone and on Play, with no known serious defects | none |
| **P2 Data integrity and foundations** | Backups that prove themselves, a restore that survives interruption, one set of calculations | Verified backups, a trial restore, System Health, a calculation spec with shared code | P1 (released baseline, provenance) |
| **P3 Coach you can evaluate** | Measure and explain the coach. Change what it decides only on evidence, starting with today's workout context | A wider guard, outcome reports, a confidence level, targets that know the exercise order and the same-muscle work already done, deload-aware review and analytics | P2-M2/M3 (calculations), P1-M2 |
| **P4 Daily tracking** | Less friction during a real session | Last-session line, faster entry, Undo last set, a timer that survives the process, a key-lifts dashboard | P1-M4, P2-M2/M3, P3-M5 |

No phase needs a schema change. v18 stays unused unless the owner picks P3-M8, or P3-M6 shows a primary muscle group is needed.

## C. Milestones
Each milestone lists: priority · size (S/M/L) and the session effort to use (low/medium/high), with the reason.

### Phase 1: establish trust and release integrity

#### P1-M1 · Record what is actually released
Must · S, low: the owner reads the Play Console; docs only.
- **Objective:** know which build is installed where, and from which commit.
- **Exists:** four AABs in `~` (no commit id); plan 6's note; the owner's 9 Dec backup at v10.
- **Work:**
  - The owner lists, for each Play track: versionCode, versionName, rollout, date.
  - Read the owner's installed version from Android Settings → Apps. Before 1.6.1, About is hard-coded to "1.0.0".
  - New `docs/RELEASES.md`, one row per uploaded build: version, code, schema, track, date, commit (or "presumed `c79b4b8`"), the AAB's SHA-256, notes.
  - The owner decides the target track for the P1 release.
- **Files:** `docs/RELEASES.md` (new).
- **Depends:** the owner.
- **Risks:** none.
- **Tests:** n/a.
- **Accepted when:** every track and the owner's phone are listed with a source, or marked "unknown" where the Console can't tell.

#### P1-M2 · One authoritative branch
Must · S, low: fast-forwards only.
- **Objective:** end the seven-deep stack.
- **Exists:** the linear stack (A1). The old rule was "merge after the device pass".
- **Work:**
  - Fast-forward `main` to `docs/roadmap-2026-12`, then push.
  - From then on, `main` is the CI-green integration branch, and a release tag (P1-M9) means "verified". This needs owner decision 2.
  - Archive `feature/pro-unlock` as `~/platelog-release/archive/pro-unlock-2026-10.bundle` (plus an off-box copy), verify it, then delete the local branch. This needs owner decision 3.
  - Delete the merged remote branches only after `git merge-base --is-ancestor` passes for each, and only after asking.
  - Fetch `gh-pages`.
- **Files:** none in the tree.
- **Depends:** owner decisions 2 and 3.
- **Risks:** `main` would hold code that hasn't had a device pass. Mitigation: nothing ships without P1-M7 and P1-M9, and CI, the tests and the guard are green. If the owner keeps the old rule, do P1-M7 first. No other milestone changes.
- **Tests:** CI on `main`; `git bundle verify`.
- **Accepted when:** `git branch -a` shows `main` and `gh-pages` (plus any active work branch), and `main` equals the old stack tip plus the roadmap commit.

#### P1-M3 · Quality bar and device checklist
Must · S, low: docs.
- **Objective:** a permanent release gate, plus one reusable device checklist.
- **Exists:** the Definition of Done in the private `~/.claude/CLAUDE.md`, and device lists scattered across plans 1, 2, 3, 5 and 8.
- **Work:**
  - `docs/quality-bar.md`: the gates from section E, who runs each, and where the evidence goes (`~/scratch/<release>/`, never the repo).
  - `docs/device-checks.md`:
    - groups: lifecycle, timer and notifications, data actions, upgrade, calculations, l10n, permissions, old Android;
    - each item tagged with the code area it protects;
    - a 15-minute smoke set.
    - Every pending item from plans 1–8 is moved into it once.
  - Point `CLAUDE.md` at both files.
- **Depends:** none.
- **Risks:** a list too long to run. Keep the smoke set short and run only the groups the diff touches.
- **Accepted when:** both docs exist, and no pending device item is left only in the old plans.

#### P1-M4 · Upgrade safety net and residual lifecycle gaps (N1–N4)
Must · M, high: raw SQLite files and native alarms.
- **Objective:** close the gaps before the release runs v10 → v17 on real data.
- **Exists:**
  - `openWithSafetyNet` (`database_helper.dart:120`);
  - `DbSnapshots.ofOpenDatabase` (checkpoints since A9) and `ofClosedFile`;
  - the A1 stops in the screen handlers;
  - `NotificationService.cancelRestComplete` / `cancelRestOngoing`.
- **Work:**
  1. Before the pre-upgrade copy, checkpoint the WAL: open read-write without a version, run `PRAGMA wal_checkpoint(TRUNCATE)`, close. Or copy `-wal` along with the main file and put both back. Write the failing test first.
  2. Make the put-back and `replaceWithFile` copy to a sibling temp file, flush, delete `-wal`/`-shm`, then rename over the target. A rename is atomic on one filesystem.
  3. The safe-mode export includes `-wal` and `-shm`.
  4. Finish, Cancel and Discard cancel the OS rest alarm and the ongoing notification even when the controller is idle. At startup, with no active workout, cancel any leftovers.
  5. Restore, Clear and Undo stop a running rest.
- **Files:**
  - `lib/services/db_snapshots.dart`
  - `lib/services/database_helper.dart`
  - `lib/screens/safe_mode_screen.dart`
  - `lib/providers/rest_timer_controller.dart`
  - `lib/main.dart`
  - `lib/screens/settings/restore_flow.dart`
  - `lib/screens/backups_screen.dart`
  - `lib/screens/settings/data_section.dart`
- **Depends:** P1-M2.
- **Risks:**
  - The open path can brick startup. Keep safe mode and `upgradeFaultForTesting`, and never edit a migration.
  - Patch exact lines only: some of these files aren't formatted.
- **Tests:** the pattern of `test/services/audit_storage_test.dart`:
  - WAL on, autocheckpoint 0, a "crashed" copy of the db and its `-wal`: the snapshot holds every commit;
  - a test-only v99 that fails after uncheckpointed commits keeps them;
  - a fault between copy and rename leaves the old DB intact;
  - an idle controller's Finish cancels alarm 1001 (fake sink);
  - startup cleanup.
- **Accepted when:**
  - the new tests fail on `fix/audit` and pass after;
  - the suite and the guard are green;
  - device: start a rest → force-stop → relaunch → Finish → no "Rest done".
- **Outcome (2026-12-15, branch `fix/upgrade-safety`, 1.10.3+40):**
  - N1 is **confirmed**: `test/services/upgrade_safety_test.dart` lost all 5 WAL-only workouts on the old code. The upgrade check now opens read-write without a version and snapshots through `DbSnapshots.ofOpenDatabase` (`VACUUM INTO`, or checkpoint + copy); closing that connection checkpoints the WAL. `ofClosedFile` is gone.
  - N2: `_swapIn` copies to `<db>.replacing`, flushes, drops `-wal`/`-shm`/`-journal`, renames. A failed swap in `replaceWithFile` reopens the old file; a failed put-back still ends in safe mode.
  - N3: `DatabaseHelper.databaseFiles`; the export keeps the SQLite suffixes.
  - N4: an idle `stop()` and `clearLeftovers` (startup, after the notification init; the alarm is kept while a workout is open); `reloadAllData` stops a rest.
  - 882 tests, analyze clean, guard 5/5 identical. **Device pass not done** (phone offline in adb; the owner chose to skip). Use `am kill` on a backgrounded app, not force-stop: force-stop cancels the app's alarms itself, so it can't show the bug.

#### P1-M5 · Audit carry-overs I1, I4, I5
Should · S–M, medium.
- **Objective:** fix what the audit suggested and a lifter would notice. I2 moves to P3-M4 (it changes coach output). I3 moves to P2-M3 (CSV).
- **Work:**
  - **I1:** a repeat keeps the superset groups and the `templateId`, for non-archived members only. A group left with one member dissolves.
  - **I4:** the merge confirmation warns when the load types differ.
  - **I5:** the duplicate-name message names the archived exercise and offers Unarchive.
  - EN and IT strings.
- **Files:**
  - `lib/providers/workout_provider.dart` (`duplicateWorkout`)
  - the merge dialog in `lib/screens/exercises_screen.dart`
  - `lib/dialogs/exercise_form_dialog.dart`
  - `lib/providers/exercise_provider.dart`
  - the ARBs
- **Depends:** P1-M2.
- **Risks:** with I1, rotation now follows a repeated template workout. That is intended. Check that `TodayPlanner` matching doesn't count it twice.
- **Tests:**
  - repeating a superset workout keeps its groups;
  - an archived member is skipped;
  - rotation advances;
  - the merge text for each load type;
  - Unarchive from the duplicate message.
- **Accepted when:** the tests pass, the guard is identical, and the device items are added to `device-checks.md`.
- **Outcome (2026-12-15, branch `fix/audit-carryovers`, 1.10.4+41):**
  - I1: `duplicateWorkout` regroups the source's supersets (members still in the library; a group under 2 goes standalone) and keeps `templateId` if that template still exists. A restart then also brings back the template's exercises with no set yet (`_restoreTemplateExercises`), as for a template start. `TodayPlanner` counts a session once (its own template first), so nothing is double-counted.
  - I4: `mergeLoadTypeWarning` (in `exercises_screen.dart`) adds one sentence to the merge confirmation.
  - I5: `offerUnarchive` (`lib/dialogs/unarchive_offer_dialog.dart`) from the exercise form's Add and from the picker's "Create" (which used to pick the archived exercise itself); editing onto an archived name gets a field message.
  - 890 tests (8 new), analyze clean, guard 5/5. Device pass skipped by the owner; items in `device-checks.md`. The picker path has no widget test.

#### P1-M6 · Build provenance and automated release checks
Must · S, medium.
- **Objective:** trace any build to one commit, and have a machine check the offline promise.
- **Work:**
  1. `tool/build_release.sh`:
     - refuses a dirty tree;
     - passes `--dart-define=GIT_SHA` and `GIT_DIRTY`;
     - Settings → About shows "1.11.0+40 · <sha>" ("dev" when unset);
     - writes the SHA-256 of the AAB and the mapping into `RELEASES.md`;
     - tags `v<ver>+<code>`;
     - copies the AAB, the mapping and the symbols to `~/platelog-release/<ver>/`.
     - It runs only when the owner asks for a release build.
  2. `tool/release_check.sh`:
     - analyze, test, the synthetic guard;
     - the real-data guard, if the backups are present;
     - `./gradlew :app:processReleaseManifest`;
     - fails on INTERNET or on any permission outside an allowlist.
  3. CI: the same merged-release-manifest check in the `android-build` job (no signing needed).
- **Files:**
  - `tool/build_release.sh` and `tool/release_check.sh` (new)
  - `.github/workflows/ci.yml`
  - the About section under `lib/screens/settings/`
  - `docs/RELEASES.md`
- **Depends:** P1-M1, P1-M2.
- **Risks:** a manual build without the define shows "dev"; it never crashes.
- **Tests:**
  - a widget test that About shows the define;
  - a one-off CI run on a scratch branch with INTERNET added fails (not merged).
- **Accepted when:** CI blocks INTERNET in the release manifest, and About shows the SHA on the phone.
- **Outcome (2026-12-16, branch `feature/build-provenance`, 1.11.0+42):**
  - `lib/app_version.dart` holds `appBuildNumber` (checked against pubspec like `appVersion`), `gitSha`/`gitDirty` from the defines and `versionLabel()`; About shows "1.11.0+42 · 1a2b3c4" or "· dev".
  - `tool/check_release_manifest.py`: an allowlist of the 9 permissions in today's merged release manifest (WorkManager, via home_widget, brings WAKE_LOCK, ACCESS_NETWORK_STATE, FOREGROUND_SERVICE); INTERNET is always refused. CI runs it in `android-build` after `processReleaseManifest`. A scratch branch with INTERNET added (`scratch/p1m6-internet-check`, deleted after) failed that step.
  - `tool/release_check.sh`: analyze, tests, the synthetic and real-data guards, the manifest, the upload key. Green on 16 Dec (896 tests, guard 5/5).
  - `tool/build_release.sh` builds from a clean `main`, runs the check, passes the defines, splits the Dart symbols, refuses a debug-signed AAB, copies AAB + mapping + symbols + `SHA256SUMS` to `~/platelog-release/<ver>+<code>/` and records a row in `docs/RELEASES.md`. **Deviation:** it does not tag. A tag means verified (`quality-bar.md`), so `tool/build_release.sh tag` sets it later, after checking the AAB still matches its recorded hash. Only the refusal paths were exercised: no release build was asked for.
  - `docs/RELEASES.md` also lists the hashes of the earlier hand-built AABs still on the dev box (+10, +11, +16, +18).

#### P1-M7 · Device verification of the integrated build
Must · L, medium: needs the phone paired.
- **Objective:** prove plans 1–3, 5 and 8 and P1-M4/M5 on Android.
- **Exists:**
  - `device-checks.md`;
  - the `ui.py` and `shot.sh` helpers in `~/scratch/coach-v2/n9/`;
  - the test phone (LineageOS, Android 16);
  - the a16 AVD.
- **Work:** one debug build of `main`, with evidence in `~/scratch/p1-m7/`.
  - **a. Upgrade with real data.**
    1. Build a debug APK of the 1.2.1+18 commit and install it.
    2. Restore the owner's newest v10 backup, then log a workout, a rating and a rest.
    3. Install the `main` debug build over it (v10 → v17 in place). Both builds are debug-signed with the same key.
    4. Compare the counts.
    5. Then run the dated backups, Restore + Undo, Clear + Undo, archive and unarchive, and merge.
  - **b. Lifecycle:**
    - start, finish, cancel, discard, and a rest running at Finish;
    - background and foreground;
    - force-stop and `am kill` mid-rest and mid-workout;
    - a restart restores the template members and the supersets;
    - notification permission denied, then granted;
    - exact alarms denied, so the inexact path runs;
    - a reminder fires on a locked phone;
    - backfill mode.
  - **c. Calculations and screens:**
    - bodyweight, assisted and both-sides lifts: form, labels, records, Progress, History, Details, PDF and CSV volumes;
    - kg and lb;
    - EN and IT at 360 dp;
    - the Coach tab in dark and light.
  - **d. Emulator, only for API levels the phone can't cover:**
    - API 28/29: the file-copy snapshot path and the exports via `WRITE_EXTERNAL_STORAGE`;
    - API 24: a smoke test;
    - API 31–33: the exact-alarm request flow.
- **Depends:** P1-M3 to M6, and the owner's pairing code.
- **Risks:** the phone is unreachable. Wait and ask; never fall back to the emulator for (a) to (c).
- **Tests:** every bug found gets a failing automated test first, where one can be written.
- **Accepted when:** every item for this release is ticked with a screenshot or a note, and every bug is either fixed or listed as a known issue with its severity.
- **Outcome (2026-12-16, branch `fix/p1-m7-device-pass`, 1.11.1+43), emulator only by the owner's choice** (a16 for a–c, API 28 for d; the "never fall back to the emulator" risk line was overridden by the owner). Results per item: the run log in `device-checks.md`.
  - **Fixed, each with a failing test first:** Undo SnackBars (archive, workout delete, History) stayed up until dismissed (`persist: false`); "All" didn't leave the Archived view; set rows showed "25 kg" for an assisted lift (now `formatLoad`, wider column); the Workout tab's Start stored "My Workout" as the name (the owner's data has one such workout); History cards overflowed 21 px at 360 dp in Italian (`Wrap`); Clear All Data said it couldn't be undone; `template_edit_test` flake.
  - **Known issues, not fixed:**
    - **High:** on API 28 (Android 7–9 users) every write to Download/PlateLog fails with EACCES, even with WRITE_EXTERNAL_STORAGE granted, so a restore refuses to start and backups and exports fail. The app never requests the permission either. Needs its own milestone (or a minSdk 29 decision by the owner).
    - Low: a reminder 2 min ahead didn't post once (09:29), then did (09:37); recheck on the phone.
    - Low: after a reinstall, every workout adds a "platelog_auto_backup (n)" pair to Downloads (the old files belong to the earlier install).
    - ~~Low: after a break, a bodyweight lift says "start 5% lighter" and targets one more rep (`body_load.dart` turns add-weight into add-reps).~~ Fixed in 1.39.0 (coach engine 5).
    - Low: after a kg → lb switch, coach targets and totals show unrounded conversions ("230,46 lbs").
    - ~~Low: while exact alarms are denied, the first rest of each launch opens the system page again.~~ Fixed in 1.39.0: only the button in the rest timer's sheet opens it.
    - Low (wording, owner's call): the Italian nav label "Allenamento" breaks onto two lines at 360 dp; the exercise chart's date labels collide.
  - **Not run:** the real phone, API 24 and 31–33, the PDF, the home-screen widget, the coach-block and template groups, supersets after a restart.

#### P1-M8 · Privacy policy, listing and docs match the app (N11)
Must · S, low. The owner publishes the Console changes.
- **Work:**
  - Remove the billing and Pro text from the policy (`gh-pages:privacy.html`; touch only PlateLog's file there).
  - List the real permissions and what each is for.
  - Mention the dated backups in `Download/PlateLog/auto` and the private snapshots.
  - An Italian page is optional.
  - Re-check the Data safety form (nothing collected or shared), the ads declaration (none) and the content rating.
  - Mark `COACH.md` "Free vs Pro" and plan 6 as superseded.
  - Refreshing the listing screenshots is optional and the owner's call.
- **Depends:** none. It can run at any time in P1.
- **Accepted when:** the live policy matches the release candidate's merged manifest.

- **Outcome (2026-12-16, 1.12.0+44):**
  - **minSdk 24 → 29** (owner's call, instead of fixing the API 28 EACCES from P1-M7): Android 7–9 are dropped; `WRITE_EXTERNAL_STORAGE` is removed from the manifest and from `tool/check_release_manifest.py`'s allowlist. The release merged manifest now has 8 permissions, no INTERNET, minSdkVersion 29.
  - **Policy:** `gh-pages:privacy.html` (local commits d12e749 + 9e52e2e, **not pushed**): no billing or Pro, the dated backups and private undo copies, the permission list matches the 8 above (storage line removed, WorkManager line added), effective 16 Dec 2026. No Italian page.
  - `COACH.md` "Free vs Pro" and plan 6 were already marked superseded (P1-M2 session).
  - **Owner:** push `gh-pages`; re-check the Data safety form (nothing collected or shared), ads (none) and content rating in the Console; the Console will show Android 7–9 devices as no longer supported. Screenshots unchanged.

#### P1-M9 · Verified release through Play
Must · M, low/medium: owner-driven.
- **Work:**
  1. Bump to 1.11.0+40 and write release notes in EN and IT.
  2. Run `release_check.sh`, then build the AAB (only when the owner asks).
  3. Run an x86_64 release smoke test on the emulator first, as an R8 check.
  4. Upload to internal testing.
  5. On the test phone, install the currently released build **from Play**, restore a backup, then update **from Play** to the candidate.
     - Play App Signing means a locally signed APK can't upgrade a Play install. This is the only true test of the owner's own update path.
  6. Run the smoke set.
  7. The owner exports a backup, then updates their own phone.
  8. Promote according to owner decision 1.
  9. Fill in `RELEASES.md` and tag the commit.
- **Depends:** P1-M1 to M8.
- **Risks:** missing R8 keep rules; a versionCode that is not above every uploaded one.
- **Accepted when:** the owner's phone runs the tagged build with counts equal to their pre-update backup, and the `RELEASES.md` row is complete.

### Phase 2: data integrity and technical foundations

#### P2-M1 · Write down every training calculation
Must · S, medium.
- **Objective:** one definition per number, written before any code moves.
- **Exists:**
  - volume: `ExerciseSet.volumeFor` and the SQL `AnalyticsService._volumeWeight`;
  - e1RM: `estimateOneRepMax` (Epley, null above 12 reps);
  - the coach's own Epley copies (N7);
  - records: `utils/personal_records.dart`, plus negated weight for assisted lifts;
  - effective load and the body-weight lookup fallback: `coach/body_load.dart:58–80`;
  - `formatLoad`; kg storage and display conversion (`utils/weight_format.dart`).
- **Work:** `docs/CALCULATIONS.md`. For each metric:
  - definition and inputs;
  - the warm-up and partial-rep rule;
  - per load type, and the both-sides rule;
  - body-weight lookup and fallback;
  - units and rounding;
  - where it is computed (`file:function`);
  - deliberate differences, such as the coach using one body weight per plan where Progress uses one per date.

  Number every divergence; they feed P2-M3.
- **Accepted when:** every figure on Home, History, Details, Progress, Analytics, the PDF, the CSV and the coach maps to a section.

- **Outcome (2026-12-16):** `docs/CALCULATIONS.md`. Twelve divergences D1–D12 for P2-M3, among them warm-ups counted in History, PDF and workouts CSV set counts (D2, D3), the bodyweight placeholder counting in records only (D5), both-sides reps inflating e1RM and rep bands (D6), muscle-group double counting (D7), and mixed range ends (D11). A third volume copy lives in the workouts CSV (D12): P2-M2 should add `exportWorkoutsAsCsv` to its file list and parity test.

#### P2-M2 · One calculation module, no behaviour change
Must · M, medium.
- **Objective:** screens and exports can't drift apart again (that is how A3 happened).
- **Work:**
  - New `lib/metrics/`: pure Dart, no Flutter, with a test that checks its imports, like `lib/coach/`. It holds:
    - the working-set filter and external volume;
    - e1RM and reps per side;
    - the record key by load type;
    - effective load, delegated to `BodyLoad`, which stays where it is.
  - Point these at it: `ExerciseSet.volumeFor`, `ProgressProvider`, the Dart side of `AnalyticsService`, `PdfReportService`, the CSV export and the records code.
  - Keep the SQL expression, and add a seeded parity test: the SQL sum equals the Dart sum.
  - The coach keeps its own formulas, so the guard can't move.
- **Files:**
  - `lib/metrics/` (new)
  - `lib/models/exercise_set.dart`
  - `lib/models/analytics.dart`
  - `lib/providers/progress_provider.dart`
  - `lib/services/analytics_service.dart`
  - `lib/services/pdf_report_service.dart`
  - `lib/services/database_helper.dart` (CSV)
  - `lib/utils/personal_records.dart`
- **Risks:** small changes in output.
- **Tests:**
  - goldens on the synthetic history, taken before the refactor: Progress data, Analytics summaries, CSV and PDF totals;
  - seeded property tests in the style of `next_set_test`, with no new dependency:
    - volume ≥ 0;
    - external volume doesn't depend on body weight;
    - assisted records are monotone in assistance;
    - kg → lb → kg display stays stable.
- **Accepted when:** the goldens and the guard are identical, and only call sites moved.

- **Outcome (2026-12-16, branch `refactor/p2-m2-metrics`, 1.12.1+45):**
  - `lib/metrics/metrics.dart`: `volumeWeightSql`, `volumeWeightOfStored`, `setVolume`, `isWorkingSet`, `estimateOneRepMax` (moved from `models/analytics.dart`, which re-exports it for the coach), `addedLoad`, `effectiveLoad`, `recordWeight`, `repMaxWeight`.
  - Call sites moved: `AnalyticsService` (SQL and Dart), `ExerciseSet.volumeFor` (so History, Details and the PDF), `ProgressProvider` (both paths and the rep-max table), `WorkoutRepository.recalculatePersonalRecords`, the workouts CSV (D12 closed). `personal_records.dart` keeps the rule itself; the live check `isRepPersonalRecord` keeps its SQL `<=`/`>=` form.
  - Goldens first: `test/services/metrics_golden_test.dart` (synthetic history with one lift each turned bodyweight with placeholders, assisted and both-sides) wrote `test/fixtures/metrics_golden.json` before the move: Analytics summaries, per-workout Dart volume, record ids, Progress points and rep maxes, both CSVs. Identical after. The PDF has no golden of its own (its totals are `volumeFor`, covered).
  - `test/metrics/metrics_test.dart`: import check, seeded property tests, SQL/Dart parity (orphans and an unknown type included; D13 found).
  - Checks: analyze `--fatal-infos` clean, 909/909, coach guard identical. No screen changed; no device pass (phone unavailable).

#### P2-M3 · Calculation corrections (N5, N6, I3)
Must · S–M, medium: the numbers change on purpose.
- **Work:** one commit each, with the before and after.
  1. Both-sides lifts: e1RM and the rep bands use reps per side (odd totals floor).
  2. Progress set counts leave out warm-ups.
  3. The workouts CSV gets columns for external volume and for the bodyweight/assisted set count.
  4. Anything else P2-M1 lists.
- **Tests:** a test per fix; regenerated goldens, with the reason in the commit message.
- **Accepted when:** `CALCULATIONS.md` has no open divergence, or each one left is marked deliberate.

- **Outcome (2026-12-16, branch `fix/p2-m3-calculations`, 1.13.0+46), owner: "your discretion"** — one commit each, golden regenerated with the reason:
  1. D6/N5: both-sides lifts use reps per side for e1RM (Progress) and the rep bands (`repsPerSide`, `repsPerSideSql`). Golden: only that lift's e1RM points and the bands moved.
  2. D2/D3/N6: History, Workout Details, the PDF, Progress and the workouts CSV count working sets; the workouts CSV adds `warmupSets`, `bodyLoadSets` (last). Golden: only Progress `totalSets` and the CSV moved.
  3. D8: Progress falls back to the profile body weight, as the coach does. Golden unchanged.
  - D10 checked (cancel/delete recalculate records). D1, D4, D5 (→ P2-M4), D7, D10, D11, D13 marked deliberate in `CALCULATIONS.md`; D9 stays with the coach's lb display.
  - Tests: `test/services/calculation_corrections_test.dart` (8, each failing on the old code). Checks: analyze `--fatal-infos` clean, 917/917, coach guard identical.
  - Not verified: no device pass (phone unavailable): the History and Details set counts and the Progress "N sets" are visible changes, Italian included (no new strings).

#### P2-M4 · Database consistency check
Must · M, high.
- **Objective:** foreign keys are off on purpose. This check replaces the guarantees they would give. It is reused by P2-M5/M7/M9.
- **Added by P2-M3:** a bodyweight placeholder (< 1 kg) counts as no added load in the record rule too (`CALCULATIONS.md` D5): change `recordWeight` and `isRepPersonalRecord`, then recalculate every exercise's stored flags once.
- **Work:** `DatabaseConsistency.check(db)`, read-only, returning a report. It covers:
  - `quick_check` (`integrity_check` on demand);
  - sets whose workout or exercise is missing;
  - groups, ratings and check-ins that point at a missing row;
  - templates that name a missing exercise;
  - more than one active workout;
  - sets dated in the future;
  - a duplicate (workout, exercise, setNumber);
  - completed workouts with no sets (counted only).

  Repairs stay where they are (`repairOrphanedSets`).
- **Files:** `lib/services/database_consistency.dart` (new).
- **Tests:**
  - one seeded broken row per check;
  - a clean synthetic history reports nothing;
  - 5 years of data checks in under 1 s on ffi.
- **Accepted when:** the owner's latest backup (outside the repo) is either clean or its findings are explained.

- **Outcome (2026-12-16, branch `feature/p2-m4-consistency`, 1.14.0+47):**
  - `lib/services/database_consistency.dart`: `DatabaseConsistency.check(db, {fullIntegrityCheck, now})` → `ConsistencyReport` (findings with a count and up to 10 ids; `isClean` ignores the informational empty-workout count). Every check in the list above. Read-only; nothing calls it in the app yet (P2-M5/M7/M9 will).
  - Tests: `test/services/database_consistency_test.dart`, 16: one broken row per check, the synthetic history clean, 900 workouts (5 years, >10,000 sets) under 1 s on ffi.
  - **Owner's latest backup** (10 Dec, dev box only: 86 workouts, 1,450 sets, 29 ratings): **clean**, full `integrity_check` included, 12 ms.
  - D5: `recordWeight` reads a bodyweight placeholder as no added load in the live check (`recordWeightSql`) and the replay; `ensureRecordRuleCurrent` (startup, after the database opens, failures logged only) recalculates every stored flag once, keyed by `record_rule_version` in SharedPreferences. Restores already recalculate.
  - Checks: analyze `--fatal-infos` clean, 938/938, coach guard identical, metrics golden unchanged.
  - Not verified: device (phone unavailable): the startup recalculation on a real upgrade.

#### P2-M5 · Backup inspector and counts in every export (N8)
Must · M, high.
- **Work:**
  1. Exports gain `"integrity"`: row counts per table, plus the app version and SHA. The `format` id stays the same, so older apps ignore it.
  2. `BackupInspector` (pure Dart) checks:
     - the tables required at that `schemaVersion`;
     - the required columns and their types;
     - duplicate ids;
     - references;
     - the counts against `"integrity"`.

     Errors block a restore; warnings show in the dialog.
  3. (Should) SHA-256 over the canonical `tables`, using `package:crypto` (already a transitive dependency; promote it to direct).
- **Files:**
  - `lib/services/backup_inspector.dart` (new)
  - `lib/services/database_helper.dart`
  - `lib/services/backup_service.dart`
  - `lib/l10n/backup_errors.dart`
  - the ARBs
- **Risks:** rejecting a valid old backup. Every old-schema fixture must still pass; add any that are missing.
- **Tests:** truncated JSON, a missing table, a count mismatch, a dangling set, and all old-schema fixtures accepted.
- **Accepted when:** a crafted incomplete file is refused with a clear message in EN and IT.

- **Outcome (2026-12-22, branch `feature/p2-m5-backup-inspector`, 1.15.0+48):**
  - `lib/services/backup_inspector.dart` (pure Dart): `BackupInspector.inspect(backup)` runs in `BackupService.readBackup`, so both restore paths (picked file, dated copy) go through it. `BackupService.exportAll` adds `"integrity"`: `appVersion`, `commit`, `counts` per table, `tablesSha256`. A file without it (before 1.15.0) is accepted without a warning.
  - **Errors** (refused, naming the data in the app's language): a missing table, a count that differs, a missing/null/wrong-type value, a repeated id or unique key, a malformed `"integrity"`, a file cut short (also inside a multi-byte letter).
  - **Warnings** (in the restore dialog): sets whose exercise is gone (the restore repairs them), other dangling references, a checksum that differs. A dangling set only warns, on purpose: versions before v16 left them in real backups.
  - Tables count as required from the first version whose exporter is known to write them: 6 since v1; templates, supersets and measurements since v8 (the v2–v7 exporters aren't in the repo); ratings v10; readiness v12.
  - Tests: `test/services/backup_inspector_test.dart` (the column, unique-key and table lists are held to a fresh database's `PRAGMA`s; a backup of every version v1–v17 is accepted and restored), the messages in EN and IT, both dialogs in Italian. The synthetic fixture gained its four empty tables.
  - Checked outside the repo: the four real and demo backups on the dev box (v8, v9, v9, v10) have no errors and no warnings.
  - Checks: analyze `--fatal-infos` clean, 981/981, coach guard identical, metrics golden unchanged.
  - Not verified: device (phone unavailable): the refusal, the warning and a normal export → restore, in Italian (`docs/device-checks.md`).

#### P2-M6 · Verify every backup after writing it
Must · M, medium.
- **Work:**
  - After every write (automatic and manual), read the file back through MediaStore (`ExportService.readFromDownloads`).
  - Inspect it, and compare the counts with the database at export time.
  - Store `backup_last_verified` (when, file, counts, ok, error).
  - Settings → Backups shows "Last verified backup …".
  - A failure is always visible (on the screen plus one SnackBar), never silent.
- **Risks:** an extra ~1 MB read after each workout; MediaStore latency on old Android.
- **Tests:** a `BackupFileStore` that truncates or drops the write makes the verification fail; the good path passes.
- **Accepted when:** on the phone, a backup shows as verified with its counts.
- **Outcome (2026-12-22, branch `feature/p2-m6-verify-backups`, 1.16.0+49):**
  - The read-back must equal what was written, character for character, which is stricter than comparing counts; the export itself goes through `BackupInspector`. Covers the latest file, the dated copy, the manual JSON export and the safety copy. Not the CSVs.
  - `lib/services/backup_verification.dart`: `BackupProblem` (not written, missing, unreadable, damaged, not restorable), `BackupFailure`, `BackupVerification` (the pref `backup_last_verified`).
  - A dated copy that fails isn't listed and prunes nothing. A failing latest file no longer stops the dated copy from being written.
  - The safety copy must pass before a restore starts, except for data the inspector rejects (a restore is the way out of that). It isn't recorded as the last backup.
  - `media_store_plus` never completes a call that throws on the Android side, so the app would have waited forever: storage calls now time out after 30 s.
  - Tests: `test/services/backup_verification_test.dart` (files dropped, cut, cut inside a letter, stale, write and read errors, no answer), the Backups screen in Italian, the message after Finish.
  - Checks: analyze `--fatal-infos` clean, 1007/1007 tests, coach guard identical, metrics golden unchanged.
  - Not verified: device (phone off): the MediaStore read-back itself, its speed, and the new line in Italian (`docs/device-checks.md`).
  - **Finding, from reading the code, not reproduced: backups probably fail on Android 10 (API 29), the oldest version supported.** There the plugin uses plain file paths instead of MediaStore, and the manifest has neither `requestLegacyExternalStorage` nor a storage permission, so Download/PlateLog should be refused, as on API 28 in P1-M7. That would also block every restore (no safety copy). Needs an API 29 emulator to confirm and its own fix. **Closed 2026-12-23** by dropping Android 10: `minSdk` 30 (owner's call, 1.25.0+61). It was never reproduced.

#### P2-M7 · Trial restore into a temporary database
Must · M, high.
- **Work:**
  - `importAllTables` takes a target `Database`.
  - `BackupService.trialRestore`:
    1. opens a temp file at the current schema (`openDatabaseAt`);
    2. imports, repairs, recomputes the records and runs P2-M4;
    3. compares the counts;
    4. deletes the temp file.
  - It runs before every real restore (any error refuses the restore), and from Settings → Backups → "Test restore", which records the last successful test.
- **Risks:** repositories use the singleton database. Pass the database explicitly, so the trial never touches the live one.
- **Tests:**
  - after a trial, the live DB is byte-identical;
  - a bad backup fails the trial, and the real restore never starts.
- **Accepted when:** the restore flow runs the trial first.
- **Outcome (2026-12-22, branch `feature/p2-m7-trial-restore`, 1.17.0+50):**
  - `BackupService.trialRestore` runs in `confirmAndRestore` after the confirmation and before the safety copy, so both restore paths go through it. It shares its import, repair and record steps with the real restore (`_load`), in a database that `DatabaseHelper.withTrialDatabase` opens in `gym_tracker.db.trial` and always deletes (also at the next start, if the app was killed).
  - **Refuses on:** any error while loading, a table with a different number of rows than the file (exercises added by the repair are expected), a failed integrity check, a set still without its exercise. What the inspector only warns about doesn't refuse.
  - **Settings → Backups → Test restore** reads the newest daily copy from storage and tries it. The last one that passed is the pref `backup_last_trial`; a failure is said in a dialog and not recorded.
  - Repositories take the database as an optional argument (`importAllTables(into:)`, `repairOrphanedSets(on:)`, `recalculatePersonalRecords(on:)`).
  - Tests: `test/services/trial_restore_test.dart` (the live file byte-identical after a pass and after each kind of failure), and the Backups screen in Italian, including the first test that confirms a real restore through the dialogs.
  - Checks: analyze `--fatal-infos` clean, 1019/1019 tests, coach guard identical, debug APK builds.
  - Not verified: device (phone off): how much longer a restore takes (it now loads the data twice), and the new card in Italian (`docs/device-checks.md`).

#### P2-M8 · Restore, Undo and merge that survive interruption (N9, N10)
Must · M–L, high.
- **Decision:** keep the in-place transactional import rather than building the database aside and swapping files. With P1-M4's atomic put-back and P2-M7's trial, the guarantee is the same with less change. Revisit only if a device test disagrees.
- **Work:**
  - A journal in prefs (op, snapshot, stage), written before the import.
  - The Undo record is written before the import.
  - The post-import steps are made idempotent, and re-run at startup while the journal is open.
  - The journal is cleared last.
  - Clear and Undo follow the same pattern.
  - Merge and the coach reset take a snapshot and offer Undo.
  - Free space must be at least 2 × the database plus the backup before a snapshot or a restore. It is read through a small StatFs method channel (no new package).
- **Files:**
  - `lib/services/backup_service.dart`
  - `lib/services/db_snapshots.dart`
  - `lib/services/exercise_repository.dart`
  - `lib/main.dart` (startup)
  - `MainActivity.kt`
- **Tests:**
  - fault hooks after each stage, then a simulated relaunch: the end state equals a completed restore;
  - a store that throws "storage full";
  - Undo after a merge.
- **Accepted when:** every stage boundary has a test, and on the device, `am kill` during a large restore is finished by the relaunch.
- **Outcome (2026-12-22, branch `feature/p2-m8-interruption-safe`, 1.18.0+51):**
  - Restore, Clear, Undo, merge and the coach reset all run through `BackupService._change` → `_complete` on a journal (`lib/services/data_journal.dart`, pref `data_journal`). The journal and the Undo record are written before the data changes, and the journal is closed last. `resumeInterrupted` runs in `main.dart` before any provider reads.
  - **After a kill** the next start finishes the change, from a copy of the backup kept in the snapshots folder. If that fails, or two starts are cut short, it puts the snapshot, the prefs and the earlier Undo back.
  - **After an error** in the running app, everything is taken back at once. The journal never stays open while the app is in use, so nothing logged later can be lost to it.
  - **Merge and coach reset** take a snapshot and offer Undo for 7 days. Since they are more frequent than a restore, undoing one offers the change before it again, up to three deep. Their confirmations now point to Settings → Backups.
  - **Free space:** 2 × the database plus the backup, through a StatFs channel in `MainActivity.kt`. An unknown amount stops nothing.
  - The app doesn't say at startup that it finished or took back a change.
  - Tests: `test/services/interrupted_change_test.dart` kills and fails each operation at each of the eight stages, plus a second kill while finishing, a change that can't be finished, Undo after a merge, and storage full. Widget tests cover the new messages.
  - Checks: analyze `--fatal-infos` clean, 1146/1146 tests, coach guard identical, debug APK builds.
  - Not verified: device (phone off): the kill during a large restore from the acceptance criteria, the StatFs channel, and the new texts in Italian (`docs/device-checks.md`).

#### P2-M9 · System Health screen
Should (its core is Must) · M, medium.
- **Work:** Settings → System health shows:
  - the version and SHA, the schema version, the database size;
  - the consistency check (runs on tap);
  - the last backup written and verified, and the dated copies on record against those still present;
  - the last restore test;
  - snapshots and any pending Undo;
  - free storage;
  - the notification permission and exact-alarm capability (`refreshExactAlarmCapability`);
  - language, units, coach and goal.

  "Copy diagnostics" holds these values only, with no exercise names, workouts or notes. Training data is added only through an opt-in "counts" box. The screen says exactly what the export contains.
- **Files:** `lib/screens/settings/system_health_screen.dart` (new), `NotificationService`, the ARBs.
- **Tests:**
  - widget tests in EN and IT, plus the Italian smoke walk;
  - the diagnostics contain no exercise name from the fixture.
- **Accepted when:** the screen is right on the phone.
- **Outcome (2026-12-22, branch `feature/p2-m9-system-health`, 1.19.0+52):**
  - Settings → About → System health (`system_health_screen.dart`), with every value above. `SystemHealth.collect` (`lib/services/system_health.dart`) reads each one on its own, so one that can't be told shows as "Unknown" and the rest still appear. It reads again when the app comes back to the front.
  - **Dated copies:** each one on record is looked up in the folder (`BackupFileStore.exists`), after the screen is already up. Storage that refuses or never answers is "could not be checked", not "missing".
  - **Diagnostics:** the screen shows the exact text it copies, in English whatever the app's language. Beyond the spec, error details, file names and sample ids are left out too, since those can quote data. The data check gives only kinds and numbers. Counts go in only when the box is ticked.
  - Tests: `test/widgets/system_health_screen_test.dart` (EN and IT; no exercise name from the library or the fixture in the text; a deleted copy, storage that throws or hangs, a failed backup, refused permissions, a pending Undo), and the Italian smoke walk scrolls the whole screen.
  - Checks: analyze `--fatal-infos` clean, 1157/1157 tests, coach guard identical, debug APK builds.
  - Not verified: device (phone off): the acceptance criterion itself, with the real permissions, MediaStore lookup and free space (`docs/device-checks.md`).

#### P2-M10 · Long-history and upgrade-chain tests
Should · M, medium.
- **Exists:** frozen per-version migration tests; `integration_test/perf_test.dart` (600 workouts); `tool/synthetic_history.dart`.
- **Work:**
  1. Full-chain tests: populated v8 and v10 databases (the shipped schemas), built from frozen SQL plus synthetic rows, upgraded to the current schema; compare the exported rows.
  2. A 5-year synthetic history (about 1,300 workouts and 30,000 sets) with ffi timing budgets for:
     - History search and paging;
     - Analytics;
     - export, inspect and trial restore;
     - the consistency check.

     Keep the margins generous, to avoid flaky tests.
  3. Run `perf_test` on the phone once per phase.
- **Accepted when:** the budgets are written in `quality-bar.md` and met.
- **Outcome (2026-12-22, branch `feature/p2-m10-long-history`, 1.19.1+53):**
  - **Upgrade chain:** `test/upgrade_chain_test.dart` builds a v8 and a v10 database from the schemas as shipped (`test/fixtures/schema_v8.sql`, `schema_v10.sql`, taken from git and frozen). It fills them with the synthetic history plus templates, a superset, measurements, partial reps, notes and every profile setting, then upgrades. Every exported row must equal the old one, with the later columns at their defaults and the columns of a fresh install. The consistency check must be clean and the export must pass a trial restore. A set orphaned by an old exercise delete gets its archived exercise.
  - **Budgets:** `test/performance/long_history_test.dart`, 1,300 workouts and about 30,000 sets; the table is in `quality-bar.md`, and all are met.
  - **Found and fixed:** the History filter by exercise reread every set of that exercise for each workout, so its time grew with the square of the history: 405 ms on the dev box, now 4 ms, with the same results.
  - **Seen, not changed:** most of the Analytics time (0.77 of 0.95 s) is `muscleGroupVolume`, which reads every set of the range to show the last 12 weeks. It grows in line with the history.
  - Checks: analyze `--fatal-infos` clean, 1170/1170 tests, coach guard identical, debug APK builds.
  - Not verified: `perf_test` on the phone (phone off; `docs/device-checks.md`).

### Phase 3: make the coach demonstrably useful

#### P3-M1 · Widen the coach guard first
Must · M, medium.
- **Objective:** protect the parts that P3 changes before changing them.
- **Work:**
  - New backtester modes:
    - `--review`: replays every day (nudges, the usual, the gaps);
    - `--deload`: the detected weeks.
  - Add the existing `--bodyweight` report to CI.
  - Add a **second** synthetic fixture with bodyweight, assisted and both-sides lifts, check-ins, a planned deload week, and varied exercise order (the same lift sometimes first, sometimes after same-muscle work, for P3-M6). It is a new file, so today's two reports stay byte-identical.
  - Extend `guard.sh` (outside the repo) the same way.
- **Files:**
  - `tool/coach_backtest*.dart`
  - `tool/synthetic_history.dart`
  - `test/fixtures/`
  - `.github/workflows/ci.yml`
- **Accepted when:** CI fails if any of these reports changes.
- **Outcome (2026-12-22, branch `feature/p3-m1-coach-guard`, 1.19.2+54; no change to the app itself):**
  - **Second fixture:** `test/fixtures/synthetic_varied.json`, written by `make_synthetic_history.dart --varied`: 114 workouts with belted, assisted, plain bodyweight and both-sides lifts, weigh-ins, ratings, check-ins, one unplanned and one planned deload week, a two-week break, and lifts done both first and after same-muscle work. The first fixture and its two reports didn't move.
  - **`--review`** replays every day to 23:59: the usual, the gaps, the nudges, the next workout and the deload-week advice. **`--deload`** lists every week with a light session, the share, and what was detected or planned. `--bodyweight` is unchanged and now runs in CI.
  - **The replay is held to the app:** the tools can't import `CoachService`, so `tool/coach_replay.dart` composes the same engines and `test/services/coach_replay_test.dart` compares it with the real service and Today hub at six dates.
  - **CI** regenerates both fixtures and all five reports. `guard.sh` checks eight real-data reports instead of five.
  - **Proved by changing rules one at a time:** the reports moved for the usual's weeks, the volume margin, the light share, the stalled-lift count, the rest cap, the unused-template days and the assisted load. Two rules move no report, and only unit tests catch them: the gap's weight in the next-workout pick, and the 14-day body-weight window.
  - **In the data, in no report yet:** check-ins (P3-M2/M3) and both-sides reps, which only change the engine under a goal other than Balanced.
  - **Finding, not changed:** deload-week detection reads logged weights (`docs/COACH.md` § 16), and the report shows the effect. Less assistance is progress but counts as a light session, more assistance in a real deload week doesn't, and a small drop in belted weight counts as light although the total barely moves. No week was wrongly detected in the fixture. The owner's data has no detected week and no assisted lift, so it isn't affected today. A fix belongs in P3-M4 or M7, with the reports regenerated. **Fixed** in 1.21.0 (branch `fix/gemini-port`): detection reads effective load.
  - Checks: analyze `--fatal-infos` clean, 1182/1182 tests, all guard reports identical, debug APK builds.

#### P3-M2 · Measure outcomes from the history (no schema)
Must · M, high.
- **Exists:** everything a replay needs is stored:
  - sets (weight, reps, RPE, warm-up, time), ratings and check-ins;
  - body weights by date;
  - deload weeks (in backups since 1.8.0);
  - the engine is deterministic and takes `asOf`;
  - the backtester already scores agreement, exact weight, reps in target and next-set decisions.
- **Not stored:**
  - the goal in force at the time (`coachGoal` holds the current one only);
  - whether "Use" was tapped;
  - the engine version that showed the advice.

  A replay therefore scores today's engine, not what the owner saw. That is enough to evaluate the engine.
- **Work:**
  - An `engineVersion` constant in `lib/coach`, bumped with any intentional change and printed in every report.
  - New report sections:
    - by confidence level (after P3-M3);
    - by workout context: position, and earlier same-muscle sets (feeds P3-M6);
    - after breaks of 14+ and 28+ days;
    - a "too hard" proxy: missed by 2+ reps, or rated too hard;
    - a "too easy" proxy: hit at RPE ≤ 7, or rated too easy;
    - stability: up, down, up within 3 sessions;
    - by month.
  - Each section states that agreement isn't the same as optimal.
- **Accepted when:** the reports run on both fixtures and on the owner's data, with a short written reading of the real report kept in `~/scratch`.
- **Outcome (2026-12-22, branch `feature/p3-m2-outcomes`, 1.19.3+55; no change to the app itself):**
  - **`engineVersion`** is 1 (2 since 1.21.0), in `lib/coach/progression_engine.dart`. Every report prints it, the only line that changed in the existing ones.
  - **`--outcomes`** scores the target each lift started its workout with, from what was logged before it, the deload weeks known then and the day's check-in. Sections: month, position, earlier same-muscle sets, break, check-in, action, the too-hard and too-easy sessions one by one, and stability. Sessions in a baseline or a deload are left out. "By confidence level" comes with P3-M3. By check-in and by action are extra: the first covers what P3-M1 left out, the second shows which targets are missed.
  - **A rating counts only if today's engine still asks for as much** (too hard) or as little (too easy), within a rep. The rated target may come from another version.
  - **Held to the app:** `test/services/coach_replay_test.dart` starts six workouts of the varied fixture in the real `CoachProvider` and gets the same targets, deload weeks and check-in calibration. `test/services/coach_outcomes_test.dart` covers the report's own rules.
  - **CI** runs it on both fixtures, and `guard.sh` checks nine real-data reports.
  - **Reading of the real report:** `~/scratch/coach-v2/outcomes-reading-2026-12-22.md`. Earlier same-muscle work is the clearest sign of a target that is too hard, also within the same lift, which supports P3-M6. Breaks have too few sessions to act on. Nothing else calls for a rule change.
  - **Limits:** without an RPE on the top set an easy session doesn't show, and the owner's data has no check-ins.
  - Checks: analyze `--fatal-infos` clean, 1201/1201 tests, all guard reports identical, debug APK builds.

#### P3-M3 · Confidence that means something
Should · M, high.
- **Work:** `lib/coach/confidence.dart` returns High, Moderate or Low, plus the reason codes that set it, from:
  - qualifying sessions in the window;
  - days since the last one;
  - a baseline, `welcomeBack` or unsupported status (any of these means Low);
  - the age of the body weight, for bodyweight lifts;
  - a recent rating that contradicts the rule;
  - a load-type or both-sides change inside the window.

  It shows no percentages. It is output-only: `analyze` and `nextSet` never read it, so the guard stays identical. The UI shows one line in the Why sheet and a marker on the lift board, in EN and IT.
- **Testable definition:** in P3-M2's report, the exact-weight and reps-in-target rates must order High > Moderate > Low on both fixtures and on the real data. If they don't, change the thresholds, not the wording.
- **Accepted when:** the ordering holds, there are unit tests per rule, and the guard is identical.
- **Outcome (2026-12-22, branch `feature/p3-m3-confidence`, 1.20.0+56):** the rules, thresholds and limits are in `docs/COACH.md` § 17.
  - **Built:** the model, one line in the Why sheet, signal bars on the lift board (EN + IT), and "By confidence level" in `--outcomes`, with a second table by reason.
  - **The ordering holds fully on the real data only.** Exact weight / reps in target ±1 / too hard:

    | Data | High | Moderate | Low |
    |---|---|---|---|
    | Real data (139 / 258 / 68 sessions) | 59 / 87 / 8% | 52 / 84 / 9% | 46 / 68 / 13% |
    | Main fixture (349 / 235 / 35) | 35 / 83 / 9% | 47 / 82 / 10% | 43 / 47 / 20% |
    | Varied fixture (81 / 327 / 52) | 63 / 82 / 11% | 56 / 71 / 16% | 63 / 64 / 19% |

    Reps in target orders on all three, and so does too hard. Exact weight doesn't on the fixtures, and none of the thresholds tried (window, sessions, days since) made every ordering hold: a baseline repeats the last weight and so do the made-up lifters. So the report's note now asks for reps and too hard to order.
  - **Rechecked with engine version 2 when both were merged (1.22.0):** the same reading, no threshold moved.

    | Data, version 2 | High | Moderate | Low |
    |---|---|---|---|
    | Real data (140 / 258 / 68 sessions) | 59 / 87 / 8% | 54 / 85 / 9% | 46 / 68 / 13% |
    | Main fixture (349 / 235 / 35) | 35 / 83 / 9% | 48 / 82 / 10% | 43 / 47 / 20% |
    | Varied fixture (82 / 326 / 52) | 65 / 81 / 11% | 57 / 72 / 16% | 63 / 64 / 19% |

  - **High and Moderate are close:** 1 to 3 points of reps in target on the main fixture and the real data. Low is the level that says something.
  - **A changed load type or "both sides" is inferred from the numbers**, because nothing dates it. It fires on 1 session in each fixture and 3 in the real data, and those look like ordinary jumps. Dating the change would need a schema column.
  - **`longGap` and the two body-weight reasons never set a level in any of the three data sets**; only the unit tests cover them.
  - **Guard:** `analyze` and `nextSet` don't read it. Every report is identical except `--outcomes`, which only gained the new section (fixtures updated in this commit; `engineVersion` stays 1).
  - Checks: analyze `--fatal-infos` clean, 1222/1222 tests, debug APK builds. Device pass pending.

#### P3-M4 · Deload weeks out of the review's usual (I2)
Should · S, medium: an intended change in coach output.
- **Work:** exclude planned and detected deload weeks from the `usual` (`weekly_review.dart:252–259`). Look further back, up to 8 weeks, to keep 4 trained weeks. The review says the deload weeks were left out.
- **Tests:**
  - unit tests;
  - the P3-M1 review report changes, with the diff explained and the baselines regenerated in the same commit.
- **Outcome (2026-12-22, branch `fix/gemini-port`, 1.21.0):**
  - The usual skips deload weeks and looks up to 7 weeks back, not 8: the 56-day window only holds 7 whole past weeks on every weekday. The card says how many were skipped.
  - Three small rules came with it (`docs/COACH.md` §§ 11–13): a group trained once a week isn't behind before its day; a workout started from a template counts for that one only; a deload week called off within 2 days doesn't hold back the next.
  - What moved is in `docs/COACH.md` § 18: only `synthetic_varied_review.md`. The owner's logs don't move, because they hold no deload week.

#### Outside the milestones: what came over from `gemini/coach-overhaul` (2026-12-22, branch `fix/gemini-port`, 1.21.0+57)
Another assistant's rewrite of the coach and a wide patch to the app were reviewed line by line. What held up was rewritten here, each part with tests:
- **Data:** "Clear all data" left every default exercise without its category; deletes and record recalculation run in one transaction; exports and snapshots are whole; queries on many workouts stay under Android 10's 999 variables.
- **State:** exercises without a set survive a reload during a workout; settings changed at the same time don't undo one another; the coach reloads only when something it reads changed; failed saves say so.
- **Coach engine version 2**, with P3-M4 above: `docs/COACH.md` § 18.
- **UI:** plates per side and a warm-up chip in the workout row, the real time span on the coach card, Italian decimals on charts.
- **Left out on purpose** (no evidence, or they made targets worse): lowering targets for earlier same-muscle work without a measurement (that is P3-M6), scoring sessions by RPE, patience while cutting, a peaking week.
- **Open question for the check-in (§ 14):** its calibration compares low and normal days on performance, but a low day was also prescribed one step less, so the lower result partly confirms itself. Fixing it needs the performance measured against what was prescribed, which isn't stored. No effect for a lifter who doesn't use check-ins.

#### P3-M5 · Deload-aware analytics
Should · M, medium.
- **Work:**
  - Give Progress and Analytics the same deload-week set the coach uses (planned weeks from `CoachReviewStore` plus detected ones).
  - Mark those weeks on the trend chart and the heatmap.
  - Week-over-week against a deload week says so, instead of showing "−40%".
  - Muscle-balance and rep-range baselines leave deload weeks out.
  - Consistency still counts them as trained weeks.
  - Strength trends keep the points, but no "drop" is drawn across them.
- **Files:**
  - `lib/services/analytics_service.dart`
  - `lib/screens/analytics/*`
  - `lib/providers/progress_provider.dart`
  - `lib/coach/deload_week.dart` (read-only)
- **Tests:** a synthetic history with a deload week; widget tests in EN and IT.
- **Outcome (2026-12-22, branch `feature/p3-m5-deload-analytics`, 1.23.0+59):**
  - One set of weeks, from `CoachProvider`; `progress_provider.dart` didn't need to change. With the coach off no week is known, and the screens are as before.
  - Marks: hollow dots on the weekly trend and the strength chart, rings on the heatmap, paler bars, each with a legend that shows only when there is something to explain. The home-screen widget is left unmarked.
  - The strength line joins the normal sessions and passes over the light ones, whose points stay and can be touched.
  - Week over week shows last week's figure instead of a percentage when only one of the two was a deload week. Two in a row compare as usual.
  - Balance and rep ranges leave the weeks out by day and say so. Volume by muscle and tag still counts them, because they are totals, not baselines.
  - Fixed on the way: changing the date range or the weekly goal with Analytics open tripped a `setState` assertion in debug builds.
  - The coach's output doesn't move: all fixture and real-data reports are identical.

#### P3-M6 · Targets that know today's workout (exercise order and same-muscle work)
Must (the owner's request, 15 Dec) · L, high: a new coach input, a calibration and UI. It is switched on only if the backtest says it helps.
- **Objective:**
  - Today an exercise's session target is the same whether it comes first or after two exercises for the same muscles (a chest press done first, or after incline press and flyes).
  - The target should reflect the work already done in this workout.
  - It should also reflect the context of the past session it came from: if the lift came third last time and comes first today, last time's numbers understate it.
- **Exists:**
  - `CoachExposure` (`lib/coach/coach_models.dart`) holds a date and that exercise's sets only, so `analyze` treats every past session as if it had the same context.
  - `nextSet` (`lib/coach/next_set.dart`, `FatigueModel`) adapts within one exercise, from today's sets of that exercise only.
  - The readiness shift is the pattern to follow. `ProgressionEngine.withReadiness`:
    - runs after `analyze`, in `CoachProvider._engineSessionReport`;
    - is calibrated from the lifter's own history (§ 14);
    - moves at most one load step;
    - says when it doesn't apply (`readinessIgnored`);
    - is never seen by `analyze`.
  - The data is already stored, so no schema change is needed:
    - every set has a timestamp and an exercise id, so each past workout's order can be rebuilt;
    - every exercise has its muscle groups.

    The groups are a flat list, with no primary or secondary role (Bench Press = "Chest, Triceps, Shoulders").
- **Work, stage A** (output-only, like readiness):
  1. **The context of an exposure** (pure, new `lib/coach/workout_context.dart`). For exercise X in one workout, from the working sets logged before X's first working set:
     - its position (the n-th exercise started);
     - earlier working sets that share a muscle group with X, weighted by overlap (shared groups ÷ X's groups);
     - earlier hard sets (RPE ≥ 9, or no RPE logged);
     - all earlier working sets.

     Edge cases:
     - in a superset, only the sets logged before X started count;
     - warm-ups never count;
     - a backfilled workout uses its stamped order;
     - an exercise with no muscle groups gets its position and the total only;
     - the muscle groups are read as they are now, so an edited list also applies to the past (documented).
  2. **Carry it to the engine.** `CoachExposure` gets an optional `context`, filled in by `CoachService` and `tool/backtest_data.dart`. `analyze` ignores it, so the guard stays byte-identical.
  3. **Calibrate it from the lifter's own history** (like § 14):
     - Across all lifts, measure how a top set's e1RM changes, against that lift's own recent level, with more earlier same-muscle sets.
     - It uses `lib/metrics` (P2-M2); both-sides lifts are measured per side.
     - If the history has too little variation (always the same order), or the effect is under one load step, the calibration doesn't shift and says so.
  4. **`ProgressionEngine.withContext`** runs after `analyze` and after readiness. It compares today's context with the context of the sessions the target came from:
     - Clearly more same-muscle work today: one load step lighter, same reps. Bodyweight and assisted lifts work on effective load, so a lighter assisted set means more assistance.
     - Clearly less: one step heavier, only when calibrated (owner decision 8). Never on a deload, a baseline, an unsupported lift, or right after a missed target.
     - Readiness and context together move the target at most two steps from `analyze`'s.
     - `nextSet` re-plans from this target, as it does today.
  5. **Live and planned context:**
     - In a workout, the target is recomputed from today's logged sets when the lifter opens or returns to an exercise, never while they are typing a set.
     - The Today hub and the next-workout card assume the template's order, and say so.
     - `CoachProvider` invalidates the context when a set is added, edited, deleted or undone (P4-M4).
  6. **Explain it:**
     - New reason codes `contextLighter`, `contextHeavier` and `contextIgnored` (codes, never text).
     - One line under the target, in EN and IT, e.g. "One step lighter: 6 chest sets already done today (last time this came first)".
     - The Why sheet shows today's context next to the reference session's.
- **Measure before switching it on:** a `--context` backtest mode reports:
  - how much order variation each lift has (positions, and earlier same-muscle sets);
  - the effect measured in each bucket;
  - weight-exact and reps-in-target with and without the shift, on the tuning and holdout windows.

  It is on by default only if the holdout doesn't get worse. Otherwise it stays off in `CoachConfig`, the measurement is kept, and the reason is written down. The same report runs on the owner's data, outside the repo.
- **Stage B, later, through P3-M7:** let `analyze` itself read history in context. For example, a miss that came after much more same-muscle work than usual would count less toward a stall.
  - This changes `analyze`, so it needs an `engineVersion` bump and regenerated baselines.
  - Do it only if stage A's report shows misses or stalls being misread because of exercise order.
- **Files:**
  - `lib/coach/workout_context.dart` (new)
  - `lib/coach/coach_models.dart`
  - `lib/coach/progression_engine.dart`
  - `lib/services/coach_service.dart`
  - `lib/providers/coach_provider.dart`
  - `lib/widgets/coach/{coach_suggestion_row,coach_card,coach_why_sheet,coach_text,next_workout_card}.dart`
  - `tool/backtest_data.dart`, `tool/coach_backtest.dart`, `tool/synthetic_history.dart`
  - the ARBs
  - `docs/COACH.md` (a new section once it is built)
- **Depends:**
  - P3-M1, whose second fixture must vary the order, with the same lift done both first and after same-muscle work;
  - P3-M2 (the report framework and `engineVersion`);
  - P2-M2 (one e1RM).
- **Risks:**
  - The flat muscle list overstates overlap: triceps work "pre-fatigues" Bench Press. Start with overlap weighting. Add a primary-group flag (schema v18) only if the backtest shows overlap is too coarse.
  - The history may vary too little to calibrate. Then the coach stays honest: no shift, with the reason shown.
  - A target that moves mid-workout could surprise the lifter. It changes only when an exercise is opened.
- **Tests:**
  - context extraction: order, supersets, warm-ups, no muscle groups, backfill;
  - a rule table: first vs third, equal context, deload, baseline, unsupported, bodyweight and assisted, combined with readiness;
  - calibration: too little variation means no shift;
  - seeded properties:
    - equal context changes nothing;
    - more earlier same-muscle work is never heavier;
    - the total shift is never more than two steps;
  - widget tests for the reason line and the Why sheet, in EN and IT;
  - the existing guard reports stay byte-identical, and the `--context` report on the fixture becomes a CI baseline.
- **Accepted when:**
  - the holdout is no worse, or the shift stays off with the reason written down;
  - on the phone, the same lift shows a lighter target, with its reason, when done third after same-muscle work than when done first, in EN and IT;
  - the guard is identical.
- **Outcome (2026-12-23, branch `feature/p3-m6-workout-context`, 1.24.0+60):** built as planned and **switched on**. Rules, measurements and their limits: `docs/COACH.md` § 19.
  - Each earlier same-muscle set costs the owner 0.9% of e1RM (4.9 standard errors over the whole history). The holdout is no worse, but only 2 of its 40 sessions move.
  - The context isn't on `CoachExposure`: the provider reads all past orders once per change (`CoachService.contextHistory`), instead of once per lift.
  - Lighter from half a step, heavier only from a whole one.
  - Hard sets were tried and explain nothing more, so they aren't kept.
  - On the phone (1.24.0+60, the owner's history): Chest Press is 90 kg × 8 done first and 87.5 kg × 8 after three Pectoral sets, with the reason in the row (EN and IT) and the Why sheet (IT), and goes back to 90 when two of those sets are deleted. The next-workout card plans the same and says so (EN).
  - `engineVersion` is 3. Reports that use only `analyze` or `nextSet` differ in the version line alone; the `--context` report on the varied fixture is a new CI baseline.

#### P3-M7 · Rule changes only on evidence
Nice-to-have, conditional · per change.
- **Candidates:** only those that come out of the P3-M2/M3/M6 reports, such as the behaviour after a break, COACH_V2 open question 15, or stage B of P3-M6 (`analyze` reading history in context).
- **What each change needs:**
  - its own branch;
  - the reasoning in `COACH.md`;
  - an `engineVersion` bump;
  - before and after on both fixtures and on the real data;
  - baselines regenerated in the same commit;
  - unit and synthetic-history tests;
  - updated reason codes and EN/IT text.

#### P3-M8 · In-app recommendation log (schema v18)
Nice-to-have · M. Owner decision 5; the default is not to do it.
- **When it is worth doing:** only for in-app "followed the coach N%" statistics, or if replays drift too far from what was shown.
- **What it would take:**
  - a `coach_shown` table (workout, exercise, set, target, action, reason, `engineVersion`, used);
  - `_upgradeToV18` with a frozen test;
  - export and import;
  - inspector rules.
- Everything else in P3 works without it.

### Phase 4: make daily tracking exceptional

#### P4-M1 · Measure a real session first
Must · S, low: needs the phone.
- **Work:** record one real workout and note:
  - taps and seconds per logged set;
  - keyboard opens;
  - scrolls;
  - mis-taps;
  - how often the lifter looks for last session's numbers.

  Rank the top three frictions. Each later P4 milestone names the friction it removes. One that removes none is dropped.
- **Desk part (2026-12-23):** the owner's 1,450 logged sets, and the real flow on the a16 emulator (1080 × 2400, his data, English, coach, RPE and partials on). Time per set, mis-taps and looking up last time still need a real workout. Screenshots in `~/scratch/p4m1/shots/`.
  - **What is entered:** the next set keeps the weight 73% of the time, but weight and reps only 17% (usually 1–3 fewer reps). The first set keeps last time's first weight 67% of the time (79% since October). Since October 88% of sets have an RPE, 7% a note, 4% partials. No superset is stored.
  - **What it costs:** with "Use": 2 taps, plus a scroll after set 1. Typed: 4 taps plus the digits (weight, reps, close the keyboard, Add Set). RPE is 2 more.
  - **Frictions, ranked:**
    1. With the keyboard open, the floating Rest Timer button covers the weight field, so the number being typed can't be seen (bug).
    2. After set 1 the "How did it feel?" question pushes weight, reps and Add Set off the screen.
    3. The keyboard's key closes it instead of going from weight to reps to Add Set.
  - **Also:** without the exact-alarm permission, the first rest opens Android's "Alarms & reminders" page over the workout.
  - **P4-M3 follows from this:** fix 1 to 3 first. "Same as last set" should fill the weight only.
  - **P4-M5 confirmed:** kill the app mid-rest and relaunch, and the countdown is gone.

#### P4-M2 · Last session in the exercise card
Must · M, medium.
- **Exists:**
  - the coach card shows "Last top set" (coach on only);
  - `set_input_form.dart:76–83` deliberately doesn't prefill.
- **Work:**
  - One line under the exercise header: "Last: 60 × 8, 57.5 × 7 @ 9.5 · 3 days ago". It shows working sets, uses `formatLoad`, and notes "per side" for both-sides lifts.
  - Tapping it shows the last 3 sessions.
  - One indexed query (`idx_exercise_sets_exercise`), cached per workout.
  - With the coach on, don't repeat its line.
  - Optionally say where it came in that workout ("done 3rd"), the same context P3-M6 uses.
- **Tests:**
  - widgets: bodyweight, assisted, lb, IT, no history;
  - performance on the 5-year history.
- **Outcome (2026-12-29, 1.28.0+68):** `LastSessionLine` in the set form, under the coach's target and above the fields, so it is in sight while typing (the exercise header scrolls away).
  - "Last time · 3 days ago" and the working sets with their partials; the one that matches the next set stands out. A tap opens the last three sessions with dates and RPE.
  - It shows with the coach on or off. A workout logged after the fact gets the date and only what came before it.
  - A both-sides lift says "Reps count both sides" in the sheet; the line shows the reps as they are logged.
  - `WorkoutRepository.getLastSessions`: 4 ms on five years. Read again only when a finished workout changes.
  - Left out: where the lift came in that workout. The coach's reason says it when it matters (P3-M6).
  - Fixed on the way: after the first set on a small phone, Add Set could end 4 px under the Rest Timer button. The form gave up scrolling while the field's own scroll was still running.
  - Also fixed: on the Workout tab the Rest Timer button still covered the weight field with the keyboard open. The 1.26.0 fix only worked on the pushed page (the shell's Scaffold takes the keyboard out of `MediaQuery`).

#### P4-M3 · Faster, safer set entry
Should · M, medium.
- **Work:** only what P4-M1 justifies:
  - ± step buttons (the plate step from the equipment, and 1 rep);
  - an explicit "Same as last set" chip, so the no-prefill rule holds;
  - keyboard Next → reps → Log;
  - the Log button within thumb reach;
  - 48 dp targets and semantics labels;
  - one TalkBack check.
- **Tests:** the input flow, and the layout at 360 × 640 in EN and IT (the pattern of `workout_layout_test`).

- **First part (2026-12-23, 1.26.0+62):** the three frictions P4-M1 ranked.
  - The Rest Timer button hides while the keyboard is open.
  - The rating question sits under Add Set (`CoachRatingRow`), and the form scrolls back after a set, with the coach's target in sight where there is room.
  - The keyboard's key goes from weight to reps, then logs the set.
  - Italian on a phone: "Cancella" on one line, "Rip." and "Parz." instead of cut-off words, the three ratings on one line at 393 dp.
  - Checked on the a16 emulator and the Redmi (IT, dark). Not checked: light theme, English on the phone, TalkBack, a superset, a plate-loaded lift.
- **Second part (2026-12-30, 1.38.0+79):** what was left.
  - − and + under the fields (`ValueStepper`), 48 dp each: the weight by the step the coach learned for the lift (`CoachReport.step`; 2.5 kg or 5 lbs without the coach), the reps by one. While a field is empty they count from the last working set of today, and with none they are off.
  - "Same as last: 100 kg" writes the weight only, as P4-M1 asked. Neither fills anything by itself.
  - The notes are behind a "Note" chip and close again after the set: 7% of sets have one, and their place is what the steppers use. After a set, the target, the fields, the steps and the rating are still on one screen at 393 × 873. Partials stay: they share the fields' row, and have their switch in Settings.
  - A set 2 one rep down is now 3 taps without the keyboard, instead of 4 and the digits.
  - Not done: a TalkBack pass. The labels are there ("Weight: 5 kg less").

#### P4-M4 · Undo last set
Should · S–M, high: state spans the timer and the coach.
- **Exists:**
  - `deleteSet` recomputes records;
  - the set-added SnackBar (`workout_screen.dart:655`);
  - `nextSet` re-plans from today's sets.
- **Rules:**
  - It applies only to the active workout's most recent set, from the SnackBar or the set's own row.
  - It deletes the set and recomputes the records.
  - A rest started by that set stops, with its OS alarm. A rest started some other way is left alone.
  - It clears `CoachProvider`'s per-workout cache, so the coach row re-plans.
  - The superset pointer steps back one.
  - After a restart there is no Undo, only the normal delete.
  - Backfill follows the same rules, without the timer.
- **Tests:**
  - undo with a rest running, inside a superset, and on a record set;
  - the coach row after the undo equals the row before that set.
- **Outcome (2026-12-30, 1.36.0+77):** `WorkoutProvider.undoLastSet`, from the SnackBar and from "Undo set" in the row's menu, without a question.
  - The SnackBar holds two actions when there is a rest to offer, and stays 4 s. A newer one replaces it at once, and it goes when the workout ends.
  - "A rest started by that set" is any rest begun after it, whichever button started it (`RestTimerController.startedSince`): from the SnackBar, the coach's chip and the Rest Timer button the lifter means the same. One already running goes on.
  - The app never moved on by itself in a superset, so stepping back means the form returns to the undone set's exercise.
  - The coach keeps nothing per set, so its row re-plans by itself. The rating does stay, so it is deleted when no working set of the lift is left for it to be about.
  - One set only: after an Undo, the set before has just the normal delete.

#### P4-M5 · The rest timer survives the process
Should · M, high: native.
- **Work:**
  - Persist the end time (or the paused remainder) together with the active workout id.
  - On launch, restore it, or show "Rest done" if the time has passed.
  - Clear it on finish, cancel, restore and clear.
  - Builds on P1-M4 item 4.
- **Tests:**
  - controller tests with a fake clock and store;
  - device: kill the app mid-rest, relaunch, and the same countdown is still running.
- **Outcome (2026-12-30, 1.37.0+78):** every change of the rest is written to SharedPreferences (`PrefsRestTimerStore`), and startup restores it (`RestTimerController.restore`). No native code was needed, and no schema change.
  - Running goes on from the wall clock, paused stays paused, and one that ended meanwhile shows "Rest done", without a sound: the alarm announced it. An unacknowledged "Rest done" comes back too.
  - It is kept with the workout's id and date, and comes back only while that workout is open. So a finished, cancelled or restored workout can't bring back an old rest, even if the app is killed before the timer is cleared.
  - Startup no longer keeps the old process's alarm while a workout is open (P1-M4 N4): the rest is back, so the chime announces it, or the alarm is set again on leaving.
  - It keeps when the rest began, for `startedSince`. Undo itself is still not offered for a set from before the restart (P4-M4).
  - **Left as it was:** while the process is dead, the notification counts down but its -15 s, Pause and +15 s do nothing. Opening the app brings back the rest as it was.

#### P4-M6 · Key lifts over 3, 6 and 12 months
Should · M, medium.
- **Work:** Progress → Key lifts.
  - Up to 6 lifts. The default is the coach's main lifts (most trained in 56 days); they can be pinned.
  - Each lift is shown in its own terms:
    - external: e1RM and best weight;
    - bodyweight: best reps and best added load;
    - assisted: least assistance;
    - both-sides lifts: per side.
  - A 3-, 6- or 12-month change is shown only when there is data at both ends.
  - It never compares or ranks lifts across load types.
- **Depends:** P2-M2/M3, and P3-M5 for the deload marks.

#### P4-M7 · Swap an exercise in today's workout
Nice-to-have · S, medium.
- **Work:** "Swap for…" opens the picker, sorted by shared muscle groups, and swaps the exercise in this workout only:
  - the template is untouched;
  - history is logged under the exercise actually done;
  - the coach plans the substitute from its own history.

  No schema change.
- **Not recommended:** stored alternatives per exercise. They need a table, links between exercises and rules for the coach, all for one lifter whose gym rarely changes.

#### P4-M8 · Training calendar
Not recommended now.
- **Why:** no planned dates exist in the data. Templates have an order and a rotation, but no dates. A planner would need a new scheduling model and a schema change.
- **Already covered:** the heatmap shows consistency, and the Coach tab's strip shows the deload week.
- **The cheap useful part** (deload shading, tapping a day) is in P3-M5.

## D. Order and dependencies
- **P1:** M1 → M2 → M3 → (M4 ∥ M5 ∥ M6) → M7 → M9. M8 can happen at any point before M9.
  - The owner's input is needed in M1, M2, M7 and M9.
- **P2** has two tracks:
  - calculations: M1 → M2 → M3;
  - data: M4 → M5 → M6 → M7 → M8 → M9.

  M10 can run at any time after M4. P2-M1 is docs only and can be done while P1 waits for the phone.
- **P3:** M1 first, then M2 → M3 and M2 → M6 (workout context), and M4 and M5 after M1. M7 only after M2, M3 and M6. M8 is optional.
- **P4:** M1 first. Then:
  - M2 → M3;
  - M4 and M5 after P1-M4;
  - M6 after P2-M2/M3 and P3-M5;
  - M7 at any time.
- **Schema:** no milestone needs one except P3-M8 (v18), and P3-M6 only if a primary-muscle flag proves necessary. P2-M5 adds a top-level JSON key, which older builds ignore.
- **Device testing is essential for:** P1-M4 (alarms, WAL), P1-M7, P1-M9, P2-M6 (MediaStore read-back), P2-M8 (kill mid-restore), P2-M9, P3-M6 (the same lift done first and third), and P4-M1 to M5.
- **The guard must grow before:** P2-M2 (app-side goldens) and P3 (P3-M1).

## E. Definition of done
- **Every milestone:**
  - `flutter analyze --fatal-infos` clean, and the full suite green;
  - the coach guard (CI synthetic and real data) identical, unless the milestone changes it on purpose;
  - ARB parity;
  - for changed screens, a debug APK on the real phone, in EN and IT, with screenshots outside the repo;
  - a version bump, docs and the roadmap status updated;
  - commit and push;
  - a "Not verified" list for anything skipped.
- **P1 exit:**
  - one branch;
  - the owner's phone and the chosen Play track run a tagged build from a clean commit, with `release_check.sh` green;
  - a full `device-checks.md` run is recorded;
  - no open High or Medium finding, and the known Lows are listed in `RELEASES.md`;
  - the privacy policy matches the merged manifest;
  - CI blocks INTERNET.
- **P2 exit:**
  - every backup is verified after it is written;
  - a restore runs a trial first, and an interrupted restore recovers;
  - merge has Undo;
  - System Health works on the phone;
  - `CALCULATIONS.md` has no open divergence;
  - the goldens and property tests are in place;
  - the 5-year budgets are met;
  - device passes are done for M6 to M9;
  - all of it ships in a release.
- **P3 exit:**
  - the wider guard is in CI;
  - the outcome report on the real data has been read and summarised (outside the repo);
  - the confidence ordering holds;
  - workout-context targets are measured on the real data, and checked on the phone if switched on (or left off, with the reason written down);
  - the deload-aware review and analytics work on the phone;
  - every intentional coach change is documented, with `engineVersion` bumped;
  - all of it ships in a release.
- **P4 exit:**
  - repeating P4-M1's measurement shows fewer taps and seconds per set;
  - the lifecycle device group is clean;
  - all of it ships in a release.

## F. Regression prevention (never break these)
| Area | Invariant | Protected by |
|---|---|---|
| Lifecycle | One active workout; Finish, Cancel and Discard stop the timer and the OS alarms; a restart restores template members and groups; a backfill never stamps a future set | workout_finish/provider tests, device lifecycle group |
| Migrations | `_upgradeToVN` blocks are append-only; frozen per-version tests; old backups restore | `database_migration_test`, old-schema restore tests, P2-M10 |
| Backups | Snapshot before every destructive change; 7-day Undo; shrink guard; prefs whitelist; Clear clears the coach prefs | backup, snapshot and prefs tests, P2-M6/M7 |
| Archive | Archived exercises never come back on their own; history keeps their names | A2 tests |
| Calculations | Volume excludes bodyweight and assisted loads; records follow the load type; e1RM cap; body-weight lookup rules; stored in kg | P2-M2 goldens and properties, `CALCULATIONS.md` |
| Coach | Deterministic; reason codes, never text; Balanced = the default config; no ratings = stateless rules; never reads UI or entitlement state; readiness and workout context shift only after `analyze`, at most two steps in total | CI synthetic guard, `guard.sh`, P3-M1 |
| L10n | EN/IT parity; no literals; stored names never translated in storage | `arb_parity_test`, `italian_smoke_test` |
| Privacy | No INTERNET in release; no fonts fetched at runtime; no analytics SDK; diagnostics hold no training data; personal data never in git | the P1-M6 CI check, review, `.gitignore` |
| Performance | Budgets on 5 years of history | `perf_test`, P2-M10 |

Never do these:
- edit a shipped migration;
- turn on SQLite foreign-key enforcement casually (it changes delete semantics app-wide);
- add an analytics or crash SDK;
- put coach maths in widgets;
- commit backups, backtest reports, `key.properties` or the keystore.

## G. Git workflow
- `main` is authoritative and always CI-green.
- One branch per milestone, named `p<phase>/m<n>-<slug>` (for example `p1/m4-upgrade-safety-net`), branched from `main` and fast-forward merged. Rebase on `main` if it has moved. No merge commits, matching the history.
- Stack at most two branches. A milestone waiting for the phone can still merge once it is CI-green; its device items are tracked in `device-checks.md`, and only a release needs them done.
- Small commits, one concern each. An intentional coach change goes in its own commit, with its baselines regenerated in that same commit.
- Tags `v<ver>+<code>` only for builds uploaded to Play, made by `build_release.sh`.
- Version per phase release:
  - 1.11 for P1, 1.12 for P2, 1.13 for P3;
  - 1.14 for P4, or 2.0 if the owner wants.
  - Patch releases for fixes.
- Never force-push `main`, rewrite pushed history, or delete an unmerged branch without asking.
- Update `HANDOFF.md` at the end of each session, and the status column in H after each milestone.

## H. Priorities and status
| ID | Title | Priority | Size | Status |
|---|---|---|---|---|
| P1-M1 | Record what is released | Must | S | closed 2026-12-16 by the owner: phone presumed 1.2.1+18 (coach v1, schema v10), tracks unknown (`RELEASES.md`) |
| P1-M2 | One authoritative branch | Must | S | done 2026-12-15 |
| P1-M3 | Quality bar + device checklist | Must | S | done 2026-12-15 |
| P1-M4 | Upgrade safety net + lifecycle gaps | Must | M | code done 2026-12-15 (1.10.3+40); device pass pending |
| P1-M5 | Audit carry-overs I1, I4, I5 | Should | S–M | code done 2026-12-15 (1.10.4+41); device pass pending |
| P1-M6 | Build provenance + release checks | Must | S | code done 2026-12-16 (1.11.0+42); About on the phone pending |
| P1-M7 | Device verification | Must | L | emulator pass 2026-12-16 (1.11.1+43): 7 fixes; API 28 High closed by minSdk 29 (1.12.0+44); phone not used |
| P1-M8 | Policy/listing consistency | Must | S | done in the repo 2026-12-16; publishing gh-pages and the Console re-checks are the owner's |
| P1-M9 | Verified release through Play | Must | M | 1.38.0+79 in production (2026-12-30); the full device check and the tag left |
| P2-M1 | Calculation spec | Must | S | done 2026-12-16: `docs/CALCULATIONS.md`, divergences D1–D12 |
| P2-M2 | One calculation module | Must | M | done 2026-12-16 (1.12.1+45): `lib/metrics/`, golden + parity, numbers identical |
| P2-M3 | Calculation corrections | Must | S–M | done 2026-12-16 (1.13.0+46): D2, D3, D6, D8 fixed, CSV columns, the rest deliberate |
| P2-M4 | Consistency check | Must | M | done 2026-12-16 (1.14.0+47): `DatabaseConsistency.check`, owner backup clean; D5 fixed |
| P2-M5 | Backup inspector + counts | Must | M | done (device pass pending) |
| P2-M6 | Verify after write | Must | M | done (device pass pending) |
| P2-M7 | Trial restore | Must | M | done (device pass pending) |
| P2-M8 | Interruption-safe restore/Undo/merge | Must | M–L | done (device pass pending) |
| P2-M9 | System Health | Should | M | done (device pass pending) |
| P2-M10 | Long-history + chain tests | Should | M | done (`perf_test` on the phone pending) |
| P3-M1 | Widen the coach guard | Must | M | done |
| P3-M2 | Outcome evaluation | Must | M | done, merged (1.19.3+55) |
| P3-M3 | Confidence | Should | M | done, merged (1.22.0+58); exact weight orders on the real data only; device pass pending |
| P3-M4 | Review usual without deloads | Should | S | done, merged (1.22.0+58); device pass pending |
| P3-M5 | Deload-aware analytics | Should | M | done on its branch (1.23.0+59), not merged; device pass pending |
| P3-M6 | Targets that know today's workout | Must | L | done on its branch (1.24.0+60), not merged; device pass done in EN and IT |
| P3-M7 | Evidence-driven rule changes | Nice | per change | conditional |
| P3-M8 | Recommendation log (v18) | Nice | M | owner decision |
| P4-M1 | Measure a real session | Must | S | desk part done 2026-12-23; a real workout still to record |
| P4-M2 | Last session in the card | Must | M | done (1.28.0+68) |
| P4-M3 | Faster set entry | Should | M | done (1.26.0+62, 1.38.0+79); a TalkBack check left |
| P4-M4 | Undo last set | Should | S–M | done (1.36.0+77) |
| P4-M5 | Timer survives the process | Should | M | done (1.37.0+78) |
| P4-M6 | Key lifts 3/6/12 months | Should | M | done on `p13/release-a` (1.40.0+82): plan 13, A6 |
| P4-M7 | Swap an exercise today | Nice | S | done on `p13/release-a` (1.40.0+83): plan 13, A1 |
| P4-M8 | Training calendar | Not now | n/a | not recommended |
| Plan 9 | Body screen: 3D figure, habits, shape, photos, plan | asked for by the owner | L | merged, 1.27.0+67 (schema v18); the owner's phone (Vulkan) to do (`plans/09-body.md`) |
| Plan 12 | Third audit: bugs and performance (W1–W3) | asked for by the owner | L | done, 1.39.0+80, merged and in production; W4 (features) and W5 (coach rules, schema) became plan 13 (`plans/12-audit-2026-12-30.md`) |
| Plan 13 | Features F1 to F22, in six releases | asked for by the owner | XL | releases A to E on `main` and in production on Play since 1 Jan 2027, 1.44.0+89; release G on `main` and on beta since the same day, 1.45.0+91, production once the owner has tried it; the last checks and their fixes on `p13/talkback`, 1.45.1+92; combining two phones (F21) dropped (`plans/13-features-2026-12-31.md`, section 13) |

**Not worth doing, and why:**
- Rebuilding restore as build-aside-and-swap: after P1-M4, P2-M7 and P2-M8 it gives the same guarantee.
- Turning on FK enforcement: P2-M4 gives the visibility without changing delete semantics.
- Stored exercise alternatives, and a calendar of planned sessions: see P4-M7 and P4-M8.
- Confidence as a percentage.
- Cloud sync, accounts, or an LLM coach: they break the product principles.
- Vendoring `media_store_plus` or migrating to built-in Kotlin now: watch only (`FLUTTER_UPGRADE.md`), unless an upgrade forces it.
- Reviving `feature/pro-unlock`.
- Tests that only raise the count.

**Owner decisions:**
1. What is on Play, track by track, and where the P1 release should go.
2. Adopt "main = CI-green integration, tags = verified releases" and fast-forward `main` now. Recommended: yes.
3. `feature/pro-unlock`: archive it as an off-repo bundle and delete it (recommended), push an archive branch instead, or keep it.
4. Pair the phone for P1-M7. Use emulators only for API 24, 28/29 and 31–33.
5. P3-M8's recommendation log. Default: no.
6. Still open from plan 1: V2.8 (Home ring against the review's usual). Default: leave it as it is.
7. Optional: refresh the Play listing screenshots (Coach tab, Italian).
8. P3-M6: may the workout context also make a target heavier (one step, only when calibrated) when today's lift comes earlier than the session it is based on? Default: yes. A primary muscle group per exercise? Default: no; use overlap weighting until the backtest says otherwise.

**Recommended first task:**
- First P1-M1 and P1-M2, which take minutes of the owner's input.
- Then **P1-M4**, the first engineering task. The owner's phone will jump from v10 to v17, through the exact path whose safety net has the WAL gap.
