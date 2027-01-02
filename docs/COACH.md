# Progressive-overload coach

The coach reads an exercise's logged history and does four things. It estimates the 1RM trend and suggests the next session's weight and reps. It also flags stalls and recommends a deload. All of it is pure maths on existing data. The only state is the lifter's optional ratings (§ 8b, schema v10).

Status: built on `feature/coach` (C0–C5) and extended on `feature/coach-feedback` (F1–F5: Settings switch, ratings, explanations; 1.2.0+17), merged into `main` on 2026-11-13 (1.2.1+18). Free (see Free vs Pro). Coach v2 (`docs/COACH_V2.md`) is in progress on `feature/coach-v2`; its in-workout layer is § 10.

## Progression rules (v1, tunable by the backtest)
All maths works on **completed** workouts only. A **working set** is non-warm-up, weight > 0, reps ≥ 1; partial reps are ignored, and so is a set that only completes the one before it (`continuesSet`, schema v21, `docs/plans/15-joined-sets.md`): the coach judges the set that was failed. Sessions with an exercise = "exposures". Weights are computed in kg and rounded in the **display unit**.

### 1. Rep range (learned per exercise)
- **Top:** `hi` = the 75th percentile (nearest rank) of the top set's reps over the last 8 exposures.
- **Bottom:** `lo` = `hi − max(2, round(0.2·hi))`.
- Example: a lift whose top set usually lands at 7–8 reps gets **6–8**; one at 14–16 gets **13–16**.
- **Fallback:** 8–12 when there are fewer than 3 exposures.
- **Reps counted for both sides** (`exercises.repsBothSides`, § 15): the range is learned on half the reps and doubled back, and every rep in the rules below is one on **each** side. A lift logged as 22 (11 a side) gets 18–22, "one more rep" is 24, and it is scored as 11 reps. Targets are always even.

### 2. Top set and fragments
- **Fragments** are sets with fewer than half the session's best reps (fatigued back-offs and failed tail sets). They are ignored everywhere.
- The **top set** is the first remaining set at the session's heaviest weight. The **2nd set** is the next remaining set at that weight.
- A session whose top weight is ≤ 92.5% of the median top weight of the previous 4 sessions is **light**. It is a deload if one was due. Otherwise a **one-off** light session is ignored and suggestions build on the session before it. Two light sessions in a row are the new normal and are not ignored. After a break that earns a "welcome back" cut (rule 8) only the sessions since the break are compared: coming back lighter is what the coach asked for. Because the median includes light sessions, a deliberate drop in weight stops counting as light after a couple of sessions.

### 3. 1RM and trend
- **Session e1RM** = max Epley over working sets. This is what the trend chart shows.
- **Session score** = the mean e1RM of the two best sets. Stall and regression use the score, so 2nd-set rep gains (how a double progression moves) count as progress. A one-set session of a lift usually done for 2+ sets has no score, because its single set would beat every normal session's average.
- **If `hi` ≤ 12:** show the e1RM in kg/lb, using the existing helper with its 12-rep cap.
- **If `hi` > 12:** the existing helper deliberately refuses estimates. So:
  - Track a relative **strength index** (Epley allowed up to 20 reps), used only for the trend and stall maths.
  - The card shows the **best set** and a **% trend**, not a fake 1RM.
- **Trend line:** session values plus a 3-exposure moving average, without the light sessions (deloads are light on purpose, not strength lost). The headline shows the change vs about 4 weeks ago; `CoachReport.changeDays` says how many days it really spans.

### 4. Next-session suggestion (double progression)
Take the last exposure's top weight W and top reps R, plus R2 = reps of the 2nd set at W (if any):

| Last exposure | Suggestion |
|---|---|
| R ≥ hi and (R2 ≥ hi−1 or no 2nd set) | **Add weight:** W + 1 step, target `lo`–`hi` (2 steps if R ≥ hi+3) |
| R ≥ hi, but R2 < hi−1 | **Hold W:** 2nd set target R2+1 |
| lo ≤ R < hi | **Hold W:** target R+1 |
| R < lo, once | **Hold W:** target `lo` |
| R < lo on 2 exposures in a row | **Step back** 1 step, target `hi`−1. Light sessions in between don't count, a miss before a deload or a long break doesn't either, and with nothing lighter to load (an empty bar) it stays **Hold W** |

- **Big relative jumps:** if one step is more than 12.5% of W (light dumbbells, small cables), extend `hi` by 4 ("add reps first").
- **Shown as:** top set plus the 2nd-set target, e.g. "92.5 kg × 6–8, then × 6+".

### 5. Increments and rounding
- **Plate-loaded** (`usesPlateCalculator`):
  - Step = 2 × the smallest plate (2.5 kg / 5 lb).
  - Round **down** to the nearest weight the bar (`barWeightKg ?? defaultBarWeightKg`) can load, using `PlateCalculator`. With pound plates the default 20 kg bar is a 45 lb one (`PlateDefaults.barWeightIn`).
- **Machine, cable or dumbbell:**
  - Step = the **learned** step: the most common gap between the adjacent distinct weights this exercise used in the last 12 weeks (ties go to the smaller gap). Converted to the display unit and snapped to {1, 1.25, 2, 2.5, 5} kg or {2.5, 5, 10} lb. 7.5 and 10 kg (15 and 20 lb) need more proof, at least 4 distinct weights all a multiple of it apart: a lifter who adds two pins at a time looks the same for a while.
  - Default when there are fewer than 3 distinct weights: 2.5 kg / 5 lb.
  - The grid is **anchored on a weight actually used**, so 16/18/20 dumbbells and odd stacks stay reachable. Two steps up land on a used weight just under the target when there is one.
- **The floor:** nothing goes under the lightest weight there is: the empty bar, the lightest weight used, or body weight with nothing added (§ 16). A cut that can't be loaded leaves the weight alone, and the reason doesn't quote a percentage that wasn't taken.
- **Pounds:** the history is converted before the step is learned. A weight logged in kilograms ("230.38 lb") is no weight that pounds can load, so as a target it becomes the nearest one: for a barbell what the plates make, else a weight used in pounds before, else a whole number of steps, never more than half a step away (engine version 6, `LoadGrid.inPounds`). What was logged in pounds stays exactly that: a quarter of a pound that isn't a round number of kilograms (`LoadGrid.loggedInPounds`; 22 kg come to 48.5 lb and are 50 as a target). The step is learned from the weights in pounds once there are three, before that from the converted ones, never from both. Only targets move: strength, stalls and light sessions are judged on the kilograms, and a reason quotes the weight that was lifted. For a bodyweight or assisted lift it is the belt or the help that is rounded (`BodyLoad`), and the step can still come from both units for the 12 weeks after a change.

### 6. Stall
- **Definition:** the best score of the **recent block** of sessions is no more than 0.5% above the best score of the **block before it**. A session that is itself a new best is never a stall.
  - A block covers the last 21 days (so it holds more sessions for lifts trained more often) and never fewer than 5 sessions.
  - Both blocks must fall inside the current comparison window.
  - Every window of days (21 here, 12 weeks for a best, 6 for a regression) counts calendar days, whatever the time of day: weekdays repeat, so there is often a session exactly that many weeks back.
- **Window restarts** after a deload and after any break that earns a "welcome back" cut (rule 8). The first session of a window is its baseline.
- **No deload call within 14 days of a light session:** the lifter already backed off.
- **No deload call while the top of the range is being hit:** if the suggestion is "add weight", the lifter needs more load, not a deload.
- **UI:** the status chip shows "Stalled", and the session count shown is the number of sessions since the last new best.

### 7. Deload
- **Trigger** (either):
  - a stall, or
  - **regression:** 2 consecutive sessions whose scores are ≥ 5% below the best of the last 6 weeks, at the **same weight** as that best session. Lighter sessions score lower by design. A failed attempt at a heavier weight is handled by the rep rules (hold, then step back).
- **Size:** −10% of W, rounded **down** to loadable. Same sets, target `lo` reps, with the instruction "leave 2–3 reps in the tank".
- **Length:** 1 session if the exercise was trained ≤ 4 times in the previous 28 days, otherwise 2 (about a week either way).
- **Detection is stateless:** a light session (rule 2) that comes while a stall or regression is active is a deload. This survives backup and restore, and needs no schema change.
- **Resume:** the next suggestion is pre-deload W − 1 step (W itself when nothing lighter can be loaded), then normal double progression in a fresh window.

### 8. Edge cases
| Case | Behaviour |
|---|---|
| 0 exposures | Empty state: "Log a session to get suggestions" |
| 1–2 exposures | "Building your baseline (n of 3)"; suggestion = repeat W, R+1; no trend or stall |
| New exercise | Same as 1–2 exposures |
| Break > max(14 days, 2× the usual gap between sessions) | Suggestion −5% (rounded down); reason says "welcome back"; any deload call is dropped (the break was the deload) and the stall window restarts. Not on top of a deload, which is already lighter. When nothing lighter can be loaded, the weight stays and the reps start again from `lo` |
| Break > max(28 days, 4× the usual gap) | Suggestion −10% instead |
| Unit changed | Nothing stored per unit: history is kg, and the step and grid are re-derived in the new unit |
| Not weight × reps (time-based, unweighted, reps off) | Card says the coach covers weight × reps exercises only; no workout row |
| Working weights all below 1 kg (bodyweight logged as 0.1 kg) | Status `unsupported`, same as above |
| Sets of deleted exercises, in-progress workout | Ignored |
| RPE | Not used by the session rules. The in-workout layer reads it against the lifter's usual (§ 10) |

