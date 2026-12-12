# Coach v2: adaptive sets, a Coach tab, Italian

Status: **N0–N8 done** (1.5.0+27, 2026-12-12) on `feature/coach-v2` off `main` (1.2.1+18), ready to merge. **N9 done** (1.6.0+28, 2026-12-12) on `feature/coach-goals` off `feature/coach-v2`. The N1 review defaults (open questions 6–8) were accepted when the owner started N2. Everything stays **free**: no `ProFeature.coach`, no `ProGate` (the Pro follow-up in `docs/COACH.md` § Free vs Pro is shelved).

Builds on `docs/COACH.md`. The v1 rules (rep range, double progression, stall, deload, ratings) stay as they are; v2 adds the in-workout layer, a tab, and a second language.

## Goals
1. **Set-by-set adaptation.** After each logged set the coach re-plans the next one from what actually happened. Example: the target for set 1 was 30 kg × 8, the lifter got 5. The coach must not say "30 kg × 8" again.
2. **A Coach tab**: today's plan, a status board for every lift, a weekly review, a deload planner.
3. **Better inputs** that make suggestions sharper with almost no extra effort from the lifter.
4. **Italian** across the whole app (not only the coach), with a language setting.

## Guardrails (apply to every milestone)
- `lib/coach/` stays pure Dart, text-free: reason codes plus numbers, UI maps them to ARB strings.
- **Regression guard:** `tool/coach_backtest.dart` output for the existing session-level rules must stay byte-identical (baselines in `~/scratch/coach-feedback/base-*.md`, personal data, never in the repo). New in-workout logic must not change the "next session" suggestion unless a milestone says so explicitly.
- Every new string goes into `app_en.arb` **and** `app_it.arb` when written, with `@key` placeholder metadata, ICU plurals, no concatenation. Tests stay English.
- Schema changes follow the `database_helper.dart` checklist (append-only `_upgradeToVN`, frozen migration test, `_createTables` current, backup import/export, Clear All Data).
- Pushed screens use `SystemNavBarSpacer`; sheets pad by `MediaQuery.paddingOf(context).bottom`.
- Definition of done per milestone: `flutter analyze` clean, **full** suite green, fresh debug APK on the real phone with the changed screens exercised (screenshots; if the phone is unreachable, ask the owner to unlock/reconnect), version bumped, docs updated, commit and push. Italian layouts checked on the device. 2× font checks only if asked.
- No release AAB unless asked.

---

## Part A: adaptive next set (the headline feature)

