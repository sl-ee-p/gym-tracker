# Handoff: coach v2 (`feature/coach-v2`, off `main` 1.2.1+18)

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

## Not verified
- Light theme on the device (checked dark only).
- A plate-loaded or lb exercise on the device (covered by unit tests only).

## Seen, not changed
- The RPE picker sheet ("Effort (RPE)", its hint, "Clear") and the set form ("Add Set", "Weight", "Reps", "RPE", "Warm-up", "Notes") stay English in Italian: older screens wait for N7.
- A disabled rest chip (while a rest runs) is a dark, low-contrast pill: it is Material's disabled chip style.
- Settings → About shows "App Version 1.0.0": it's hard-coded, not read from pubspec.
- The Theme picker's selected "System" wraps to two lines (check icon plus label). It predates this branch.
- The workout screen's Rest Timer button sits over the third rating chip until you scroll.
- "Annotato: Troppo difficile." / "Noted: Too hard.": the rating label keeps its capital after the colon.
- Backtest: the advice that misses most is "stay" when the lifter went lighter anyway (47 of 470 on the tuning window). It is listed in the reports' Disagreements.

## Data
- The owner's latest backup is at `~/scratch/coach-v2/backup-2026-12-10.json` (personal data, never in the repo).
- The debug phone (192.168.0.13) holds that backup restored, debug 1.3.0+21, language Italiano, and an unfinished test workout (Chest Press 95 × 5 @10, 92.5 × 6 @9.5). Discard it before using the phone's data for anything.
- The a16 emulator still holds the backup with debug 1.3.0+19.

## Next
- **N3** (effort **medium**): Coach tab shell (nav change), Today hub, lift board. See `docs/COACH_V2.md`.