### 8b. Feedback (v1.2, `feature/coach-feedback`)
After logging sets, the lifter can rate the suggestion: **Too easy / About right / Too hard** (+1 / 0 / −1). Ratings live in the `coach_feedback` table (schema v10, one row per workout and exercise, included in backups). Deload sessions are never rated.

- **Logged signal:** if the top set was lifted at the rated weight, ±0.5 is added when it landed above `repsMax` or below `repsMin`. "Too hard" with every rep made therefore counts for less, and "About right" with the range missed leans easier. A rating belongs to its own workout (`workoutSessionId`), so two workouts in a day don't share one.
- **Calibration `b`** (−2…+2): the recency-weighted mean of the last 6 ratings (each older one × 0.75), × 2, × confidence `min(1, n/3)`. The rest of the weight goes to the **prior**, which is half of what the lifter's last 20 ratings on other exercises would give. A new exercise leans the way the others do.
- **`b ≤ −1` (ease off):** weight goes up only when set 2 also reaches the top (slack 0), never two steps at once, and one miss below the range steps back.
- **`b ≥ +1` (push):** one rep short of the top is enough to add weight, set 2 may be 2 short, and two steps come from `hi+2`. The reason quotes the ratings the lifter tapped that way, not the adjusted ones.
- **Last rating acts directly:** "too easy" on the session the suggestion builds on turns a hold or add-reps into add weight, unless the reps were under the range; "too hard" after an add-weight holds the weight.
- **Explanations:** reason codes `feedbackAdjusted` (counts + direction), `lastRating` (with the rated top set; it replaces the reason of the rule it overrode, so "Time to add weight" never sits above "the weight stays the same"), and `missedEaseOff` (the one-miss step back; `missedTwice` stays for two real misses).
- **UI:**
  - **Workout row:** after the first working set, "How did 92.5 kg × 6–8 feel?" with three chips. The answer collapses to "Noted: … · Change". It is never asked on deloads or after "Not now".
  - **Coach card:** a "Tuned to your ratings" line when a feedback reason applies. A "too hard" or "too easy" on the last session becomes the headline reason.
  - **Why sheet:** a "What the coach learned" section with the feedback reasons and the rating count. With no ratings, it explains how to rate.
- **Settings → Workout → Coach** turns the whole coach off (card, row, loading). Ratings are kept.
- **No feedback = the stateless rules exactly.** The backtest reports for both windows are byte-identical before and after this change.

### 9. "Why" explanations
The engine returns **reason codes + numbers** (e.g. `hitTopOfRange{w, r, hi, step}`), never text. The UI maps them to ARB strings, so the pure layer stays text-free and translatable later.

### 10. In-workout adaptation (coach v2, N1)
After each working set the coach re-plans the next one from what the set actually got. Plan and milestones: `docs/COACH_V2.md` (Part A). Built in N1 as a pure engine and backtest; the workout-screen UI comes in N2.

- **Entry point:** `ProgressionEngine.nextSet(report, today:, history:, equipment:, rating:)` → `NextSetAdvice?` (`lib/coach/next_set.dart`).
  - `report` is `analyze`'s result for the same history.
  - `today` holds today's sets of the exercise in logged order, with warm-ups dropped. Sets with no weight or no reps are ignored.
  - `rating` is today's rating, if the lifter gave one.
  - It returns null before the first working set (the session suggestion applies), on deload plans, and when there is no suggestion (no data, unsupported).
  - **`analyze` is untouched.** The session backtest reports are byte-identical.
- **Stateless replay:** the advice for set k+1 is replayed from the session plan through every set logged so far. It always knows what each set was asked for, and edits and deletes just re-plan.
- **Fatigue model** (`FatigueModel.learn`, last 12 sessions):
  - **typical drop per set position:** the median of `reps(k) − reps(k+1)` for consecutive sets at the same weight.
    - Fragments (rule 2) and weight changes don't count. Gains count as no drop.
    - A position needs 3 samples; otherwise it borrows the nearest learned position before it, else 1 rep (2 above 12 reps).
  - **usual RPE per set position:** the median, needing 3 samples; otherwise the exercise's overall median, else 9.
  - **usual number of sets:** the median of the last 8 sessions, rounded; 3 without history.
- **Range:** the learned `lo`–`hi`. A big-step plan's extended `hi` counts. A baseline plan (range not learned yet) anchors on its own target: `hi` = target, `lo` = `hi − max(2, round(0.2·hi))`.
- **Effort** is RPE against the lifter's *own* usual for that set: easy at ≤ usual − 2, hard at ≥ usual + 1. Someone who logs RPE 10 on every set isn't grinding at RPE 10. With no RPE, today's rating stands in ("too easy" = easy, "too hard" = hard), for the first set and any other at the weight it rated: one tap doesn't make every later, lighter set a hard one.
- **Prediction:** `p = a − drop`, minus 1 more when hard, rounded with ties going down. `a` = the reps the set got.

| After a set of `a` reps at weight W | Next set |
|---|---|
| Failed (`2a < lo`, or hard and `a ≤ lo − 4`) **after a good set today** | **Hold W**, rest longer. Target from the last good set (its `p`, moved to W by Epley): it was an off set (short rest, lost groove). Never over `hi`. If the good set was lighter and W predicts under `lo − 1`, the jump was too big: **back to the good set's weight** |
| Failed as the first set (or after only failed sets) | **2 steps lighter**, rest longer |
| `a < lo`, `p ≥ lo − 1` | **Hold W**, target `p`, rest longer |
| `a < lo`, `p < lo − 1` | **1 step lighter** (2 if `a ≤ lo − 4` or hard), target = Epley reps at the new weight (≤ `hi`), range up to `hi` |
| `a ≥ hi` and easy | **Hold W**, target `hi`, short rest. After a cautious plan (step back, resume after deload, welcome back, a low readiness day): **one step up**, once per workout |
| Set 1 hit the plan, and the plan has a 2nd-set target (rule 4) | **Hold W**, target `max(2nd-set target, p)` |
| `a ≥ lo`, but `p < lo − 1` | **1 step lighter**: the next set would land under the range |
| Otherwise | **Hold W**, target `p` ("× 7+", the usual drop) |

- **Guards** (all property-tested on 600 seeded random histories, for three configs):
  - **Never repeats a missed target:** at the same weight, a target missed by more than one rep is never asked again; it is capped at the miss minus 1.
  - **Weights:** they come from the load grid (rule 5). Today's weights and the plan's weight join the ladder. When the grid ends (empty bar, lightest dumbbell) the advice takes fewer steps or holds.
  - **Never up** within a workout, except the cautious step.
  - **More reps never earn a lighter or easier next set.** The one exception is the off-set rule above.