### A1. What the coach knows mid-workout
For the exercise being logged: the **plan** (today's suggestion: weight, `lo`–`hi`, set-2 target, planned set count), the **sets logged so far today** (weight, reps, partial reps, optional RPE, warm-up flag), and **history** (every earlier exposure). New pure function, next to `analyze`:

`ProgressionEngine.nextSet(report, today: List<CoachSet + rpe>, exposures, feedback, config) → NextSetAdvice`

It is only used from the 2nd working set on; set 1 keeps the v1 suggestion.

### A2. Fatigue model (learned, per exercise)
From history, compute the **typical rep drop** between consecutive working sets at the same weight: median of `reps(set k) − reps(set k+1)` per position (set 1→2, 2→3, …), ignoring fragments (the v1 rule: sets under half the session's best reps). Fewer than 3 exposures with that many sets → fallback of −1 rep per set, −2 once reps are above 12.

Together with Epley, this predicts the reps the lifter can do on the next set at any weight: `predictedReps(w) = repsFromE1RM(currentSetE1RM × fatigueFactor, w)`, where `currentSetE1RM` is the Epley value of the set just done (RPE-corrected when present, see A5).

### A3. Decision table for the next set
Let `t` = the target set k had (weight W, reps `lo`–`hi`), `a` = reps actually done at weight W, `p` = predicted reps for set k+1 at W given `a`.

| Situation | Next-set advice |
|---|---|
| `a` in range or above, normal drop | **Hold W**, target = `max(lo, a − typicalDrop)`, e.g. "30 kg × 7+" |
| `a` ≥ `hi` and last set felt easy (RPE ≤ 7 or "too easy") | **Hold W**, target `hi` (don't chase weight mid-session; the next *session* adds it) |
| `a` < `lo` but `p` ≥ `lo − 1` | **Hold W**, target = `p` (a realistic number, shown honestly: "30 kg × 5+") |
| `a` < `lo` and `p` < `lo − 1` (the "too hard" case: 30 × 8 → got 5) | **Step down** the load grid by 1 step (2 if `a` ≤ `lo − 4` or RPE 10) and set the target to the reps the lifter should reach there (`predictedReps` at the lower weight, clamped to `lo`–`hi`). Reason: "Set 1 was harder than planned; 27.5 kg × 6–8 keeps the set productive" |
| Failed set (reps < 3, or marked failure via RPE 10 and `a` < `lo − 3`) | Step down 2 steps **and** suggest a longer rest (A6) |
| Set ≥ planned set count | Row shows "Planned sets done"; offers one **optional** back-off ("−10%, × `hi`") only if the lifter is below the learned set count for this exercise |
| Warm-up set | Never changes the advice |

Rules:
- Steps and rounding always use the existing load grid (`load_grid.dart`: plate calculator or learned stack step, kg/lb aware, anchored to weights actually used). A dumbbell lifter never gets a weight that doesn't exist.
- **Never repeat a failed target.** If the last set missed the target by more than 1 rep and the new advice equals the old target, the engine must lower reps or weight; this is a property test.
- Weight only goes **down** within a session (never up), except when a working set was clearly easy and the plan was a conservative "step back"/"welcome back" cut; then one step up is allowed once. Keeps the first version predictable.
- The session-level suggestion for the **next workout** also learns: if the lifter had to step down mid-session, the v1 engine already sees the lighter sets next time (the top set is still the heaviest weight, so the plan stays; add a "needed a drop-set" signal as an implicit "too hard" with weight 0.5, same as the logged signal in COACH.md § 8b, and gate it behind the same backtest guard).

**As built (N1):** `docs/COACH.md` § 10 holds the rules as implemented and their validation. The `--sets` backtest on the owner's logs changed four things in the table above. Each is a `NextSetConfig` switch, and the table as first written is one config away.
- **Targets are honest:** `p`, not `max(lo, p)`.
- **The prediction decides:** a set inside the range goes lighter when `p < lo − 1`.
- **A failed set after a good one holds the weight** (an off set) instead of going 2 steps lighter.
- **RPE is read against the lifter's own usual per set** (easy ≤ usual − 2, hard ≥ usual + 1). The absolute "RPE ≤ 7 / RPE 10" thresholds are now just the fallback for a lifter with no RPE history (usual 9).

The "optional back-off after the planned sets" became "the advice continues for an optional extra set": templates carry no set count, so "planned" is the learned count.

### A4. UI in the workout screen
- The existing `CoachSuggestionRow` becomes **live**: after each working set it animates to the new target ("Set 2 · 27.5 kg × 6–8"). "Use" keeps being the only way the form is filled (SetInputForm stays no-prefill).
- Under the target a one-line reason from reason codes, e.g. `setTooHard{done 5, planned 8}` → "Set 1 landed 3 reps short, so go lighter". The Why sheet shows the fatigue model numbers ("You usually drop 1–2 reps per set").
- The rating chips (Too easy / About right / Too hard) stay the post-set-1 feedback; a quick **RPE** control (1 tap, optional, existing `rpe` field on sets, no schema change) sits next to them.
- Rest-timer hook: suggested rest shown on the row (A6); one tap starts the timer.
- Deload workouts and unsupported exercises (time-based, bodyweight) keep their current behaviour.

### A5. RPE and partial reps
RPE already exists on sets (`ExerciseSet.rpe`). v2 uses it:
- RPE 9.5–10 on a hit target → treat as "grinder": next-set weight holds with reps `a − typicalDrop − 1`.
- RPE ≤ 7 on a hit target → "easy": hold weight, target `hi`; and it counts as a +0.25 push signal for next session.
- RPE is never required. With no RPE anywhere, behaviour is driven by reps alone.
- Partial reps stay ignored (v1 rule).

### A6. Suggested rest
Pure function of the set outcome and exercise type (compound vs isolation from the exercise's muscle groups/equipment): easy → 60–90 s, normal → 90–150 s, near-failure or step-down → +30–60 s. Shown as a suggestion only; the rest-timer default is untouched. Open item: whether to expose per-lifter defaults (no, defer).

### A7. Backtest for the new layer
Extend `tool/coach_backtest.dart` with a second mode (`--sets`): replay every logged workout set by set, ask `nextSet` after each working set, and compare with what the lifter really did next. Metrics: weight agreement (exact / within 1 step), reps within ±1, **"repeated a failed target" count (must be 0)**, and the share of step-downs the lifter actually followed. Reports go to `~/scratch/coach-v2/`, outside the repo. The existing session-level report must stay identical.

---

## Part B: the Coach tab

### B0. Navigation
The shell has five destinations (Home, Workout, Exercises, Progress, Weight); Material allows 3–5. **Default applied:** the Coach tab replaces **Weight**, because Progress already has a Body Weight tab and Weight stays reachable from Home and Progress. To verify at the start of B1: nothing else deep-links to the Weight tab index. If that turns out wrong, the fallback is to move the Coach entry into Home as a card plus a pushed screen. Open question for the owner, default stands unless they say otherwise.

### B1. Today hub (tab home)
- **Next workout** card: the coach picks from the owner's templates using days since each muscle group was last trained, recent frequency and the weekly volume gap (B2). Shows exercises with the *first set's* target from the v1 engine. "Start workout" opens an active workout pre-filled with those exercises (targets arrive through the same Use path; no pre-filled inputs).
- **Lift board:** every supported exercise trained in the last 8 weeks, sorted by what needs attention: deload due, stalled, welcome back, progressing, holding. Each row: status chip, e1RM trend, next target. Tap → Exercise details (existing coach card).
- **Empty / loading states** with same-height placeholders so nothing jumps. Respects Settings → Coach switch (off = tab shows a short "Coach is off" with a button to Settings, tab stays).

### B2. Weekly review
Computed on demand from existing tables, no new state:
- Sets per muscle group this week vs the owner's own 4-week average (and vs a simple 10–20 sets/week guideline band, shown as a hint, never as a rule).
- New PRs (existing `personal_records.dart` rule), sessions done vs the usual count, stalled lifts.
- **Up to three suggestions**, each with one tap to act: e.g. "Back is at 6 sets this week (usual 12): add rows to Pull day" → opens the template editor with the exercise appended. Suggestions are ranked, deduplicated and capped; never nag (a dismissed suggestion stays hidden for the week, kept in SharedPreferences).
- Week boundaries and day names respect the locale (Monday start in Italian).

### B3. Deload planner
- **Cross-lift deload:** if ≥ 3 of the owner's main lifts (most-trained 6) are stalled or regressing in the same window, recommend a **whole-body deload week** (−10% load, same exercises, −1/3 sets). A banner on the Today hub; "Start deload week" flags the next workouts in the workout row as deload targets using v1's existing deload advice per exercise.
- The state is stateless like v1 (derived from light sessions), so it survives backup/restore and needs no schema change.
- Calendar strip showing the deload week and when normal progression resumes.

### B4. Readiness check-in (optional)
A 10-second, skippable prompt when starting a workout: sleep / soreness / energy (3 taps, 1–3 each) producing a score −2…+2.
- Stored in a new `readiness` table (date, score, three raw values), schema v12, included in backups.
- Effect: shifts the *first-set* target by at most one step down on a bad day, never up; shown plainly ("Slept badly, so start one step lighter"). Calibrated by the same logged-vs-rated mechanism as v1 ratings: with no check-ins the output is identical.
- Settings → Coach: "Ask how I feel before workouts" (off by default).

### B5. Coach reset
Per-exercise "Reset what the coach learned" (deletes that exercise's `coach_feedback` rows, with a confirm dialog), and a global one in Settings. This was already listed in `HANDOFF.md` as a possible extra.

### B6. Goals and mesocycles (N9)
A goal setting (strength / size / maintain) that only tunes `CoachConfig`: rep-range bias, progression speed, deload frequency. Optional 4–6 week block that ends in a deload week, built on B3.

**N9 plan (2026-12-12, branch `feature/coach-goals` off `feature/coach-v2`, 1.6.0+28):**
- **Goal** (`lib/coach/coach_goal.dart`, `CoachGoal`): Balanced (default), Strength, Size, Maintain. Stored in `user_profiles.coachGoal` (schema v13, TEXT, default `balanced`), so it travels in backups. `CoachConfig.forGoal(goal)`; Balanced is `const CoachConfig()` exactly, so the session backtest stays byte-identical and nothing changes until the lifter picks a goal.

  | | Rep range (top of the learned range) | Progression | Deload |
  |---|---|---|---|
  | Balanced | as learned | as v1 | deload week when 3 of 6 main lifts stall |
  | Strength | × 0.75, top kept in 5–8 | two steps from top + 2 reps (v1: + 3) | when 2 of 6 stall |
  | Size | top kept in 10–15 | as v1 | as v1 |
  | Maintain | as learned | set 2 must reach the top too; never two steps | stall blocks span 42 days; no deload-week advice |

  The bottom of a moved range follows the v1 rule (top − max(2, 20%)). A range the goal leaves alone keeps its bottom (the 8–12 default stays 8–12 under Size). The Why sheet and the coach card say when the goal moved the range ("Rep range 4–6 for strength, your usual top is 8").
- **Training block** (`lib/coach/training_block.dart`): 4, 5 (default) or 6 weeks from the day it starts; the last week is a deload week. Starting one saves the block (SharedPreferences `coach_block`, per-device like N5's weeks) and its deload week as a planned week, so N5's engine path, strip and End button run that week unchanged. While a block runs the cross-lift deload advice stays quiet (the block already ends in one).
- **UI:** Settings → Workout → Training goal (a dialog with the four goals and one line each). Coach tab: a Training block card under the deload planner. With no block running it shows "Plan a block" (a sheet: goal, length, Start). During weeks 1 to n−1 it shows "Strength block · week 2 of 5", a strip of week pills with the deload week last, when the deload starts, and End block (confirm; it removes the block's future deload week). From the deload week on, N5's strip takes over and the card hides.
- **Not in N9:** per-block rep schemes (undulating, wave loading), a goal per exercise, goal backtests (the backtest scores against what the owner actually lifted, which followed no goal).

---

## Part C: Italian

### C1. Infrastructure
- `app_it.arb` next to `app_en.arb`; `supportedLocales` becomes `[en, it]`.
- Settings → **Language**: System (default) / English / Italiano, stored in the user profile (schema v11, N0: `languageCode` nullable text; null = follow system). Applied through `MaterialApp.locale`, so it flips live.
- A context-free fallback for non-widget code (notifications, home widget, PDF report) that reads the current locale from a small holder updated by `UserProvider`, since those have no `BuildContext`.
- `intl` `DateFormat`/`NumberFormat` everywhere dates and decimals are shown (Italian uses a decimal comma: weights and rep inputs must accept both `82,5` and `82.5`; check `weight_format.dart` and every `TextField` that parses numbers).

### C2. Existing ARB strings (76, done in N0)
Translate the current `app_en.arb` (coach and F-series strings) into Italian first. Plural forms for Italian (one/other, no "few"); gendered phrases ("pronto/a") worded neutrally.

### C3. Retrofit the rest of the app
About 250 hard-coded `Text('…')` literals in 34 files, plus SnackBars, dialogs, tooltips, tab labels (Home/Workout/Exercises/Progress, Progress's four sub-tabs), validators and notification text. Use a one-off extraction script (`tool/extract_l10n.py` style, not committed to the repo's long-term tooling) that **must preserve `@key` placeholder metadata**, then hand-review. Rules:
- No concatenated sentences; ICU placeholders and plurals instead.
- Strings in `const` contexts get fixed rather than skipped.
- Do not touch palette or typography names.
- **Content that lives in the database** (default exercise names, categories, muscle groups): default applied is **keep exercise names in English** (it's user data and how Italian gym-goers often name lifts), but translate the **UI labels** for muscle groups and categories shown in the muscle map and filters through a lookup keyed by the stored English name. Open question for the owner.
- Home-screen widget labels (Kotlin side), notification channel names, PDF report headings, JSON export field names (**unchanged**, the format must stay importable).

### C4. Verification
- A test that every key in `app_en.arb` exists in `app_it.arb` with the same placeholders (fails the build if not).
- A smoke test pumping the main screens under the `it` locale to catch overflow.
- On the phone: every tab and the workout screen in Italian (longer strings wrap), decimal comma input, a workout logged end-to-end, notification and widget text.

### C5. Store listing
Italian Play listing text (short/full description) goes in `~/platelog-store/` as a new file; no screenshots regenerated unless asked. The privacy policy page gets an Italian version only if the owner asks.

---

## Architecture and files (new or touched)
- `lib/coach/next_set.dart` (new, pure): `NextSetConfig`, `FatigueModel`, `NextSetPlanner` (the A3 table). `coach_models.dart` gains `NextSetAdvice` and a separate `SetReasonCode` enum (`setOnPlan`, `setFatigueExpected`, `setFeltEasy`, `setFeltHard`, `setTooHard`, `setFailed`, `setStepDown`, `setStepUp`, `plannedSetsDone`; built in N1). New `CoachReasonCode`s would have broken the v1 UI's exhaustive switches before N2 has their strings. `readinessEasier` comes with N6. `progression_engine.dart` gets a thin `nextSet` entry; it must not alter `analyze`.
- `lib/coach/weekly_review.dart`, `lib/coach/readiness.dart` (pure): review suggestions, deload-week detection, readiness shift.
- `lib/providers/coach_provider.dart`: tracks today's logged sets per exercise and recomputes `nextSet` after each `addSet`/edit/delete (listen to `WorkoutProvider`), caches per workout + exercise.
- `lib/widgets/coach/`: live suggestion row (extends `coach_suggestion_row.dart`), RPE chip, rest suggestion, plus the tab's `coach_tab.dart`, `today_hub.dart`, `lift_board.dart`, `weekly_review_card.dart`, `deload_planner.dart`.
- `lib/screens/home_screen.dart`: the nav change in B0.
- `lib/services/database_helper.dart`: schema v11 (`user_profiles.languageCode`, N0) and v12 (`readiness` table and `user_profiles.readinessPrompt`, N6), migration test frozen, backup/restore, Clear All Data.
- `lib/l10n/app_it.arb`, `l10n.yaml` unchanged, language setting UI in Settings.
- Docs: extend `docs/COACH.md` (new § 10 in-workout adaptation, § 11 tab, § 12 readiness), keep this file as the milestone tracker, short note in `CLAUDE.md` (Italian now ships, so remove "Only English ships"), `HANDOFF.md` at the end of each session.

## Tests
- **Property tests** for `nextSet` (table-driven plus randomized): never repeats a failed target; never suggests a weight outside the load grid; never exceeds the previous set's weight; monotone in reps (doing more reps at the same weight never produces a lower next-set target than doing fewer).
- The user's own example as a named case: target 30 kg × 8, achieved 5 → next advice is lighter or fewer reps, and the reason is `setTooHard`.
- Table cases for each A3 row, RPE variants, lb users, plate vs dumbbell grids, sparse history fallback.
- Widget tests: live row updates after logging, Use fills the form, rating + RPE chips, Today hub states, Coach-off state.
- Service/DB tests on real SQLite (ffi): v10 → v11 and v11 → v12 migrations, backup round trip with `readiness`.
- The ARB parity test and the Italian smoke test (C4).

## Milestones
Effort is the recommendation for **Opus** implementing it. Per working agreement, state it again before starting each one.

| # | Content | Effort |
|---|---|---|
| N0 | Branch, this doc, language setting + `app_it.arb` scaffold, translate the existing 76 coach strings, parity test, schema v11 migration (languageCode only) | medium |
| N1 | `nextSet` engine: fatigue model, A3 table, RPE, property tests, `--sets` backtest and report. **Pause for the owner to review the backtest** | **xhigh** |
| N2 | Live suggestion row in the workout screen, RPE chip, suggested rest, "Why", IT strings, device check | medium |
| N3 | Coach tab shell (nav change), Today hub, lift board | medium |
| N4 | Weekly review and its suggestions | high |
| N5 | Deload planner (cross-lift), banner, calendar strip | high |
| N6 | Readiness check-in (schema v12 `readiness`), coach reset | high |
| N7 | Retrofit Italian across the old screens (script + hand review + decimal comma + native strings) | high (long, mechanical but fussy) |
| N8 | Italian device pass, store listing text, docs, CLAUDE.md, final DoD wrap-up | low |
| N9 (optional) | Goals and mesocycles (plan in B6) | high |

Order rationale: N1 first because it is the owner's top ask and the riskiest maths; N0 before it so no new string is ever English-only; N7 late so the UI it touches has stopped changing. Release 1.3.0 after N2 would already be shippable; 1.4.0 after N6; 1.5.0 with full Italian.

Versioning: N0–N2 → 1.3.0, N3–N6 → 1.4.0, N7–N8 → 1.5.0 (build numbers continue from +18).

## Progress log
- **N0 (2026-12-10, 1.3.0+19):** `app_it.arb` (all 76 coach strings + 4 language-picker strings), Settings → Appearance → Language (System / English / Italiano, `showSelectedIcon: false` so "Italiano" fits), `user_profiles.languageCode` (schema v11, its own migration; readiness moved to v12), `MaterialApp.locale` from `UserProvider.locale`, ARB parity test (`test/l10n/arb_parity_test.dart`). The context-free locale holder from C1 is deferred to N7, where notifications/widget/PDF first need it. Checked on the a16 emulator (owner's choice for now, phone not connected): v10 → v11 upgrade of the real data, restore of the owner's 2026-12-10 v10 backup (86 workouts, 1450 sets, 29 ratings), coach card, Why sheet, workout row and rating in Italian, live switch back to System.

- **N1 (2026-12-10, 1.3.0+20):** the `nextSet` engine (`lib/coach/next_set.dart`): fatigue model, A3 table, relative RPE, reasons. 34 table and detail tests and 6 fatigue-model tests, plus 4 properties on 600 seeded random histories under 3 configs (never repeats a missed target, loadable weights, never heavier except the cautious step, monotone in reps). The `--sets` backtest is in `tool/coach_backtest_sets.dart`, with the backup loader moved to `tool/backtest_data.dart`. Reports: `~/scratch/coach-v2/sets-tune.md` (12 Aug–11 Nov, 470 transitions) and `sets-holdout.md` (12 Nov–10 Dec, 64).
  - Against the v1 row, decision agreement goes from 42% to 83% (unseen: 41% to 84%) and exact weight from 40% to 75% (38% to 83%). Repeated missed targets go from 62 to 0 (5 to 0).
  - The session reports stay byte-identical on all three backups. A third baseline, `~/scratch/coach-v2/base-2026-12-10.md`, was added before any change.
  - No screen changes in N1 (the app doesn't call `nextSet` yet). The phone wasn't reachable over adb at wrap-up, so there has been no device pass yet.

- **N2 (2026-12-10, 1.3.0+21):** the live workout row (`docs/COACH.md` § UX → Live next set). `CoachService.analyse` returns the history and equipment with the report (history sets now carry RPE; `analyze` ignores it), `CoachProvider.nextSetFor` runs `nextSet` on build. Rest chip (`lib/coach/rest.dart`: compound vs isolation × rest category; `RestTimerController.start(remember: false)`), RPE chip for the set just logged, Why sheet "Why this set" with the fatigue numbers, 25 new EN + IT strings. Tests: 8 widget tests for the live row (including the owner's 95 × 8 → 5 case and an Italian smoke test), 5 for the rest helper, 1 for the timer; full suite 551 green. Session backtest reports byte-identical on all three baselines.
  - Checked on the real phone (Redmi Note 10 Pro, LineageOS / Android 16, 192.168.0.13) with the owner's 10 Dec backup restored: Chest Press planned 95 × 8, logged 95 × 5 → "set 2 · 92.5 kg × 5–8, Set 1 got 5 of 8, so go lighter", Rest 3:00 started the timer while the timer's own picker still opened on 2:30, RPE 10 / 9.5 saved from the chip, then 92.5 × 6 → "set 3 (optional) · 92.5 kg × 5+", Rest 2:30. Same screens in Italian. Two fixes came from the device pass: the RPE chip now drops focus first (closing its sheet re-opened the keyboard), and the Why sheet gives "usual sets done" its own icon.

- **N3 (2026-12-11, 1.4.0+22):** the Coach tab (`docs/COACH.md` § 11). It replaced Weight in the bottom bar, and Progress → Body Weight gained a **Log weight** button: without it, with Home's quick actions hidden (the owner's layout), there was no way left to log a weight. `lib/coach/today_plan.dart` picks the next template and orders the lift board. The Today hub has the next-workout card (session targets, Start / Continue workout) and the lift board; there are loading placeholders, a no-templates state and a coach-off state. 23 EN + IT strings. The ARB parity test no longer reads a one-word plural body (`=0{oggi}`) as a placeholder.
  - Tests: 11 planner tests, 1 repository test, 8 widget tests (incl. Italian); full suite 571 green.
  - Checked on the a16 emulator (the owner's choice; phone unavailable) with the 10 Dec backup, EN and IT: pick, board order, row → Exercise details, Start workout → workout row target (then the test workout was cancelled), Continue workout, Log weight, coach-off state. The device pass found that the owner's workouts carry no name, which led to the exercise-overlap rule, and that a FAB on Body Weight covered the latest entry, so it became a button above the content.

- **N4 (2026-12-11, 1.4.0+23):** the weekly review (`docs/COACH.md` § 12). `lib/coach/weekly_review.dart` holds the rules: the usual from trained weeks only, paced nudges, merging, the cap, dismissals. The card is `lib/widgets/coach/weekly_review_card.dart`; `coach_today.dart` computes the pick and the review once for both cards. Dismissals are in SharedPreferences (`CoachReviewStore`; new dependency `shared_preferences: ^2.5.6`, the same constraint as `feature/pro-unlock`). The next-workout score now weighs the volume gap. 25 EN + IT strings.
  - **As built, against B2:** the group nudge **repeats the owner's own last workout** for that group instead of opening the template editor with an exercise appended. The editor can only create templates, not edit them, and the owner works from repeated workouts (85 of 86 unnamed, one template).
  - Tests: 12 rule tests, 5 widget tests (incl. Italian), 1 store test, 1 service test; full suite 590 green. A replay of the owner's backup (1 Oct–11 Dec) nudges on 17 of 72 days, all but 3 of them in break weeks.
  - Checked on the a16 emulator (owner's choice) with the 10 Dec backup, EN + IT. Friday 11 Dec shows "Chest is behind this week, 0 of your usual 9 sets so far, Also behind: Triceps, Shoulders → Repeat the Nov 30 workout" and the Low Row deload nudge. Repeat started the 30 Nov push day (then cancelled); Continue workout labels while a workout runs; Open Low Row; Show all. Hide survives a restart. Two fixes came from the device: hiding a merged nudge brought back its next group, and "Show all" was indented.

- **N5 (2026-12-11, 1.4.0+24):** deload weeks across lifts (`docs/COACH.md` § 13). `lib/coach/deload_week.dart` picks the 6 main lifts, recommends a week when 3 of them are stalled (not during a week or within 28 days after one), and detects past weeks from the history. `ProgressionEngine.analyze` takes optional `deloadWeeks`: inside one every suggestion is the v1 deload (−10%, bottom of the range, about a third fewer sets); afterwards stalled lifts restart a step lower and the others resume. The Today hub gets a banner (Start deload week / Not now), and while a week runs it shows a calendar strip to the resume day and **End deload week** for a started week. The weekly review stays quiet during the week. 12 EN + IT strings.
  - **As built, against B3:** not fully stateless. A started week is stored in SharedPreferences (`CoachReviewStore`, per-device, kept 180 days), because the first days of a week have no light sessions to derive it from. Detection from history covers a restored backup (3+ lifts light in a calendar week and ≥ 40% of those trained; the ramp back after a break doesn't count). On the owner's three backups it detects no week. No schema change.
  - Tests: 10 engine tests, 7 planner tests, 2 provider tests, 4 widget tests (incl. Italian); full suite 613 green. Session backtest reports byte-identical on all three baselines (no windows passed).
  - Checked on the a16 emulator with the 10 Dec backup, EN + IT (screens in `~/scratch/coach-v2/n5/`): no banner on the real data (fewer than 3 main lifts stalled), a started week (strip Fri 11 → resumes Fri 18), the workout row's "Coach · deload" target and Why, End dialog in Italian. One fix came from it: a lift finishing its own deload showed its normal target mid-week (Bayesian Curls).

- **N6 (2026-12-11, 1.4.0+25):** readiness check-in and coach reset (`docs/COACH.md` § 14). Schema v12: the `readiness` table (one check-in per workout, in backups) and `user_profiles.readinessPrompt` (off by default). `lib/coach/readiness.dart` scores the answers and calibrates from the lifter's own low days (e1RM against their other days plus that day's ratings, recency-weighted, blended with a "low days hurt" prior); `ProgressionEngine.withReadiness` moves the session plan one step lighter on a low day, or keeps it and says the lifter's low days usually go fine. The check-in is a card at the top of the workout (not a modal, since the workout screen can be mounted twice). Reset: per exercise from the Why sheet, all from Settings, each with a counted confirm. 31 EN + IT strings.
  - **As built, against B4/B5:** the check-in links to its workout (`workoutSessionId`), so cancelling the workout removes it and the calibration can read what was lifted. "Calibrated by the same mechanism as the ratings" became e1RM-vs-other-days plus ratings, since the suggestion shown on a past day isn't stored. The global reset deletes ratings only; check-ins stay (open question 13).
  - Tests: 17 engine tests, 4 calibration tests on SQLite, 6 storage tests (incl. the frozen v11 → v12 migration and a v11 backup restore), 10 widget tests (incl. Italian and the reset dialog); full suite 650 green. Session backtest reports byte-identical on all three baselines.
  - Checked on the a16 emulator (phone unreachable: wireless debugging off) with the 10 Dec backup, upgraded in place from +24 (v11 → v12 kept the data). Italian: Settings, the card, a bad-sleep day moving Lat Machine from 100 to 95 kg × 7 with "Hai dormito male…", the Why sheet, both reset dialogs (29 and 4 ratings, cancelled), then set 2 re-planned from 95 kg. English: the card, a good day keeping 100 kg × 7, Skip. One fix came from it: the card sat 4 dp left of the exercise cards.

## Open questions (defaults applied, tell me to change)
1. Coach tab replaces the Weight tab (Weight stays inside Progress → Body Weight).
2. Exercise names stay English in Italian; only UI labels are translated.
3. Readiness check-in is off by default and strictly opt-in.
4. Weight only moves **down** mid-session in v2 (never up), to keep the first version predictable.
5. Goals/mesocycles (N9) are optional and only done if time remains.
6. **N1 review:** keep the four backtest-driven changes to the A3 table (see "As built" under A3, and `docs/COACH.md` § 10)? Default: keep. `sets-tune.md` and `sets-holdout.md` list every disagreement for spot checks. The biggest remaining miss is advice to stay after which the lifter went lighter (47 of 470).
7. **Next-session signals (A3 last bullet, A5):** not applied. "Had to go lighter" as an implicit "too hard" would fire on routine back-off sets (50 times in 3 months, mostly Delts Machine, Hammer/Bayesian/Preacher curls), and the next session usually repeats the weight, so it would mostly make the coach timid. "Easy RPE on a hit target" never fires for the owner. Default: leave both out.
8. **"Planned sets done" without a back-off offer:** templates have no set count, so the advice simply continues for an optional extra set. Default: as built.
9. **N3, one template:** the owner has a single template (Pull Revised), so the next-workout card always picks it, even the day after a pull session ("Last done yesterday"). Saving the other days (push, legs) as templates makes the pick rotate. Default: no change in code; the card stays honest about when it was last done.
10. **N4, week start:** the review's week runs Monday to Sunday in every language, matching the Home ring's "Resets Monday", rather than following the locale's first day (Sunday for US English). Default: Monday everywhere.
11. **N4, the group nudge's action** repeats a past workout instead of appending an exercise to a template (see the N4 log). Default: as built. Template editing is a possible extra.
12. **N5, started deload weeks are per-device** (SharedPreferences, not in backups). After a restore, a week in progress is found again only once 3+ lifts have had their light session. Default: as built, no schema change.
13. **N6, what the global reset clears:** only the ratings (`coach_feedback`), as B5 says; readiness check-ins stay, so the low-day calibration survives a reset. Default: as built. Say if "Reset" should clear check-ins too.
14. **N9, Strength's numbers:** top × 0.75 kept in 5–8, two steps at the top + 2, a deload week at 2 of 6 stalled. Switching usually adds weight at the next session (often two steps: 8 reps against a 4–6 range). Default: as built.
15. **N9, the goal and stalls:** a goal that moves the range down can turn a stall into "add weight" (the owner's Low Row under Strength), because v1 never calls a stall while the suggestion is to add weight. Default: as built.
16. **N9, blocks are per-device** (SharedPreferences, like N5's weeks), and the goal is in the database and in backups. A restored backup keeps the goal but not a running block. Default: as built.

- **N7 (2026-12-11–12, 1.5.0+26):** Italian across the whole app. 620 new EN + IT strings (816 in all), every old screen, dialog, sheet and snackbar, ICU plurals instead of glued sentences.
  - **Context-free locale:** `lib/l10n/app_locale.dart` (`AppLocale`, kept in step by `MaterialApp.builder`) serves numbers, notifications, the home-screen widget and the PDF. Its `changes` notifier re-renders the widget and re-schedules the reminders when the language changes.
  - **Decimal comma:** `formatDecimal` (so every weight and length) uses the language's separator; the decimal input formatter types either separator as the language's own; parsing accepts both. Exports still write raw numbers.
  - **Dates:** `lib/l10n/l10n_format.dart` (intl): weekday names, day-first dates, `12 mar 2026`, `mar '26`, `18:04`.
  - **Enum labels** (date ranges, chart metrics and styles, rep bands, measurement types, home sections) through `lib/l10n/enum_labels.dart`; the models keep their English labels for tests and logs.
  - **Stored data (C3's open question, default applied):** exercise names stay as stored. Default muscle groups (plus Front/Side/Rear Delts, Lats, Lower Back, Traps, Adductors, Neck) and the 6 default categories show translated through `lib/l10n/data_labels.dart`, keyed by the stored English name; custom ones show as typed; the data never changes. The weekly review's group names are now Italian too (the N4 note).
  - **Native and generated text:** notification channels, reminders, the rest notification and its buttons; the home-screen widget image (and `values-it` for its picker label and placeholder); PDF headings and table (Latin-1 for the built-in font). A workout-count milestone carries its count so the row words it live.
  - **Tests:** an Italian smoke test (`test/l10n/italian_smoke_test.dart`: real providers on SQLite, a 360 dp phone, every tab and Progress sub-tab, an active workout and its picker; any Flutter error fails with the widget that caused it). It found two overflows, both fixed: the chart-metric dropdowns now ellipsize, the analytics delta line wraps. Plus lookup, milestone and widget-canvas tests in Italian. Full suite 660 green; `flutter analyze` only the 8 earlier infos.
  - Fixed on the way: ending a deload week used the wall clock instead of the Coach tab's (a test pinned to 11 Dec failed from the 12th).
  - **Checked on the a16 emulator** (owner's choice; phone had wireless debugging off), upgraded in place from +25 with the owner's 10 Dec data, in Italian: Home, every tab and Progress sub-tab, Settings, a set logged as 82,5 kg with the coach planning set 2 from it, the rest notification and its buttons, the channel names after a relaunch, the PDF export, the home-screen widget image. Screens in `~/scratch/coach-v2/n7/dev/`. Three fixes came from it: the set table's headers broke mid-word ("N." and "Rip." now), the theme picker's "Sistema" wrapped (labels only now, like the language picker), and RPE kept a decimal point ("9,5" now).

- **N8 (2026-12-12, 1.5.0+27):** wrap-up. The Italian device pass was done with N7 (a16 emulator, owner's choice). Italian Play listing in `~/platelog-store/` (`1-short-description/short-description-it.txt`, 72/80 characters; `2-full-description/full-description-it.txt`, 2708/4000), a translation of the English text plus one line saying the app speaks Italian and English; `~/platelog-store.zip` rebuilt. No screenshots regenerated, privacy policy unchanged (C5). `CLAUDE.md` now describes the bilingual app instead of "older screens are English". No code changes.

- **N9 (2026-12-12, 1.6.0+28, branch `feature/coach-goals` off `feature/coach-v2`):** training goals and blocks (`docs/COACH.md` § 15, plan in B6).
  - **Goal:** `CoachGoal` (Balanced, Strength, Size, Maintain) and `CoachConfig.forGoal`: rep-range bias (`rangeScale`, `rangeMinHi`, `rangeMaxHi`), progression speed (`secondSetSlack`, `doubleStepExtraReps`), deload frequency (`stallDays`, the new `deloadWeekStalled`). Balanced is `const CoachConfig()`. Sets are scored on the lifter's own range (`RepRange.usualHi`). Schema v13 `user_profiles.coachGoal` (default `balanced`, in backups). Settings → Workout → Training goal.
  - **Block:** `TrainingBlock` (4–6 weeks, the last a deload week), stored in SharedPreferences `coach_block` with its deload week saved as a planned week, so N5's path runs it. The Coach tab's Training block card (plan sheet with goal and length, running card with a week strip and End block); the cross-lift deload advice is quiet during a block.
  - 31 EN + IT strings. Tests: 14 engine and block tests, 5 provider and store tests, 4 + 3 widget tests (incl. Italian), migration and backup tests; full suite 689 green; analyze only the 8 earlier infos. Session backtest reports byte-identical on all three baselines.
  - **Reps for both sides (1.6.0+29, after the owner's review):** the owner logs Low Row, Lat Pulley (Single Arm), Bayesian Curls, Hammer Curls and Bicep Curls (inclined seat) as the total of both arms (16 = 8 a side), so Strength's fixed 5–8 gave them 3–4 a side. New exercise switch "Reps count both sides" (schema v14 `exercises.repsBothSides`); the goal then works per side (Low Row under Strength 8–12 logged). Balanced ignores it; backtests byte-identical; full suite 695 green.
  - **Checked on the real phone** (192.168.0.13, Android 16), upgraded in place from 1.3.0+21 (schema v11 → v13, data kept), IT then EN: plan sheet, Strength × 4 weeks → "Blocco di forza · settimana 1 di 4" and the lift board in 4–6 / 6–8, the coach card and Why sheet line "Ripetizioni 6–8 per il tuo obiettivo (Forza), di solito arrivi a 16", the goal dialog, Size → "Size block · week 1 of 4" and 9–10 / 12–15 targets, End block (prefs emptied), and a block in its deload week (prefs set by hand on the debug build): the deload planner runs it and the card steps aside. Screens in `~/scratch/coach-v2/n9/`. No code fixes came from it; one docs fix (open question 15).
