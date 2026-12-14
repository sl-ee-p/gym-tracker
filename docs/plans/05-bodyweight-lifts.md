# Plan 5: bodyweight and assisted lifts

**Goal:** the coach handles pull-ups, dips, push-ups and similar lifts. That covers bodyweight only, bodyweight plus a belt, and machine-assisted. Charts and records stop treating 0.1 kg as a weight.

**Version:** 1.10.0. **Schema:** v17 (`exercises.loadType`). **Recommended effort:** xhigh for B2 (engine maths and backtests), high for the others.

## What happens today (checked 2026-12-13)
- **The owner logs bodyweight pull-ups as 0.1 kg.** The engine (`progression_engine.dart`, "placeholder weights" rule, `minRealWeightKg`) marks them `unsupported`. They are left off the lift board and get no session target, no `nextSet` and no weekly-review credit beyond the set count.
- **Every other place reads 0.1 kg as a real weight:** records (`personal_records.dart`), Progress charts (a flat line at 0.1), volume (≈ 0), the PDF and the CSV.
- **Body weight is logged** (Progress → Body Weight, `weight_entries`), so we know the lifter's weight on most days.
- **Exercise flags:** `isWeightBased`, `isRepsBased`, `isTimeBased`, `usesPlateCalculator`, `barWeightKg`, `repsBothSides`. Nothing says what "weight" means for a bodyweight lift.

## B1: load type (high, schema v17)
- **The column:** `exercises.loadType TEXT NOT NULL DEFAULT 'external'`, one of:
  - `external`, today's meaning;
  - `bodyweight`: the weight field is **added** load, 0 = none, and a belt adds to it;
  - `assisted`: the weight field is the **assistance**, and more is easier.
- **Migration v17:** add the column. **Don't** reinterpret data. The 0.1 kg sets stay as they are, so a downgrade still makes sense.
- **The exercise form** gets a three-way selector with one help line each. For `bodyweight`, the set form says "Added weight (kg)" and accepts 0. For `assisted`, it says "Assistance (kg)".
- **One-time suggestion:** an exercise whose working sets are all < 1 kg shows a banner on its details page: "Looks like a bodyweight lift. Mark it?" → it sets `bodyweight` and offers to **rewrite its 0.1 kg sets to 0**. That rewrite is the owner's explicit choice, in one transaction, and is part of the plan 2 snapshot if plan 2 is done.
- **Backups:** `loadType` travels. Old backups restore as `external`.
- **Tests:** the frozen v16 → v17 migration, an old backup, the form, the banner, the rewrite.

## B2: the coach for bodyweight lifts (xhigh)
- **Effective load:** `bodyweight` = `bw + added`, `assisted` = `bw − assistance`. `bw` is the body-weight entry nearest the session date (within 14 days; otherwise the latest; otherwise a profile weight, otherwise no effective load).
- **The e1RM** is computed on the effective load, so the 4-week change on the lift board and the stall detection both work. Records stay on the **logged** numbers (reps at an added weight), so losing body weight never creates fake records.
- **Progression, as a pure Dart table in `docs/COACH.md` § 16:**
  - **No added load and a reps-only ladder:** double progression on reps. Hit the top of the range on all working sets, then the next step is "add 2.5 kg" (if the lifter has used added load before) or "aim for +1 rep" up to a cap (default 15). After that, suggest added load.
  - **Added load:** the same as external lifts, on the added weight's grid (2.5 kg default, `LoadGrid`).
  - **Assisted:** progress means **less** assistance. The grid runs the other way. Never suggest a negative assistance: at 0, the lift becomes `bodyweight`, and the coach says so.
- **`nextSet`** works on effective load for the fatigue model, and prints the advice in the logged unit ("+0 kg, aim for 9", "assistance 25 kg").
- **Guards:**
  - `external` lifts must be byte-identical in all three session baselines and both `--sets` reports. The owner's pull-ups are the only change.
  - A new report, `--bodyweight`, replays the owner's pull-ups with their logged body weight (`~/scratch/plan5/`, personal data).