- **Sets past the usual count:** a `plannedSetsDone` reason comes first, and the advice continues for an optional extra set. There is no separate "−10% × hi" back-off. "Planned" is the learned count, unless the workout was started from a template that gives the exercise a set count (plan 4 T3, `workout_templates.setCounts`): then `nextSet(plannedSets:)` uses the template's count (`FatigueModel.withPlannedSets`), and `NextSetAdvice.plannedByTemplate` makes the text say "your template plans" instead of "your usual". Only the count changes, never a weight or a rep target, so the backtests (which pass no count) are byte-identical.
- **Rest category:** short (easy), normal, or long (short of the plan, lighter, hard, failed). The UI turns it into seconds with `suggestedRestSeconds` (`lib/coach/rest.dart`): isolation 60 / 90 / 120 s, compound 90 / 150 / 180 s. A lift is compound when it is plate-loaded, works two or more muscle groups including a big one (chest, back, lats, shoulders, quads, hamstrings, glutes; forearms, lower back, rear delts, calves and abs don't count), or its name says so (press but not pressdown, row, squat, deadlift, pull-up, pulldown, dip, lunge, thrust, and the Italian panca, rematore, stacco, trazioni, pressa, affondi).
- **Reasons:**
  - The set-level codes are `SetReasonCode`: `setOnPlan`, `setFatigueExpected`, `setFeltEasy`, `setFeltHard`, `setTooHard`, `setFailed`, `setStepDown`, `setStepUp`, `plannedSetsDone`.
  - They are kept apart from `CoachReasonCode`, so the v1 UI's exhaustive switches stay untouched until N2 adds strings.
  - `NextSetAdvice` also carries `typicalDrop`, `dropLearned` and `plannedSets` for the Why sheet.
- **Tunable:** `NextSetConfig`, reached as `CoachConfig.nextSet`. Three defaults depart from the first A3 table in `COACH_V2.md`; the backtest chose them (Validation N1). Setting `honestTargets`, `decideOnPrediction` and `failedHolds` to false gives the table exactly as first written.
  - **Honest targets:** a hold asks for `p` even when it is under the range. The first table used `max(lo, p)` after a set in the range.
  - **The prediction decides:** a set inside the range still leads to a lighter weight when the next one is predicted more than a rep under it. The first table held whenever `a ≥ lo`.
  - **A failed set after a good one is an off set:** the weight holds. The first table went 2 steps lighter. In the owner's logs the next set after such a set was at the same weight 15 times out of 15, with normal reps.
  - **RPE is relative** (see Effort above). Absolute thresholds would call most of the owner's sets "RPE 10 = failure".
  - **Fixed steps, not Epley-sized ones:** sizing by Epley lost exact-weight agreement on both windows, because the lifter steps one increment almost every time. It stays a config option (`epleySteps`).

**Not applied:** `COACH_V2.md` A3/A5 also propose two next-session signals: going lighter mid-workout as an implicit "too hard", and an easy RPE on a hit target as a push. Either would change the session suggestions. The `--sets` report only measures them. On the owner's logs the first fires on routine back-off sets (50 times in 3 months), and the second never fires.

### Validation (N1)
Run: `dart run tool/coach_backtest.dart --sets <backup.json> <report.md> [from] [to]`.
- It replays each scored workout set by set, starting from the plan the app would have shown that day (earlier history and ratings).
- After every working set it asks `nextSet`, and compares the advice with the set lifted next.
- Its baseline is the v1 row: the plan's weight and reps for every set.
- Reports go to `~/scratch/coach-v2/`.

| Window (backup of 10 Dec) | Transitions | Advice | Decision agrees | Weight exact | Weight ±1 step | Reps ±1 | Repeated misses |
|---|---|---|---|---|---|---|---|
| Tuning: 12 Aug–11 Nov | 470 | v1 row | 42% | 40% | 80% | 53% | 62 |
| | | A3 as first written | 79% | 73% | 90% | 71% | 0 |
| | | **default** | **83%** | **75%** | **93%** | **75%** | **0** |
| Unseen: 12 Nov–10 Dec | 64 | v1 row | 41% | 38% | 89% | 71% | 5 |
| | | A3 as first written | 78% | 77% | 97% | 80% | 0 |
| | | **default** | **84%** | **83%** | **97%** | **83%** | **0** |

- "Decision" means lighter, same or heavier than the set before. "Reps ±1" is measured at the exact weight only. "Repeated misses" counts asking again, at the same weight, for a target just missed by more than a rep.
- On the tuning window, 73 sets landed 2+ reps short of their target. The v1 row asked for the same target again 35 times; the new advice never did.
- **The learned fatigue model**, against the fixed fallback, adds 2 (tuning) to 6 (unseen) points of decision agreement and 3 to 12 points of reps ±1.
- **RPE** moves the numbers by 1–3 points, in both directions. "Hard" sets came almost only from the first weeks of RPE logging, while the exercise still had under 3 RPEs and the usual defaulted to 9.
- **A learned back-off habit** ("you usually go lighter for set 2") was measured and not built. Only 14 tuning transitions had such a habit, and the advice already agreed with 93% of them.

### 11. The Coach tab: Today hub (coach v2, N3)
The Coach tab replaced Weight in the bottom bar (`COACH_V2.md` B0). Nothing deep-linked to the Weight tab's index. Body weight is logged from a **Log weight** button on Progress → Body Weight, or from Home's quick actions. The pure rules are in `lib/coach/today_plan.dart`; the data is the completed workouts of the last 56 days (`WorkoutRepository.getTrainedSessionsSince`, warm-ups ignored), cached by `CoachProvider.recentSessions` and reloaded whenever workouts change.
- **Next workout** (`TodayPlanner.pick`):
  - A workout counts as a template's when its name matches (ignoring case and outer spaces) **or** it trained at least half of the template's exercises, and at least 2 of them. The owner repeats past workouts instead of starting templates, so 85 of 86 workouts have no name. On the 10 Dec backup the overlap rule tells Pull days (5–7 of the template's 7 exercises) from the other days (0–1).
  - A workout started from a template (`workout_sessions.templateId`, schema v15) counts as that template's only, so of two similar templates the one not done comes next. Workouts of a deleted template go by the name and exercise rule.
  - **Rotation off (default):** the templates done in the window are the rotation; the others compete only when none was done.
  - Score = days since last done (capped at 14, also used for "not done") + mean days of rest of the template's muscle groups (a group counts as rested after 7 days). Highest wins; ties go to the template listed first.
  - **Rotation on** (Templates → Rotation, `user_profiles.templateRotation`, plan 4 T4): the template after the one done last, in the Templates list's order (drag to reorder, `workout_templates.sortOrder`), wrapping around; the first one when none was done in the window. No scores.
  - The card shows the template, "Last done n days ago" (or "Not done in the last 8 weeks"), the muscle rest, up to 6 exercises with their **session** target (`CoachReport.suggestion`, the same target as the workout row's set 1), and **Start workout** (`WorkoutProvider.startWorkoutFromTemplate`; nothing is pre-filled). With a workout in progress the button is **Continue workout**.
  - The weekly volume gap (B2) joins the score in N4.
- **Lift board:** every exercise the coach supports that has a working set in the window. Order (`TodayPlanner.boardRank`): deload due, deloading, stalled, back from a break (a `welcomeBack` reason), progressing, holding, baseline; then the most recently trained first. No-data and unsupported lifts are left out. Each row shows the status chip ("Deload due" and "Back from a break" are board-only labels), the session target, and the 4-week change of the e1RM. Tapping a row opens Exercise details.
- **States:** same-shape placeholders while the sessions or a report load; "No templates yet" with a link to Templates; with the coach off the tab stays and shows "Coach is off" with a button to Settings.

### 12. The weekly review (coach v2, N4)
A card on the Coach tab between the next workout and the lift board. Computed on demand by `WeeklyReviewer.review` (`lib/coach/weekly_review.dart`) from the same 56-day window, plus the "New best" sets of that window (`WorkoutRepository.getPersonalRecordsSince`). The only stored state is the dismissals.
- **Week:** Monday to Sunday, like the Home ring ("Resets Monday"); `firstWeekday` is a parameter. Today counts as elapsed, so on Friday 5 of 7 days are gone and 3 are left. Dates follow the locale ("Week of Dec 7" / "Settimana del 7 dic").
- **Usual:** the mean over the previous 4 weeks **that had at least one workout**, so a break week doesn't lower it. Fewer than 2 such weeks: no usual, no nudges, a short explanation instead.
- **Deload weeks** (started or detected, § 13) are left out of the usual, and older weeks take their place, up to 7 weeks back (what the 56-day window always holds in full). A week counts as one when the deload covers at least 4 of its 7 days, so a deload from Thursday to Wednesday takes out one week, not two. The card says how many were skipped. The review waits until the deload weeks are known.
- **Sets per muscle group:** every working set counts fully for each group its exercise lists, as the Analytics tab counts them. Untagged exercises count as workouts only. Rows run from the most usual group down; 6 are shown until "Show all". The 10–20 sets a week guideline is a hint line, never a rule.
- **Tiles:** workouts (with "usually n"), new bests this week (up to 3 listed), stalled lifts (reports that say stalled).
- **Suggestions** (at most 3, most severe first; severity = how far behind, as a share of the usual):
  - *A group behind its pace:* usual ≥ 4 sets, and this week's sets below `usual × elapsed/7` by more than 3 sets or 40% of the usual, whichever is larger. Action: **repeat the most recent workout that trained the group properly** (at least half of the most the group got in any one workout of the window), via `WorkoutProvider.duplicateWorkout`. When that workout was started from a template that still exists, the action starts the template instead (plan 4 T3), so the plan the lifter edits is the one that runs. A deload week's workouts are only repeated when no other trained the group. Groups the same workout trains fold into one nudge ("Also behind: Triceps, Shoulders"). At most 2 such nudges.
  - *Not before its day:* a group trained on at most one day in each usual week isn't behind until that weekday comes (the median of those days). Legs every Thursday aren't behind on Wednesday; on Thursday they are. Its gap still counts in the next-workout pick.
  - *Fewer workouts than usual:* usual ≥ 2, and this week's count below `usual × elapsed/7` by more than 1. Only when no group nudge fired, since that one already says "train". Action: start the next-workout pick's template, or repeat the latest workout without templates.
  - *Deload due:* the lifts whose report recommends a deload; the nudge names the one stalled longest, and opens it.
- **Never nag:** the replay of the owner's history (1 Oct–11 Dec) nudges on 17 of 72 days. Steady 4-a-week weeks get none except three days in early October; the nudges come in the break weeks (17–22 Nov, 2–11 Dec). The tap targets are the owner's own workouts, since 85 of 86 have no name.
- **Hide until next week:** stored in SharedPreferences (`CoachReviewStore`, key `coach_review_dismissed`, entries `<week start>|<key>`; other weeks are dropped on the next write). It is per-device UI state, so it never travels in a backup. Hiding a merged group nudge hides every group in it, so the same advice doesn't come straight back under the next group's name (found on the emulator). Hiding a group nudge doesn't bring back the workouts nudge.
- **The next-workout pick** (§ 11) also weighs the gap: + 3 days × the mean of its groups' `volumeGaps` (0 on pace, 1 nothing yet).

### 13. Deload weeks across lifts (coach v2, N5)
v1 deloads one lift at a time (§ 7). N5 adds a whole-body week (`COACH_V2.md` B3). The pure rules are in `lib/coach/deload_week.dart` (`DeloadWeekPlanner`) and in `ProgressionEngine.analyze`, which takes optional `deloadWeeks` (`DeloadWindow`: local midnight start, inclusive, to end, exclusive). The banner and strip are `lib/widgets/coach/deload_planner.dart`, at the top of the Today hub.
- **Main lifts:** the 6 supported lifts with the most sessions in the 56-day window; ties go to the most recently trained, then the lower id.
- **Recommendation:** at least 3 of the main lifts have a report that says stalled. Never while a week runs, nor within 28 days after one ended. A week ended within its first 2 days was called off and holds nothing back. The banner ("3 of your 6 main lifts have stalled", the lifts named) offers **Start deload week** and **Not now** (hidden until next week, stored like the review's dismissals under the key `deloadWeek`).
- **During the week** (7 days from the day it starts): every suggestion is a deload, 10% lighter at the bottom of the range (or, with nothing lighter to load, the same weight for fewer reps than last time: at least two a side), with about a third fewer sets and 2–3 reps in reserve. That is the v1 deload advice, reason `deloadWeek` with the days left after today. A lift that would resume after its own deload during the week deloads with the others, from the weight it would resume at (found on the emulator: Bayesian Curls showed its normal target mid-week). Inside the week a session is compared only with the sessions before the week, and with no other deload, so a lift's second light session is still a deload. A session in the week is a deload when it is light by § 7's rule, or when it is no more than the coach asked for that day: its weight or less, for no more reps in any set. So a lift with nothing lighter to load has its deload by the reps, and one whose weight has just gone up isn't judged by the lower weights before it. More is training. A lift with fewer than 3 sessions repeats its last weight for the bottom of its reps (all since engine version 6). A deload also covers a break, so `welcomeBack` doesn't stack on it. The weekly review stays quiet: no volume, sessions or per-lift deload nudges.
- **After the week:** a lift that was stalled or regressing before it restarts one step lower, like after its own deload. The others resume at their working weight (reason `deloadWeekDone`, "Deload week done. Back to 92.5 kg."). A lift not trained at all in the week has rested, which counts as its deload (since engine version 4, for a week of at least 4 days): a stalled one restarts one step lower too, and its comparison window starts again.
- **The banner while a week runs:** what the week means, when normal progression resumes, and a calendar strip of the 7 days plus the resume day (today outlined). A week the lifter started can be ended early (**End deload week**, with a confirm dialog); the end becomes today. If it was the last week of a training block, the block is over as well.
- **Where the weeks come from** (as built, against B3's "stateless"):
  - *Started weeks* are stored in SharedPreferences (`CoachReviewStore`, key `coach_deload_weeks`, entries `<start>|<end>`, forgotten after 180 days). They are per-device, so they don't travel in a backup.
  - *Detected weeks* cover a restored backup: a calendar week (Monday start) where at least 3 lifts had a light session (`ProgressionEngine.lightSessionDates`) and those were at least 40% of the lifts trained that week. Light sessions compared with sessions behind a break don't count, because the ramp back after a layoff is light too. On the owner's three backups this detects no week; the July lows were the ramp back after a 26-day break.
  - `CoachProvider` merges both (a started week wins over an overlapping detected one) and passes them to every report; starting or ending a week re-plans every report.
- **Who else uses the weeks:** Progress and the heatmap read the same merged set from `CoachProvider`, and none while the coach is off (`CALCULATIONS.md` § 5). They never detect a week themselves. `isDeloadWeek` is the one rule for a whole calendar week (at least 4 of its 7 days), for the weekly review and Analytics.
- **Regression guard:** without windows, `analyze` is the per-lift rules exactly, and the session backtest reports stay byte-identical on all three baselines. The backtest passes no windows.

### 14. Readiness check-in and coach reset (coach v2, N6)
`COACH_V2.md` B4–B5. The pure rules are in `lib/coach/readiness.dart` (`ReadinessModel`) and `ProgressionEngine.withReadiness`; the card is `lib/widgets/coach/readiness_check_in_card.dart`, the reset dialog `lib/widgets/coach/coach_reset.dart`.
- **Asking:** Settings → Workout → **Ask how I feel before workouts** (`user_profiles.readinessPrompt`, schema v12, off by default; shown only with the coach on). A workout then opens with a card at the top: Sleep (Poorly / OK / Well), Soreness (Very sore / A bit / Fresh), Energy (Low / OK / High), one tap each, **Save** once all three are answered, or **Skip**. It goes away after Save or Skip and never shows once the workout has a set. Skip isn't stored, so a restart before the first set asks again.
- **Stored:** the `readiness` table (schema v12): one row per workout (`workoutSessionId` unique), the date, the three answers 1–3 and the score. In backups; removed with its workout (cancel or delete) and by Clear All Data.
- **Score:** the three answers around their middle, summed, capped at −2…+2. A **low day** is −1 or less, so one bad answer is enough unless another is good.
- **Effect:** on a low day the session plan (`CoachReport.suggestion`, the workout row's set 1 and the anchor of `nextSet`) goes **one step lighter** on the lift's load grid, same reps. Never heavier, never more than one step, never on a deload. The row says why under the target: "Slept badly, so start one step lighter." (or "Still sore", "Low on energy", "A rough day" when several answers are bad). The rating prompt then asks about the lighter target. With no check-in, or a day that isn't low, the report is untouched; the next-session suggestion, the coach card and the Coach tab never change.
- **Calibration** (`ReadinessModel.calibrate`, the same shape as the ratings' in § 8b):
  - Each past low day of a completed workout is evidence from −1 to +1: its **performance** (the mean change of each lift's top-set e1RM against that lift's previous session within 42 days) against the mean of the lifter's other check-in days (0 with fewer than 2), scaled so 3% worse counts fully as "it hurt". That day's ratings move it by 0.5 × their mean ("too easy" says it didn't hurt). A low day with neither is skipped. Since engine version 4, what was lifted in a deload week is left out (light on purpose), and a light session isn't the "previous session" of the next one; on its own day it counts, since going lighter is what a low day does.
  - Belief = recency-weighted mean of the last 6 (each older one × 0.75) × confidence `min(1, n/3)` + the prior (+1, "low days hurt") × the rest. The shift applies while the belief is above 0.
  - When it doesn't, the row says so instead: "Not your best day, but your low days usually go fine (4 so far), so the plan stays."
- **Reset what the coach learned:** in the Why sheet's "What the coach learned" section when the exercise has ratings (deletes that exercise's `coach_feedback` rows), and in Settings → Workout for all of them. Both confirm first with the count ("Your 4 ratings of the suggestions for Lat Machine will be deleted…"), then every report re-plans. Workouts and check-ins stay. Settings → Backups can undo it for 7 days (`BackupService.resetCoachUndoable`).
- **Regression guard:** none of this runs in `analyze`, so the session backtest reports stay byte-identical on all three baselines.

### 15. Training goals and blocks (coach v2, N9)
`COACH_V2.md` B6. The goal is `lib/coach/coach_goal.dart` (`CoachGoal`) and `CoachConfig.forGoal`; the block is `lib/coach/training_block.dart`; the widgets are `lib/widgets/coach/coach_goal_picker.dart` and `training_block_card.dart`.
- **Goal:** Settings → Workout → **Training goal** (shown with the coach on; `user_profiles.coachGoal`, schema v13, default `balanced`, in backups). It only tunes the rules; `CoachProvider` swaps the engine when it changes and every report re-plans.

  | Goal | Rep range | Progression | Deload |
  |---|---|---|---|
  | Balanced | as learned | as above | a deload week when 3 of the 6 main lifts stall |
  | Strength | top × 0.75, kept in 5–8 | two steps from the top + 2 reps | when 2 of 6 stall |
  | Size | top kept in 10–15 | as above | as above |
  | Maintain | as learned | set 2 must reach the top too; never two steps | stall blocks span 42 days; no deload-week advice |

  A moved range's bottom follows the learned-range rule (top − max(2, 20% of the top)); a range the goal leaves alone keeps its bottom, so the 8–12 default stays 8–12 under Size (and becomes 6–8 under Strength). Sets are still **scored** on the lifter's own range (the 1RM-or-index choice and the e1RM rep cap use the range before the goal), so the trend and bests don't move with the goal. A stall still shows only when the suggestion isn't to add weight (§ 6), so a goal can turn one into "add weight": under Strength, a lift done for 16 reps is far above its new range (seen on the owner's Low Row, even per side: 8 a side against 4–6). "Pushing" ratings never bring the two-step threshold below +2. The coach card and the Why sheet say when the goal moved the range: "Rep range 4–6 for your goal (Strength), your usual top is 8".
- **Reps counted for both sides:** one-arm and alternating lifts are often logged as the total (the owner's Low Row, Lat Pulley (Single Arm), Bayesian, Hammer and inclined-seat curls: 16 = 8 a side). The exercise form's **Reps count both sides** switch (`exercises.repsBothSides`, schema v14, off) makes the goal work on half the reps and double back, so Low Row under Strength is 8–12 logged (4–6 a side) instead of 6–8 (3–4 a side), and under Size 16–20 (8–10 a side). The range line adds the per-side numbers. Since engine version 2 the flag counts under every goal and in every rep threshold (rule 1).
- **Switching goal mid-history:** the first session after switching to Strength usually adds weight, often two steps (8 reps against a 4–6 range is +2). That is the point of the goal: a 6-rep max is heavier than an 8-rep one. Size holds the weight and asks for more reps.
- **Training block:** Coach tab → Training block → **Plan a block**: the goal (saved if changed), 4, 5 or 6 weeks, a preview strip and "Weeks 1–4: normal training. Week 5: deload, from Fri, Jan 8." **Start block** saves the block from today (SharedPreferences `coach_block`, `<start>|<weeks>`, per-device like the deload weeks) and its last week as a planned deload week, so § 13 runs that week unchanged (the engine's deload rules, the calendar strip, End deload week).
  - While the block builds (weeks 1 to n−1) the card shows "Strength block · week 2 of 5", when the deload week starts, a strip of the weeks (done, current, the deload week last) and **End block** (confirm). Ending it drops a deload week that hasn't started, or ends a running one today. Starting a new block replaces the old one the same way.
  - From the deload week on the card steps aside for the deload planner; once the block is over it offers "Plan a block" again.
  - The cross-lift deload advice stays quiet while a block runs, because the block already ends in a deload week. Per-lift deloads (§ 7) are unchanged.
- **Regression guard:** Balanced is `const CoachConfig()`, so the session backtest reports stay byte-identical on all three baselines. No goal backtest: the backtest scores against what the owner lifted, and that followed no goal.

### 16. Bodyweight and assisted lifts (plan 5)
`docs/plans/05-bodyweight-lifts.md` B2. The adapter is `lib/coach/body_load.dart` (`BodyLoad`); `CoachService.analyse` applies it, `CoachProvider` runs the readiness shift and the next set on its engine side.
- **Load type:** `exercises.loadType` (schema v17): `external` (as before), `bodyweight` (the logged weight is added load, 0 = none, and anything under 1 kg reads as 0, so the owner's 0.1 kg pull-ups work without a rewrite) or `assisted` (the logged weight is the assistance; more is easier). External lifts never reach the adapter, so their reports can't move.
- **Effective load:** the engine runs unchanged on body weight + added, or body weight − assistance, with stack equipment whose floor is the body weight (`BodyLoad.equipment`; a barbell's plates don't apply). Out of it, every weight goes back to what the lifter logs: the suggestion, the deload, the last top set, the reasons' weights. Steps stay plain amounts. The trend (e1RM, the lift board's 4-week change) stays on effective load: body weight is part of what is lifted.
- **One body weight per plan:** the entry nearest the plan's date within 14 days; otherwise the latest before it; otherwise the nearest at all; otherwise the profile's weight. It is used for the **whole** history, not per session: a 1 kg swing on the scale would otherwise read as a lighter or heavier set, which the rules take for a stall, a light session or a new best. So the rules see exactly the logged changes shifted by a constant, and the step ladder is the logged one. Records stay on the logged numbers (a set at an added weight), so losing body weight never makes a fake record. No body weight at all: the lift is unsupported and the card says to log one.
- **Rules on top of the engine's:**

  | Case | Engine says | Coach says |
  |---|---|---|
  | Bodyweight, never logged with added load, top set < cap | add weight | one more rep: `addReps`, same weight, target top + 1 (`bodyweightMoreReps`, which replaces the reason to add weight) |
  | Same, after a break, on a low day or late in the workout | add weight, less a cut | body weight in the engine's range (`repeat`): not the day for a rep record, nor for a first added plate. After a break the text says "fewer reps", as no percentage can be taken off |
  | Same, top set ≥ cap | add weight | add weight from the grid, 2.5 kg default (`bodyweightAddLoad`) |
  | Bodyweight with added load before | anything | as the engine, on the added weight |
  | Assisted | add weight | less assistance by a step |
  | Assisted, the next step reaches 0 or less | add weight | 0 assistance, and "switch this lift to Bodyweight" (`assistanceDone`) |
  | Any, below 0 (a deload under body weight) | lighter | 0 added (never negative) |

  The cap is `CoachConfig.bodyweightRepCap`: 15, and 12 under the Strength goal.
- **In the workout:** `nextSet` measures today's sets against the plan as shown (`BodyLoad.planAsShown`): where the coach asks for one more rep, that is body weight and that rep, not the added weight the engine had in mind. Today's sets go to it on effective load and the advice comes back logged, so a lighter assisted set is **more** assistance. The readiness shift works the same way. Ratings store the suggestion as shown (logged) and are converted back in.
- **Text:** `CoachText` writes a bodyweight load as "BW + 10 kg" (or "BW" for none; "Corpo + 10 kg" in Italian) and an assisted one as "BW − 25 kg"; steps stay "2.5 kg".
- **Across lifts** (since engine version 2): the deload detection (§ 13) and the check-in calibration (§ 14) compare these lifts on effective load too (`BodyLoad.acrossLifts`), so less assistance is progress and not a light session, and more assistance in a deload week counts as one. The body weight is the one at the lift's **last session**, so a later weigh-in can't change a past week. Without a body weight the lift is left out, as the coach doesn't steer it either.
- **Not changed:** the default and `--sets` backtests only score external lifts.
- **Replay:** `dart run tool/coach_backtest.dart --bodyweight <backup> <report> [name...]` replays the lifts stored as bodyweight or assisted, or, in an older backup, every lift logged only under 1 kg, on the backup's body-weight log. On the owner's 10 Dec backup (Pull-ups, 11 scored sessions, two body-weight entries): the plan's weight always matched, its rep target was hit 82% of the time and missed by one rep the rest. It mostly says "repeat 10, 2nd set one more", because the owner's 2nd set drops 1–2 reps; the rep ladder only starts once the 2nd set reaches 9.
- **Guard:** the five real-data reports and both synthetic ones are byte-identical.

### 17. Confidence (P3-M3)
How much history stands behind a suggestion: High, Moderate or Low, with the reasons that set it (`lib/coach/confidence.dart`, `ConfidenceModel`). No percentages. It is **output only**: neither `analyze` nor `nextSet` reads it, so it can never move a target.

| Level | When |
|---|---|
| Low | nothing to suggest (`unsupported`), a `baseline`, a target cut after a break (`welcomeBack`), or the logging seems to have changed (`loggingChanged`) |
| Moderate | fewer than 12 sessions in the last 12 weeks (`fewSessions`), the last one over 14 days ago (`longGap`), a body weight older than 30 days or taken from the profile (`bodyWeightOld`, `bodyWeightUndated`; bodyweight and assisted lifts only), or the last rating and the rule point different ways (`ratingDisagrees`) |
| High | none of these (`steadyHistory`) |

- **Only the level's own reasons are given:** a Low says why it is low, not what else speaks against it.
- **`ratingDisagrees`:** the last session was rated too hard and the coach still asks for more, or too easy and it asks for less; or the engine already gave way to the rating (`lastRating`). Ratings of a deload don't count.
- **`loggingChanged` is a guess.** No change of load type or "both sides" is dated in the database, so the model looks for its trace in the last 8 top sets: everything since some session at 1.5× the weight of everything before it (or the reverse), or 1.7× the reps on about the same weight, with at least two sessions before the split. A real jump, such as another machine under the same name, looks the same. It fires on under 1% of sessions. The sessions the rules leave aside as light on purpose don't count here (`CoachReport.setAside`: deloads, and a light one on its own; two in a row are the new normal, as for the target), or one light day would make the next target look unsure. The key lifts of Analytics ask the same rule over their whole period (`CALCULATIONS.md`), with two sessions after the split as well.
- **Same place as the target:** `CoachService.analyse` works it out next to the report (`CoachAnalysis.confidence`), on the engine's side for a bodyweight lift. A low check-in shifts the target and leaves the confidence alone.
- **Shown** as one line in the Why sheet, after the reasons ("High confidence: 14 sessions in the last 12 weeks."), and as signal bars on the lift board, with the level as tooltip and screen-reader label.
- **Thresholds** (`ConfidenceConfig`) are set on `--outcomes`, "By confidence level". Reps in target falls and too hard rises from High to Low on both synthetic histories and on the owner's data. High and Moderate are close (1 to 3 points on two of the three); Low is where the difference is. Weight exact orders on the owner's data only: in a baseline the coach repeats the last weight, and so do the synthetic lifters, which makes Low look exact. If reps in target or too hard stop ordering, move the thresholds, not the wording.

### 18. Engine versions
`engineVersion` goes up with every intentional change to what the coach decides.

**Version 6** (2026-12-31). Deload weeks for every lift, and targets in pounds that can be loaded (`docs/plans/13-features-2026-12-31.md`, B2 and B3; §§ 5 and 13). Tests in `test/coach/engine_v6_test.dart` and `pounds_test.dart`.
- **A lift that can't get lighter** (body weight, an empty bar, the lightest dumbbell) has had its deload when it is done in the week at that weight for no more reps than the coach asked for. Before, only 92.5% of the usual weight or less counted, so such a lift never qualified: its easy week read as a bad one, a belted pull-up went on from body weight, and a stalled lift was told to deload again the day after the week. More reps than asked is training, and stays a normal session.
- **A lift with one or two sessions** repeats its last weight for the bottom of its own reps in an active week, instead of "one more rep". Its status stays "baseline" and its confidence low.
- **Two weeks close together:** the usual weight a week's sessions are compared with leaves out every other deload, not only the week's own.
- **The reason** says "same weight, fewer reps" when nothing comes off, no longer "10% lighter". The reps are then the bottom of the range, and at least two a side under the last top set: push-ups done for 9 with a range of 9 to 11 were asked for 9 again "with 2–3 in the tank" (found on the phone, 31 Dec), and now for 7. A lift's own deload outside a week (§ 7) still asks for the bottom of the range: at the lightest weight that can be what was done last time. So can the reps after a break ("start again with fewer reps"). Both wait for the next engine version.

Without a deload week nothing changes: 40,000 random histories, in kg and in pounds, give the same answer as version 5 in every field, and a test holds a digest of version 5's answers. Of 5,662 random deloads at the lightest weight, done exactly as asked, version 5 saw 1,306 and version 6 all.
- **Synthetic histories.** The first differs in its version line only. The varied one got a case for each rule: pull-ups without the belt at the bottom of the range, curls with an empty bar, and push-ups that go on as always. There, four targets after the two light weeks go from "repeat" to "resume" (pull-ups and curls, once after each); all four fit what was lifted next at least as well. In `--review`, nine days after the planned week lose a second "deload" (one for the pull-ups, eight for the curls), and on twelve the nudge names the push-ups, which did train through the week, instead of the pull-ups. In `--context` one more target after such a week can go a step lighter. `--outcomes`: "too hard" is the same in every row.
- **The owner's logs hold no bodyweight lift and no deload week:** all ten reports differ in the version line alone. So these rules are proven on made-up histories only.
- **A lift whose weight has just gone up** (B3). The week asks for 10% less than the last weight (47.5 → 42.5 kg), but the session was judged by the median of the last four (45 kg: 94%), so it was no deload. Now whatever is no more than the coach asked for is one. Of 4,622 random deloads above the lightest weight, done exactly as asked, 436 weren't seen before, and all are now. It is measured from the weight the plan builds on, so two sessions at a new lower weight count as the usual, and it takes every set: 8, 12 and 16 reps where 8 were asked is training. No report moves, made-up or real.
- **Pounds** (B3, D9 of `CALCULATIONS.md`). Of 13,821 random targets after a change from kilograms, 3,386 couldn't be loaded before ("230.46 lb"); all can now, and nothing moves for who logs in one unit only. `--pounds` lists the targets of a made-up lifter who changes in the middle: 238 of 238 can be loaded, and a weight that is kept stays within 0.48 of a step. The owner uses kilograms, so this is proven on made-up histories only.

**Tried for version 7 and left out** (2026-12-31, plan 13 B4): the effort of the top set against the lift's usual one, the median of its last 8 top sets with an RPE, from 4 on. One rep short of the top of the range at 1.5 easier than usual counted as the top; the top at 1 harder than usual asked for the same weight once more. The pass mark was set first: at least 40 targets changed, 15 of them the owner's, "too hard" no higher, and weight or reps in target 5 points better.
- 21 targets changed on both made-up histories, **none on the owner's** 196 top sets with an RPE (14 October to 29 December). On the 21 the exact weight fell from 62% to 38%; "too hard" went from 3 to 0, as it does for any rule that asks for less. The first half of the rule never fired.
- Why: two in three of the owner's top sets are at 9.5 or 10, so nothing can be 1 harder than usual, and an easy one is nearly always one that reached the top anyway. Smaller margins (1 easier, 0.5 harder) change one target of theirs.
- So the RPE stays what it is: read inside a workout (§ 10), not for the next one. To try again with twice as many rated sets, about 1,000.

**Version 5** (2026-12-30). One rule, from the third audit (`docs/plans/12-audit-2026-12-30.md`, B22). Tests in `test/coach/engine_v5_test.dart`. **A bodyweight lift never done with added load** stays at body weight whenever something took a step back off (§ 16). Before, on a light lifter (about 42 kg or less) the cut after a break was smaller than the two steps earned, so the coach said "add 2.5 kg" and "start 5% lighter" together; at any body weight it quoted the percentage although nothing had been taken off. Every report, synthetic and on the owner's logs, differs from version 4 in its version line alone: none of them has such a lift coming back from a break.

**Version 4** (2026-12-29). From an audit of the whole app, each claim checked against the code first. Tests in `test/coach/engine_v4_test.dart`. What moved:
- **Windows of days count calendar days.** They were counted in hours, so the session exactly 3, 6 or 12 weeks back counted or not depending on whether today's workout started a little earlier or later than that one, or on a clock change.
- **A deload week spent resting** counts as the lift's deload (§ 13). Before, a stalled lift was told to deload again the day after.
- **An assisted lift** stops at no assistance inside the engine as well. After a double step past it, a low day took a step off and still said 0.
- **The next set** of a bodyweight lift is measured against the rep it was asked for (§ 16). It used to be compared with an added weight nobody had seen, so a missed target went unnoticed.
- **The check-in calibration** leaves deload weeks out (§ 14).
- **The weekly review** folds two groups into one nudge when they would start the same template, and the confidence reads the rating of the workout the plan builds on.

On the owner's logs the totals of the tuning, holdout and `--outcomes` reports are the same as in version 3 (419 sessions: 60% decision, 56% exact weight, 86% reps in target, 34 too hard). One target of the holdout's 71 and one deload call of the tuning window's 235 change.

**Version 3** (2026-12-23, 1.24.0). A lift's place in the workout can move the workout's target by one step (§ 19). `analyze` and `nextSet` are unchanged: every report that uses only them differs from version 2 in its version line alone. On the owner's logs, `--outcomes` (15 May–9 Dec, 419 sessions) goes from 54% to 56% on the exact weight, from 85% to 86% on reps in target ±1, and from 38 to 34 sessions that were too hard.

**Version 2** (2026-12-22, 1.21.0). Found while reviewing a proposed rewrite of the coach; each was checked against the code, has a test in `test/coach/engine_v2_test.dart` or `load_grid_test.dart`, and was kept only when the reports on the owner's logs held or got better. The rules above are the current ones. What moved:
- **Reps counted for both sides** are ruled per side under every goal, not only when the goal moves the range.
- **Coming back from a break:** the welcome-back session is a step taken, not a light session to ignore. Before, the coach asked for 90 kg, got it, then went back to 100.
- **Deloads:** they no longer lower the 4-week change, a break isn't cut on top of one, and misses on both sides of one aren't "two in a row".
- **A new best is never a stall**, even when a better one has aged out of the 12 weeks.
- **The floor:** no weight under the empty bar, the lightest weight used, or body weight. Before, a cut on a light stack could suggest 0 kg.
- **Steps** of 7.5 and 10 kg (15 and 20 lb) can be learned, and a 20 kg bar is 45 lb with pound plates.
- **Ratings** belong to their workout, "too easy" under the range doesn't add weight, and one "too hard" doesn't carry over to later, lighter sets.
- **Next set:** after a jump that was too big it goes back to the weight that worked; a failed light set never asks for more than the range.
- **Body weight:** a break or a low day no longer asks for a rep record, and "one more rep" doesn't sit next to "time to add weight".
- **Deload weeks and check-ins** read bodyweight and assisted lifts on effective load, and a check-in's performance counts both-sides reps per side. In the `--deload` report on the synthetic history the five weeks where less help on the assisted pull-up read as light are gone, and it now counts as light in both real deload weeks, so both calendar weeks of the planned one are detected. The owner's logs have no such lift: nothing moves.
- **The weekly review's usual** leaves deload weeks out (§ 12): they made the weeks after look better than they were. In the `--review` report on the synthetic history only weeks after a deload week move, for example back from 13.8 to 15 sets.
- **A group with one day a week** isn't behind before that day. In the same report 25 days lose a "Legs" nudge: 23 were the day before Legs was trained, and in the other two weeks, when Legs was skipped, the nudge comes on the Thursday. The owner's logs have no deload week and no such nudge: nothing moves.
- **Next workout and deload advice:** a workout started from a template counts for that one only, and a deload week called off within 2 days doesn't hold back the next one. No report moves.

| Owner's logs, version 1 → 2 | Scored | Decision agrees | Weight exact | Weight within 1 step |
|---|---|---|---|---|
| Tuning: 20 Jul–20 Oct | 235 | 58% → 58% | 51% → 53% | 88% → 90% |
| Unseen: 21 Oct–11 Nov | 71 | 49% → 49% | 48% → 49% | 93% → 94% |

In the `--outcomes` report (15 May–9 Dec) the exact weight goes from 53% to 54% and reps in target ±1 from 84% to 85%. "Too hard" stays at 38 sessions and "too easy" at 0. Lifts whose target went up, down and up again fall from 2 to 0. The `--sets` default row is unchanged.

### 19. Workout context (P3-M6)
A lift done after other work for the same muscles is weaker than the same lift done fresh. The rules are in `lib/coach/workout_context.dart` and `ProgressionEngine.withContext`; `CoachService.contextHistory` reads the past orders. Like the check-in it runs **after** `analyze`, which never sees it.
- **Context of a lift in a workout** (`WorkoutContext`), from the working sets logged before its own first one: its position, the earlier sets that share a muscle group with it, and those same sets weighted by overlap (shared groups ÷ the lift's groups). Pushdowns before a bench press (chest, triceps, shoulders) count a third each; bench sets before pushdowns count whole. In a superset only the sets before the lift started count, and warm-ups never do. A lift without muscle groups is never moved. The groups are read as they are now, so editing them changes the past too.
- **What it costs** (`ContextModel`): every session's top-set e1RM against the lift's mean over up to 3 sessions in the 42 days before, by how many more weighted sets came before it. One line through all lifts gives the change per set, separate from what the lifter gains anyway; each lift's own number is pulled toward it while it has little variation. Light sessions, deload weeks and changes over 20% are left out.
- **It moves nothing** until 12 sessions were at a clearly different place (1.5+ weighted sets away) and the cost is at least 2 standard errors from zero.
- **The shift** compares today with the session the plan builds on (`CoachReport.basisWorkoutId`: the last one, or the one before a light session or a deload):
  - about the same place: nothing, and nothing is said;
  - later, and the expected loss is worth half a load step or more: **one step lighter**, same reps (`contextLighter`);
  - earlier, and the expected gain is worth a whole step: **one step heavier** (`contextHeavier`). Not after a missed target, a break, a deload or on a low day, not for a bodyweight lift never done with added load, and not past zero assistance;
  - otherwise the plan stays, and only the Why sheet says so (`contextIgnored`).
  - Never on a deload or a baseline. With a low check-in the target moves at most two steps.
- **In the workout** the target follows the sets logged, edited or deleted so far, without reading the history again. It is fixed once the lift has its first working set. In a workout logged after the fact it doesn't apply, like the check-in.
- **The next-workout card** assumes the template's order and set counts (the lifter's usual number where the template has none), and says so when that moved a target. The coach card and the lift board don't know an order and show the plain plan.
- **Measured** with `dart run tool/coach_backtest.dart --context <backup> <report> [holdout from]`. "Fits" scores the reps a top set was worth at the target's weight, whatever weight was lifted, because the lifter never saw these targets.

  | | Cost per set | Std errors | Moved | Those that fit, before → after |
  |---|---|---|---|---|
  | Owner's logs, tuning (to 11 Nov) | −0.9% | 4.4 | 10 lighter, 2 heavier of 379 | lighter 50% → 90%, heavier 50% → 50% |
  | Owner's logs, holdout (from 12 Nov) | | | 2 lighter of 40 | 50% → 100% |
  | Synthetic, tuning | −1.3% (1.2% was built in) | 15.9 | 40 lighter, 10 heavier of 300 | lighter 65% → 68%, heavier 80% → 90% |
  | Synthetic, holdout | | | 16 lighter, 3 heavier of 126 | lighter 63% → 63%, heavier 33% → 67% |

  Over all sessions the owner's holdout goes from 68% to 73% on the exact weight and from 85% to 86% on reps in target. The synthetic holdout goes from 75% to 78% on reps in target, and from 56% to 50% on the exact weight: that lifter always loads last time's weight, whatever came before, so any shift counts against it.
- **How sure:** the cost is well established, the benefit less so. Few of the owner's sessions move (12 of 419), only 2 of them in the holdout. The thresholds were compared on both windows at once, so the holdout isn't fully blind. Check again with a few more months of logs.
- **Tried and dropped** (owner's logs, tuning window): counting only hard sets (4.2 standard errors against 4.4), all earlier sets whatever they trained (2.4), and the position alone (1.4). The heavier shift at half a step made the synthetic targets too hard (fits 81% → 65%).

### 20. Linear training blocks (plan 13, G2)
The numbers were read by the owner before any code (1 Jan 2027: linear as below with its limit on strength, no wave). A training block (§ 15) has steady weeks, as before and by default, byte for byte, or **linear** ones. Code: `LinearBlock` in `lib/coach/training_block.dart`, `ProgressionEngine._linearTarget`.
- **Where it applies:** the main lifts (§ 13) of the eight weeks before the block started, the same ones to its end, whose range ends at 12 reps or fewer, a side. Above that the 1RM formula is too rough to turn 16 reps into 8, so those lifts stay steady, and so do all the others, and a bodyweight lift never done with added load. The plan sheet and the card name the ones that follow it.
- **What a week asks:** reps, and how much easier than the lifter's best it is, in reps. 0 is as good as the best of the last 6 weeks, +1 is one rep easier, −1 one rep better. *Top* is the top of the lift's own range (§§ 1 and 15).

  | Linear, weeks in all | 1 | 2 | 3 | 4 | 5 | Last |
  |---|---|---|---|---|---|---|
  | 4 | top + 2, +1 | top, 0 | top − 2, −1 | | | deload |
  | 5 | top + 2, +1 | top, 0 | top − 2, 0 | top − 3, −1 | | deload |
  | 6 | top + 2, +1 | top + 1, +1 | top, 0 | top − 2, 0 | top − 3, −1 | deload |

  Never under 3 reps a side.
- **The weight:** the best e1RM of the last 42 days (not of a deload or a light session) ÷ (1 + (reps + easier) ÷ 30), to the **nearest** loadable weight; then the reps that weight is worth, within 2 of the week's. Always rounding down gave "70 × 7, then 70 × 5" on a lift that moves in steps of 5 kg.
- **The limits:** never more than one rep better than the best, and never more than 10% over the heaviest weight lifted before the block (one step, where a step is more). The plan said "the best plus one step". For someone who always does 8 reps that stops the heavy weeks from being heavy: 5 reps are about 9% heavier than 8 at the same strength.
- **With the other rules:** it takes the place of the plain target at the end of `analyze`; then a break's "welcome back" cut, the check-in (§ 14) and the order of the workout (§ 19) act on it as always, except that an early place adds no weight. A week that was missed is not made up for: the calendar goes on, and the weights follow the best that was really lifted. Two targets missed in a row (each judged by the best known that day) make the rest of the block a step lighter. No stall and no deload of a single lift is called in it, and its sessions aren't rated: they are easy or hard on purpose.
- **In the workout** (§ 10) the week's reps are the range, or a set of 4 would read as a miss.
- **What the weeks leave in the history.** They are light or heavy on purpose, which the history can't say, so the store keeps every linear block for 180 days, ended early or not (`coach_linear_blocks`, in backups; apart from `coach_block`, whose older readers take a third part there for no block at all). On those sessions:
  - light means worth less too, reps counted, as with a range of the lifter's own (§ 21). Without this the first week was a deload, and of three lifts or more a deload week across lifts (§ 13);
  - their reps don't count for the learned range (§ 1), nor their weights for the learned step (§ 5): a block goes up several steps at a time. Both are read as if the block weren't there, so neither changes while it runs.
- **After it** (reason `blockDone`): the best e1RM of the last 42 days at the top of the lift's own range, to the nearest loadable weight, never over the last one lifted. 102.5 kg × 6 comes back as 97.5 × 6–8, where it was 95 before.
- **What speaks for it, and how much:**
  - Periodized against not, at the same volume: a small gain in 1RM (effect size 0.31, 95% CI 0.04 to 0.57), none that can be told in muscle size (0.13, −0.10 to 0.36). [Moesgaard et al. 2022](https://pubmed.ncbi.nlm.nih.gov/35044672/), 35 studies. So it is for strength, and the app says that.
  - In the same paper, changing within the week beat linear for trained lifters (0.31, 0.02 to 0.61). Linear does not do that. A later [preprint](https://www.preprints.org/manuscript/202612.0109), not reviewed, says that result rests on one trial.
  - Stopping a few reps short costs no strength that can be told ([Robinson et al. 2024](https://sportrxiv.org/index.php/server/preprint/view/295)): hence the easier first weeks.
  - **The weeks themselves are a choice, not a finding:** no study compares these numbers with others. Read from abstracts and summaries, not from the full papers.
- **Left out: the wave** (three weeks that climb, repeated a little heavier). It needs 7 weeks to go round twice, isn't shown to work better, and with steps of 5 or 10 kg it mostly repeats the same weights. The numbers it was drafted with are in the history of this file (1 Jan 2027).
- **On lifts with coarse steps** (10 kg, or 2.5 kg on 40) a whole block holds two or three different weights, so it differs little from a steady one.

### 21. The lifter's own targets (plan 13, G1)
`exercises.restSeconds`, `repMin`, `repMax` and `targetRpe` (schema v20), set in the exercise form under **Your targets**; the rest also in the timer's sheet ("Keep 02:45 for Squat"). All optional. Empty is the coach as before, byte for byte, so the engine version stays 6.
- **Rep range** (`OwnReps`, a side when the reps count both): takes the place of the learned one (§ 1), and the goal's limits (§ 15) don't apply. It isn't stretched by 4 reps where a step is a big part of the weight (§ 4), a first session's target stays inside it, and a bodyweight lift gets a belt at its top instead of at 15 reps (§ 16). The card and "Why?" say "set by you". Sets still **score** on the reps the lifter does, so the trend and the bests don't move with it.
- **A range above what the lifter does** (its bottom over the learned top): a step at a time would take weeks, so the weight goes at once to the loadable one nearest to what the last set is worth at the bottom of the range (reason `ownRangeLighter`; 60 kg × 8 is worth 54 × 12). One **below** is reached by the normal rule, two steps at a time at most.
- **Light sessions** (§ 2) with a range of one's own: less weight for more reps is what the range asks for, so a session is light only when its top set is worth less too (Epley). Without this, the first session at the new weight was set aside as light, or taken for a deload, and the coach went back up. The same in the deload-week detector, the check-in calibration and the workout context.
- **A deload week done before the range was chosen** stays one: when it was chosen isn't known, so what either range would have asked for counts as easy.
- **Rest:** the lifter's own beats the coach's suggestion and the last one used, in the chip under the target, the timer's sheet and "Start Rest Timer". Starting it doesn't change what the timer opens on for other exercises. The short rest inside a superset stays what it is.
- **Target RPE:** shown beside the target ("92.5 kg × 6–8 at RPE 8") while effort is tracked, never on a deload. In the workout (§ 10) a logged RPE is compared with it instead of with the lifter's usual. The session rules don't read it (B4 failed, § 18).
- **Merging two exercises:** the target's stay.
- **Guard:** `--own` in the backtest tool prints, for a made-up lifter with nine ranges, every target with and without them (`synthetic_own.md`); `own_range_test.dart` follows lifters who do what they are told; `coach_replay_test.dart` holds the replay to the app with them.

## UX
- **Exercise details → Coach card**, the first section above Instructions:
  - **Header:** "Coach", with a status chip: Progressing / Holding / Stalled / Deload.
  - **Headline number:** e1RM (or best set) with its change and the time it really covers (`changeDays`: "+3% in 10 days", "in 9 weeks"), and the last top set as logged ("BW + 10 kg × 8").
  - **Sparkline:** `fl_chart` `LineChart`, minimal, last 12 exposures + moving average, theme colours in light and dark.
  - **"Next session" block:** weight × reps, a one-line reason, and "Rep range 6–8 · learned from your history".
  - **Empty state:** baseline progress dots (n of 3).
  - **Loading state:** a same-height placeholder, so the layout doesn't jump.
- **Workout screen → suggestion row**, above each exercise's `SetInputForm`:
  - It reads, e.g., "Coach · 92.5 kg × 6–8".
  - **Use** fills the weight and reps fields, which is the user's explicit accept. The row then shows the next-set target.
  - **Plates:** on an external lift with the plate switch on, the plates per side under the target ("25 + 10 + 1.25 per side", "Empty bar"), from the same `PlateCalculator`; nothing when the plates can't make the weight.
  - **Warm-up chip** ("Warm-up sets"): before the first working set, on external lifts, it opens the warm-up sheet filled with the target. Not in a deload, for a past workout, once warm-ups are logged, or when there is nothing lighter to load.
  - **Not now** hides the row for this workout (in memory).
  - **Why?** opens a bottom sheet with the reasons + sparkline.
- **Live next set (coach v2, N2):** from the 2nd working set on, the row shows `ProgressionEngine.nextSet` instead of the session plan, through `CoachProvider.nextSetFor` (pure maths on the history cached with the report, recomputed on every build, so edits and deletes re-plan too).
  - "Coach · set 3 · 92.5 kg × 5+" (an open target is "n+"; past the usual set count the label says "(optional)"), with a one-line reason from `CoachText.setHeadline`, and the target animates to each new value.
  - **Rest chip** ("Rest 2:30"): starts the rest timer with the suggested rest through `RestTimerController.start(remember: false)`, so the timer's own remembered duration is untouched. Disabled while a rest runs.
  - **RPE chip** ("Set 2 RPE" / "Set 2 · RPE 9.5"): only with Settings → Track effort (RPE) on. It sets the RPE of the set just logged (`WorkoutProvider.updateSet`, no schema change) and the advice re-plans from it.
  - **Why?** opens on "Why this set": the reason, the step down or up, the usual-sets line, the learned or default rep drop, the usual set count and the suggested rest, then today's plan as before.
  - The rating prompt still rates the session plan. Deloads (planned or started) keep the v1 targets; with no history the session targets stay.
- **Stall/deload banner:** shown in that row, tinted (`tertiaryContainer`):
  - Wording: "Stalled 4 sessions · Deload suggested: 80 kg × 6, easy".
  - Buttons: **Start deload** (switches the row's targets to the deload values) and **Not now**.
  - The same state shows as the chip and a line on the coach card.
- **Visuals:** existing tokens only (`AppSpacing`, `AppRadius`, `NumericTextStyles`, colour scheme roles), no new colours. Bottom sheets pad by `MediaQuery.paddingOf(context).bottom`.

## Free vs Pro
- **Superseded (2026-12-14):** the owner decided nothing goes behind Pro. `feature/pro-unlock` was archived as a bundle outside the repo on 2026-12-15 (roadmap P1-M2) and won't be revived. The coach is free.

## Architecture and files
- **`lib/coach/`** (pure Dart, no Flutter imports):
  - `coach_models.dart`: `CoachSet`, `CoachExposure`, `CoachSuggestion`, `CoachStatus`, `CoachReason`.
  - `load_grid.dart`: learned step, snapping, plate rounding via `PlateCalculator`.
  - `progression_engine.dart`: `CoachReport analyze(exposures, CoachConfig, {required DateTime now, required String unit})`, plus the thin `nextSet` entry (§ 10).
  - `next_set.dart`: `NextSetConfig`, `FatigueModel`, `NextSetPlanner` (§ 10).
  - All thresholds go in `CoachConfig`, so the backtest can tune them.
- **`lib/services/coach_service.dart`:** maps `getExerciseProgressData` rows → exposures and returns a `CoachReport` per exercise.
- **`lib/providers/coach_provider.dart`:**
  - A per-exercise cache, invalidated when a workout completes or sets change.
  - Registered in `main.dart`.
  - Holds the in-memory "Not now" / "Start deload" state.
- **UI:**
  - `lib/widgets/coach/coach_card.dart`, `coach_sparkline.dart`, `coach_suggestion_row.dart`, `coach_why_sheet.dart`.
  - Hooks in `exercise_details_screen.dart` and `workout_screen.dart`, with `SetInputForm` gaining a small "apply values" entry point (key/controller), the only change to it.
- **l10n:**
  - `l10n.yaml` (arb-dir `lib/l10n`, template `app_en.arb`).
  - `flutter_localizations` + `generate: true` in pubspec.
  - `localizationsDelegates`/`supportedLocales: [en]` in `MaterialApp`.
  - Only the coach's strings, with `@key` placeholder metadata. No `app_it.arb`.
- **Backtest:**
  - `tool/coach_backtest.dart`, a pure Dart CLI that takes a backup path as an argument.
  - It replays each scored exposure from only the prior history.
  - Its report is written **outside the repo** (`~/scratch/coach-backtest/report.md`), so personal training data is never committed.
- **Tests:** `test/coach/*_test.dart`, table-driven (`for (final c in cases) test(c.name, …)`) covering:
  - normal progression
  - hold
  - step back
  - stall
  - deload trigger, length and resume
  - sparse data (0/1/2 exposures)
  - layoffs of 15 and 30 days
  - lb rounding
  - plate vs stack vs dumbbell grids
  - fragments ignored
  - high-rep index mode

  Plus widget tests for the card states and the Use/Not now row, and a service test on real SQLite (ffi).
- **Docs:** `docs/COACH.md` (these rules, kept current, plus the Pro follow-up), a short `CLAUDE.md` note (coach module + l10n), and `HANDOFF.md` if the session runs short.

## Milestones (branch `feature/coach` off `main`, commit and push after each)
| # | Content | Effort |
|---|---|---|
| C0 | Branch, `docs/COACH.md` rules, l10n scaffold (EN ARB, delegates), app still runs | low |
| C1 | Pure engine + table-driven tests | **high** |
| C2 | Backtest on the Oct 20 backup, tune `CoachConfig`, report the agreement + wrong-looking cases, **pause for review** | **high** |
| C3 | Service + provider + Coach card (sparkline, empty/loading, light/dark) + why sheet | medium |
| C4 | Workout suggestion row, Use / Not now, deload banner | medium |
| C5 | DoD wrap-up: full suite, fresh debug APK, screenshots, version **1.1.0+12**, docs, push | low |

The backtest's metrics, per exposure in 20 Jul–20 Oct:
- **decision agreement:** add / hold / back off vs what was actually lifted
- **weight:** exact, and within 1 step
- **reps:** top-set reps within ±1
- **calls:** every stall/deload call next to what was done over the following 2 exposures

Progress:
- [x] C0: l10n scaffold + this document
- [x] C1: pure engine (`lib/coach/`) + table-driven tests (`test/coach/`)
- [x] C2: backtest (`tool/coach_backtest.dart`) + tuning (see Validation)
- [x] C3: CoachService, CoachProvider, Coach card on Exercise details, "Why?" sheet
- [x] C4: workout-screen row (Use / Not now / Why?), set-2 target, deload offer (Start deload / Not now)
- [x] C5: wrap-up: analyze, full suite, emulator screenshots (light, dark, 2× font), 1.1.0+16
- [x] F1: Settings switch + schema v10 (`coachEnabled`, `coach_feedback`)
- [x] F2: engine calibration from ratings (§ 8b); backtest byte-identical without feedback
- [x] F3: rating prompt in the workout row
- [x] F4: "What the coach learned", "Tuned to your ratings", plainer reasons
- [x] F5: wrap-up on a16 (real v9 → v10 upgrade, rate, card, Why sheet, switch off/on; light, dark, 2× font), 1.2.0+17

## Validation (C2)

Run: `dart run tool/coach_backtest.dart <backup.json> <report.md> [from] [to]`. Each scored session is predicted from earlier history only. The other modes: `--sets` (§ 10), `--bodyweight` (§ 16), `--review` (the Today hub as it stood each day) `--deload` (weeks with light sessions, detected and planned) and `--outcomes` (what came of each target: too hard, too easy, by month, workout context, break, check-in and confidence). Each report prints `engineVersion`, which goes up with every intentional change to what the coach decides. Aggregate results on the owner's own logs:

| Window | Scored sessions | Decision agrees | Weight exact | Weight within 1 step | Deload episodes |
|---|---|---|---|---|---|
| Tuning: 20 Jul–20 Oct (backup of 20 Oct) | 235 | 58% | 51% | 88% | 1 (the one clear plateau) |
| Unseen: 21 Oct–11 Nov (backup of 11 Nov) | 71 | 49% | 48% | 93% | 0 |

- **Low exact agreement is mostly the lifter's own inconsistency.** The same situation gets "add" one week and "hold" the next.
- **When the lifter did go up, it worked.** Where the coach said "add weight" and the lifter went up, they still hit the bottom of the rep range 96% (tuning) and 100% (unseen) of the time. They also hit it 95–100% of the time when they went up after "climbing reps".
- **Rule changes from the backtest:**
  - stall = block versus block, not session versus a 12-week peak
  - the stall score counts the 2nd set
  - breaks scale with training frequency, and a break cancels any deload call and restarts the stall window
  - only one-off light sessions are ignored
  - regression requires the same weight
  - no deload while "add weight" applies
  - placeholder weights are unsupported
  - after review: the minimum stall block is 5 sessions, and no deload is called within 14 days of a light session. On the unseen window, 4 calls (1 false alarm, 3 early) became 0, while the real plateau in the tuning window was kept.

Validation data stays outside the repo. The backtest reads a backup path given on the command line and writes its report to `~/scratch/coach-backtest/`, because the report contains personal training data.

## Extras (suggestions, not in scope)
- **RPE-aware tweak:** RPE ≤ 7 at `hi`−1 → allow adding weight.
- **Per-exercise rep-range override.**
- **Coach line on the Progress tab.**
- **Weekly "coach digest" on Home.**
