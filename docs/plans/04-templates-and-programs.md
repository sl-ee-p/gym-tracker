# Plan 4: templates and programs

**Goal:** templates become what the owner actually trains from. You can edit one, save a workout as one, give each exercise a set count, and run them in a rotation. The coach can then pick the right day and know when the planned sets are done.

**Version:** 1.7.0+32 (done first, so earlier than planned). **Schema:** v15 (`workout_templates.setCounts`, `workout_templates.sortOrder`, `workout_sessions.templateId`, `user_profiles.templateRotation`).

**Status (2026-12-13):** T1–T5 done on branch `feature/templates` (not merged). The device pass ran on the a16 emulator by the owner's choice; the real phone is still to do.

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

## Progress log
- **T1 (2026-12-13):** tapping a template opens the editor filled in; the card's menu has Edit, Duplicate ("Push (copy)") and Delete. `WorkoutTemplate.edited` (clears category and notes), `WorkoutProvider.updateTemplate` / `duplicateTemplate`.
- **T2:** Workout details has a Save as template action (bookmark icon), and the finish dialog an "Also save as a template" box. `templateDraftFromWorkout` (`lib/utils/template_from_workout.dart`) takes the exercises in first-logged order with supersets kept together, leaves out deleted exercises, and counts the working sets. The name is suggested from the workout's name, or else its main category, shown translated.
- **T3:** schema v15. Set counts per exercise (stepper in the editor, 1–10, + starts at 3, − below 1 clears). A workout remembers its template (`workout_sessions.templateId`), so the cards read "2 of 3 sets", also after a restart, and an edit to the template mid-workout shows at once.
  - **As built, against the plan:** the coach uses the template's count *instead of* the lifter's usual for the "planned sets done" point, and keeps offering the optional extra set after it. The plan said "no extra-set offer". Keeping it means logging a bonus set still gets a target, and the advice can never contradict itself. See open question 4.
  - **The plan's "one backtest run with set counts"** was replaced by an argument plus tests: the count only feeds `plannedSetsDone` and `plannedSets`, never the weight or the reps (`next_set_test.dart` checks that the advice is the same with and without it). The five reports are byte-identical.
  - **The group nudge (open question 11):** when the workout to repeat was started from a template that still exists, the nudge starts the template. "Append an exercise to a template" was not built: the nudge names a muscle group, not an exercise, so it would have to guess which exercise. See open question 5.
  - The test found a bug on the way: merging two groups into one nudge dropped the template id.
- **T4:** drag to reorder (long-press). New templates go first while the list is newest-first, and last once it has an order. The Rotation switch is stored in `user_profiles.templateRotation` (in the unreleased v15, so it travels in backups, like the goal). Rotation picks the template after the one done last, in list order.
- **Checks:** analyze shows the 89 earlier infos plus 2 (the material_ui import deprecation in the two new files, which plan 7 Q1 sweeps). Full suite 732 green (697 before). All five backtest reports (`base-{tune,holdout}`, `base-2026-12-10`, `sets-{tune,holdout}`) byte-identical after T3.
- **T5 (2026-12-13), device pass on the a16 emulator** (the owner's choice; the phone wasn't reachable over adb). Screens are in `~/scratch/plan4/dev/`.
  - **Upgrade in place:** a debug 1.6.2+31 build from `main` with the 10 Dec backup restored (86 workouts, schema v14), then 1.7.0+32 installed over it. `user_version` is 15, the new columns are there, and the data is kept.
  - **EN:**
    - set counts on Pull Revised;
    - Save as template from the 30 Nov workout (suggested "Push", counts 2,3,3,4,3,2) and from the 28 Nov one (a mixed day, suggested "Push" by sets, renamed "Upper");
    - drag to reorder (Pull Revised, Push, Upper) and Rotation on: the Coach tab picks Push, after the 9 Dec pull day;
    - a Push workout: "0 of 2 sets", then "2 of 2 sets", "set 3 (optional)" and the Why lines "That makes the 2 sets your template plans…" and "Your template plans 2 working sets…";
    - force-stop and relaunch: the plan holds;
    - Finish with "Also save as a template" ("Push B", appended last, `templateId` 2 on the workout): Rotation then picks Upper;
    - Duplicate → "Push (copy)".
  - **IT:** the list with Rotazione, the menu (Modifica modello / Duplica / Elimina modello), the editor, an Upper workout ("0 di 2 serie", "serie 3 (facoltativa)", "Hai fatto le 2 serie previste dal modello…", "Il tuo modello prevede 2 serie allenanti…"), and the save dialog ("Salva come modello", suggestion "Braccia").
  - **Two fixes came from the pass:**
    - a restarted template workout lost every exercise without a set (Push came back with 1 of 6). The missing template exercises are now put back in the template's order;
    - the editor's "Esercizi" title was squeezed into a column of letters in Italian. The title now sits over the buttons, the set-count label ellipsizes, and a 360 dp Italian widget test guards it.
- **Not verified:** the real phone; the dark theme of the new screens; a superset carried into Save as template on a device (unit and widget tests only).

## Seen, not changed
- An exercise added by hand (not from the template) that has no set yet still disappears on a restart. That is the older behaviour, unchanged.
- Save as template from a template workout takes only the exercises that got a set ("Push B" has Chest Press only), as designed.
- A name suggested from a category is stored in the app's language at that moment ("Braccia"), like a name the lifter typed.
- The template editor still can't reorder exercises, only add and remove them.

## Open questions added while building
4. **After the template's sets:** keep offering an optional extra set (as built) or stop advising? Default: keep it.
5. **"Add exercise X to template"** from the group nudge: not built (which exercise?). Default: starting the template is the action. A possible extra is "Add an exercise for Chest to Push", which opens the exercise picker filtered to that group.
