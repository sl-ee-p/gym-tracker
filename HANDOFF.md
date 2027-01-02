# Handoff: PlateLog 1.49.0+97: plan 14, M3, the rest timer (2027-01-02)

## Current state
- **`main` is 1.48.0+96, schema v21**: plan 14 M1 and M2, plan 15, merged on the owner's word, 2 Jan 2027. **Production and beta are still 1.45.1+92.**
- **Not merged:** `p14/m3-rest-timer` (1.49.0+97), no schema change.
- **M3 built:** the page "Rest Timer", from Settings and from the timer's sheet: after a set (offer, **start by itself**, nothing), the rest inside a superset, preset times, the − and + buttons, sound and vibration at the end, the countdown among the notifications. And how long the message after a set stays, on the page "Workout screen". With nothing changed the app is as before. What came out different is at the end of `docs/plans/14-customisation.md`.
- No coach change: engine 6, the guards identical.
- **Checks:** analyze clean, the full suite (2,532 tests), 28 rules taken out one by one to see a test fail, a pass on the spare Redmi in IT (light) and EN (dark) with a debug build of a separate copy, since removed, with rests that ended in the background.

## Next
1. The owner: `p14/m3-rest-timer` to `main`? That ends plan 14's Release 1. Then Play, on their word: the update takes phones to schema v21.
2. Plan 14, M4, cards in your order (effort: medium).
3. M9 (a weight step for one exercise): explained to the owner, no answer yet; it would be schema v22.
4. A real workout recorded (P4-M1). Then the coach's engine version 7 (`COACH.md` § 18, "The reason").

## Not verified
- The end of a rest **heard and felt**: the spare phone was on Do Not Disturb, so only the channel each alert came on was read. The owner's phone.
- The settings, and a set that completes another, in a backup taken to another phone: only in tests.
- TalkBack on the new pages: only the pressable-buttons check. The PDF with a set that completes another, seen.

---

# Handoff: PlateLog 1.48.0+96: a set that completes the one before it, schema v21 (2027-01-02)

## Current state
- **`main` is 1.46.0+94** (plan 14, M1, with the device pass 1.45.2), merged by fast-forward on the owner's word, 2 Jan 2027. **Production and beta are still 1.45.1+92.**
- **Not merged, stacked:** `p14/m2-coach-in-workout` (1.47.0+95, no schema change), then `p15/joined-sets` (1.48.0+96, **schema v21**). Both wait for the owner's word; the second can't be taken back from a phone that has opened it.
- **Plan 14, M2** (`docs/plans/14-customisation.md`): the card "Coach" on the page "Workout screen": the coach's row with details, target only or off; plates, reason, warm-up, rest; the question after a set; the deload offer.
- **Plan 15** (`docs/plans/15-joined-sets.md`, asked for by the owner): "Completes last set" in the set form. 100 kg × 3, then 80 kg × 3 is one set in every count; volume and reps add up; the coach sees only the 100 kg × 3. Editable afterwards, with a switch of its own.
- No coach change: engine 6, the guards identical.
- **Checks:** analyze clean, the full suite (2,511 tests), 12 rules of M2 and 31 of plan 15 taken out one by one to see a test fail, a pass on the spare Redmi in IT (light, kg) and EN (dark, lbs) with debug builds of a separate copy, since removed: an old database upgraded with every set kept, a set completed, edited, finished, seen in the next workout, in the details and on the Body screen.
- **Found on the phone, fixed:** a choice alone among switches was the whole card to a screen reader (`SettingChoice`).

## Next
1. The owner: `p14/m2` and `p15` to `main`? Then Play, on their word.
2. Plan 14, M3, the rest timer (effort: **high**). Starting by itself after a set: an option, off (confirmed by the owner, 2 Jan 2027).
3. Plan 14, M9 (a weight step for one exercise): explained to the owner, no answer yet; it would be schema v22.
4. A real workout recorded (P4-M1). Then the coach's engine version 7 (`COACH.md` § 18, "The reason").

## Not verified
- The settings, and a set that completes another, in a backup taken to another phone: only in tests.
- TalkBack on the new card and chip: only the pressable-buttons check. The PDF with such a set, seen. The owner's phone.

---

# Handoff: PlateLog 1.46.0+94: plan 14, M1 (2027-01-02)

## Current state
- **Production and beta are 1.45.1+92.** Branch `p14/m1-workout-screen` (1.46.0+94), pushed, not merged, on top of `fix/device-pass` (1.45.2+93, not merged either): both on the owner's word.
- **Plan 14** (`docs/plans/14-customisation.md`): settings for the newer features, each with the kind that fits it. Nine milestones, three releases, every feature and its choices in section 4.
- **M1 built:** the foundation (`lib/models/feature_settings.dart`, one key in SharedPreferences, in every backup) and the page "Workout screen", from Settings and from the workout's ⋮ menu: 14 settings, and the RPE and partial-reps switches, which moved there from Settings. With nothing changed the app is as before.
- No schema change, no coach change.
- **Checks:** analyze clean, the full suite (2,474 tests), the coach guards unchanged, 19 rules taken out one by one to see a test fail, a pass on the spare Redmi in IT (light, kg) and EN (dark, lbs) with a debug build of a separate copy, since removed.

## Next
1. M2, the coach inside a workout (effort: medium). Then M3, the rest timer (high).
2. The owner: 1.45.2 and this to `main`? The three questions in section 6 of the plan have defaults.
3. A real workout recorded (P4-M1). Then the coach's engine version 7 (`COACH.md` § 18, "The reason").

## Not verified
- The settings in a backup taken to another phone: only in tests.
- TalkBack on the new page: only the pressable-buttons check. The owner's phone.

---

# Handoff: PlateLog 1.45.2+93: the old device checks (2027-01-01)

## Current state
- **Production and beta are 1.45.1+92.** Branch `fix/device-pass` (1.45.2+93), pushed, not merged: on the owner's word.
- **The checks that plans 1 to 11 had left** were run on the spare Redmi in release builds of a separate copy, mostly IT. 38 items of `docs/device-checks.md` closed; each says what was seen. No data was lost in any of them: kills in the middle of a restore, a full phone, a failed upgrade, Clear all, merges, all undone row for row.
- **Found, fixed, each with a test:** the last date under line charts ran over the card (`ChartDateLabel`); "… è archiviato: ripristinalo da …" under an exercise's name was cut off.
- **Checks:** analyze clean, the full suite (2,453 tests), the coach guards unchanged, CI green, both fixes seen on the spare Redmi in a release build of a separate copy, since removed with its files.
- **To run them again:** `~/scratch/devcheck/dc.py` drives the app on the phone (find, tap, load a database, compare tables), `g*.py` are the checks. Reading the screen closes an open menu: use coordinates there.

## Next
1. The owner: 1.45.2 to `main` and Play? Nothing in it is urgent.
2. A real workout recorded (P4-M1). Then the coach's engine version 7 (`COACH.md` § 18, "The reason").

## Not verified
- What is still *(pending)* in `device-checks.md`: the owner's phone (Vulkan), frame times with `perf_test`, a mail app, a move to a new phone, two real days of backups, the camera with a person, the Italian PDF, TalkBack on food and habits. So no release is tagged as verified yet.

---

# Handoff: PlateLog 1.45.1+92, in production: plan 13 finished (2027-01-01)

## Current state
- **main** = 1.45.1+92, merged by fast-forward on the owner's word, 1 Jan 2027. Built from `8fa7e90`: `~/platelog-release/1.45.1+92/`.
- **On Play: beta and production (100%)** since 1 Jan 2027, on the owner's word; production came from 1.44.0, with release notes of its own. Google may still review it. Phones that update go to database v20 and can't go back.
- **Update tested** on the a11 emulator with the exact bundle, over 1.45.0 with an open workout and a rest running: every table the same, the rest through the update and a kill, Finish, the dated backup, a new set. Scripts: `~/scratch/release-1.45.1/`.
- **Plan 13 is built**, and the checks it had left are run: TalkBack, photos of real people, a shared file that arrives, the update from v19 to v20 on a real phone, the last screens in the other language. `docs/device-checks.md` has each one.
- **What TalkBack found, fixed:** in a superset a swipe skipped the first exercise; "Space" between the fields of a set; the message after a set went before its Undo could be reached (20 seconds now with a screen reader); the two points of a pair in the photo editor had one name; numbers read apart from their names; nameless bars; "7 g" and "90g" as grams in Italian; in Settings the names of a card all read before its buttons; the weekly goal as "50%"; in Records the month glued to its first record. Held by `screen_reader_test.dart`.
- **Seen on the way, fixed:** the help of the weight goal and of the default bar cut off in Italian; the date and the duration touching in Workout Details. A test now holds the zip that is opened again after writing (left over from release D).
- No schema change, no coach change.
- **Checks:** analyze clean, the full suite (2,452 tests), the coach guards unchanged, CI green, each rule taken out to see a test fail, every fix heard or seen on the spare Redmi in release builds of a separate copy, since removed with its files.
- **TalkBack again:** `~/scratch/p13-fin/`: `talkback.apk` (built from Google's source), `rx/a2.apk` (a speech engine that logs, tag `SPOKEN`, and a share receiver, tag `RXTEST`), `finger.py` (real touches as root: TalkBack doesn't see `input tap`), `p.sh` (`walk`, `act`, `tb`). `uiautomator dump` switches TalkBack off and on.

## Next
1. Watch the Play Console: review, crashes, ratings.
2. No plan is open: the owner says what comes next (`docs/roadmap-2026-12.md`, P4-M6 and after). Model for the next release: `~/scratch/release-1.45.1/`.

## Not verified
- Android's own move to a new phone with encrypted backups on: needs two phones.
- Sharing to a real mail or files app: only to a test app.
- TalkBack on the food search and its sheets, the habits editor, a saved meal, the encryption dialogs. English with TalkBack.
- The owner's phone. A whole linear block by a real lifter.
- The full `device-checks.md`: the items from plans 1 to 9 marked *(pending)* there are not part of plan 13 and weren't run.

---

# Handoff: PlateLog 1.45.0+91, on beta: plan 13, release G (2027-01-01)