- **Tests:** the table, property tests (never a negative assistance, never heavier after a missed target, monotone in reps), a body-weight lookup with gaps, and lb users.

## B3: charts, records, volume (medium)
- **Progress → Exercise:** for `bodyweight`, the default metric is reps (or e1RM on effective load), never "max weight 0.1 kg". For `assisted`, the weight chart inverts its axis label ("less assistance is better").
- **Volume** uses effective load when a body weight is known, otherwise it counts sets only, and the analytics say "bodyweight lifts count by sets".
- **Rep maxes:** "Added weight for at least N reps". For `assisted`, "Least assistance".
- **PDF and CSV:** a `loadType` column in the CSV, and the PDF writes "BW + 10 kg" or "BW − 25 kg".
- **Tests:** analytics with a mix of lift types, and the PDF text.

## B4: wrap-up (low)
- `docs/COACH.md` § 16, CLAUDE.md, 1.10.0+N, HANDOFF.
- **Device pass** with the owner's data: mark Pull-ups as bodyweight, rewrite 0.1 → 0, the lift board row, a session target, a mid-workout `nextSet`, the charts, and an assisted dip created by hand.

## Progress log (branch `feature/bodyweight`, off `feature/history`)
- **B1 (done):** `exercises.loadType` (v17, `LoadType` in `lib/models/exercise.dart`), nothing reinterpreted by the migration. The exercise form's "What the weight means" selector (Load / Bodyweight / Assisted, a help line each, shown for weight-based exercises); the set form and Edit set say "Added weight" / "Assistance" and accept 0 for those.
  - "Looks like a bodyweight lift" on Exercise details (`lib/widgets/bodyweight_hint_card.dart`) when every working set is under 1 kg: **Mark as bodyweight** → Keep weights, or Set them to 0 kg (a database snapshot first, one transaction, records recomputed). "Not now" hides it for good (prefs `bodyweight_hint_dismissed`, per device, not in backups).
  - Backups carry `loadType`; older ones restore as external. The synthetic fixture carries it; its reports didn't move.
- **B2 (done):** `lib/coach/body_load.dart`, rules in `docs/COACH.md` § 16. The engine is unchanged and runs on effective load; one body weight per plan (not per session, see § 16 for why, a departure from this plan's text). No body weight: the lift stays unsupported and the card says to log one.
  - `tool/coach_backtest.dart --bodyweight`: on the owner's 10 Dec backup, Pull-ups (11 sessions): weight always matched, rep target hit 82%, within one rep 100%. Report in `~/scratch/plan5/bodyweight.md`.
  - Guard: the five real-data reports and both synthetic ones byte-identical.
- **B3 (done):** Progress → Exercise opens a bodyweight lift on Reps; its stat card is "Most added" / "Least assistance" written "BW + 5 kg" / "BW − 25 kg"; e1RM and volume use that day's body weight ± the logged weight (no body weight: no e1RM, volume "—"). Rep maxes read "most added" / "least assistance". The record rule runs on the negated weight for assisted lifts, and records are redone when a lift moves in or out of assisted.
  - Analytics volume counts bodyweight and assisted lifts by sets (their logged number isn't the load; an assisted one was adding its assistance as volume), and the volume-by-group card says so when the library has such lifts. External lifts read exactly as before.
  - The CSV gets a last `loadType` column; the PDF and the analytics records list write "BW + 10 kg" / "BW - 25 kg".
  - Not done: per-session effective volume in the analytics (it would need the body weight per date in SQL).

## Open questions (defaults applied)
1. Rewrite the 0.1 kg sets to 0, or leave them and read < 1 kg as 0 for `bodyweight`? Default: offer the rewrite, and also read < 1 kg as 0, so it works if the owner declines.
2. Is the rep cap before suggesting added load 15 for everyone? Default: 15, and 12 under the Strength goal (`CoachConfig.forGoal`).
3. Count bodyweight lifts in the cross-lift deload (N5's six main lifts)? Default: yes, once they have an effective load.
