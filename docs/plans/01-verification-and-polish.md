# Plan 1: verification debt and polish

**Goal:** check everything built in N3–N9 and the Flutter 3.50 upgrade on the real phone with the owner's current data, then fix the small issues listed under "Seen, not changed" in `HANDOFF.md`. No new features and no schema change.

**Version:** 1.6.3 (build numbers continue from +31).

## Why
- N3, N4, N5, N6 and N7 were checked on the a16 emulator only, because the phone was locked or had wireless debugging off. N9 and N2 got a real-phone pass. The Flutter 3.50 build has run on the emulator only.
- Several items are covered only by widget tests: the deload recommendation banner, "your low days usually go fine", a block's deload week reached by the calendar, the "sessions behind" nudge, the Coach tab's empty and loading states, dark theme on the Coach tab, a plate-loaded or lb exercise.
- The debug phone still holds an unfinished test workout from N2 (Chest Press 95 × 5 @10, 92.5 × 6 @9.5) on 1.6.0+29.

## V1: real-phone regression pass (medium)
**Setup**
1. Ask the owner to unlock the phone and turn wireless debugging on. Find the port with `nmap -p 30000-49999 192.168.0.13` (the IP moves, see the old-phone memory) and `adb connect`.
2. Ask for a fresh backup from the owner's own phone (the last one is from 10 Dec). Save it as `~/scratch/plan1/backup-<date>.json`, never in the repo.
3. On the debug phone, discard the N2 test workout, build a fresh debug APK from `main` (1.6.2+31), and install it over +29 so the v14 → v14 path keeps the data. Then restore the new backup.
4. Copy the helpers `ui.py`, `shot.sh` and `find.sh` from `~/scratch/coach-v2/n9/` to `~/scratch/plan1/` and point them at the phone's port.

**Checklist** (screenshot each item, EN unless noted; do the starred items in IT too)
- Home: ring, heatmap card, the order from Customise home.
- Coach tab* (N3): next-workout card, lift board, a row → Exercise details, Start workout → the workout row's target.
- Weekly review* (N4): the card, Show all, Hide until next week (then clear `flutter.coach_review_dismissed`).
- Deload (N5): seed `coach_deload_weeks` with a week running today through `adb shell run-as`. Check the strip, the "Coach · deload" target and End deload week. Then seed a week that ended yesterday and check for "Deload week done. Back to …".
- Readiness* (N6): switch the check-in on, run a bad-sleep day, look at the Why sheet, then cancel the workout.
- Italian sweep (N7): every tab and Progress sub-tab, the rest notification and its buttons, the home-screen widget **placed on a real home screen** (never checked so far), and the PDF.
- Goals and blocks (N9): a block with its deload week reached. Advance it with a prefs edit, as in N9.
- 3.50 specifics: the reminder notification really fires. Set a weekly reminder 2 minutes ahead and leave the phone locked.
- Dark theme on the Coach tab. Light theme on one workout.
- An lb exercise and a plate-loaded exercise: open the plate calculator from the set form.

**Output:** `~/scratch/plan1/v1/` (screens + `NOTES.md`). Every bug found goes into V2 or into its own commit. The HANDOFF "Not verified" list shrinks to what is still left.

