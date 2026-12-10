# Handoff: coach v2 (`feature/coach-v2`, off `main` 1.2.1+18)

Plan and milestone tracker: `docs/COACH_V2.md`. The previous handoff (coach feedback, merged as 1.2.1+18) is in git history.

## Done
- **N0 (2026-12-10, 1.3.0+19):** Italian scaffold and language setting.
  - `lib/l10n/app_it.arb` translates all 76 existing strings. There are 4 new strings for the language picker.
  - Settings → Appearance → Language offers System / English / Italiano. It is stored in `user_profiles.languageCode` (schema v11, null = system) and switches the app live via `MaterialApp.locale`.
  - Readiness moved to schema **v12**, since v11 is now its own migration.
  - `test/l10n/arb_parity_test.dart` checks keys, placeholders, descriptions and Italian plurals.
  - `flutter analyze`: only the 8 earlier infos, in untouched files. Full suite green.
  - Checked on the a16 emulator (the owner chose the emulator for now; the phone wasn't connected), with a fresh x86_64 debug APK:
    - the existing v10 debug install upgraded to v11 with its data intact;
    - restored the owner's 2026-12-10 backup (v10: 86 workouts, 1450 sets, 29 ratings), all rows present;
    - in Italian: coach card, Why sheet (singular plural form), workout row, rating and "Cambia";
    - a throwaway workout was cancelled, so the counts are back to the backup's;
    - switched back to System → English, live.
  - Screenshots: `build-logs/n0-*.png` (gitignored).

## Not verified
- On the real phone: not connected, so the emulator was used at the owner's request.
- Old screens are still English (planned for N7). Only coach strings and the language picker are Italian.

## Seen, not changed
- Settings → About shows "App Version 1.0.0": it's hard-coded, not read from pubspec.
- The Theme picker's selected "System" wraps to two lines (check icon plus label). It predates this branch. The Language picker avoids this with `showSelectedIcon: false`.
- The workout screen's Rest Timer button sits over the third rating chip until you scroll. The tap target is reachable after scrolling.
- "Annotato: Troppo difficile." / "Noted: Too hard.": the rating label keeps its capital after the colon (lowercase is more natural in Italian).

## Data
- The owner's latest backup is at `~/scratch/coach-v2/backup-2026-12-10.json` (personal data, never in the repo). Use it for the N1 `--sets` backtest.
- The a16 emulator holds that backup restored, debug 1.3.0+19, language System.

## Next
- **N1** (effort **xhigh**): the `nextSet` engine, the fatigue model, the A3 table, property tests and the `--sets` backtest. Then pause for the owner to review the backtest.
