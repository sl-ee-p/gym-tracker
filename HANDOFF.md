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

## Waiting on the owner
- **Review of the N1 backtest:** `docs/COACH_V2.md` open questions 6–8.
  - Keep the four tuned changes?
  - Leave the next-session signals out? On these logs they would fire on routine back-off sets.
  - "Planned sets done" without a back-off offer?

## Not verified
- **On a device.** N1 changes no screen (nothing in the app calls `nextSet` yet), and the phone wasn't reachable over adb (no wireless-debugging port open on 192.168.0.20). No debug APK was built for N1; N2 needs a device pass anyway.

## Seen, not changed
- Settings → About shows "App Version 1.0.0": it's hard-coded, not read from pubspec.
- The Theme picker's selected "System" wraps to two lines (check icon plus label). It predates this branch.
- The workout screen's Rest Timer button sits over the third rating chip until you scroll.
- "Annotato: Troppo difficile." / "Noted: Too hard.": the rating label keeps its capital after the colon.
- Backtest: the advice that misses most is "stay" when the lifter went lighter anyway (47 of 470 on the tuning window). It is listed in the reports' Disagreements.

## Data
- The owner's latest backup is at `~/scratch/coach-v2/backup-2026-12-10.json` (personal data, never in the repo).
- The a16 emulator holds that backup restored, debug 1.3.0+19, language System.

## Next
- **N2** (effort **medium**), after the review:
  - the live suggestion row in the workout screen (it shows `NextSetAdvice` after each working set, Use still the only way to fill the form);
  - the RPE chip;
  - the suggested rest (`NextSetRest` → seconds, compound vs isolation);
  - the Why sheet showing the fatigue numbers;
  - EN and IT strings for every `SetReasonCode`;
  - a device pass on the phone.