## V2: fixes from the "Seen, not changed" list (medium)
Each item is small. One commit per item, each with a widget test where it can have one.
1. **The check-in card hides the first exercise's set form** (N6). Collapse the card into a one-line chip ("How do you feel? · Answer") once the screen scrolls, or put it under the first exercise card. Default: under the first exercise card, so the form stays above the fold. Test: on a 360 × 640 surface, the first set form's top is visible.
2. **The Rest Timer button covers the third rating chip** (`workout_screen.dart`). Add bottom padding equal to the FAB's height plus its margin to the list, so the last row can scroll clear. Test: hit-test the third chip after scrolling to the end.
3. **"Noted: Too hard."** The label keeps its capital after the colon. Use a lower-case variant of the rating labels for inline use (`coachRatingInline*`), or reword the sentence to "Noted ({rating})". Default: new inline keys in EN + IT.
4. **Disabled rest chip has low contrast.** Give it the theme's `onSurface` at 38% on `surfaceContainerHighest`, and keep the label readable. Check the contrast ratio in a widget test with the theme colours (≥ 3:1).
5. **The Categories edit dialog shows the stored English name** of a default category ("Push") while the list shows it translated. Show the translated name as the dialog's hint and keep the stored text in the field. Or, when the user saves without changing anything, keep the stored name. Default: the field starts with the stored name, the hint names it as "Default: Spinta", and saving without changes writes nothing.
6. **The Progress chip "Tutto"** is 5 characters where the English ones are 4. Measure it on a 360 dp phone. If it fits, close the item as fine. Otherwise use "Sempre".
7. **Restore errors are English in Italian.** `DatabaseHelper.validateBackup` throws `FormatException`s with English text ("This is not a PlateLog backup…", "…made by a newer version of the app…"). `settings_screen.dart` `_restoreFromBackup` shows `e.message` as it is. N7 missed these because they live in a service with no context. Fix: throw a typed `BackupValidationError` (enum code + the schema numbers) and map it to new ARB strings in the screen. Test: an Italian widget test restores a file with `schemaVersion` 99 and finds the Italian text.
8. **Home ring vs review numbers** (goal 4 vs usual 3): different on purpose. Add one hint line under the review's number ("your usual, not your goal"). Default: do nothing unless the owner finds it confusing (ask in the wrap-up).

## V3: wrap-up (low)
- 1.6.3+32, `HANDOFF.md` rewritten for the post-coach state (the current one still describes the coach-v2 branches as unmerged), the CLAUDE.md "No CI is configured" line fixed (CI exists: `.github/workflows/ci.yml`), commit, push, CI green.
- The phone is left on 1.6.3 debug with the owner's restored data and no running workout.

## Open questions (defaults applied)
1. Use the emulator if the phone can't be reached? Default: **no**, wait and ask. This plan exists only for the phone.
2. Restore the owner's newest backup on the debug phone (overwrites the 10 Dec data there)? Default: yes. The old data stays in `~/scratch/coach-v2/backup-2026-12-10.json`.

## Progress log
Built on `fix/polish`, stacked on `feature/bodyweight` (data-safety → history → bodyweight → polish), so the version continues from 1.10.0+37 and not from the 1.6.3+32 planned above.

- **V2.7 (done):** restore errors in the app's language. `BackupValidationError` (a `FormatException` with a code) is mapped by `lib/l10n/backup_errors.dart`.
- **V2.3 (done):** "Noted: too hard" uses the inline (lower-case) rating keys, in EN and IT.
- **V2.5, V2.6 (already right, now tested):** the Categories dialog (`test/widgets/categories_edit_test.dart`), and "Tutto", which fits at 360 dp, also at 1.3× text (`test/l10n/progress_range_chip_test.dart`).
- **V2.1 + V2.2 (done):** the readiness check-in sits under the first exercise card, so that card's set form stays above the fold on 360 × 640. The list's bottom padding (96) clears the Rest Timer button. `test/widgets/workout_layout_test.dart` fails on the old layout.
- **V2.4 (done):** while resting, the disabled rest chip is filled (`surfaceContainerHighest`) with an `onSurfaceVariant` label and icon. The default 38% `onSurface` label was about 2.3:1. Contrast test ≥ 3:1 in light and dark.
- **V2.8 (open):** the home ring vs the review's usual. Left as it is until the owner says it confuses them.
- **V3 (1.10.1+38):** analyze 0 issues, full suite green (854), and the five real-data coach reports byte-identical. A full-suite flake was fixed: "Clear all data reloads every provider" now waits for the "cleared" SnackBar. The CLAUDE.md CI line was already fixed by plan 7.
- **V1 (not done):** the phone at 192.168.0.4 had adb ports open, but every one reported "offline". It needs Wireless debugging → Pair device and a new code. The phone pass for plans 2, 3 and 5 waits for the same pairing.
