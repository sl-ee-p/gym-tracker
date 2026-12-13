# Plan 4: templates and programs

**Goal:** templates become what the owner actually trains from. You can edit one, save a workout as one, give each exercise a set count, and run them in a rotation. The coach can then pick the right day and know when the planned sets are done.

**Version:** 1.9.0. **Schema:** v16 (`workout_templates.setCounts`, `workout_templates.sortOrder`).

## What happens today (checked 2026-12-13)
- **Templates** can only be created (`TemplateEditorScreen` has no "existing template" input) or deleted (`templates_screen.dart`). To change one you delete it and build it again.
- **Storage:** a template stores `exerciseIds` and `exerciseGroupIds` as comma-separated text. It has **no set count** and no order of its own (it sorts by `createdDate`).
- **The owner has one template** (Pull Revised) and repeats past workouts for the other days. So:
  - the next-workout card always picks Pull Revised, even the day after a pull session (open question 9);
  - the weekly review's group nudge repeats a workout instead of editing a template (open question 11);
  - "planned sets done" can't be known, so the coach always offers an optional extra set (open question 8).

## T1: edit templates (medium)
- `TemplateEditorScreen({WorkoutTemplate? initial})`: it pre-fills the name, category, notes, exercises and groups, and saves with an `update`. Tapping a template card opens it (Start stays a button). Add a "Duplicate" item in the card's menu.
- **Tests:** the edit round trip, groups are kept, and Italian labels.

## T2: save a workout as a template (medium)
- In Workout Details (plan 3's ⋮ menu, or an action button if plan 3 isn't done yet) and in the Finish dialog: "Save as template". It takes the exercises in workout order, their superset groups, and **the number of working sets done per exercise** as the set counts (T3). The name comes from plan 3's derived name, or "Template 2".
- **Device (the owner's real need):** save their push and legs days from history.

## T3: set counts per exercise (high, schema v16)
- **v16:** `workout_templates.setCounts TEXT` (a list parallel to `exerciseIds`, empty means not set) and `sortOrder INTEGER`. Add a new `_upgradeToV16`, a frozen test, and an old-backup restore test.
- **Editor:** a "3 sets" stepper per exercise (1–10, blank = not set).
- **Workout screen:** a workout started from a template shows "Set 2 of 3" on each exercise card.
- **Coach (the reason for the schema):**
  - `NextSetPlanner` gets an optional `plannedSets`. When today's working sets reach it, the advice becomes "Planned sets done" with no extra-set offer. Without it, nothing changes (open question 8 keeps its current answer).
  - The `--sets` backtest gets `plannedSets` from nothing, so its reports stay byte-identical. Add a unit test case for the new branch, plus one backtest run where every workout of Pull Revised gets the owner's usual count, to see what changes.
- **Weekly review (open question 11):** the group nudge can now offer "Add Incline Press to Push" (append to that template, with a set count of 3) when the lifter's last workout for that group came from a template. Otherwise it keeps "Repeat".

## T4: rotation (medium)
- **Templates screen:** drag to reorder (`sortOrder`). A "Rotation" switch on the screen header.
- **Next-workout pick** (`lib/coach/today_plan.dart`):
  - With rotation on, it picks the template after the last one done, by `sortOrder`, wrapping around.
  - With it off, today's rule (least recently done) stays.
  - A workout counts as a template's by the N3 rule.
- **Tests:** the rotation pick with gaps, a template done out of order, and a deleted template in the middle.

## T5: wrap-up (low)
- `docs/COACH.md` § 11 and § 10 (planned sets), the COACH_V2 open questions 8, 9 and 11 marked as answered by this plan, 1.9.0+N, HANDOFF.
- **Device pass** with the owner's data: save Push and Legs from history, set counts, turn rotation on, the Coach tab's pick the next day (move the date with the debug clock override if the Coach tab has one, otherwise check over 2 days), "Set 3 of 3 → Planned sets done", edit a template, the nudge "Add … to Push".

## Open questions (defaults applied)
1. Should set counts also allow a rep target per exercise ("3 × 8–12")? Default: **no**. The coach already owns the rep range per lift, and a second source would contradict it.
2. Turn rotation on by default for users with 2+ templates? Default: **off**. The owner switches it on.
3. A template with plan 6 in place: should editing an existing template above the free limit be allowed? Default: yes, which matches `pro_feature.dart` (only creation is limited).