## Current state
- **main** = release G, merged by fast-forward on the owner's word, 1 Jan 2027. Built from `7a1a97b`: `~/platelog-release/1.45.0+91/`.
- **On Play: beta (100%)** since 1 Jan 2027. **Production is still 1.44.0+89: the owner tries the beta first**, and only their word moves it.
- **The owner's answers of 1 Jan 2027:** nobody logs on two phones, so **G3 and G4 are dropped** and v20 is four columns only. G2's numbers were left to Claude Code: linear as drafted, with its limit on strength, **no wave**.
- **G1**, the lifter's own rest, rep range and RPE for an exercise (schema v20, all empty by default; `docs/COACH.md` § 21). Exercise form → Your targets, and "Keep … for …" in the rest timer.
- **G2**, linear training blocks (`docs/COACH.md` § 20): Coach tab → Plan a block → Linear. Done blocks are kept for 180 days in `coach_linear_blocks`, as their weeks would otherwise be taken for deloads. To see one week by week on a real backup: `~/scratch/p13-g/linear.dart <backup> <weeks> <gain a week>`.
- Without either, every coach report is byte-identical (CI's and the real-data guard), so the engine version stays 6. New guard: `--own`, `synthetic_own.md`. `CLAUDE.md` has the rules for whoever goes on.
- **Checks:** analyze clean, the full suite (2,441 tests), a pass on the spare Redmi in IT and EN with a debug build.
- **Update tested** on the a11 emulator with the exact bundle, over 1.44.0 with an open workout and a rest running: v19 to v20, every table the same row by row, the four new columns empty, the copy from before the upgrade made, the rest timer through the update and a kill, Finish, the dated backup. Then, in the same build: a rep range saved, followed by the coach and in the backup; a linear block started. Scripts: `~/scratch/release-1.45.0/`.

## Next
1. The owner tries the beta and says when it goes to production. Model: `~/scratch/release-1.44.0/release_production.py`, with this version and its notes. An older app can't read a v20 backup, and a phone can't go back from v20.
2. Plan 13 is then done. Left over in it: body photos with real pictures, TalkBack, the full `device-checks.md`.

## Not verified
- The release build on a real phone, the owner's included.
- A whole linear block by a real lifter: only followed by simulated ones, on the owner's history.
- On the release bundle: an own rest and RPE, Italian (both done on the debug build). TalkBack on the new fields.

---

# Handoff: PlateLog 1.44.0+89, in production: plan 13, releases A to E (2027-01-01)

## Current state
- **main** = release E, merged by fast-forward on the owner's word, 1 Jan 2027. Built from `bc6fde6`: `~/platelog-release/1.44.0+89/`.
- **On Play: beta and production (100%)** since 1 Jan 2027, on the owner's word. Production went from 1.39.0 to 1.44.0 in one step, so it got releases A to E at once, with release notes of its own.
- **Privacy page** (`privacy.html` on `gh-pages`): published before the release, with the words the owner approved on 1 Jan 2027, like those of the Photos tab.
- **In E:** E1 (shortcuts on the app's icon, the widget opens its page), E2 (a habits widget; both widgets turn dark with the phone), E3 (encrypted backups, off by default), E4 (body photos to another phone in an encrypted archive). `docs/DATA_SAFETY.md` has E3 and E4, `CLAUDE.md` the rules for whoever goes on. No schema change, no coach change.
- **Update tested** on the a11 emulator with the exact bundle, over 1.39.0 and over 1.43.0, each with an open workout: every table the same row by row, the rest timer through the update and through a kill, Finish, the dated backup. Then, in the same release build: a backup encrypted, opened by the Python implementation, tried and restored; a shortcut cold and warm; the habits widget placed; a body photo (a drawing) archived, deleted and brought back byte for byte. Scripts: `~/scratch/release-1.44.0/`.
- **Don't run the emulator and the full suite together** on the dev box: on 1 Jan memory ran out, tests timed out and the container restarted.

## Next
1. Release G (database v20), on the owner's word: G1 first. G2 waits for their reading of its numbers, G3 and G4 are asked again.

## Not verified
- Real photos in an archive (drawings only). Android's own move to a new phone with encrypted backups on: the app should say that the key is missing.
- The release build on a real phone, one with another launcher, the owner's phone, TalkBack.
- Whether the Play Console asks about encryption: the API accepted the release without a question.

---

# Handoff: PlateLog 1.43.0+88, on beta: plan 13, release D (2026-12-31)

## Current state
- **main** = release D, merged by fast-forward on the owner's word, 31 Dec, after B and C. Built from `21fe6c5`: `~/platelog-release/1.43.0+88/`.
- **On Play: beta (100%)** since 31 Dec, on the owner's word, in place of 1.40.0. Production is still 1.39.0+80: only on their word.
- **Update tested** on the a11 emulator with the exact bundle, over 1.40.0 with an open workout: every table the same row by row, the rest timer through a kill, Finish, the backup; then Records, the zip, the PDF, the data check and Android's share sheet (Gmail and Drive listed, nothing sent). Scripts: `~/scratch/release-1.43.0/`.
- **In it:** D1 (all records and round totals by month), D2 (a backup guard for each kind of data; a clean-up of what points at nothing, with Undo), D3 (everything in one zip, which restores too; Share after an export), D4 (the PDF by period, with the lifter's own habits). `docs/DATA_SAFETY.md` and `docs/CALCULATIONS.md` § 4 have the rules. No schema change, no coach change.
- **New dependency by name:** `archive`; it was in the build already, through `image`.
- **Checks:** analyze clean, the full suite (2,294 tests), the coach guard unchanged, the new rules taken out one by one to see a test fail (one exception below), a pass on the spare Redmi in IT (light, kg) and EN (dark, lbs) on a separate copy, since removed with its files. It found four small flaws, all fixed: records that lost their weight behind a long name, "75 kg" and "× 9" on two lines, the same problem listed twice in the data check, and "Backup del Oggi" in the restore dialog.
- **CI was red twice** on workout-screen tests that waited a fixed time, on a runner with a slow disk. Shown here by slowing every disk sync (20 ms: 4 fail, 50 ms: 20 fail); they now wait for the database, and pass at both. About 25 other test files still wait a fixed time.
- **Five years in one PDF** take 7.5 s on the spare Redmi (profile build).

## Next
1. The owner tries the beta (1.43.0: releases A to D) and says when it goes to production.
2. Release E, once they say so. **E4 has its yes (31 Dec):** photos may leave the app in an encrypted archive that the lifter makes. The new wording of the promise (Photos tab, `privacy.html`, `BODY.md`, `CLAUDE.md`) still goes to them first. G2 needs their reading of its numbers.
3. The next engine version: the reps at the lightest weight in a lift's own deload and after a break (`COACH.md` § 18).

## Not verified
- A shared file received by another app: the share sheet opens and lists Gmail and Drive, nothing was sent.
- After a reinstall Android hides the old install's copies from the app, so the list can say "The file is gone" of one that is still in the folder (seen on the emulator). The words should allow for it.
- The zip opened again after writing: no test fails without it.
- A dated copy deleted by a program that doesn't tell Android's media index still counts as there (seen with `rm` over adb). From the code, restoring it should fail with a message only after the 30 seconds given to storage; not tried.
- The clean-up carried out in English, TalkBack, the release build on a real phone, the owner's included.

---

# Handoff: PlateLog 1.42.0+87: plan 13, release C (2026-12-31)

## Current state
- **Branch** `p13/release-c`, pushed, on top of `p13/release-b` (1.41.1+86, below). On `main` since 31 Dec, on beta with 1.43.0.
- **In it:** C1 (edit a saved meal, Gemini's, reviewed), C2 (energy over time), C3 (weight against waist), C4 (meals with enough protein; sleep and steps on training and rest days), C5 (opposite muscles), C6 (the photo before, see-through). The reasons are in `docs/BODY.md` §§ 4 to 7 and 9. No schema change, no coach change.
- **Not as the plan said:** the waist is steady under 2 cm, not 1.5 (the tape's own error, by the sources). Water is left out of training against rest days: its target asks for more on training days by itself.
- **Checks:** analyze clean, the full suite (2,216 tests), the coach guard unchanged, 29 rules taken out one by one to see a test fail, a pass on the spare Redmi in IT (light, kg) and EN (dark, lbs) on a separate copy, since removed. It found one flaw, fixed: the new line and the photo comparison gave two weights for the same dates.

## Next
1. The owner tries the beta of A (1.40.0) and says when it goes to production. Then B to `main` and beta, then C.
2. Release D, once B is in `main`. E4 needs the owner's answer first (photos in an archive), and G2 their reading of its numbers.

## Not verified
- C1 in English and C6 in English on a phone; "steady" and the other two sentences of C3; a pair that is very uneven; under 18 and kcal hidden. All have tests. C6 on real photos: only drawings were used.
- TalkBack; the owner's phone.

---

# Handoff: PlateLog 1.41.1+86: plan 13, release B (2026-12-31)

## Current state
- **Branch** `p13/release-b`, on `main` since 31 Dec, on beta with 1.43.0.
- **In it:** B1 (what the coach learned), B2 and B3 (coach engine 6: deload weeks for every lift, targets that pounds can load, light days). **B4 was tried and missed its mark:** nothing ships, the numbers are in `COACH.md` § 18.
- **Checks:** analyze clean, 2,170 tests, the made-up reports as committed, the ten real-data reports the same as version 5 but for the version line, 31 rules taken out one by one to see a test fail. No schema change.
- **Phone:** all of "Plan 13, release B" in `device-checks.md` done on the spare Redmi, on a separate copy, since removed. It found one flaw, fixed in 1.41.1: in a deload week a lift with nothing lighter to load was asked for "fewer reps" that could be as many as last time.
- The branches `p13/b1-coach-learned` and `p13/b2-deload-weeks` are in this one: don't merge them again. `p13/c1-edit-meal` waits for release C.

## Next
1. The owner tries the beta of release A (1.40.0). Then, on their word: A to production, B to `main` and beta.
2. The next engine version: the reps at the lightest weight in a lift's own deload and after a break (`COACH.md` § 18, version 6, "The reason").
3. Release C (`p13/release-c`, from here): C1 comes in from `p13/c1-edit-meal` (use `cardDragProxy` for the dragged row), then C2 to C6.

## Not verified
- TalkBack: the spare Redmi has none installed. On real data: a deload week, a bodyweight lift, a change to pounds; the owner's history has none.

---

# Handoff: PlateLog 1.40.0+84, on beta: plan 13, release A (2026-12-31)

## Current state
- **main** = release A (A0 to A7, and the exact-alarm question), merged by fast-forward on the owner's word, 31 Dec. Built from `4d2c8f0`: `~/platelog-release/1.40.0+84/`.
- **On Play: beta (100%)** since 31 Dec, on the owner's word. Production is still 1.39.0+80: only on their word.
- **Update tested** on the a11 emulator with the exact bundle, over 1.39.0 with an open workout: every table the same row by row, the question before 950 kg, last time's set by its chip, the rest timer through a kill, Finish, the backup, About. Scripts: `~/scratch/release-1.40.0/`.
- **New in 1.40.0+84:** A4 (last time's sets as chips, "Next" in a superset, a tick on each warm-up) and A7 (a question before an odd set, targets that stay worked out, the rest from any tab).
- **Checks:** analyze clean, the full suite (2,099 tests), the coach guard byte-identical, 34 rules taken out one by one to see a test fail, a pass on the spare Redmi in IT (light) and EN (dark), kg and lbs, on a separate copy, since removed. No schema change, no coach change.
- **Held for later releases, pushed:** `p13/b1-coach-learned`, `p13/b2-deload-weeks` (release B), `p13/c1-edit-meal` (release C). None seen on a phone.

## Gemini
- **Its swarm may wake up when its quota is back (31 Dec, 16:20 UTC).** Its clones in `~/.gemini/antigravity-cli/scratch/p13-*` are behind. Read this file and `docs/plans/13-review-2026-12-31.md` first, start again from the pushed branches, and commit nothing from the old clones.

## Next
1. Production, when the owner has tried the beta and says so (`~/scratch/release-1.39.0/release_production.py` is the model).
2. Release B on `p13/release-b`: B1 and B2 brought in, then B3 (pounds, light days, and a lift whose weight has just gone up counts its deload: the owner left that one to Claude Code), then the B4 experiment.

## Not verified
- On a phone: the template editor in English, a swap in a workout logged after the fact, `am kill` in one, Undo of a coach reset, a key lift with the "big jump" line, A3 in English, A5 in Italian. All have tests.
- TalkBack; the release build on a real phone, the owner's (Vulkan) included.

---

# Handoff: PlateLog 1.40.0+81: the exact alarm permission, asked once (2026-12-31)

## Current state
- **Branch** `feature/ask-exact-alarms`. Not merged, not released: only on the owner's word. Play is at 1.39.0+80.
- **What it does:** on the first rest without Android's "Alarms & reminders", a dialog says why and offers the settings page. Once per install (`ExactAlarmPrompt`, kept in SharedPreferences, not in backups). No schema change, no coach change.

## Next
1. Plan 13: under way, above. Its section 12 has the questions, with defaults; number 6 (photos) has none.
2. This branch goes out with release A, not before: the owner said to wait.

---

# Handoff: PlateLog 1.39.0+80, in production: the third audit, waves 1 to 3 (plan 12) (2026-12-30)

## Current state
- **main** = 1.39.0+80, merged by fast-forward on the owner's word. Built from `a2caa85`: `~/platelog-release/1.39.0+80/`.
- **On Play: production and beta (100%)** since 30 Dec, on the owner's word. Google may still review it.
- **What it does:** `docs/plans/12-audit-2026-12-30.md`, section 0. Coach engine version 5, no schema change. It also fixes the backups that stopped after a reinstall, in 1.38.0.
- **Update tested** on the a11 emulator with the exact bundle, over 1.38.0 with the owner's 9 Dec data and an open workout: every table the same row by row, the rest timer through a kill, Finish, the backup, the PDF. The backup bug shown in 1.38.0 and gone after the update.
- **Phone pass** of the same screens on the spare Redmi, on a debug build.
- Scripts and evidence: `~/scratch/release-1.39.0/`.

## Next (the owner decides)
1. Watch the Play Console: review, crashes, ratings.
2. The exact-alarm permission: ask once per install, or leave it to the timer's sheet as now.
3. Which features of W4 (F1 to F18) to build; whether W5 (coach version 6, schema v20) goes ahead.
4. The three open Lows of the phone pass. The rest of `device-checks.md`, then the tag.

## Not verified
- The release on a real phone, the owner's own included. The Photos tab, a real new day in the background, pounds, TalkBack.

---

# Handoff: PlateLog 1.38.0+79, in production (P1-M9) (2026-12-30)

## Current state
- **Built** from `3f5bf52` with `tool/build_release.sh` (all checks passed): `~/platelog-release/1.38.0+79/`.
- **On Play: in production** since 30 Dec (100%), and on beta. The owner asked for it after updating their own phone from the beta without trouble. Google may still review it.
- **Access:** a service account key in `~/.config/platelog/play-key.json` (never in the repo, never printed), which can also release to production: **only on the owner's word, each time**. Scripts in `~/scratch/play/`: `access_test.py` only looks, `upload_draft.py` keeps the track's live release beside the draft.
- **Update tested** on the a11 emulator with the exact bundles: 1.26.3 with the owner's 9 Dec backup and an open workout, updated in place. Schema v17 to v19, the data check clean, all 1,450 sets and 86 workouts the same column by column, the rest timer through a kill, the backup and the PDF.
- **Public texts, on the owner's word (30 Dec):** the privacy policy (`gh-pages`) and the store text in EN and IT, without the "Pro" that never existed.
- **Screenshots:** eight new slides per language, from made-up data, in `~/platelog-store/2026-12-1.38/` (`build.py` composes them; the old ones are in `live-before/`). All eight are live.

## Next
1. Watch the Play Console for a review result, crashes and ratings.
2. The rest of `device-checks.md` on a phone, then the tag (`tool/build_release.sh tag`).
3. P4-M6 key lifts over 3, 6 and 12 months (medium).

## Not verified
- A full run of `device-checks.md` on the release. On the owner's phone only the update itself, their data and the figure, by their own word.

---

# Handoff: PlateLog, 1.38.0+79: faster set entry, second part (P4-M3) (2026-12-30)

## Current state
- **main** = 1.38.0+79: merged by fast-forward on 30 Dec, on the owner's word.
- **What it does:** `docs/roadmap-2026-12.md`, P4-M3 "Second part". No schema change, no coach maths touched.
- **For the owner to judge:** the notes field is now behind a "Note" chip.
- **Checks:** analyze clean, 1812 tests, each rule taken out to see its test fail, a pass on the spare Redmi in IT (light) and EN (dark) on a separate copy, since removed. That phone's own PlateLog still runs 1.35.1.

## Next
1. The release, above. Then P4-M6 key lifts over 3, 6 and 12 months (medium).

## Not verified
- On a phone: pounds, an assisted lift and a bar with the plate button (the first two have tests), TalkBack.
- Everything under "Not verified" and "Checks still to run" in the sections below.

---

# Handoff: PlateLog, 1.37.0+78: the rest timer survives the process (P4-M5) (2026-12-30)

## Current state
- **main** = 1.37.0+78: merged by fast-forward on 30 Dec, on the owner's word.
- **What it does:** `docs/roadmap-2026-12.md`, P4-M5 "Outcome". Kill the app mid-rest, open it again, and the rest goes on. No schema change, no new strings.
- **Checks:** analyze clean, 1805 tests, each fix taken out to see its test fail, a pass on the spare Redmi in IT (light) and EN (dark) on a separate copy, since removed. That phone's own PlateLog still runs 1.35.1.
- **H8, Health Connect: parked** by the owner on 30 Dec. Don't propose it again unprompted.

## Next
1. P4-M3: done, above.

## Not verified
- A rest across a reboot of the phone. Restore, Clear and Undo with a rest running, on a phone.
- The owner's phone (Vulkan) and a release build: only on their word.
- Everything under "Not verified" and "Checks still to run" in the sections below.

---

# Handoff: PlateLog, 1.36.0+77: undo the last set (P4-M4) (2026-12-30)

## Current state
- **main** = 1.36.0+77: `feature/body-habits` (plan 11, below) and `feature/p4-m4-undo-set` merged by fast-forward on 30 Dec, on the owner's word. Nothing is waiting to be merged. `main` is schema v19 now.
- **What it does**, and how the rules were read: `docs/roadmap-2026-12.md`, P4-M4 "Outcome". No schema change, no coach maths touched.
- **Checks:** analyze clean, 1790 tests, each fix taken out to see its test fail, a pass on the spare Redmi in IT (light) and EN (dark) on a separate copy with real history, since removed. That phone's own PlateLog still runs 1.35.1.

## Next
1. P4-M5: done, above. Then what is left of P4-M3, or the P1-M9 release.

## Not verified
- Undo in a workout logged after the fact, and on an assisted lift, on a phone (the first has a test). TalkBack on the message with two actions.
- Everything under "Not verified" and "Checks still to run" in the two sections below.

---

# Handoff: PlateLog, 1.35.1+76: body and habits, expanded (plan 11, H1–H7) (2026-12-30)

## Current state
- **Branch** `feature/body-habits`, from `main` 1.28.0+68. Pushed, **not merged**: a fast-forward once the owner agrees.
- **Plan:** `docs/plans/11-body-and-habits-expansion.md`. Gemini wrote it; section 0 lists what was wrong in it (V1–V18) and section 9 what was built and where it differs. Rules and sources: `docs/BODY.md` §§ 3–9.
- **Schema v19.** A phone that runs this can't go back to 1.28.0 without its v18 copy.
- **The coach's maths is untouched** (guard: 10 of 10 real histories, 8 made-up ones, the same to the byte).
- **Checks:** analyze clean, 1772 tests, a pass on the spare Redmi in IT and EN (`docs/device-checks.md`), the figure at 118–120 frames a second.
- The spare Redmi's `com.slp.platelog` runs a debug build of this branch; its data before v19 is `~/scratch/plan11/phone/before-v18.tar`.

## Next
1. The owner looks at it, then the merge.
2. **H8, Health Connect: the owner decides** (plan 11, question 7). It needs Google's declaration form and a new privacy policy.
3. P4-M4 (Undo last set, high), P4-M5 (the rest timer survives the process, high), what is left of P4-M3, or the P1-M9 release.

## Not verified
- The owner's phone (Vulkan) and a release build: only on their word.
- The evening reminder's notification: its alarm was seen scheduled, not going off.
- Photos of a real person (renders of the figure were used), a HEIC photo, TalkBack on the new cards.
- The checks still open from 1.28.0, in the section below.
- Before a release: read the privacy policy again, now that the app keeps habits, food and more about the body (all on the phone).

---

# Handoff: PlateLog, 1.28.0+68: the last session above the set fields (P4-M2) (2026-12-30)

## Current state
- **main** = 1.28.0+68: `feature/p4-m2-last-session` merged by fast-forward, CI green. The owner paused here on 30 Dec.
- **What it does** and what was left out: `docs/roadmap-2026-12.md`, P4-M2. Two layout bugs were fixed on the way: Add Set under the Rest Timer button after a first set on a small phone, and the button over the weight field with the keyboard open on the Workout tab.
- **Checks:** analyze clean, 1667 tests, a pass on the spare Redmi (`docs/device-checks.md`, "Set entry").

## Next
1. P4-M4 (Undo last set, effort high), P4-M5 (the rest timer survives the process, high), what is left of P4-M3 (medium), or the P1-M9 release.

## Checks still to run
- **P4-M2, on a phone** (all but TalkBack have tests): an assisted lift, pounds, a superset, a workout logged after the fact, the workout opened from Home with the keyboard up, TalkBack.
- **Since 1.27.0, on a phone:** a HEIC photo, a photo of a real person, a new day while the app is in the background, frame times after the audit's performance changes.
- **The owner's phone** (Vulkan), when they say so: the figure's edges and smoothness, then the rest. It has 1.26.3 from Play. Never install over `com.slp.platelog.body`.
- **A release build** of 1.27.0 or later: never made. Only on the owner's word (`tool/build_release.sh`, `docs/quality-bar.md`).

---

# Handoff: PlateLog, 1.27.0+67: the Body screen and the second audit, merged (2026-12-29)

## Current state
- **main** = 1.27.0+67: `feature/body` (plan 9: the 3D figure, habits, macro tracker, photos, plan; schema v18) and `fix/audit-2026-12-29` (plan 10: Gemini's audit, bugs and performance; coach engine version 4), merged by fast-forward. The owner is happy with the figure.
- **Checks:** analyze clean, 1654 tests, coach guard 10/10 on real data. Passes on the spare Redmi in IT and EN, dark and light: `docs/device-checks.md`. On the build of 1.27.0 itself: a backup, a restore ("Last backup" now stays the phone's own) and the Body screen.
- **One folder** (owner, 29 Dec): `~/projects/gym-tracker`, no worktrees; the scripts in `~/scratch` point there.
- **Branches kept, not for merging:** `gemini/coach-overhaul` (Gemini's work of 22 Dec, archived; what held up is on `main` since 1.22.0) and `exp/figure-fewer-points` (the figure sends fewer points: on the spare Redmi turning with a month of worked muscles fell from 119-120 to 97-101 frames a second; not measured on the owner's phone, where the raster thread is the slow one).
- **Debug on the spare Redmi, not the owner's phone** (owner, 29 Dec, for now). It sleeps 8 s after a scripted wake unless it is touched: `~/scratch/audit/bin/wake.sh`.
- Gemini's audit report also had UX ideas and features (sections 3-5): suggestions, not built.

## Next
1. The owner's phone when they say so (Vulkan): the figure's edges, smoothness. It has 1.26.3 from Play; `com.slp.platelog.body` there isn't ours and may hold an old v18: never install over it.
2. A release build of 1.27.0 (`tool/build_release.sh`), only on the owner's word.
3. Roadmap: P4-M2 or the P1-M9 release.

## Not verified
- The owner's phone (Vulkan); a release build of 1.27.0.
- On a phone: a HEIC photo, a new day in the background, the frame times of the audit's performance changes, a photo of a real person. The first two have tests.

## Tools (`~/scratch/audit/bin/`)
- `ci.sh <name>`: stages everything, runs analyze and the full suite on a copy of exactly that (5-7 min, in the background), prints the tree. If `git write-tree` still gives it, `git commit` commits what was tested.
- `ui.py` (taps by text on the spare Redmi), `mutate.sh` (takes a fix out to see its test fail), `l10n.py add|rm`, then `flutter gen-l10n`.
- `~/scratch/audit/diffL674/fuzz.dart` compares two engines on random histories; `prof.dart` times the engine compiled.

---

# Handoff: PlateLog, Body screen: a better-looking figure and a macro tracker (2026-12-29)

## Current state
- **Branch** `feature/body`, worktree `~/projects/gym-tracker-body`, from `main` 1.26.4+66. Pushed, not merged, version NOT bumped. Plan: `docs/plans/09-body.md`; the figure and how to rebuild it: `docs/BODY.md` § 1.
- **The figure** is Blender Studio's CC0 sculpt, man and woman, matte, lit in Cycles and baked into a texture. Worked muscles turn red. **Second pass, 29 Dec:** Gemini's version checked, its better half kept (plain skin, hands at rest, bent elbows, a sports bra), the rest redone: sharp worked muscles with skin between them, ab segments even at a light load, closed mouth and eyes, clean bra edges, no black dot on her belly (a hole in the fine mesh, there since the start). Rebuilt from the sculpt with `make.sh` into an empty folder (25 min): the shipped files are that build's. The tape reads the girths within 0.10% over 280 bodies; 3% fewer points to draw. **Then a little more definition at rest** (owner: "don't overdo it"): a stronger relief on the abs and a soft shade where two muscles meet, half as strong on the woman, none on soft bodies; how it works and why not more: `docs/BODY.md` § 1. Seen on the spare Redmi (the man, Today at rest and over 30 days); frames not measured again, the triangles are as many. What the picture has to keep: `docs/BODY.md` § 1, "Three rules"; the first is a test (`body_figure_test.dart`).
- **Phone pass** on the spare Redmi (OpenGL, IT and EN, dark and light): 115 fps in a debug build on its 120 Hz screen, no frames at rest, every tab, camera and gallery. What it covered is marked in `docs/device-checks.md`.
- **The macro tracker** (B8, 29 Dec): the protein square is now kcal and three macros, still one of four. `lib/food/` (maths, 232 common foods, search), `food_repository.dart`, `macros_screen.dart`, `food_screen.dart`, `food_sheets.dart`. Rules and sources: `docs/BODY.md` § 4.
- **Smoothness on the owner's phone** (b3c941a, 29 Dec): the owner saw lag when adding food and, for a while, when turning the figure afterwards. After a quiet page Android runs the app on the slow cores (seen in `/proc` during the run). Now half the work per frame plus performance hints while the figure moves (`lib/services/frame_hints.dart`, `docs/BODY.md` § 1): 119 frames a second with 0 to 3 gaps right after the food list. Saving a food: worst frame 24–36 ms before, 7–11 now; the owner finds it smooth. Opening the list (0682c4e): longest frame on the spare Redmi 46 → 21 ms the first time, 21–30 → 9–13 after; not measured on the owner's phone, where the install was refused (29 Dec): ask before installing there again. The first tap on the search field still costs about 36 ms on the Redmi, 17–22 on the owner's phone.
- **Gemini worked in this same folder** (29 Dec, `agy`); its changes are now in the commit above, nothing of it is left uncommitted. Its untouched version: `~/scratch/body/verify/gemini.patch` (on 9e84d80). If it is started here again: commit only your own paths.
- **Schema v18 was changed in place**, as it never shipped: `foods`, `food_entries`, three target columns, no `protein` in `daily_habits`. A phone that ran an earlier build of this branch must go back to v17 data (or be cleared) first. The spare Redmi had one: done, and its 87 workouts and 1,452 sets upgraded v17 → v18.
- **Gemini's review** (d5ffb9e): each fix was checked, the new tests fail on the old code.
- **Then fixed** (89f2875 and after): a photo recovered after a kill keeps its view; an old open workout isn't today's; sets past the plan are counted; no duplicate girths in inches; saving a plan offers to move the weekly goal; the dark blotch on the shorts (a mask in `figure.py`, no bake needed).
- **Checks:** analyze `--fatal-infos` clean, 1568/1568 tests. The new figure on the spare Redmi (fresh debug build): Home card, Today over 30 days from three sides, a tap on the chest, the tapes, man and woman, dark and light, in Italian. Turning it: 120 frames a second, same as the build before (profile builds, two runs each). Earlier fixes were repeated there, except inches and sets past the plan (tests only). The macro tracker was used there in IT and EN, dark and light.

## Next
1. **The look:** the owner's eye on the second pass. Pictures: `~/scratch/body/v3/look/final/cmp_*.png` (shipped, Gemini's, new). The definition, before and after: `fin.png` and, on the phone, `phone2.png` there. New colours take about 10 minutes (delete `ok_colour_*` in `~/scratch/body/v3/final2`, run `make.sh`), a full rebuild 25; the lamps (`lib/body/body_lighting.dart`) take seconds.
2. **The owner's phone:** it draws with Vulkan. `com.slp.platelog.macros` ("PL-Macros", profile build of 52f63f7, the new figure) was installed on 29 Dec at 14:10, a fresh install without data: the earlier copy was gone. Waiting for the owner's eyes on clean edges, smoothness and the look. APK: `~/scratch/food/main/pl-macros-52f63f7.apk`. The phone had to be paired again with a code. `com.slp.platelog.body` was already there (28 Dec 23:24, not ours, not readable): left alone, and it may hold the old v18, so never install this branch over it.
3. The privacy policy with photos, food and the body profile is live (18559a5, 29 Dec, the owner's go).
4. Then version 1.27.0 and the merge.

## Not verified
- The owner's phone (Vulkan); a photo of a real person; an export on a phone (that it holds no photo rests on the photos living outside the database).
- The coach guard on real data (no coach code changed).

## Tools
- `integration_test/body_perf_test.dart` measures the figure and the food list on a phone; `~/scratch/food/bin/perf_build.sh <name>` (`TREE=` for another checkout) builds it as `com.slp.platelog.perf`, `perf.sh <apk> <ip:port> [runs]` runs it, prints the lines and removes it; `cores.sh` with `corr.py` shows the cores and clocks. `ui.py` taps by text on the Redmi (HyperOS blocks taps on the owner's phone).
- `~/scratch/body/preview.sh` draws the figure alone into `preview.png` in seconds (`SEX=male,female`, `BODIES=1` for five body types). `shots.sh [dark_en|light_it]` photographs every tab, with `HOMEPAGE=1` Home. Both copy a test into the project for the run and delete it.
- `~/scratch/body/phone/`: `frames.dart` reads frame times from a running debug build, `rec.sh`, `shot.sh`, `sheet.sh`.
- The official Blender 4.5 is in `~/scratch/body/src/blender-app`; the build folder is `~/scratch/body/v3/final2` (complete, from one run of `make.sh`); the Python with numpy is `~/icon-gen/venv`; `final.sh` calls it all. `sheet_run.sh <name>` renders twelve views, `lamp_run.sh <name>` six of the man for trying lamps. `v3/look.sh <name>` zooms in: `VIEW=face|torso|hips|legs|page CELLS="m:0:none f:180:pull" ZOOM=6` (who:angle:load, `ms`/`fs` for the soft bodies).

---

# Handoff: PlateLog, 1.26.4+66 the blocks and tearing, fixed at the cause (2026-12-27)

## Current state
- **main** = 1.26.4+66: `fix/scanout-glitch` merged by fast-forward.
- **Cause:** 1.26.0 to 1.26.3 shipped with `io.flutter.embedding.android.EnableHcpp=true`, which nobody had asked for. The dev box has Flutter checked out at a tag, so the tool reports channel `[user-branch]`, takes it for master (`features.dart`: `'master' || _ => master`), where `enable-hcpp` is on by default, and Gradle writes it into the manifest. On Vulkan, Impeller then hands its own buffers to the display (`ImpellerSurface`) instead of going through Android's queue. 1.2.1 and before have no such entry.
- **Proof, on the owner's phone** (Redmi Note 13 Pro 4G, Helio G99, Mali-G57, Vulkan, HyperOS 3): two debug builds of f0b297e side by side, only the switch different. The owner sees the blocks and tearing only with it on.
- **Why it was missed until now:** the artifacts don't show in recordings (owner), the a16 emulator and the spare Redmi (Adreno 618) render with OpenGL and never use that path, and `release_check.sh` runs Gradle directly, without the injection.
- **Fix:** an explicit `false` in `AndroidManifest.xml`, held by `test/android_manifest_test.dart` and `tool/check_release_manifest.py`. No native views in the app, so nothing is lost.
- **Also, seen in the owner's clips:** set rows had no corners (a square outline clipped round); after ±30 s the timer's ring moved up to 0.1 s after the digits.
- **Checks:** analyze `--fatal-infos` clean, 1451/1451 tests, the new tests fail on the old code, debug APK on the spare Redmi (IT): set rows and a warm-up row, five -30 s taps with ring and digits in the same frame. On the owner's phone the copy with only the switch off shows `SurfaceView (BLAST)` and no `ImpellerSurface`; the final build has the same `false` in its manifest and is installed there, but its layers were not read (the phone was in use).
- **Not verified:** a release build of 1.26.4; what exactly goes wrong in Impeller's own path on this GPU (fences or buffer layout); why a recording hides it.
- **Left as is:** the timer sheet still opens, closes and changes height in one frame, by design so far.
- **On the owner's phone:** the test copies `com.slp.platelog.ab1` (PL-OLD) and `.ab2` (PL-FIX), with made-up data, can go.
- **Next:** a release build when the owner asks (signing files: see 1.26.3 below). Until then the phone's PlateLog, 1.26.3 from Play, still glitches. Other apps built on this box with Flutter 3.50 get the same switch: add the manifest line, or run `flutter config --no-enable-hcpp`.

---

# Handoff: PlateLog, 1.26.3+65 AAB built (2026-12-27)

## Current state
- **Release build** 1.26.3+65 from f02d05a by `tool/build_release.sh`: `~/platelog-release/1.26.3+65/` (AAB, mapping, symbols), copy at `~/platelog-1.26.3-65.aab`. Row in `docs/RELEASES.md`. Not uploaded, not tagged.
- **Checks:** analyze `--fatal-infos` clean, 1448/1448 tests, synthetic and ten real-data coach reports identical, 8 permissions and no INTERNET, upload key.
- **Not verified:** the release build has not been run on any device; the full `docs/device-checks.md` run and the upgrade from schema v10.

---

# Handoff: PlateLog, 1.26.3+65 pages that arrive with their content, and a smoother app (2026-12-26, night)

## Current state
- **main** = 1.26.3+65: `perf/smooth-app` merged by fast-forward.
- **The app-wide glitch that was new since 1.2.1:** `material_ui` 1.13 slides a still picture of each page, taken as the 450 ms transition starts (its changelog calls it "snapshotting"). Anything a page loads after its first frame appeared only when the slide was over. Flutter's own Material library, 3.47.9 and 3.50.3 alike, doesn't do that; PlateLog moved to `material_ui` after 1.2.1. The set rows fixed in 1.26.1 were one symptom. Now `SteadyPageTransitionsBuilder`: live pages, on whole pixels.
- **Not seen before because** the `a16` emulator had `animator_duration_scale` at 0, which cuts every Flutter animation to 5%. It is at 1 now: check it before judging anything that moves.
- **Spinners for a frame or two** on every load (Progress went "Select an exercise", spinner, chart, then the rep maxes pushed the chart down). Screens keep their content, `LoadingIndicator` waits 0.3 s, and Progress fills in once.
- **A regression of 1.26.1, never released:** the tab label style used a closure, so two equal themes differed and starting a rest animated the theme: 25,308 widget rebuilds in the test workout, 1,464 in 1.26.0, 683 now.
- **Stutter while scrolling a workout** (it shows in the owner's two recordings, both with a rest running): cards were thrown away off screen and built again. They stay built, each exercise follows its own sets, and the timer sheet no longer touches them.
- **Also:** coach reports shown a few at a time, backups encoded and checked on another isolate, home-screen widget redrawn only when it would change, timer ring repainted only when it has moved, "Rest done!" as tall as the countdown.
- **Measured** (`integration_test/perf_test.dart`, profile, a16 at 540x1200, best of two runs, build time in ms, before → after): scrolling six lifts 287 → 109 in all, worst frame 20.8 → 5.5, frames over 8 ms 5 → 0; starting a rest 129 → 29; the open timer sheet 80 → 35; opening Coach 89 → 62; longest stall during a backup of 600 workouts 262 → 148. Switching tabs and logging a set are about the same. Raster times there come from a software GPU and say nothing about a phone.
- **Checks:** analyze `--fatal-infos` clean, 1448/1448 tests, debug APK on the a16 emulator in EN and IT: a workout with the timer, a set logged, the "Rest complete" alert outside the app on time, the workout finished with its backup written, all five tabs, History and a past workout, the exercise picker.
- **Not verified:** any real phone (the Redmi was off the network and still has 1.26.2, with the theme regression); GPU cost on a phone.
- **Next:** a release build (`tool/build_release.sh` on `main`), then the owner tries it on the phone. Not built yet: the signing key is only in `~/projects/gym-tracker/android/`, and linking it into another worktree needs the owner's go.

---

# Handoff: PlateLog, 1.26.2+64 the shaking text, fixed at its cause (2026-12-26)

## Current state
- **main** = 1.26.2+64: `fix/visual-glitch` merged by fast-forward on 2026-12-26, with 1.26.1+63 (below).
- **Cause:** Impeller rounds each line of text to a whole pixel, but not boxes, borders or icons. Scroll offsets are fractions of a pixel, so lines rounded up or down independently on each frame. In the owner's two scroll recordings 70 of 80 and 136 of 164 moving frames are uneven.
- **Fix:** `PixelSnappedScrollBehavior` on `MaterialApp` draws every scroll view on whole pixels. The pulsing countdown, the "Rest done!" pill and a new set row scale as one picture (`filterQuality`), since scaled text is rounded letter by letter.
- **Measured** on the Android 16 emulator at 440 dpi, same scroll on Settings: 66-87% of moving frames uneven before, 0-2% after. Countdown digits: up to 0.43 px out of place while pulsing before, 0.02 px after. On the tabs a few frames still read as uneven (flings beyond the script's search range, flat cards); the Coach ones checked by eye were identical.
- **Not new:** 1.2.1+18 measures 81% in the same test. The 3.47.9 to 3.50.3 engine diff has no change to text rounding, and the pointer dispatcher it removed was iOS only.
- **Checks:** analyze `--fatal-infos` clean, 1434/1434 tests, debug APK on the Android 16 emulator (Home, Exercises, Progress, Coach, Settings, rest timer; IT, dark).
- **On the Redmi** (Android 16, 440 dpi, Impeller on OpenGLES), 1.24.0 against 1.26.2, same scrolls: uneven frames 69 to 0% on Home, 73 to 1% Settings, 68 to 0% Exercises, 61 to 6% Progress, 72 to 5% Coach, 72 to 11% Workout. What is left is noise in near-empty bands: once aligned, the median frame has 0.000% of its pixels out of place on all six, against 0.17-0.38% before. Countdown digits within 0.03 px. No pale strip with a dark app on a light phone and 3 buttons; set rows come in with the page; the "notifications blocked" hint shows. The data is the same row by row after the update.
- **Phone gotcha:** `screenrecord` there needs `--codec-name c2.android.avc.encoder`; the Qualcomm encoder writes empty files.
- **Not verified:** the owner's own phone; the "Rest done" alert outside the app on a real phone (the Redmi has notifications and exact alarms off for PlateLog); frame pacing in a release build.
- **Next:** a release build, when the owner asks.

---

# Handoff: PlateLog, 1.26.1+63 visual glitches and the late rest alert (2026-12-26)

## Current state
- **Branch** `fix/visual-glitch` (from `main` 0b5d60f, pushed, not merged). From three screen recordings by the owner (phone in light mode, app in dark, 3-button navigation).
- **Pale strip behind the navigation buttons:** Android 15+ judges the app by its window background, which was light on a light phone. `NormalTheme` now uses the splash teal, and `AppTheme.systemBarStyle` says the rest. 1.2.1+18 shows the same strip on the Android 16 emulator, so it is not new in 1.26.0.
- **Content under the buttons:** Workout, Exercises, Progress and Weight, when pushed, now have `SystemNavBarSpacer`.
- **Set rows nearly invisible, then popping in:** they faded in while the page transition showed a still picture of them. Only a set logged while the card is open animates now.
- **Rest timer:** the picker overflowed by 20 px at 360 dp; the ring started with a blob of its end colour. "Allenamento" broke over two lines in the tab bar at 360 dp.
- **"Rest done" missing outside the app:** with "Alarms & reminders" off (the default on Android 14+), a 30 s rest alerted after 50 s on the emulator; with it on, after 30 s. The timer sheet now says so, with a button to the setting.
- **Checks:** analyze `--fatal-infos` clean, 1427/1427 tests, debug APK on the Android 16 (360 and 393 dp, EN + IT, light and dark) and Android 11 emulators.
- **Not verified:** the owner's phone (unavailable), so neither the Vulkan renderer nor its battery management; which permission is off there. Text still settles by up to 1 px while scrolling: Impeller does that in both releases, and nothing here changes it.
- **Next:** the owner tries it on the phone. If something still glitches there, compare a build on Flutter 3.47.9.

---

# Handoff: PlateLog, 1.26.0+62 AAB built (2026-12-25)

## Current state
- **Release build** 1.26.0+62 from 0b8557c by `tool/build_release.sh`: `~/platelog-release/1.26.0+62/` (AAB, mapping, symbols), copy at `~/platelog-1.26.0-62.aab`. Row in `docs/RELEASES.md`. Not uploaded, not tagged.
- **Checks:** analyze clean, 1420/1420 tests, synthetic and ten real-data coach reports identical, 8 permissions and no INTERNET, upload key.
- **Smoke test** of an x86_64 release APK of the same commit on the a11 emulator (Android 11, empty app): launch, JSON export, About shows the commit, rest timer notification. Screenshots in `~/scratch/release-1.26.0/`.
- **Not verified:** the full `docs/device-checks.md` run, the upgrade from schema v10, the real phone. So no `v1.26.0+62` tag yet.
- **Gotcha:** `~/scratch/plan7/guard.sh` defaults to `~/projects/gym-tracker-port`; run `REPO="$PWD" tool/build_release.sh`.

---

# Handoff: PlateLog, P3-M6 merged, Android 11 is the oldest version (2026-12-23)

## Current state
- **main** = 1.26.0+62: P3-M5, P3-M6, `minSdk` 30, P4-M1's desk part and the first part of P4-M3 merged by fast-forward. Nothing is waiting to be merged.
- **Android 10 dropped** (`minSdk` 29 → 30, owner's call): the suspected backup failure there is closed without a fix. Restore, backup, read-back, Test restore and Undo pass on Android 11 (a11 emulator), now the oldest version. The picker there ignores adb taps: choose a file with DPAD and ENTER.
- **P3-M6:** a lift done after more sets for the same muscles than last time starts one step lighter, and one heavier when clearly earlier. On by default, coach engine version 3. `docs/COACH.md` § 19, roadmap P3-M6 "Outcome".
- **How sure:** the cost of earlier sets is clear in the owner's logs (0.9% of e1RM each), the benefit of the shift rests on few sessions (12 of 419, 2 in the holdout). Rerun `--context` after a few more months.
- **Real-data reports:** `~/scratch/plan7/guard.sh` now checks ten, against version 3 in `~/scratch/coach-v2/engine-v3/`.
- **Checks:** analyze `--fatal-infos` clean, 1420/1420 tests, real-data reports identical to the new baselines, debug APK builds and is installed on the test phone.
- **Device pass:** P3-M6 done on the Redmi in EN and IT, on a side-by-side copy of the app with a copy of the data. Screenshots in `~/scratch/p3m6/shots/`. PlateLog itself went from 1.7.2 to 1.24.0 there (schema v15 → v17) and kept its history; a copy of the data from before is in `~/scratch/p3m6/phone-before/`. Its running workout of 10 Dec, with 2 sets, was left alone.
- **Quick device pass, 23 Dec** (side-by-side copy, screenshots in `~/scratch/devpass/shots/`): restore, damaged files, killed restore, Undo, Test restore, System health, deload marks, confidence bars: no bug found. `docs/device-checks.md` says what is done and what is pending.
- **Not verified:** what is still "pending" in `docs/device-checks.md`, mainly P2-M3/M4, the timer and reminders with the phone locked, storage nearly full, dated copies over two days, light theme, templates and history, and `perf_test`.
- **P4-M3, first part:** the set form no longer hides behind the Rest Timer button or scrolls away after a set (roadmap P4-M1 and P4-M3). PlateLog on the Redmi is still 1.24.0.
- **`gemini/coach-overhaul`** in `~/projects/gym-tracker`: left as found.
- **Known, not changed:** the check-in calibration partly confirms itself (roadmap, "Outside the milestones"); a deload week is only detected Monday to Sunday.
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9.
- **Next:** P4-M2 (last session in the card), effort **medium**, or P1-M9 (release) when the owner wants it; its gates are in `docs/quality-bar.md`. P3-M7 has no candidate with enough evidence and P3-M8 is off by default, so phase 3's code is complete; P4-M1 (time a real session) needs the owner in the gym.

---

# Handoff: PlateLog, P3-M5 done, device passes paused (2026-12-22)

## Current state
- **main** = 1.22.0+58 (a621ce1), CI green: everything up to P3-M4 and the Gemini port.
- **P3-M5** on `feature/p3-m5-deload-analytics` (1.23.0+59, pushed, not merged; a fast-forward of `main`): Progress and the heatmap know the coach's deload weeks. Roadmap P3-M5 "Outcome", `docs/CALCULATIONS.md` § 5.
- **Checks:** analyze `--fatal-infos` clean, 1374/1374 tests, fixture and real-data coach reports identical, debug APK builds.
- **Not verified:** device passes, paused by the owner while the phone is off: P2-M3 to P2-M10, P3-M3, P3-M4 and the port, P3-M5 (`docs/device-checks.md`; crafted files in `~/scratch/p2m5/files/`), and phase 2's `perf_test`. Analytics' first load now waits for the coach's deload weeks: look at that on the phone with the full history.
- **`gemini/coach-overhaul`** in `~/projects/gym-tracker`: left as found, its CLI may still be open there.
- **Finding to confirm: backups, exports and restores probably fail on Android 10 (API 29, our minSdk).** From reading the code only. Needs an API 29 emulator, then its own fix. Settle it before P1-M9 (release).
- **Known, not changed:** the check-in calibration partly confirms itself (roadmap, "Outside the milestones"); a deload week is only detected Monday to Sunday.
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P3-M6 (targets that know today's workout), effort **high**.

---

# Handoff: PlateLog, P3-M2 to P3-M4 merged, P3-M5 next, device passes paused (2026-12-22)

## Current state
- **main** = 1.22.0+58: P3-M2, the Gemini port with coach engine version 2 and P3-M4, and P3-M3's confidence on top. Nothing else is waiting to be merged.
- **Confidence with version 2:** rechecked on both fixtures and the real data, the levels order as before (roadmap P3-M3). `docs/COACH.md` § 17 is confidence, § 18 the engine versions.
- **Real-data reports:** `~/scratch/plan7/guard.sh` now compares against version 2 in `~/scratch/coach-v2/engine-v2/`. The version 1 set stays in `~/scratch/coach-v2/` and `~/scratch/coach-feedback/`.
- **`gemini/coach-overhaul`** in `~/projects/gym-tracker` was left as found: uncommitted changes, a stray file `x`, and its CLI still open there. What was worth keeping is on `main`; the rest is flagged in the roadmap, "Outside the milestones".
- **Checks:** analyze `--fatal-infos` clean, 1354/1354 tests, fixture and real-data reports as expected, debug APK builds.
- **Not verified:** device passes, paused by the owner while the phone is off: P2-M3 to P2-M10, P3-M3, P3-M4 and the port (`docs/device-checks.md`; crafted files in `~/scratch/p2m5/files/`), and phase 2's `perf_test`.
- **Finding to confirm: backups, exports and restores probably fail on Android 10 (API 29, our minSdk).** From reading the code only. Needs an API 29 emulator, then its own fix. Settle it before P1-M9 (release).
- **Known, not changed:** the check-in calibration partly confirms itself (roadmap, "Outside the milestones"); a deload week is only detected Monday to Sunday.
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P3-M5 (deload-aware analytics), effort **medium**, on `feature/p3-m5-deload-analytics`.

---

# Handoff: PlateLog, P3-M2 done, device passes paused (2026-12-22)

## Current state
- **main** = P3-M1 tip (9d91ca3, 1.19.2+54): the whole stack P2-M5 to P3-M1 was merged by fast-forward and pushed.
- **P3-M2** on `feature/p3-m2-outcomes` (1.19.3+55, pushed, not merged; a fast-forward of `main`): `engineVersion`, and the `--outcomes` report. Tools and tests only, the app behaves the same. Roadmap P3-M2 "Outcome".
- **The real report, read:** `~/scratch/coach-v2/outcomes-reading-2026-12-22.md`. Targets come out too hard more often after earlier work for the same muscle, also within the same lift: evidence for P3-M6.
- **Checks:** analyze `--fatal-infos` clean, 1201/1201 tests, coach guard identical (CI fixtures and nine real-data reports), debug APK builds.
- **Not verified:** device passes, paused by the owner while the phone is off: P2-M3 to P2-M10 (`docs/device-checks.md`; crafted files in `~/scratch/p2m5/files/`). P3-M1 and P3-M2 change no screen. The acceptance of P2-M8 (kill during a large restore) and P2-M9 (the screen on the phone) needs the device, and so does phase 2's `perf_test`.
- **Finding for P3-M4/M7:** deload-week detection reads logged weights, so assisted lifts count the wrong way round (roadmap P3-M1).
- **Finding to confirm: backups, exports and restores probably fail on Android 10 (API 29, our minSdk).** From reading the code only. Needs an API 29 emulator, then its own fix. Settle it before P1-M9 (release).
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P3-M3 (confidence levels), effort **high**.

---

# Handoff: PlateLog, P3-M1 done, device passes paused (2026-12-22)

## Current state
- **main** = P2-M4 tip (852c31f, 1.14.0+47).
- **Branches (stacked, pushed, not merged, each a fast-forward of the one before):** `feature/p2-m5-backup-inspector` (1.15.0+48) → `feature/p2-m6-verify-backups` (1.16.0+49) → `feature/p2-m7-trial-restore` (1.17.0+50) → `feature/p2-m8-interruption-safe` (1.18.0+51) → `feature/p2-m9-system-health` (1.19.0+52) → `feature/p2-m10-long-history` (1.19.1+53), all CI green → `feature/p3-m1-coach-guard` (1.19.2+54). The roadmap says at most two stacked: merge them when the owner agrees.
- **P3-M1:** a second synthetic history, `--review` and `--deload` reports, and `--bodyweight` in CI; `~/scratch/plan7/guard.sh` now checks eight reports. Tools and tests only, the app behaves the same. Roadmap P3-M1 "Outcome".
- **Checks:** analyze `--fatal-infos` clean, 1182/1182 tests, coach guard identical (CI fixtures and real data), debug APK builds.
- **Not verified:** device passes, paused by the owner while the phone is off: P2-M3 to P2-M10 (`docs/device-checks.md`; crafted files in `~/scratch/p2m5/files/`). P3-M1 changes no screen. The acceptance of P2-M8 (kill during a large restore) and P2-M9 (the screen on the phone) needs the device, and so does phase 2's `perf_test`. CI on the push: check.
- **Finding for P3-M4/M7:** deload-week detection reads logged weights, so assisted lifts count the wrong way round (roadmap P3-M1).
- **Finding to confirm: backups, exports and restores probably fail on Android 10 (API 29, our minSdk).** From reading the code only. Needs an API 29 emulator, then its own fix. Settle it before P1-M9 (release).
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P3-M2 (outcomes from the history), effort **high**.

---

# Handoff: PlateLog, P2-M10 done, device passes paused (2026-12-22)

## Current state
- **main** = P2-M4 tip (852c31f, 1.14.0+47).
- **Branches (stacked, pushed, not merged, each a fast-forward of the one before):** `feature/p2-m5-backup-inspector` (1.15.0+48) → `feature/p2-m6-verify-backups` (1.16.0+49) → `feature/p2-m7-trial-restore` (1.17.0+50) → `feature/p2-m8-interruption-safe` (1.18.0+51) → `feature/p2-m9-system-health` (1.19.0+52), all CI green → `feature/p2-m10-long-history` (1.19.1+53).
- **P2-M10:** whole v8 and v10 databases are upgraded in a test and compared row by row; time budgets on five years of history (`docs/quality-bar.md`). It found and fixed a slow History filter by exercise. Roadmap P2-M10 "Outcome". Phase 2 has no code left to write.
- **Checks:** analyze `--fatal-infos` clean, 1170/1170 tests, coach guard identical, debug APK builds.
- **Not verified:** device passes, paused by the owner while the phone is off: P2-M3 to P2-M10 (`docs/device-checks.md`; crafted files in `~/scratch/p2m5/files/`). The acceptance of P2-M8 (kill during a large restore) and P2-M9 (the screen on the phone) needs the device, and so does this phase's `perf_test`. CI on the push: check.
- **Finding to confirm: backups, exports and restores probably fail on Android 10 (API 29, our minSdk).** From reading the code only. Needs an API 29 emulator, then its own fix. Settle it before P1-M9 (release).
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P3-M1 (widen the coach guard first), effort **medium**.

---

# Handoff: PlateLog, P2-M9 done, device passes paused (2026-12-22)

## Current state
- **main** = P2-M4 tip (852c31f, 1.14.0+47).
- **Branches (stacked, pushed, not merged, each a fast-forward of the one before):** `feature/p2-m5-backup-inspector` (1.15.0+48) → `feature/p2-m6-verify-backups` (1.16.0+49) → `feature/p2-m7-trial-restore` (1.17.0+50) → `feature/p2-m8-interruption-safe` (1.18.0+51), all CI green → `feature/p2-m9-system-health` (1.19.0+52).
- **P2-M9:** Settings → About → System health: versions, data check on tap, backups and copies still present, permissions, settings, and "Copy diagnostics" without training data. Roadmap P2-M9 "Outcome".
- **Checks:** analyze `--fatal-infos` clean, 1157/1157 tests, coach guard identical, debug APK builds.
- **Not verified:** device passes, paused by the owner while the phone is off: P2-M3 to P2-M9 (`docs/device-checks.md`; crafted files in `~/scratch/p2m5/files/`). The acceptance of P2-M8 (kill during a large restore) and P2-M9 (the screen on the phone) needs the device. CI on the push: check.
- **Finding to confirm: backups, exports and restores probably fail on Android 10 (API 29, our minSdk).** From reading the code only. Needs an API 29 emulator, then its own fix. Settle it before P1-M9 (release).
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P2-M10 (long-history and upgrade-chain tests), effort **medium**.

---

# Handoff: PlateLog, P2-M8 done, device passes paused (2026-12-22)

## Current state
- **main** = P2-M4 tip (852c31f, 1.14.0+47).
- **Branches (stacked, pushed, not merged, each a fast-forward of the one before):** `feature/p2-m5-backup-inspector` (1.15.0+48) → `feature/p2-m6-verify-backups` (1.16.0+49) → `feature/p2-m7-trial-restore` (1.17.0+50), all CI green → `feature/p2-m8-interruption-safe` (1.18.0+51).
- **P2-M8:** restore, Clear, Undo, merge and coach reset run on a journal, and a relaunch finishes one that was killed; merge and coach reset can be undone; a free-space check comes first. Roadmap P2-M8 "Outcome".
- **Checks:** analyze `--fatal-infos` clean, 1146/1146 tests, coach guard identical, debug APK builds.
- **Not verified:** device passes, paused by the owner while the phone is off: P2-M3 to P2-M8 (`docs/device-checks.md`; crafted files in `~/scratch/p2m5/files/`). P2-M8's acceptance (kill during a large restore) needs the device. CI on the push: check.
- **Finding to confirm: backups, exports and restores probably fail on Android 10 (API 29, our minSdk).** From reading the code only. Needs an API 29 emulator, then its own fix. Settle it before P1-M9 (release).
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P2-M9 (System Health screen), effort **medium**.

---

# Handoff: PlateLog, P2-M7 done, device passes paused (2026-12-22)

## Current state
- **main** = P2-M4 tip (852c31f, 1.14.0+47).
- **Branches (stacked, pushed, not merged, each a fast-forward of the one before):** `feature/p2-m5-backup-inspector` (1.15.0+48, CI green) → `feature/p2-m6-verify-backups` (1.16.0+49, CI green) → `feature/p2-m7-trial-restore` (1.17.0+50).
- **P2-M7:** a restore first loads the backup into a temporary database and stops if that fails; Settings → Backups → Test restore does it on demand. Roadmap P2-M7 "Outcome".
- **Checks:** analyze `--fatal-infos` clean, 1019/1019 tests, coach guard identical, debug APK builds.
- **Not verified:** device passes, paused by the owner while the phone is off: P2-M3 to P2-M7 (`docs/device-checks.md`; crafted files in `~/scratch/p2m5/files/`). CI on the push: check.
- **Finding to confirm: backups, exports and restores probably fail on Android 10 (API 29, our minSdk).** From reading the code only. Needs an API 29 emulator, then its own fix. Settle it before P1-M9 (release).
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P2-M8 (restore, Undo and merge that survive interruption), effort **high**.

---

# Handoff: PlateLog, P2-M6 done, device passes paused (2026-12-22)

## Current state
- **main** = P2-M4 tip (852c31f, 1.14.0+47).
- **Branches (stacked, pushed, not merged, each a fast-forward of the one before):** `feature/p2-m5-backup-inspector` (1.15.0+48, CI green) → `feature/p2-m6-verify-backups` (1.16.0+49).
- **P2-M6:** every JSON backup is read back after writing and must equal what was written; Settings → Backups shows the last check or why it failed. Roadmap P2-M6 "Outcome".
- **Checks:** analyze `--fatal-infos` clean, 1007/1007 tests, coach guard identical, debug APK builds.
- **Not verified:** device passes, paused by the owner while the phone is off: P2-M3, P2-M4, P2-M5, P2-M6 (`docs/device-checks.md`; crafted files in `~/scratch/p2m5/files/`). CI on the push: check.
- **Finding to confirm: backups, exports and restores probably fail on Android 10 (API 29, our minSdk).** From reading the code only. Needs an API 29 emulator, then its own fix. Settle it before P1-M9 (release).
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P2-M7 (trial restore into a temporary database), effort **high**.

---

# Handoff: PlateLog, P2-M5 done, device pass pending (2026-12-22)

## Current state
- **main** = P2-M4 tip (852c31f, 1.14.0+47), merged and pushed.
- **P2-M5** on `feature/p2-m5-backup-inspector` (1.15.0+48, pushed, not merged; fast-forward of `main`): `BackupInspector` refuses incomplete or damaged backups and warns about odd ones; every export carries `"integrity"` (counts, version, checksum). Roadmap P2-M5 "Outcome".
- **Checks:** analyze `--fatal-infos` clean, 981/981 tests, coach guard identical, metrics golden unchanged, the four backups on the dev box clean.
- **Not verified:** device pass (phone not on adb): P2-M5's refusal, warning and export → restore in Italian; also still P2-M4's startup recalculation and P2-M3's visible changes. CI on the push: check.
- **For the device pass:** crafted files from the synthetic history (no personal data) in `~/scratch/p2m5/files/`: `cut.json`, `no-sets.json`, `edited.json`, `good.json`. Restoring replaces the phone's data (Undo for 7 days): use the debug install.
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P2-M6 (verify every backup after writing it), which reuses `BackupInspector`.

---

# Handoff: PlateLog, P2-M4 done (2026-12-16)

## Current state
- **main** = P2-M3 tip (1.13.0+46, CI green). Privacy policy pushed to `gh-pages` (9e52e2e); the live page still showed the old date right after the push (Pages build lag): re-check https://sl-ee-p.github.io/gym-tracker/privacy.html.
- **P2-M4** on `feature/p2-m4-consistency` (1.14.0+47, pushed, not merged; fast-forward of `main`): `DatabaseConsistency.check` + D5 record rule with a one-time startup recalculation. Owner's 10 Dec backup is clean. Roadmap P2-M4 "Outcome".
- **Checks:** analyze `--fatal-infos` clean, 938/938 tests, coach guard identical, metrics golden unchanged.
- **Not verified:** device pass (phone unavailable): the startup recalculation on an upgrade, plus the P2-M3 visible changes. CI on the push: check.
- **Owner items:** Console re-checks (Data safety, ads, content rating); TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P2-M5 (backup inspector and counts in every export, N8), which reuses the consistency check.

---

# Handoff: PlateLog, P2-M3 done (2026-12-16)

## Current state
- **Branches (stacked, all pushed, none merged, each a fast-forward of the one before):** `main` 1.12.0+44 → `docs/p2-m1-calculations` (P2-M1) → `refactor/p2-m2-metrics` (P2-M2, 1.12.1+45) → `fix/p2-m3-calculations` (P2-M3, 1.13.0+46).
- **P2-M3:** both-sides reps per side (e1RM, bands), working-set counts everywhere + 2 workouts-CSV columns, Progress profile body-weight fallback. Every divergence in `docs/CALCULATIONS.md` is fixed or marked deliberate. Roadmap P2-M3 "Outcome".
- **Checks:** analyze `--fatal-infos` clean, 917/917 tests, coach guard identical, metrics golden regenerated per fix.
- **Not verified:** device pass (phone unavailable): History/Details set counts, Progress "N sets", a both-sides lift's e1RM, in Italian too. CI on the pushes: check.
- **Owner items:** push the local `gh-pages` policy; Console re-checks; TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P2-M4 (database consistency check; now also the D5 record-flag recalculation), effort **medium–high**.

---

# Handoff: PlateLog, P2-M2 done (2026-12-16)

## Current state
- **Branches:** `main` = 1.12.0+44. `docs/p2-m1-calculations` (P2-M1) and `refactor/p2-m2-metrics` on top of it (1.12.1+45), both pushed, not merged; fast-forwards of `main`.
- **P2-M2:** `lib/metrics/metrics.dart` holds the shared rules; every call site in the roadmap list points at it. `test/fixtures/metrics_golden.json` (taken before the move) is identical after. Roadmap P2-M2 "Outcome".
- **Checks:** analyze `--fatal-infos` clean, 909/909 tests, coach guard byte-identical.
- **Not verified:** no device pass (phone unavailable; no screen changed). CI on the push: check it.
- **Owner items:** push the local `gh-pages` policy; Console re-checks; TC1 copy of the pro-unlock bundle; delete merged branches; P1-M9 when the phone is back.
- **Next:** P2-M3 (calculation corrections: N5, N6, I3 plus picks from D1–D13), effort **medium**; it moves numbers on purpose, so it regenerates the metrics golden and needs the owner to choose which divergences to fix.

---

# Handoff: PlateLog, P2-M1 done (2026-12-16)

## Current state
- **P1-M9 skipped for now** (phone unavailable). `main` = 1.12.0+44 (minSdk 29, P1-M8), CI green.
- **P2-M1** on `docs/p2-m1-calculations` (docs only, pushed, not merged; fast-forward of `main`): `docs/CALCULATIONS.md`, one section per figure, divergences D1–D12. Roadmap P2-M1 "Outcome".
- **Not verified:** docs only, no code changed, so no analyze/test/device run for this branch.
- **Owner items:** push the local `gh-pages` policy; Console re-checks; TC1 copy of the pro-unlock bundle; delete merged branches.
- **Next:** P2-M2 (one calculation module, no behaviour change), effort **medium**; add the workouts CSV (D12) to its scope. Or P2-M4 (data track).

---

# Handoff: PlateLog, minSdk 29 + P1-M8 (2026-12-16)

## Current state
- **main** = P1-M7 merged (fast-forward), then minSdk 29 + P1-M8 (1.12.0+44).
- **minSdk 29** (owner's call): the API 28 storage High is closed by dropping Android 7–9. `WRITE_EXTERNAL_STORAGE` removed from the manifest and the release allowlist; release merged manifest = 8 permissions, no INTERNET.
- **P1-M8:** policy updated on the **local** `gh-pages` (d12e749 + 9e52e2e), not pushed. Roadmap P1-M8 "Outcome".
- **Checks:** analyze clean, 899/899 tests, `check_release_manifest.py` OK on a fresh `processReleaseManifest`, debug APK built (minSdkVersion 29).
- **Not verified:** no device pass of the new build (phone .4:5555 "unauthorized": accept the Allow prompt); nothing changed on screen. CI on this push: check it.
- **Owner items:** push `gh-pages`; Console Data safety / ads / content rating re-check; TC1 copy of the pro-unlock bundle; delete merged branches.
- **Next:** P1-M9 (verified release through Play), effort **medium**, needs the phone paired. Low items from P1-M7 are still open (roadmap).

---

# Handoff: PlateLog, P1-M7 emulator pass (2026-12-16)

## Current state
- **Branches:** `main` = a7bf289 (P1-M6 + P1-M1 closed, CI green). `fix/p1-m7-device-pass` (1.11.1+43, pushed, not merged; fast-forward of `main`) holds the P1-M7 fixes and docs.
- **P1-M1 closed by the owner:** their phone runs the coach v1 build, presumed 1.2.1+18 (schema v10); Play tracks unknown and not needed (`docs/RELEASES.md`).
- **P1-M7 on the a16 emulator, by the owner's choice** (results: run log in `docs/device-checks.md`; evidence `~/scratch/p1-m7/`). The real-data upgrade v10 → v17 passed with every count identical. 7 bugs fixed with failing tests first (roadmap P1-M7 "Outcome").
- **Checks:** analyze clean, 899/899 tests (full suite at df22cbb; the last commit is version + docs only).
- **Open, High:** on API 28 every write to Download/PlateLog fails with EACCES even with WRITE_EXTERNAL_STORAGE granted, so a restore refuses to start and backups and exports fail on Android 7–9. The app never asks for the permission. Root cause not found (media_store_plus 0.1.3 creates the folder from Dart). Needs a milestone, or a minSdk 29 decision by the owner.
- **Open, Low:** see the roadmap P1-M7 outcome (reminder miss once, "(n)" backup copies after a reinstall, bodyweight after-break text, unrounded lb targets, exact-alarm page per launch, "Allenamento" wrap, chart date labels).
- **Not verified:** the real phone (adb "unauthorized" at .4:5555: the Allow prompt needs accepting), API 24 and 31–33, the PDF, the home-screen widget, the coach-block and template groups.
- **Emulator notes:** use `-gpu host` with Xvfb `:91`; swiftshader crashed the emulator twice on Workout Details. The a16 AVD now has density 480 (360 dp), app language Italiano, dark theme, lbs, the owner's data + test workouts. Reset with `adb shell wm density reset`. Disk is at 95%: an AVD needs 7.4 GB free unless its partition is shrunk.
- **CI:** not checked on the last push (9ae516a); check it before merging.
- **Next:** merge `fix/p1-m7-device-pass`; then the API 28 storage fix (high effort) or the owner's minSdk call; then P1-M8/M9.

---

# Handoff: PlateLog, P1-M6 code done (2026-12-16)

## Current state
- **P1-M6** on `feature/build-provenance` (1.11.0+42, pushed, CI green, not merged; fast-forward of `main`): About shows `<ver>+<code> · <commit>` ("dev" without the define), `tool/check_release_manifest.py` (9-permission allowlist, INTERNET always refused) in CI and in `tool/release_check.sh`, `tool/build_release.sh` (+ `tag`), `docs/RELEASES.md` with the old AAB hashes. Details: roadmap P1-M6 "Outcome".
- **Checks:** analyze clean, 896/896 tests, `release_check.sh` green (guard 5/5, manifest OK, key present). The scratch branch with INTERNET failed the CI manifest step, as intended (deleted).
- **Deviation:** `build_release.sh` doesn't tag; `build_release.sh tag` does, after the release gates (a tag means verified, `quality-bar.md`).
- **Not verified:** `build_release.sh` end to end (no release build asked for; only its refusals ran). About on the phone: see below.
- **Seen, not fixed:** `test/widgets/template_edit_test.dart` "saving updates it" failed once on CI (the scratch run; manifest-only diff), 5/5 locally: a timing flake after Save.
- **Owner items on hold:** publish the local `gh-pages` policy (d12e749), TC1 copy of the pro-unlock bundle, deleting merged branches, P1-M1 Play facts, Console checks.
- **Next:** merge `feature/build-provenance` into main; then P1-M7 (device passes) once the phone is paired.

---

# Handoff: PlateLog, P1-M5 code done (2026-12-15)

## Current state
- **P1-M5** on `fix/audit-carryovers` (1.10.4+41): I1 repeat keeps supersets + template, I4 merge load-type warning, I5 Unarchive offer for an archived name. Details: roadmap P1-M5 "Outcome".
- **Checks:** analyze clean, 890/890 tests, coach guard 5/5 identical.
- **Not verified:** no device pass (owner skipped; phone .4 still "offline" in adb). Items marked *pending, P1-M5* in `docs/device-checks.md`.
- **Owner items on hold:** publish the local `gh-pages` policy (d12e749), TC1 copy of the pro-unlock bundle, deleting merged branches, P1-M1 Play facts, Console checks.
- **Next:** P1-M6 (build provenance + release checks), effort **medium**.

---

# Handoff: PlateLog, P1-M4 code done (2026-12-15)

## Current state
- **P1-M4** on `fix/upgrade-safety` (1.10.3+40, 4 commits on `main`): N1 pre-upgrade snapshot through SQLite (the WAL-loss is reproduced by a test on the old code), N2 atomic swap for the put-back and Undo, N3 safe-mode export with `-wal`/`-shm`, N4 idle `stop()` + startup `clearLeftovers` + restore/clear/Undo stop a rest. Details: roadmap P1-M4 "Outcome".
- **Checks:** `flutter analyze --fatal-infos` clean, 882/882 tests, real-data coach guard 5/5 byte-identical, fresh debug APK built.
- **Not verified:** no device pass (phone at 192.168.0.4 shows "offline" in adb = needs a new pairing code; the owner chose to skip). Items are in `docs/device-checks.md` (Lifecycle, *pending, P1-M4*); they fold into P1-M7.
- **Owner items on hold (said "wait"):** publish the local `gh-pages` policy (d12e749), copy the pro-unlock bundle to TC1, delete the merged branches, the P1-M1 Play facts, the Console checks.
- **Next:** P1-M5 (audit carry-overs I1, I4, I5), effort **medium**; or P1-M6 (build provenance + release checks), medium.

---

# Handoff: PlateLog, P1-M2 + P1-M3 done, P1-M8 drafted (2026-12-15)

## Current state
- **P1-M2 done:** `main` fast-forwarded to the roadmap tip (fe018d3, 1.10.2+39, schema v17) and pushed. `feature/pro-unlock` archived as `~/platelog-release/archive/pro-unlock-2026-10.bundle` (`git bundle verify` ok, SHA-256 d0e32788…), then the local branch deleted. **No off-box copy yet** (TC1 needs the owner's OK). The merged work branches (local and remote) are still there: deleting them needs the owner's OK.
- **P1-M3 done:** `docs/quality-bar.md` (milestone and release gates) and `docs/device-checks.md` (smoke set + groups; every pending device item from plans 1–8 moved in, marked *pending*). `CLAUDE.md` points at both.
- **P1-M8 in progress:** `COACH.md` "Free vs Pro", plan 6 and the plans index marked superseded. The privacy policy rewrite (no billing, dated backups, undo copies, storage permission) is committed on the **local** `gh-pages` branch (d12e749), **not pushed**: publishing it is the owner's call, and the roadmap wants it to match the release candidate's merged manifest (checked in P1-M6). The owner still re-checks the Play Console Data safety form, ads and content rating.
- **P1-M1 waiting on the owner:** Play tracks (versionCode, versionName, rollout, date), the version installed on their phone (Settings → Apps), the target track.
- **Next:** P1-M4 (upgrade safety net, N1–N4), effort **high**.

---

# Handoff: PlateLog, roadmap written (2026-12-15)

## Current state
- **Plan of record:** `docs/roadmap-2026-12.md` (branch `docs/roadmap-2026-12`, on top of `fix/audit`, pushed, not merged). Four phases, 34 milestones; it replaces the order in `docs/plans/README.md`. Docs only, no code changed.
- **Checked on 15 Dec (`fix/audit`, 1.10.2+39):** analyze 0 issues, 873/873 tests, CI green, the five real-data coach reports byte-identical.
- **Facts it rests on:** the branches are one linear stack (`main` 1.7.2+34 is 32 commits behind); the owner's phone runs schema v10 (9 Dec backup), so the next update runs v11 to v17 on real data; no release after 1.2.1+18 was built, and none is tagged.
- **New gaps found (roadmap A5):** the pre-upgrade snapshot skips `-wal` (N1), the put-back is delete-then-copy (N2), the safe-mode export skips `-wal` (N3), a rest alarm can outlive a killed process (N4); calculation and backup-check gaps N5–N10; the live privacy policy still describes billing (N11).
- **Owner decisions waiting (roadmap H):** what is on Play, fast-forward `main` now, archive `feature/pro-unlock`, phone pairing.
- **Next:** P1-M1 and P1-M2 (owner input), then P1-M4 (upgrade safety net), recommended effort high.

---

# Handoff: PlateLog, audit fixes on fix/audit (2026-12-15)

## Current state
- **Audit:** `docs/plans/08-audit-2026-12.md` (plan 8). The owner asked for every finding to be fixed: **A1–A17 are fixed on `fix/audit` (1.10.2+39)**, one commit per milestone F1–F6. The Outcome table in the plan says what changed.
- **Branch stack:** `fix/audit` sits on `docs/audit-2026-12`, which sits on `fix/polish`. All pushed, **none merged**, and each is a fast-forward of the one before. Merging `fix/audit` brings plans 2, 3 and 5, plan 1's fixes and the audit. `main` = 1.7.2+34. The next schema change is still v18.
- **Checks:**
  - `flutter analyze --fatal-infos`: 0 issues.
  - Full suite: green (873, 19 new).
  - The five real-data coach reports and the two CI synthetic reports: byte-identical.
- **Not done:** the improvements I1–I5 in the plan (suggestions, not bugs). They are the owner's pick.
- **Not verified:**
  - **No device pass.** The phone was not on adb. It needs Wireless debugging → Pair device, and the owner gives the ip:port + code.
  - Run plan 8's device list together with the pending plan 1 V1 and plan 2/3/5 checks, on one debug build of `fix/audit`.
  - A7 (backup names after a reinstall) and A9 (WAL on Android 9/10) only show on real Android.
- **Gotchas found while fixing:**
  - `tools.py arb_add` doesn't check for an existing key, and a duplicate key in an ARB silently overrides the original. `workoutEmptyTitle` already existed, so the new keys became `workoutDiscardEmpty*`. Check for duplicates after every add.
  - `flutter analyze | tail` hides the exit code; use `set -o pipefail`.
- **Next:** pair the phone, run the device passes, then fast-forward `main` to `fix/audit`.

---

# Handoff: PlateLog, plan 1 V2 + V3 (polish fixes) on fix/polish (2026-12-14)

## Current state
- **Owner's decision:** nothing goes behind Pro for now. Plan 6 R1–R4 are on hold.
- `fix/polish` branches from `feature/bodyweight`. Four branches stack, all pushed, **none merged**, each a fast-forward of the one before: `feature/data-safety` → `feature/history` → `feature/bodyweight` → `fix/polish`. Merging `fix/polish` brings plans 2, 3, 5 and plan 1's fixes. `main` = 1.7.2+34.
- **Plan 1 V2 done (1.10.1+38).** The progress log is in `docs/plans/01-verification-and-polish.md`.
  - V2.1 + V2.2: the check-in card moved under the first exercise, and the list's end clears the Rest Timer button (`test/widgets/workout_layout_test.dart`).
  - V2.3: "Noted: too hard" is now lower case. V2.4: the disabled rest chip is readable (≥ 3:1, light and dark). V2.5 and V2.6 were already right and now have tests. V2.7: restore errors use the app's language.
- **Checks:** `flutter analyze` 0 issues; full suite green (854); the five real-data coach reports are byte-identical. No coach code changed.
- **Not verified:**
  - **No device pass for plans 1 (V1), 2, 3 or 5.** At 192.168.0.4 the phone had ports 33115/34059/35037/41824 open, but adb said "offline" on every one. It needs Developer options → Wireless debugging → Pair device, and the owner has to give the pairing ip:port + code. The check lists are in plan 1 V1 and in the plan 2/3/5 sections below.
  - No debug APK was built (nothing to install it on).
- **Open question for the owner:** V2.8. The home ring shows the goal (4) and the review shows the usual (3). Add a hint line or leave it?
- **Next:** pair the phone and run plan 1 V1 together with the plan 2/3/5 checks, on one debug build of `fix/polish`. Then fast-forward main to `fix/polish`. The next schema change is v18.

---

# Handoff: PlateLog, plan 5 (bodyweight and assisted lifts) on feature/bodyweight (2026-12-14)

## Current state
- `main` = 1.7.2+34. Three branches stack up, all pushed, **none merged**; each is a fast-forward of the one before. Merge in this order: `feature/data-safety` (plan 2) → `feature/history` (plan 3) → `feature/bodyweight` (plan 5).
- **Plan 5 is built on `feature/bodyweight`** (1.10.0+37, schema v17 `exercises.loadType`). Progress log and choices: `docs/plans/05-bodyweight-lifts.md`. Coach rules: `docs/COACH.md` § 16.
  - **B1:** a load type per exercise (Load / Bodyweight / Assisted) in the exercise form. The set form says "Added weight" / "Assistance" and accepts 0. Exercise details shows "Looks like a bodyweight lift", which can rewrite the 0.1 kg sets to 0 after a snapshot.
  - **B2:** the coach runs on effective load (`lib/coach/body_load.dart`) with the engine unchanged. It climbs reps before adding weight (cap 15, or 12 under Strength). Assisted lifts progress by less assistance and never go below 0. `tool/coach_backtest.dart --bodyweight` replays the lifts.
  - **B3:** Progress → Exercise works in the lift's own terms, records are direction-aware for assisted lifts, analytics volume counts these lifts by sets, and the CSV, PDF and records list show "BW + 10 kg".
- **Checks:** analyze 0 issues (fatal infos); full suite green (845). The five real-data coach reports and both synthetic ones are byte-identical.
  - On the owner's 10 Dec backup, the Pull-ups replay scored 11 sessions: the weight always matched, the rep target was hit 82% of the time and missed by one rep the rest (`~/scratch/plan5/bodyweight.md`).
- **Not verified:**
  - **No device pass for plans 2, 3 or 5.** At 192.168.0.4 the phone had no wireless-debugging port open and no adb mDNS service. It needs Wireless debugging on and a new pairing code.
  - Plan 5 checks to run with the owner's data:
    - Open Pull-ups → the banner → Set them to 0 kg.
    - The Coach tab's lift board row and a session target ("BW × 11").
    - A mid-workout next set.
    - Progress → Exercise on Reps.
    - An assisted dip created by hand (form, set labels, chart "Least assistance").
    - EN + IT on a 360 dp layout.
  - The plan 2 and plan 3 lists are in their sections below.
  - No debug APK was built (nothing to install it on).
- **Choices made (defaults, see the plan's open questions):**
  - The coach uses one body weight per plan, not one per session. Per-session weight would turn scale noise into fake stalls and fake bests (§ 16).
  - Without a body weight a bodyweight lift stays unsupported, and the card asks you to log one.
  - The cross-lift deload detection and the readiness calibration still read logged weights (open question 3 is not done).
- **Seen, not changed:** analytics volume doesn't use per-session effective load (that would need body weight by date in SQL). These lifts count by sets there instead.
- **Next:** pair the phone and do the three device passes, then merge. After that: plan 1 (phone polish) or plan 6 (Pro and release). The next schema change is v18.

---

# Handoff: PlateLog, plan 3 (history management) on feature/history (2026-12-14)

## Current state
- `main` = 1.7.2+34. Two branches wait for a device pass, then a merge (both fast-forwards, in this order):
  1. `feature/data-safety`: plan 2 (1.8.0+35, schema v16). See its section below.
  2. `feature/history`: plan 3 (1.9.0+36), branched from `feature/data-safety`, so merging it brings both. Pushed, **not merged**.
- **Plan 3:** progress log and choices in `docs/plans/03-history-management.md`.
  - **H1:** Workout Details ⋮: Rename, Change date and time (records recomputed), Notes, Delete with counts and Undo.
  - **H2:** derived names for unnamed workouts (template → category → muscle groups), shown in History, Home, Details, the PDF and the weekly review.
  - **H3:** History → Log a past workout (backfill mode: no timer or check-in, the coach plans as of that date, Finish asks the duration).
  - **H4:** search and filters in History, SQL with paging, grouped by month.
- **Checks:** analyze 0 issues; full suite green (806). Real-data coach backtests byte-identical.
- **Not verified:**
  - **No device pass for plan 2 or plan 3.** The phone (192.168.0.4, ports 33115/35037) shows "offline" in adb: it needs a new pairing code.
  - Plan 3 checks to run: delete + Undo on the N2 leftover test workout; a date change that moves a record; a backfilled workout from last week and its coach row; search by exercise and by an Italian muscle name; derived names in History, in EN and IT. Plan 2's list is in its section below.
  - No debug APK was built.
- **Seen, not changed:**
  - The date filter in History reuses the Progress ranges (30 / 90 days, 6 months, a year, all), with no custom range.
  - LIKE search is case-insensitive for ASCII only: "Ö" won't find "ö".
- **Next:** pair the phone, do both device passes, merge. Then plan 1 (phone polish), plan 5 (bodyweight lifts, schema v17) or plan 6 (Pro and release).

---

# Handoff: PlateLog, plan 2 (data safety) on feature/data-safety (2026-12-14)

## Current state
- `main` = 1.7.2+34: plan 7 (`chore/code-health`) was fast-forwarded into main and pushed at the start of this session.
- **Plan 2 is built on `feature/data-safety`** (1.8.0+35, schema v16, pushed, **not merged**). As built: `docs/DATA_SAFETY.md`; progress log and choices: `docs/plans/02-data-safety.md`.
  - **S1:** a dated JSON copy per day in `Download/PlateLog/auto/` (7 newest + newest of 8 weeks), a shrink guard, and Settings → Backups (Back up now, the copies with counts, Restore).
  - **S2:** database snapshots before restore / clear / upgrade, Undo for 7 days (restore and Clear All Data), and a safe-mode screen when the database can't open.
  - **S3:** delete on an exercise with sets archives it (v16 `archivedAt`), an Archived filter with Unarchive, and a repair for orphaned sets in the upgrade and after every restore.
  - **S4:** Exercises → ⋮ → Merge into… (sets, supersets, ratings, templates; records recomputed).
  - **S5:** the three coach keys travel in every JSON export under `"prefs"`.
- **Checks:** `flutter analyze` 0 issues; full suite green (781). No coach code changed.
- **Not verified:**
  - **The device pass.** The phone answered on 192.168.0.4 (ports 33115 and 35037) but adb reported it offline: it needs a new pairing code (Developer options → Wireless debugging → Pair device). To check: the v15 → v16 upgrade over 1.7.2+34 with the owner's data; Restore then Undo; Clear then Undo; archive and unarchive; merge two exercises; the dated copies in the Files app across two days; the shrink warning; Settings → Backups in IT and EN.
  - No debug APK was built in this session (nothing to install it on).
- **Seen, not changed:**
  - A new exercise can't reuse an archived exercise's name, and the duplicate message doesn't mention the archive.
  - From plan 7: the floating Rest timer button covers the coach row's rest chip (plan 1).
- **Next:**
  1. Pair the phone, then do the plan 2 device pass. Merge `feature/data-safety` into main after it (a fast-forward).
  2. Plan 1 (verification and polish, phone needed) or plan 3 (history management). The next schema change is v17 (plan 5's `loadType`).

---

# Handoff: PlateLog, plan 7 (code health) on chore/code-health (2026-12-13)

## Current state
- `main` = 1.7.0+32: plan 4 (templates) fast-forwarded in today.
- **Plan 7 is done on `chore/code-health`** (1.7.2+34, pushed, **not merged**). The details and progress log are in `docs/plans/07-code-health.md`.
  - **Q1:** the material_ui sweep. Analyze is at 0.
  - **Q2:** CI with fatal infos, plus a synthetic coach guard.
  - **Q3:** docs, the README with a Coach screenshot, and LF everywhere.
  - **Q4:** progress, settings and analytics are split, with a new Settings test.
  - **Q5:** the Kotlin and plugin watch, a vendoring plan, and the branch clean-up.
- **Checks:**
  - 740 tests green; CI green; the 5 real-data backtests are byte-identical.
  - Real-phone pass in EN + IT (also covers plan 4's v14 → v15 upgrade on the phone).
  - Perf on 600 synthetic workouts: 0 missed frames, worst build 8.2 ms, worst raster 15.0 ms.
- **Phone state:** debug 1.7.2+34 with the owner's 10 Dec data restored from the pre-upgrade tar. Language Italiano, and the old test workout is still open (73 h).
- **Not done:**
  - Pushing `feature/pro-unlock` as an archive (the owner didn't choose it).
  - Filing upstream issues (both already exist).
  - Vendoring media_store_plus: a plan only, in `docs/FLUTTER_UPGRADE.md`.
- **Seen, not changed:** the floating Rest timer button covers the coach row's rest chip on the workout screen (for plan 1).
- **Next:**
  - The owner decides on merging `chore/code-health` into main (a fast-forward: it branched off main after plan 4).
  - Then plan 1, 2 or 3 per `docs/plans/README.md`. The next schema change is v16.

---

# Handoff: PlateLog, plan 4 on feature/templates (2026-12-13)

## Current state
- `main` = 1.6.2+31 (coach v2 and Flutter 3.50.3 merged).
- **Plan 4 (templates and programs) is done on `feature/templates`** (1.7.0+32, schema v15, pushed, **not merged**). Details are in `docs/plans/04-templates-and-programs.md` (progress log, as-built notes, open questions 4–5).
  - T1: edit and duplicate templates.
  - T2: save a workout as a template (Workout details, and the finish dialog).
  - T3: set counts per exercise, "2 of 3 sets", the coach's planned-sets point, and the group nudge starting the template. Template workouts also keep their unlogged exercises across a restart.
  - T4: drag to reorder, and the Rotation switch.
  - Checks: full suite 732 green, analyze 91 infos (89 earlier + 2 material_ui imports in new files), all five backtest reports byte-identical.
- **T5 device pass: on the a16 emulator** (owner's choice; on 13 Dec the phone wasn't reachable over adb). It covered the v14 → v15 upgrade in place and every changed screen in EN + IT. Two fixes came from it (the restart losing template exercises, and the Italian editor header). Screens are in `~/scratch/plan4/dev/`.
- **Not verified:** the real phone, dark theme, and a superset saved as a template on a device.
- **Emulator state:** debug 1.7.0+32 with the 10 Dec backup plus these test templates: Pull Revised (counts 3,2), Push, Upper, Push B, Push (copy). Rotation is on and the language is Italiano. It also has one extra completed workout from today ("Push", Chest Press 95 × 8, 95 × 7).
- **Next:** the owner decides on merging `feature/templates` into main, and on the phone pass. The other plans in `docs/plans/` are not started (`README.md` has the order; the next schema change is v16).
- The sections below are the coach v2 handoff, kept for its "Not verified", "Seen, not changed" and "Data" lists.

---

# Handoff: coach v2 (`feature/coach-v2`, off `main` 1.2.1+18) and N9 (`feature/coach-goals`, off `feature/coach-v2`)

Plan and milestone tracker: `docs/COACH_V2.md`. The rules as built are in `docs/COACH.md` § 10. The previous handoff (coach feedback, merged as 1.2.1+18) is in git history.

## Done
- **N0 (2026-12-10, 1.3.0+19):** Italian scaffold and the language setting (schema v11, `app_it.arb`, ARB parity test). Checked on the a16 emulator. Details are in the `docs/COACH_V2.md` progress log.
- **N1 (2026-12-10, 1.3.0+20):** the `nextSet` engine and the `--sets` backtest.
  - **Engine.** `lib/coach/next_set.dart` holds `NextSetConfig`, `FatigueModel` and `NextSetPlanner`. `ProgressionEngine.nextSet` is a thin entry that shares `analyze`'s load grid.
    - The new types live in `coach_models.dart`: `NextSetAdvice`, `SetReason` and `SetReasonCode` (its own enum, so the v1 UI switches don't change), plus `CoachSet.rpe`. `LoadGrid.including` is new.
  - **The backtest changed the A3 table in four ways.** These are now defaults; the table as first written is one config away.
    - Honest targets.
    - The prediction decides when to go lighter.
    - A failed set after a good one is an off set and holds the weight.
    - RPE is read against the lifter's own usual per set.
  - **Tests.** `test/coach/next_set_test.dart` has 55 tests:
    - 25 table cases, including the owner's 30 kg × 8 → 5 example;
    - 9 detail tests and 6 fatigue-model tests;
    - 4 properties × 3 configs on 600 seeded histories, plus a generation check per config.
  - **Backtest.** `tool/coach_backtest.dart --sets` lives in `tool/coach_backtest_sets.dart`; the backup loader moved to `tool/backtest_data.dart`.
    - Reports: `~/scratch/coach-v2/sets-tune.md` (12 Aug–11 Nov, 470 transitions) and `sets-holdout.md` (12 Nov–10 Dec, 64).
    - Against the v1 row: decision agreement 42% → 83% (unseen month 41% → 84%), exact weight 40% → 75% (38% → 83%), repeated missed targets 62 → 0 (5 → 0).
  - **Regression guard.** The session reports are byte-identical on all three backups. The baselines are `~/scratch/coach-feedback/base-{tune,holdout}.md` and the new `~/scratch/coach-v2/base-2026-12-10.md`.
  - **Checks.** `flutter analyze` shows only the 8 earlier infos, in untouched files. The full suite is green (537 tests).

- **N2 (2026-12-10, 1.3.0+21):** the live workout row.
  - From set 2 on, the row shows `nextSet` with a one-line reason, a rest chip (starts the timer without changing its remembered duration) and an RPE chip for the set just logged (only with RPE tracking on). The Why sheet opens on "Why this set" with the fatigue numbers. Rules and UI are in `docs/COACH.md` § 10 and § UX.
  - `CoachService.analyse` returns history + equipment with the report; `CoachProvider.nextSetFor` runs the engine on build. Rest seconds and the compound rule are in `lib/coach/rest.dart`.
  - 25 EN + IT strings. Tests: 14 new (8 live-row widget tests incl. the owner's 95 × 8 → 5 case and an Italian smoke test); full suite 551 green; `flutter analyze` only the 8 earlier infos. Session backtest reports byte-identical on all three baselines.
  - **Device pass on the real phone** (192.168.0.13, Android 16) with the owner's 10 Dec backup restored, EN and IT: screenshots in `~/scratch/coach-v2/n2/`. Two fixes came from it (RPE sheet re-opened the keyboard; icon of the "usual sets done" line).
- The N1 review defaults (COACH_V2 open questions 6–8) were taken as accepted when the owner asked for N2.
- **N3 (2026-12-11, 1.4.0+22):** the Coach tab, which replaced Weight in the bottom bar.
  - **Today hub:** a next-workout card with the picked template, each exercise's session target and Start / Continue workout, plus the lift board. The rules are in `docs/COACH.md` § 11, the pure code in `lib/coach/today_plan.dart`, the widgets in `lib/widgets/coach/{coach_tab,next_workout_card,lift_board}.dart`.
  - **Template matching:** a workout counts as a template's by name **or** by sharing at least half its exercises (min 2). The owner's workouts have no name.
  - **Body weight** is logged from a new **Log weight** button on Progress → Body Weight (or Home's quick actions, which the owner hides).
  - 23 EN + IT strings. Tests: 20 new; full suite 571 green; `flutter analyze` shows only the 8 earlier infos.
  - **Device pass on the a16 emulator** (owner's choice, phone unavailable), EN + IT, with the 10 Dec backup. Screenshots are in `~/scratch/coach-v2/n3/` (ui.py, shot.sh and find.sh are there too, pointed at emulator-5554).

- **N4 (2026-12-11, 1.4.0+23):** the weekly review card on the Coach tab.
  - **Contents:** workouts against the usual, new bests, stalled lifts, sets per muscle group against the usual (the 10–20 guideline is a hint), and up to 3 nudges with one action and "Hide until next week".
  - **Where it lives:** rules in `docs/COACH.md` § 12, pure code in `lib/coach/weekly_review.dart`, the card in `lib/widgets/coach/weekly_review_card.dart`, shared wiring in `coach_today.dart`.
  - **Group nudge:** repeats your last workout that trained the group, not the template editor of B2 (COACH_V2 open question 11).
  - **New dependency:** `shared_preferences` (the same constraint as feature/pro-unlock) for dismissals.
  - **Checks:** 19 new tests; full suite 590 green; analyze shows only the 8 earlier infos. Replaying your backup gives nudges on 17 of 72 days, mostly in break weeks.
  - **Emulator pass**, EN + IT: screenshots in `~/scratch/coach-v2/n4/`. Two fixes came from it: hiding a merged nudge now hides all its groups, and "Show all" is aligned.

- **N5 (2026-12-11, 1.4.0+24):** deload weeks across lifts.
  - **Rules:** recommend a week when 3 of the 6 main lifts (most trained in 56 days) are stalled; never during a week or within 28 days after one. During the week every suggestion is the v1 deload; afterwards stalled lifts restart a step lower, the others resume. Past weeks are detected from the history (3+ lifts light in a calendar week, ≥ 40% of those trained; ramps back after a break don't count). Details in `docs/COACH.md` § 13; code in `lib/coach/deload_week.dart`, `analyze(deloadWeeks:)`, `lib/widgets/coach/deload_planner.dart`.
  - **UI:** a banner on the Today hub (Start deload week / Not now); while a week runs, a calendar strip to the resume day and End deload week (confirm dialog). The workout row shows "Coach · deload". The weekly review stays quiet during the week.
  - **As built, against B3:** a started week is stored in SharedPreferences (per-device, kept 180 days), not derived; detection covers a restored backup (COACH_V2 open question 12). No schema change.
  - **Checks:** 23 new tests; full suite 613 green; analyze shows only the 8 earlier infos. Session backtest reports byte-identical on all three baselines.
  - **Emulator pass**, EN + IT: screenshots in `~/scratch/coach-v2/n5/`. One fix came from it: a lift ending its own deload mid-week showed its normal target.

- **N6 (2026-12-11, 1.4.0+25):** readiness check-in and coach reset.
  - **Check-in:** Settings → Workout → Ask how I feel before workouts (off by default). A workout opens with a card: sleep / soreness / energy, one tap each, Save or Skip; gone once a set is logged. Schema v12 `readiness` (one per workout, in backups, removed with its workout).
  - **Effect:** a low day (score ≤ −1) starts the session plan one step lighter with the reason under the target, unless the lifter's own low days have gone fine (calibrated from e1RM against their other days and that day's ratings, like § 8b). Never heavier, never on a deload; the next-session suggestion never changes. Rules in `docs/COACH.md` § 14, code in `lib/coach/readiness.dart` and `ProgressionEngine.withReadiness`.
  - **Reset what the coach learned:** per exercise from the Why sheet, all from Settings, each with a counted confirm. Deletes ratings only (COACH_V2 open question 13).
  - **Checks:** 37 new tests; full suite 650 green; analyze shows only the 8 earlier infos; session backtest reports byte-identical on all three baselines.
  - **Emulator pass**, EN + IT, upgraded in place from +24 (v11 → v12 kept the data): screenshots in `~/scratch/coach-v2/n6/`. Lat Machine 100 → 95 kg × 7 after "slept badly"; set 2 re-planned from 95; good day and Skip leave 100 × 7. One fix: the card's left edge now lines up with the exercise cards.

## Not verified
- N7 on the real phone (emulator only). A scheduled reminder firing (channels and text checked, no reminder waited for).
- N6 on the real phone (emulator only; the phone was on the network but wireless debugging was off). The "your low days usually go fine" line on a device (needs 3+ low check-ins on completed workouts; widget and unit tests only). The confirmed reset itself on a device (dialogs were cancelled to keep the owner's 29 ratings; widget and repository tests cover it).
- N5 on the real phone (emulator only; the phone wasn't reachable over adb). The "Start deload week" recommendation banner on a device: the owner's data has fewer than 3 main lifts stalled, so only widget tests cover it (the running week was started through SharedPreferences on the emulator). The "Deload week done. Back to …" reason after a week ends (unit tests only).
- N4 on the real phone (emulator only). The "sessions behind" nudge, a new-best line and the no-history state on a device (widget tests only: today's data shows a group nudge instead).
- N3 on the real phone (emulator only). Dark theme of the Coach tab (emulator ran light).
- The Coach tab's "no templates" and loading states on a device (widget tests only).
- Light theme on the device (checked dark only).
- A plate-loaded or lb exercise on the device (covered by unit tests only).

## Seen, not changed
- N7: default categories are translated (Push → Spinta, Pull → Tirata, Legs → Gambe…). Italian gyms often say "Push/Pull/Legs" as is; one map entry each in `lib/l10n/data_labels.dart` if the owner prefers the English. Exercise names stay as stored.
- N7: the Categories screen shows a default category translated, but its edit dialog shows the stored name ("Push"), since that is what gets saved.
- N7: Android shows the widget's picker label and placeholder in the system language (`values-it`), while the widget image follows the app's language setting.
- N7: the Progress date-range chip reads "Tutto" (5 characters; the English ones are kept to 4).
- N6: while the check-in card is open it pushes the first exercise's set form below the fold; it closes on Save or Skip.
- N4: Home's ring says "1 of 4 workouts" (the weekly goal) while the review says "usually 3" (the lifter's own average): different numbers on purpose.
- N3: the owner has one template, so the next-workout card always picks Pull Revised (COACH_V2 open question 9).
- N3: in this emulator data, "Back from a break" shows on lifts not trained for a few weeks (Lat Pulley, Abduction). That is the v1 `welcomeBack` rule, unchanged.
- A disabled rest chip (while a rest runs) is a dark, low-contrast pill: it is Material's disabled chip style.
- Settings → About shows "App Version 1.0.0": it's hard-coded, not read from pubspec.
- The Theme picker's selected "System" wraps to two lines (check icon plus label). It predates this branch.
- The workout screen's Rest Timer button sits over the third rating chip until you scroll.
- "Annotato: Troppo difficile." / "Noted: Too hard.": the rating label keeps its capital after the colon.
- Backtest: the advice that misses most is "stay" when the lifter went lighter anyway (47 of 470 on the tuning window). It is listed in the reports' Disagreements.

## Data
- The owner's latest backup is at `~/scratch/coach-v2/backup-2026-12-10.json` (personal data, never in the repo).
- The debug phone (192.168.0.13) holds that backup restored, debug 1.3.0+21, language Italiano, and an unfinished test workout (Chest Press 95 × 5 @10, 92.5 × 6 @9.5). Discard it before using the phone's data for anything.
- The a16 emulator holds the 10 Dec backup with debug 1.4.0+25 (N6 build, schema v12), app language System (English), coach on, **Ask how I feel before workouts on**, and no workout in progress (the N6 test workouts were cancelled, which removed their check-ins). The Chest/Triceps/Shoulders nudge is hidden for the week of 7 Dec; to see it again, remove `flutter.coach_review_dismissed` from `shared_prefs/FlutterSharedPreferences.xml` (the file also holds `coach_deload_weeks`).

- The emulator's `coach_deload_weeks` holds a test week started and ended on 11 Dec (`2026-12-11|2026-12-11`): it blocks a new recommendation for 28 days. Remove the key (or the whole prefs file) to test the banner again.

## N9 (2026-12-12, 1.6.0+28/+29): done, on `feature/coach-goals`
- Training goal (Settings → Workout → Training goal: Balanced, Strength, Size, Maintain; schema v13 `user_profiles.coachGoal`) and training blocks (Coach tab → Training block: 4–6 weeks ending in a deload week). Rules in `docs/COACH.md` § 15, log and open questions 14–16 in `docs/COACH_V2.md`.
- Balanced is the default config exactly: session backtest reports byte-identical on all three baselines.
- Full suite 689 green; analyze only the 8 earlier infos.
- **Real-phone pass** (192.168.0.13, IT + EN), upgraded in place from 1.3.0+21: screenshots in `~/scratch/coach-v2/n9/` (ui.py and shot.sh there point at port 38103). The phone now has debug 1.6.0+29 (schema v14), the five both-sides lifts flagged, goal Balanced, no block, no SharedPreferences, language Italiano, and still the old unfinished test workout from N2.
- **1.6.0+29, after the owner's review:** Low Row, Lat Pulley (Single Arm), Bayesian Curls, Hammer Curls and Bicep Curls (inclined seat) are logged as the total of both arms (16 = 8 a side). New exercise switch "Reps count both sides" (schema v14 `exercises.repsBothSides`); goals now set their ranges per side. On the test phone all five are flagged (through the form) and Low Row under Strength reads "97,5 kg × 8–12 … 4–6 per lato"; goal back to Balanced. **On your own phone, flag the same five in Exercises → ⋮ → Modifica.**
- Not verified on a device: a block's deload week reached by the calendar (simulated by editing prefs on the debug build), the block card after a block has fully ended (widget test only), a workout logged under a goal.

## N8 (2026-12-12, 1.5.0+27): done
- Italian Play listing in `~/platelog-store/` (`*-it.txt`), zip rebuilt; CLAUDE.md updated for the bilingual app. No code changes.
- Not done (C5 says only if asked): Italian screenshots, an Italian privacy policy page.

## N7 (2026-12-11–12, 1.5.0+26): done
- Italian across every screen, dialog, sheet, notification, the home-screen widget and the PDF. 620 new EN + IT strings. Details in the `docs/COACH_V2.md` progress log.
- New helpers in `lib/l10n/`: `app_locale.dart` (context-free locale, decimal separator, `changes` notifier), `l10n_format.dart` (intl dates), `enum_labels.dart` (model enums), `data_labels.dart` (stored default muscle groups and categories).
- Tests: Italian smoke test on a 360 dp phone (found and fixed 2 overflows), lookup, milestone and widget-canvas tests; full suite 660 green; analyze only the 8 earlier infos.
- Emulator pass in Italian (screens in `~/scratch/coach-v2/n7/dev/`); fixes: set-table headers, theme picker wrap, RPE decimal comma.
- Retrofit tooling (one-off, not in the repo): `~/scratch/coach-v2/n7/` (`l10n.py`, `_k.py`, `addimport.py`, `testdelegates.py`, one spec per screen). Note that `l10n.py list` skips single lowercase words (it treats them as identifiers): grep for those separately.

## Next
- N9 is on `feature/coach-goals` (pushed), branched from `feature/coach-v2`. Merge order: `feature/coach-v2` into `main`, then `feature/coach-goals` (a fast-forward on top of it).
- Coach v2 is complete (N0–N8, 1.5.0+27). Next decisions for the owner: merge `feature/coach-v2` into `main`, a release AAB (only when asked), and whether to keep "Push/Pull/Legs" in English.
- Then `feature/pro-unlock` still needs a rebase onto main before it can merge.
