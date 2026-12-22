# PlateLog Virtual Coach — Exhaustive Technical, Mathematical & Algorithmic Analysis

**Audit date:** 2026-12-22  
**Codebase:** PlateLog (`gym_app`, Flutter/Dart, SQLite schema v17, Coach `engineVersion = 1`)  
**Scope:** Complete end-to-end audit of every file, formula, algorithm, state store, UI surface, and backtest harness belonging to the Virtual Coach feature (`lib/coach/`, `lib/services/coach_*`, `lib/providers/coach_provider.dart`, `lib/widgets/coach/*`, `lib/metrics/metrics.dart`, `tool/coach_*`, and all app integration points). Zero code was modified.

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [System Architecture, Data Flow & Inventory](#2-system-architecture-data-flow--inventory)
3. [Exhaustive Mathematical & Algorithmic Specification](#3-exhaustive-mathematical--algorithmic-specification)
   - [3.1 Exposure Preprocessing & Set Filtering](#31-exposure-preprocessing--set-filtering)
   - [3.2 1RM Estimation, Session Score & Trend](#32-1rm-estimation-session-score--trend)
   - [3.3 Rep-Range Learning, Training Goals & Both-Sides Lifts](#33-rep-range-learning-training-goals--both-sides-lifts)
   - [3.4 Equipment Load Grids & Rounding (`LoadGrid`)](#34-equipment-load-grids--rounding-loadgrid)
   - [3.5 Double-Progression Decision Tree & Layoff Cuts](#35-double-progression-decision-tree--layoff-cuts)
   - [3.6 Historical Replay: Light Sessions, Stalls, Regressions & Deloads](#36-historical-replay-light-sessions-stalls-regressions--deloads)
   - [3.7 Feedback Calibration & Direct Overrides](#37-feedback-calibration--direct-overrides)
   - [3.8 In-Workout Adaptation (`NextSetPlanner` & `FatigueModel`)](#38-in-workout-adaptation-nextsetplanner--fatiguemodel)
   - [3.9 Rest-Time Heuristics (`rest.dart`)](#39-rest-time-heuristics-restdart)
   - [3.10 Bodyweight & Assisted Load Adapter (`BodyLoad`)](#310-bodyweight--assisted-load-adapter-bodyload)
   - [3.11 Readiness Check-In & Calibration (`ReadinessModel`)](#311-readiness-check-in--calibration-readinessmodel)
   - [3.12 Cross-Lift Deload Weeks & Training Blocks](#312-cross-lift-deload-weeks--training-blocks)
   - [3.13 Today Hub Planner & Weekly Reviewer](#313-today-hub-planner--weekly-reviewer)
   - [3.14 Backtesting & Replay Framework](#314-backtesting--replay-framework)
4. [Confirmed Bugs, Mathematical Flaws & Edge-Case Failures](#4-confirmed-bugs-mathematical-flaws--edge-case-failures)
   - [4.1 Critical & High Severity](#41-critical--high-severity)
   - [4.2 Medium Severity](#42-medium-severity)
   - [4.3 Low Severity & Consistency Issues](#43-low-severity--consistency-issues)
5. [Deep Critique of the Underlying Sports-Science & Statistical Models](#5-deep-critique-of-the-underlying-sports-science--statistical-models)
6. [Prioritized Improvements & Algorithmic Upgrades](#6-prioritized-improvements--algorithmic-upgrades)
7. [New Ways to Use & Expand the Virtual Coach](#7-new-ways-to-use--expand-the-virtual-coach)

---

## 1. Executive Summary

PlateLog's Virtual Coach is an **offline-first, deterministic, pure-Dart coaching engine** layered across two timescales:

1. **Inter-session progression (Coach v1 + Goals + Bodyweight):** Learns each exercise's working rep range and equipment load ladder from completed workout history, computes an Epley-based strength trend, runs double progression with optional subjective ratings (`coach_feedback`), detects plateaus/regressions, prescribes per-lift and cross-lift deloads, and scales targets after layoffs.
2. **Intra-session & macro planning (Coach v2):** Re-plans each working set live after the previous set (`NextSetPlanner` + learned per-position `FatigueModel` + relative RPE + suggested rest), offers an optional pre-workout readiness check-in (`ReadinessModel`), recommends today's workout (`TodayPlanner`), tracks weekly muscle-group volume (`WeeklyReviewer`), and schedules 4–6 week mesocycles (`TrainingBlock`).

### What the Architecture Gets Right
- **Clean pure-Dart core (`lib/coach/`):** Zero Flutter imports, zero localized strings inside the engine (reason codes + numeric payloads only), allowing headless CLI backtesting (`dart run tool/coach_backtest.dart`) and fast property tests.
- **Stateless replay design:** Deloads, light sessions, stalls, layoffs, and intra-workout set plans are re-derived from raw history rather than fragile state machines, making edits, deletes, backfills (`asOf`), and backup restores naturally self-healing.
- **Strong engineering guardrails:** DST-safe calendar day math (`calendarDaysBetween`), undoable coach resets via `BackupService`, byte-identical CI regression fixtures (`synthetic_history.json`, `synthetic_varied.json`), and strict `SetInputForm` non-prefill UX ("Use" is always explicit).
- **Thoughtful real-world ergonomics:** Learned equipment ladders for irregular dumbbell racks/cable stacks, fragment filtering for failed tail sets, relative RPE baselines ("always logging RPE 10 ≠ grinding"), and honest mid-workout rep targets that never repeat a missed target.

### Where It Breaks Down (Headline Audit Findings)
Beneath the clean structure, the feature's incremental growth (v1 → feedback → v2 live sets → tab/review → deload weeks → readiness → goals/both-sides → bodyweight/assisted) introduced **26 confirmed bugs and mathematical flaws**, including several high-impact defects:

| Severity | Count | Representative Headline Failures |
|---|---|---|
| **Critical / High** | **8** | Readiness calibration is a mathematically inescapable **self-fulfilling prophecy**; `detectedDeloadWeeks` and `readinessCalibration` ignore `LoadType` (inverting assisted lifts & blowing up bodyweight e1RM); `repsBothSides` breaks e1RM/stalls (`null` above 10 reps/side); `BodyLoad` + `NextSetPlanner` violates the "never repeat a missed target" invariant at 0 added kg; `welcomeBack` −10% cuts are immediately rejected as `lightSessionIgnored` (or misread as a deload); Set 1's `rating` cascades across Sets 2–4; `CoachProvider.update()` triggers full-database scans on every single logged set. |
| **Medium** | **11** | `stallCount == 0` while `stalled == true` ("Stalled 0 sessions"); Wednesday false-alarm volume nudges on steady splits; deload weeks corrupt 4-week usual volume; `lbs` barbell targets end in `.09 lbs` (`44.09 lb` bar); deloads turn the 4-week trend headline red; `formatWeight` leaks onto bodyweight/assisted UI rows; `=0{last day}` deload string is dead code; `feedbackAdjusted` lies about rating counts (`"0 of your last 1"`). |
| **Low** | **7** | Contradictory `hitTopOfRange` + `bodyweightMoreReps` lines; `bigStepRepsFirst` target/reason mismatch; `LoadGrid.up` ignores ladder for 2-step jumps; `CoachWhySheet` lies about plate steps on BW lifts; `CoachToday.of` runs 4× per build (`WeeklyReviewer.review` 8×); same-day workout feedback collision; Monday-only deload detection misses Wed–Tue deloads. |

---

## 2. System Architecture, Data Flow & Inventory

### 2.1 File Inventory

| Layer | Files | Responsibility |
|---|---|---|
| **Pure Engine (`lib/coach/`)** | `coach_models.dart`, `coach_goal.dart`, `load_grid.dart`, `progression_engine.dart`, `next_set.dart`, `body_load.dart`, `readiness.dart`, `rest.dart`, `deload_week.dart`, `training_block.dart`, `today_plan.dart`, `weekly_review.dart` | All math, decision trees, data models, reason codes. Zero Flutter imports. |
| **Shared Metrics** | `lib/metrics/metrics.dart`, `lib/utils/plate_calculator.dart`, `lib/models/analytics.dart` | `estimateOneRepMax` (imported by `progression_engine.dart`), greedy integer-scaled `PlateCalculator` (imported by `load_grid.dart`). |
| **Data & Persistence** | `lib/services/coach_service.dart`, `lib/services/coach_review_store.dart`, `lib/services/workout_repository.dart`, `lib/services/database_helper.dart`, `lib/services/backup_service.dart`, `lib/services/exercise_repository.dart` | SQLite queries, SharedPreferences store, JSON backup/restore/undo/merge integration. |
| **State Management** | `lib/providers/coach_provider.dart`, `lib/main.dart` | `ChangeNotifierProxyProvider2<UserProvider, WorkoutProvider, CoachProvider>`, report caching, in-workout UI state (`dismiss`, `deloadStarted`, `ratings`, `checkIns`). |
| **UI (`lib/widgets/coach/`)** | `coach_tab.dart`, `coach_today.dart`, `next_workout_card.dart`, `weekly_review_card.dart`, `deload_planner.dart`, `training_block_card.dart`, `lift_board.dart`, `coach_card.dart`, `coach_suggestion_row.dart`, `coach_why_sheet.dart`, `coach_sparkline.dart`, `coach_text.dart`, `coach_goal_picker.dart`, `coach_reset.dart`, `readiness_check_in_card.dart` | Coach tab, Exercise Details summary, live Workout row, Why bottom sheet, Readiness check-in, Reset & Goal pickers. |
| **App Hooks** | `lib/screens/workout_screen.dart`, `lib/screens/exercise_details_screen.dart`, `lib/screens/home_screen.dart`, `lib/screens/settings/workout_section.dart`, `lib/widgets/set_input_form.dart`, `lib/utils/workout_naming.dart` | Navigation bar (Coach tab), live set form apply callback, RPE update callback, rest timer launch (`remember: false`), Settings toggles, derived workout naming. |
| **Backtesting & CI Guard** | `tool/backtest_data.dart`, `tool/coach_replay.dart`, `tool/coach_backtest.dart`, `tool/coach_backtest_sets.dart`, `tool/coach_backtest_bodyweight.dart`, `tool/coach_backtest_review.dart`, `tool/coach_backtest_deload.dart`, `tool/coach_backtest_outcomes.dart` | Offline replay, parameter ablation tables, synthetic CI byte-identical verification. |

### 2.2 End-to-End Data Flow

```mermaid
flowchart TD
    DB[(SQLite v17<br/>exercise_sets, workout_sessions,<br/>exercises, weight_entries,<br/>coach_feedback, readiness,<br/>user_profiles, workout_templates)]
    PREFS[(SharedPreferences<br/>coach_review_dismissed,<br/>coach_deload_weeks,<br/>coach_block)]

    DB --> WR[WorkoutRepository &<br/>WeightRepository]
    PREFS --> CRS[CoachReviewStore]

    WR --> CS[CoachService]
    CS --> BL[BodyLoad Adapter<br/>logged kg <-> effective kg]
    BL --> PE[ProgressionEngine.analyze<br/>+ LoadGrid + PlateCalculator]
    PE --> BL2[BodyLoad.reportToLogged]

    WR --> DWD[DeloadWeekPlanner.detect]
    CRS --> DWM[DeloadWeekPlanner.merge]
    DWD --> DWM
    DWM --> PE

    WR --> RM[ReadinessModel.calibrate]
    RM --> WRD[ProgressionEngine.withReadiness]

    BL2 --> CP[CoachProvider<br/>Caches CoachAnalysis,<br/>ratings, checkIns, deloadWeeks]
    CRS --> CP
    WRD --> CP

    CP --> NS[ProgressionEngine.nextSet<br/>NextSetPlanner + FatigueModel]
    NS --> REST[rest.dart<br/>isCompoundLift + suggestedRestSeconds]

    CP --> CT[CoachToday.of<br/>TodayPlanner + WeeklyReviewer +<br/>DeloadWeekPlanner.recommend]

    CP --> CARD[ExerciseDetails: CoachCard]
    NS --> ROW[WorkoutScreen: CoachSuggestionRow]
    REST --> ROW
    CT --> TAB[CoachTab<br/>DeloadPlanner, NextWorkoutCard,<br/>WeeklyReviewCard, TrainingBlockCard, LiftBoard]
```

### 2.3 Persistence & Backup Matrix

| Data Item | Storage Location | In JSON Backups? | Cleared by Coach Reset? | Cleared by Clear All Data? |
|---|---|---|---|---|
| Ratings (`coach_feedback`) | SQLite table (v10), unique `(workoutSessionId, exerciseId)` | Yes | **Yes** (undoable 7d) | Yes |
| Readiness check-ins (`readiness`) | SQLite table (v12), unique `(workoutSessionId)` | Yes | **No** (stays) | Yes |
| Coach enabled / goal / readiness prompt / rotation | SQLite `user_profiles` (v10, v12, v13, v15) | Yes | No | Reset to defaults |
| `repsBothSides` / `loadType` / `usesPlateCalculator` / `barWeightKg` | SQLite `exercises` (v4, v14, v17) | Yes | No | Yes |
| Planned deload weeks (`coach_deload_weeks`) | SharedPreferences (`start\|end`, 180d retention) | Yes (`"prefs"` whitelist, ≥ 1.8.0) | No | Yes |
| Active training block (`coach_block`) | SharedPreferences (`start\|weeks`) | Yes (`"prefs"` whitelist) | No | Yes |
| Weekly review dismissals (`coach_review_dismissed`) | SharedPreferences (`weekStart\|key`) | Yes (`"prefs"` whitelist) | No | Yes |
| In-workout "Not now" / "Start deload" / "Skip check-in" | In-memory (`CoachProvider`) | No | No | Cleared on `reset()` |

---

## 3. Exhaustive Mathematical & Algorithmic Specification

Every formula below is verified directly against the Dart implementation (not merely paraphrased from `docs/COACH.md`).

### 3.1 Exposure Preprocessing & Set Filtering
*Sources: `lib/services/coach_service.dart:249-275`, `lib/coach/progression_engine.dart:257-286, 919-935`, `lib/coach/today_plan.dart:268-272`.*

1. **Eligibility (`CoachService.supports`):** `isWeightBased && isRepsBased && !isTimeBased`. Completed workouts only (`ws.isCompleted = 1`), warm-ups dropped (`isWarmup != 1`), partial reps ignored.
2. **Valid working sets (`_summarise`):** Sets with $w > 0\text{ kg}$ and $r \ge 1$.
3. **Fragment filtering:** Let $r_{\max} = \max_{s} r_s$ in the exposure. A set $s$ is a **fragment** if $2 r_s < r_{\max}$, and is excluded from `working`.
4. **Top set & 2nd set:**
   $$w_{\text{top}} = \max_{s \in \text{working}} w_s$$
   `top` is the **first** set in `working` with $w = w_{\text{top}}$ (at index $i_{\text{top}}$). `second` is the **first** set at $j > i_{\text{top}}$ with $|w_j - w_{\text{top}}| < 0.001\text{ kg}$ (or `null`).
5. **Placeholder weight guard:** Across the last `rangeWindow` ($= 8$) sessions, if $\max w < \text{minRealWeightKg}\ (= 1.0\text{ kg})$, returns `CoachStatus.unsupported`.
6. **Unit conversion:** Constant `coachLbsPerKg = 2.20462`. Display-unit conversion rounds to 2 decimal places: $\text{round2}(x) = \text{round}(100x)/100$.
7. **Calendar day spacing (`calendarDaysBetween`):** Converts both local dates to UTC midnight before subtracting:
   $$\Delta d(a, b) = \frac{\text{UTC}(b_y, b_m, b_d) - \text{UTC}(a_y, a_m, a_d)}{86400\text{ s}}$$
   Immune to DST 23-hour/25-hour transitions.

### 3.2 1RM Estimation, Session Score & Trend
*Sources: `lib/metrics/metrics.dart:54-62`, `lib/coach/progression_engine.dart:292-354`.*

1. **Epley formula:**
   $$\text{e1RM}(w, r; R_{\max}) = \begin{cases} w \left(1 + \dfrac{r}{30}\right) & \text{if } 1 \le r \le R_{\max} \\ \text{null} & \text{otherwise} \end{cases}$$
2. **Mode selection:** Using the lifter's *unadjusted* learned top of range $h_{\text{usual}} = \text{range.usualHi} \ ?? \ \text{range.hi}$:
   - If $h_{\text{usual}} \le 12$: `showsOneRepMax = true`, $R_{\max} = 12$.
   - If $h_{\text{usual}} > 12$: `showsOneRepMax = false` (relative strength index mode), $R_{\max} = 20$.
3. **Session value & session score:** For each session, let $V = \{v_1 \ge v_2 \ge \dots \ge v_m\}$ be the non-null Epley values of `working` sets sorted descending, and let $N_{\text{usual}} = \text{median}_i(|\text{working}_i|)$ across all sessions of the lift:
   - **Session value (charted):** $s.\text{value} = v_1$ (or `null` if $V = \emptyset$).
   - **Session score (used for new bests, stalls, regressions):**
     $$s.\text{score} = \begin{cases} \text{null} & \text{if } V = \emptyset \text{ or } (N_{\text{usual}} \ge 2 \text{ and } |V| < 2) \\ v_1 & \text{if } |V| = 1 \text{ and } N_{\text{usual}} < 2 \\ \dfrac{v_1 + v_2}{2} & \text{if } |V| \ge 2 \end{cases}$$
4. **Trend & 4-week headline delta:** Over all sessions with `value != null` (ordered by date), each point $i$ stores $s_i.\text{value}$ and a trailing simple moving average of up to `averageWindow` ($= 3$) sessions:
   $$\bar{v}_i = \frac{1}{i - \max(0, i-2) + 1} \sum_{k=\max(0, i-2)}^{i} v_k$$
   Let `cutoff` $= d_{\text{last}} - 28\text{ days}$, and let $p_{\text{earlier}}$ be the last trend point with date $\le \text{cutoff}$ (falling back to `trend.first`). If $p_{\text{earlier}} \not\equiv p_{\text{last}}$ and $\bar{v}_{\text{earlier}} > 0$:
   $$\text{changePercent} = \frac{\bar{v}_{\text{last}}}{\bar{v}_{\text{earlier}}} - 1$$
   The sparkline keeps the last `trendLength` ($= 12$) points.

### 3.3 Rep-Range Learning, Training Goals & Both-Sides Lifts
*Sources: `lib/coach/progression_engine.dart:61-82, 937-969`, `lib/coach/coach_goal.dart`.*

1. **Learned range (`_learnRange`):**
   - If $|\text{sessions}| < 3$: fallback `RepRange(8, 12, learned: false)`.
   - Otherwise take the top-set reps of the last `rangeWindow` ($= 8$) sessions, sort ascending as $r_{(1)} \le \dots \le r_{(n)}$, and compute nearest-rank 75th percentile:
     $$k = \text{clamp}(\lceil 0.75\,n \rceil, 1, n), \quad \text{hi} = r_{(k)}$$
   - Dynamic floor (20% width, minimum span 2):
     $$\text{lo} = \max\big(1,\ \text{hi} - \max(2,\ \text{round}(0.2 \cdot \text{hi}))\big)$$
2. **Training goal config (`CoachConfig.forGoal`):**

| Goal | `rangeScale` | `rangeMinHi..MaxHi` | `secondSetSlack` | `doubleStepExtraReps` | `stallDays` | `deloadWeekStalled` | `bodyweightRepCap` |
|---|---|---|---|---|---|---|---|
| `balanced` | `1.0` | `null..null` | `1` | `3` | `21` | `3` | `15` |
| `strength` | `0.75` | `5..8` | `1` | `2` | `21` | `2` | `12` |
| `size` | `1.0` | `10..15` | `1` | `3` | `21` | `3` | `15` |
| `maintain` | `1.0` | `null..null` | `0` | `1 << 20` (never) | `42` | `0` (never) | `15` |

3. **Goal range transform (`_forGoal`):** Let $\text{sides} = 2$ if `repsBothSides` else $1$.
   $$\text{side} = \frac{\text{range.hi}}{\text{sides}}, \quad t = \text{clamp}(\text{side} \cdot \text{rangeScale},\ \text{rangeMinHi},\ \text{rangeMaxHi})$$
   If $t = \text{side}$ or $\text{round}(t)\cdot\text{sides} = \text{range.hi}$, return `range` untouched (preserving default 8–12 under Size). Otherwise set $\text{hi}' = \text{round}(t)$, $\text{lo}' = \max(1, \text{hi}' - \max(2, \text{round}(0.2\,\text{hi}')))$, and return `RepRange(lo' * sides, hi' * sides, usualHi: range.hi, bothSides: repsBothSides)`.

### 3.4 Equipment Load Grids & Rounding (`LoadGrid`)
*Sources: `lib/coach/load_grid.dart`, `lib/utils/plate_calculator.dart`.*

1. **Ladder construction:** Unique display-unit weights (rounded to 2 decimals) used in working sets within the last `ladderWindowDays` ($= 84$) days before the latest session, sorted ascending.
2. **Step determination:**
   - **Plate-loaded:** $\text{step} = 2 \times \min(\text{platesFor}(\text{unit}))$, i.e., $2.5\text{ kg}$ (from $1.25\text{ kg}$ plates) or $5\text{ lb}$ (from $2.5\text{ lb}$ plates).
   - **Stack / Dumbbell / Cable:** If $|\text{ladder}| < 3$, default step ($2.5\text{ kg}$ or $5\text{ lb}$). Otherwise compute adjacent gaps $g_i = \text{round2}(L_i - L_{i-1}) > 0$, pick the modal gap (ties broken to the **smaller** gap), and snap to the nearest allowed step in $\{1, 1.25, 2, 2.5, 5\}\text{ kg}$ or $\{2.5, 5, 10\}\text{ lb}$ (ties to smaller).
3. **Stepping up (`up(from, steps)`):** Target $T = \text{from} + \text{steps} \cdot \text{step}$.
   - Plate-loaded: `_plateFloor(T + 0.001)` via `PlateCalculator` (greedy largest-plate-first in integer hundredths, floor at empty bar).
   - Stack with `steps == 1`: smallest $w \in \text{ladder}$ with $\text{from} + 0.001 < w \le T + 0.001$; else $\text{round2}(T)$.
   - Stack with `steps >= 2`: always $\text{round2}(T)$ (bypasses ladder).
4. **Stepping down (`down(from, target)`):**
   - Plate-loaded: `_plateFloor(target + 0.001)`.
   - Stack: largest $w \in \text{ladder}$ in $[\text{target} - \text{step} - 0.001,\ \text{target} + 0.001]$. If none, jump down by $k = \lceil (\text{from} - \text{target})/\text{step} - 10^{-9}\rceil$ steps: $\max(0, \text{round2}(\text{from} - k\cdot\text{step}))$.

### 3.5 Double-Progression Decision Tree & Layoff Cuts
*Sources: `lib/coach/progression_engine.dart:356-590`.*

1. **Baseline (`sessions.length < 3`):** Action `baseline`, weight = last top weight, reps = `last.top.reps + 1`.
2. **Deload continuation/resume (if `last.deload`):**
   - **Planned deload week (`last.plannedUntil != null`):** If `now < plannedUntil`, continue deload at `last.top.weightKg`, reps = `lo`. Otherwise `resume`: if `last.plannedAfterFlag` (was stalled/regressed before the week), `grid.down(preU, preU - step)`; else `preU`, reps `lo..hi`.
   - **Per-lift deload:** Count trailing consecutive `deload` sessions (`done`). If `done < deloadLength`, continue deload (`lo` reps). Otherwise `resume` at `grid.down(preU, preU - step)`, reps `lo..hi`.
3. **Normal double progression:**
   - **One-off light ignore:** If `last.light && !sessions[n-2].light`, set `base = sessions[n-2]` and add `lightSessionIgnored`; otherwise `base = last`. Let $w, r, r_2$ be `base`'s top weight (display unit), top reps, and 2nd-set reps.
   - **Big-step extension:** If $w > 0$ and $\text{step}/w > 0.125$, set $\text{hi}_{\text{eff}} = \text{range.hi} + 4$ and emit `bigStepRepsFirst`.
   - **Calibration modifiers:** Let `easeOff` $= (b \le -1)$ and `push` $= (b \ge +1)$:
     - `slack` $= 0$ if `easeOff`, `c.secondSetSlack + 1` if `push`, else `c.secondSetSlack`.
     - `doubleExtra` $= 2^{20}$ if `easeOff`, $\max(2, \text{c.doubleStepExtraReps} - 1)$ if `push`, else `c.doubleStepExtraReps`.
     - `topReached` $= (r \ge \text{hi}_{\text{eff}} - 1)$ if `push` else $(r \ge \text{hi}_{\text{eff}})$.
   - **Branch table:**
     1. `topReached && (r2 == null || r2 >= hi_eff - slack)` → `addWeight`: `grid.up(w, steps: r >= hi_eff + doubleExtra ? 2 : 1)`, reps `lo..range.hi`.
     2. `else if r >= hi_eff` → `repeat`: $w$, reps `hi_eff..hi_eff`, `secondSetReps = r2 + 1`.
     3. `else if r >= lo` → `addReps`: $w$, reps `(r + 1)..hi_eff`.
     4. `else` ($r < \text{lo}$): if previous session at same weight also had $r < \text{lo}$ (`missedTwice`), OR `easeOff` (`missedEaseOff`) → `stepBack`: `grid.down(w, w - step)`, reps `(hi_eff - 1)..(hi_eff - 1)`. Else → `repeat`: $w$, reps `lo..range.hi`.
4. **Direct `lastRating` override:**
   - If `base` was rated `tooEasy` and action is `repeat` or `addReps` → replace last reason with `lastRating(+1)` and switch to `addWeight` (`grid.up(w)`, `lo..range.hi`).
   - If `base` was rated `tooHard` and action is `addWeight` → replace last reason with `lastRating(-1)` and switch to `repeat` ($w$, `lo..range.hi`).
5. **Active `DeloadWindow` override:** If `now` falls inside a `DeloadWindow` (and not baseline), clear reasons, emit `deloadWeek`, set action `deload` at `grid.down(w, 0.9·w)` × `lo`, status `deloading`, `deload = null`.
6. **Layoff ("Welcome back") scaling:** Let `usualGap` = rounded median of the last ≤ 8 inter-session calendar gaps.
   $$\text{shortBreak} = \max(14,\ 2 \cdot \text{usualGap}), \qquad \text{longBreak} = \max(28,\ 4 \cdot \text{usualGap})$$
   If `status != baseline && activeWeek == null && daysSince > shortBreak`: cut weight by $10\%$ (if `daysSince > longBreak`) or $5\%$ (else), rounded down on `grid`, drop any `deload` recommendation, and downgrade `stalled` → `holding`.

### 3.6 Historical Replay: Light Sessions, Stalls, Regressions & Deloads
*Sources: `lib/coach/progression_engine.dart:971-1180`.*

Walks sessions oldest-first maintaining comparison window start index `start`:
1. **Break reset:** If $\Delta d(s_{i-1}, s_i) > \max(14,\ 2 \cdot \text{usualGap}(s_{0..i-1}))$, set `start = i`.
2. **Light session check:** Take up to 4 top weights from the last ≤ 8 sessions before $i$ (excluding sessions inside the current `DeloadWindow` if $s_i$ is in one). If at least 2 exist and $w_i \le 0.925 \cdot \text{median}(\text{prevTops})$, mark `s.light = true`:
   - If inside a `DeloadWindow`: mark `s.deload = true`, `plannedUntil = week.end`, `plannedAfterFlag` carried from prior deload in same week or `_lastNonLight(sessions, i)?.flagged`, and restart `start = i + 1`.
   - Else if continuing an active per-lift deload (`deloadDone < deloadLength`), or `_lastNonLight(sessions, i)?.flagged` is true and previous wasn't already a deload: mark `s.deload = true`, compute `deloadLength = (sessions in prior 28d > 4) ? 2 : 1` on start, increment `deloadDone`, and restart `start = i + 1` once `deloadDone >= deloadLength`.
3. **New best & stall counter:** Over non-light scored sessions in `[start, i)` within `bestWindowDays` ($= 84$) days of $s_i$, let $B_{\text{prior}}$ be max score.
   - `baseline` $= (B_{\text{prior}} == \text{null})$.
   - `s.newBest` $= !\text{baseline} \land s.\text{score} > 1.005 \cdot B_{\text{prior}}$.
   - `s.stallCount` $= 0$ if `newBest || baseline`, else `(prevInWindow ? prevCounted.stallCount : 0) + 1`.
4. **Block-vs-block stall:** Let `counted` be all non-light scored sessions in `[start, i]`.
   $$\text{block} = \max\big(5,\ |\{p \in \text{counted} : p.\text{date} > s_i.\text{date} - \text{stallDays}\}|\big)$$
   If `s.score != null && counted.length >= 2 * block`:
   $$s.\text{stalled} \iff \max_{p \in \text{recent}} p.\text{score} \le 1.005 \cdot \max_{p \in \text{before}} p.\text{score}$$
   where `recent` is the last `block` sessions and `before` is the `block` sessions immediately preceding them.
5. **Same-weight regression:** If `prevCounted` is in the window and both `s` and `prevCounted` are scored, find the highest-scoring session `ref` in `window` (excluding `prevCounted`) within 42 days before `prevCounted`. If $|w_s - w_{\text{ref}}| \le 0.001$ and $|w_{\text{prev}} - w_{\text{ref}}| \le 0.001$, compute:
   $$\text{drop} = 1 - \frac{\max(s.\text{score},\ \text{prevCounted}.\text{score})}{\text{ref}.\text{score}}$$
   If $\text{drop} \ge 0.05$, mark `s.regressed = true`.
6. **Final deload recommendation:** Active iff `base.flagged && !recentLight && suggestion.action != addWeight`, where `recentLight` checks any light session within 14 days of `last.date`. Prescribes `grid.down(w, 0.9·w)` × `range.lo` for `deloadLength` sessions.

### 3.7 Feedback Calibration & Direct Overrides
*Sources: `lib/coach/progression_engine.dart:870-917`, `lib/services/coach_service.dart:227-234`.*

1. **Global prior (`CoachService.priorFrom`):** From the last 20 non-deload ratings across *other* exercises ($r_j \in \{-1, 0, +1\}$):
   $$\text{prior} = 0.5 \cdot 2 \cdot \bar{r} \cdot \min\left(1,\ \frac{m}{3}\right) = \bar{r} \cdot \min\left(1,\ \frac{m}{3}\right) \in [-1, +1]$$
2. **Per-exercise calibration (`_calibrate`):** Take the last `feedbackWindow` ($= 6$) non-deload ratings for the exercise, newest first ($k = 0, \dots, n-1$). For each rating $f_k$:
   - Start with $x_k = f_k.\text{rating} \in \{-1, 0, +1\}$.
   - Match a session $s$ with $\Delta d(f_k.\text{date}, s.\text{date}) = 0$. If $|s.\text{top}.w - f_k.w| \le \max(0.3,\ 0.01 \cdot f_k.w)$:
     - If $s.\text{top}.r > f_k.\text{repsMax}$: $x_k \leftarrow x_k + 0.5$.
     - Else if $s.\text{top}.r < f_k.\text{repsMin}$: $x_k \leftarrow x_k - 0.5$.
   - Exponentially weighted average with decay $\gamma = 0.75$:
     $$\bar{x} = \frac{\sum_{k=0}^{n-1} 0.75^k x_k}{\sum_{k=0}^{n-1} 0.75^k}, \qquad c = \min\left(1,\ \frac{n}{3}\right)$$
   - Blended calibration:
     $$b = \text{clamp}\Big(2\,\bar{x}\,c + \text{prior}\cdot(1 - c),\ -2,\ +2\Big)$$

### 3.8 In-Workout Adaptation (`NextSetPlanner` & `FatigueModel`)
*Sources: `lib/coach/next_set.dart`.*

1. **Fatigue model (`FatigueModel.learn`, last 12 sessions):**
   - **Per-position rep drop** $\delta_i$: median of $(r_i - r_{i+1})$ over consecutive non-fragment sets at the same weight ($|\Delta w| < 0.001\text{ kg}$). Requires $\ge 3$ samples; `dropAfter(k, a)` borrows the nearest learned $j \le k$ clamped to $\ge 0$, else falls back to `2` if $a > 12$ else `1`.
   - **Per-position usual RPE** $\rho_i$: median of logged RPEs at position $i$ ($\ge 3$ samples), falling back to exercise-wide median RPE ($\ge 3$ samples), else `9.0`.
   - **Usual set count:** rounded median of `validSets.length` over the last 8 sessions ($\ge 1$, default `3`), overridden by `workout_templates.setCounts` when present.
2. **Stateless replay:** Walks today's sets $k = 0 \dots m-1$ starting from `target = (s.weight, s.repsMin, s.secondSetReps)`, feeding each set's advice forward as the next set's `target`.
3. **Relative effort & rep prediction:**
   - If `set.rpe != null`: `easy` if $\text{rpe} \le \rho_k - 2$, `hard` if $\text{rpe} \ge \rho_k + 1$, else `normal`.
   - If `set.rpe == null`: falls back to today's `rating` (`tooEasy → easy`, `tooHard → hard`, else `normal`).
   - Predicted next-set reps at the same weight $w_0$:
     $$p = \text{roundDown}\big(a - \delta_k - \mathbb{I}[\text{hard}]\big), \quad \text{roundDown}(x) = \lceil x - 0.5 - 10^{-9}\rceil$$
   - Inverse Epley rep equivalence when changing weight from $w_0$ to $w$:
     $$\text{repsAt}(w_0, p, w) = \text{roundDown}\left(30\left(\frac{w_0(1 + p/30)}{w} - 1\right)\right)$$
4. **Guards & decision cascade:**
   - `planned`: `target.reps` if $|w_0 - \text{target.weight}| < 0.01$ else `null`; `missed` $= (\text{planned} \ne \text{null} \land a < \text{planned} - 1)$.
   - `held(r)` $= \max(1,\ \text{missed} \ ? \ \min(r, \text{planned}-1) : r)$ — enforces "never repeat a missed target" at the same weight.
   - **Step-down weight (`_lighter`):** Normally $n \in \{1, 2\}$ grid steps via `grid.down(w0, w0 - n·step)` (with optional `epleySteps` sizing $w_{\text{ideal}} = w_0(1+p/30)/(1+\text{lo}/30)$ capped at 20% drop).
   - **Cascade:** (1) Failed ($2a < \text{lo}$ or hard & $a \le \text{lo}-4$) → hold with `_lastGood` Epley projection if a prior good set exists (`failedHolds`), else 2 steps lighter; (2) Under range ($a < \text{lo}$) → hold at `held(p)` if $p \ge \text{lo}-1$, else 1 or 2 steps lighter; (3) Easy top ($a \ge \text{hi} \land \text{easy}$) → 1 step up once per workout if session plan was cautious (`stepBack`/`resume`/`welcomeBack`), else hold at `hi` with short rest; (4) Set 1 hit plan with `secondSetReps` → hold at $\max(p, \text{second})$; (5) `decideOnPrediction && p < lo - 1` → 1 step lighter; (6) Otherwise hold at `held(p)`.

### 3.9 Rest-Time Heuristics (`rest.dart`)
*Source: `lib/coach/rest.dart`.*

- `isCompoundLift` is `true` if: (a) `plateLoaded`, OR (b) $\ge 2$ non-minor muscle groups with at least one in `{chest, back, lats, shoulders, quadriceps, hamstrings, glutes}` (excluding `{forearms, lower back, rear delts, calves, abs, core, obliques}`), OR (c) exercise name matches the EN/IT compound regex (`press(?!down)`, `row`, `squat`, `deadlift`, `pull-?up`, `pulldown`, `chin-?up`, `dips?`, `lunge`, `thrust`, `panca`, `rematore`, `stacco`, `trazion`, `pressa`, `affond`).
- Rest durations: Isolation = `60 / 90 / 120 s`; Compound = `90 / 150 / 180 s` for `short / normal / long`. Started via `RestTimerController.start(..., remember: false)`.

### 3.10 Bodyweight & Assisted Load Adapter (`BodyLoad`)
*Source: `lib/coach/body_load.dart`.*

- **Single constant body weight per plan (`bodyWeightAt`):** Nearest weigh-in $> 0\text{ kg}$ within $\pm 14$ days of `at`; else latest weigh-in $\le \text{at}$; else nearest overall; else `profileBodyWeightKg`. Using a single scalar shifts the entire history by a constant so scale noise never creates fake stalls or PRs.
- **Affine load mapping:**
  $$w_{\text{engine}} = \begin{cases} \text{BW} - w_{\text{logged}} & (\text{assisted}) \\ \text{BW} + \mathbb{I}[w_{\text{logged}} \ge 1]\cdot w_{\text{logged}} & (\text{bodyweight}) \end{cases}, \qquad w_{\text{logged}} = \max\big(0,\ \text{round2}(\pm(w_{\text{engine}} - \text{BW}))\big)$$
- **Post-processing rules (`_suggestionToLogged`):**
  - Bodyweight with `!usedAddedLoad` + `addWeight`: if top reps $< \text{repCap}$ (15, or 12 for Strength), converts to `addReps` at BW (`reps + 1`, `bodyweightMoreReps`); else keeps `addWeight` (`bodyweightAddLoad`).
  - Assisted + `addWeight` reaching $\le 0.001$ assistance: clamps to `0` and appends `assistanceDone`.
  - Trend (`report.trend`) intentionally remains in effective load (kg).

### 3.11 Readiness Check-In & Calibration (`ReadinessModel`)
*Sources: `lib/coach/readiness.dart`, `lib/coach/progression_engine.dart:797-852`.*

- **Score:** $S = \text{clamp}(\text{sleep} + \text{soreness} + \text{energy} - 6,\ -2,\ +2)$, where each item $\in \{1, 2, 3\}$. Low day iff $S \le -1$.
- **Workout performance:** For each exercise in workout $W$, find its prior session within 42 days and compute relative change in **uncapped** top-set Epley e1RM: $\Delta_e = \text{e1RM}_W / \text{e1RM}_{\text{prev}} - 1$. Workout performance $P_W$ is the unweighted mean of $\Delta_e$ across matched exercises.
- **Calibration (`calibrate`):**
  - Let $\bar{P}_{\text{ok}}$ be the mean $P_W$ over non-low check-in days ($0.0$ if $< 2$ such days).
  - For each low day $W$ with $P_W \ne \text{null}$ or non-empty ratings:
    $$e_W = \text{clamp}\left(\frac{\bar{P}_{\text{ok}} - P_W}{0.03},\ -1,\ 1\right) \quad (0 \text{ if } P_W = \text{null})$$
    $$e_W \leftarrow \text{clamp}\left(e_W - 0.5 \cdot \bar{r}_W,\ -1,\ 1\right)$$
  - Recency-weighted mean $\bar{e}$ over the last 6 low days (decay $0.75^k$), blended with prior $+1.0$ by confidence $c = \min(1, n/3)$:
    $$\text{belief} = c \cdot \bar{e} + (1 - c) \cdot 1.0, \qquad \text{shifts} \iff \text{belief} > 0$$
- **Shift (`withReadiness`):** On a low day (non-deload, supported), if `shifts` is true, moves `suggestion.weight` down by 1 grid step (`grid.down(w, w - step)`), keeping reps identical; else keeps suggestion and appends `readinessIgnored`.

### 3.12 Cross-Lift Deload Weeks & Training Blocks
*Sources: `lib/coach/deload_week.dart`, `lib/coach/training_block.dart`.*

- **Main lifts:** Top 6 supported active exercises by session count in the 56-day window (ties: most recent date, then lower id).
- **Recommendation (`recommend`):** Fires when $\ge \text{deloadWeekStalled}$ (default 3; 2 for Strength; 0 for Maintain) main lifts have status `stalled`, no block is running, and no deload week is active or ended within 28 days.
- **Historical detection (`detect`):** Groups sessions and `lightSessionDates` (light sessions with no layoff inside their comparison slice) into Monday–Sunday calendar weeks. A week is detected iff $\ge 3$ lifts were light and $\text{lightLifts} / \text{trainedLifts} \ge 0.40$.
- **Merge:** Planned weeks (SharedPreferences) win over overlapping detected weeks.
- **Training block (`TrainingBlock`):** 4, 5, or 6 weeks starting at local midnight; final week `[7(w-1), 7w)` is saved as a planned `DeloadWindow`.

### 3.13 Today Hub Planner & Weekly Reviewer
*Sources: `lib/coach/today_plan.dart`, `lib/coach/weekly_review.dart`.*

- **Template matching (`sessionMatchesTemplate`):** True if `s.templateId == t.id`, OR trimmed lowercase name equals `t.name`, OR session shares $\ge 2$ exercises and $\ge 50\%$ of `t.exerciseIds`.
- **Next workout (`TodayPlanner.pick`):**
  - **Rotation on:** Template immediately following the most recently matched template in `templates` order (wrapping around).
  - **Rotation off:** Candidates are templates done within the last 56 days (or all usable templates if none was done). Score:
    $$\text{Score}(t) = \min(14,\ \text{daysSince}(t)) + \overline{\min(7,\ \text{rest}_g)} + 3.0 \cdot \overline{\text{volumeGap}_g}$$
    (fallback rest $3.5$ if untagged). Highest wins; ties go to list order.
- **Lift board priority (`boardRank`):** `0` deload due → `1` deloading → `2` stalled → `3` welcome back → `4` progressing → `5` holding → `6` baseline; ties by most recently trained.
- **Weekly review (`WeeklyReviewer.review`):**
  - Monday–Sunday week; `elapsed` $\in [1, 7]$ includes today; `pace = elapsed / 7`.
  - **Usual:** Mean across the previous 4 calendar weeks that had $\ge 1$ workout (requires $\ge 2$ trained weeks).
  - **Volume gap:** $\text{gap}_g = \text{clamp}((\text{usual}_g \cdot \text{pace} - \text{sets}_g) / \text{usual}_g,\ 0,\ 1)$.
  - **Volume nudge:** Fires when $\text{usual}_g \ge 4$ and $\text{sets}_g < \text{usual}_g \cdot \text{pace} - \max(3,\ 0.4\cdot\text{usual}_g)$. Picks the latest workout with $\ge 50\%$ of the peak single-session sets for $g$; merges groups sharing the same repeat workout; capped at 2 volume nudges.
  - **Sessions nudge:** Fires only if `volume.isEmpty`, $\text{usualSessions} \ge 2$, and $\text{done} < \text{usualSessions}\cdot\text{pace} - 1$.
  - **Deload nudge:** Severity `0.25`; names lift with highest `stalledSessions` (suppressed when a cross-lift deload banner is active). Total suggestions capped at 3.

### 3.14 Backtesting & Replay Framework
*Sources: `tool/coach_backtest*.dart`, `tool/coach_replay.dart`, `tool/backtest_data.dart`.*

Six CLI modes replay exported JSON backups chronologically without future leakage:
1. **Default (session):** External lifts only, stateless (no ratings/deloads/goals/BodyLoad); ablation table across 10 `CoachConfig` variants.
2. **`--sets`:** Replays set-by-set transitions with ratings, comparing `NextSetPlanner` vs. v1 row across 13 `NextSetConfig` variants; measures decision agreement, exact/±1-step weight, reps ±1, reps met, and repeated-miss count (must be 0).
3. **`--bodyweight`:** Replays bodyweight/assisted lifts through `BodyLoad`.
4. **`--review`:** Day-by-day 23:59 replay of `CoachToday` via `CoachReplay`.
5. **`--deload`:** Lists all weeks with light sessions vs. detected/planned deload windows.
6. **`--outcomes`:** Full-composition replay (`CoachReplay`) slicing outcomes by month, workout position, prior same-muscle sets, break length, check-in status, action, too-hard/too-easy flags, and 3-session up→down→up flip-flops.

---

## 4. Confirmed Bugs, Mathematical Flaws & Edge-Case Failures

Every finding below was verified directly in source code with exact line citations and concrete numerical proofs.

### 4.1 Critical & High Severity

#### BUG-01 [Critical]: Readiness Calibration Is a Mathematically Inescapable Self-Fulfilling Prophecy
- **Location:** `lib/coach/readiness.dart:153-235` (`performance`, `calibrate`) & `lib/coach/progression_engine.dart:797-840` (`withReadiness`).
- **Mechanism:** On a low-readiness day, `withReadiness` reduces the prescribed weight by 1 grid step (`W - step`) while keeping the rep target unchanged. If a compliant lifter follows the coach and logs `(W - step) × reps`, their top-set e1RM drops by `step / W` (typically 3%–10%) **purely from obeying the coach**.
- **Mathematical proof:** Consider a lifter doing $60\text{ kg} \times 8$ normally (`step = 2.5 kg`, i.e., $-4.17\%$). On a low day, the coach prescribes $57.5\text{ kg} \times 8$. Suppose the lifter feels completely fine, hits $57.5\text{ kg} \times 8$ effortlessly, and rates **every single exercise** `"Too easy"` ($\bar{r} = +1.0$):
  $$P_W = \frac{57.5}{60} - 1 = -0.0417, \quad \bar{P}_{\text{ok}} = 0$$
  $$e_{\text{perf}} = \text{clamp}\left(\frac{0 - (-0.0417)}{0.03},\ -1,\ 1\right) = \text{clamp}(+1.39,\ -1,\ 1) = +1.0$$
  $$e_W = \text{clamp}\big(1.0 - 0.5 \cdot (+1.0),\ -1,\ 1\big) = +0.5$$
  Even across 6 consecutive low days where **every lift is rated "Too easy"**, $\text{belief} \to +0.5 > 0$, so `shifts` **can never become `false`**. The calibration is structurally confounded by its own intervention.
- **Conceptual fix:** Normalize performance against the *prescribed* (or RPE-adjusted) expectation rather than raw prior e1RM, or give `"Too easy"` ratings sufficient weight (or use RPE / rep surplus above target) so obeying a lighter target does not count as strength loss.

#### BUG-02 [Critical]: `detectedDeloadWeeks()` and `readinessCalibration()` Ignore `LoadType` — Inverting Assisted Lifts and Corrupting Bodyweight Lifts
- **Location:** `lib/services/workout_repository.dart:883-894` (`getCoachWorkingSets`), `lib/services/coach_service.dart:155-210` (`detectedDeloadWeeks`, `readinessCalibration`), `lib/coach/readiness.dart:183-191` (`_topE1rm`).
- **Mechanism:** `getCoachWorkingSets()` fetches raw `es.weight` and `es.reps` without `e.loadType` or `BodyLoad` conversion:
  1. **Assisted lifts invert deload detection:** Reducing assistance (getting **stronger**, e.g., $30\text{ kg} \to 25\text{ kg}$) produces a lower raw `weightKg`, triggering `lightSessionRatio` ($\le 0.925$). Conversely, a genuine assisted deload increases assistance ($30 \to 35\text{ kg}$) and is *never* detected as light. *(Already visible in `test/fixtures/synthetic_varied_deload.md`: `Assisted Pull-up` is falsely flagged as "light" in 6 separate weeks!)*
  2. **Assisted lifts invert readiness calibration:** On a low-readiness day, `withReadiness` makes an assisted lift lighter by **increasing** assistance (`weightKg` goes up). `_topE1rm` computes `weightKg * (1 + reps/30)` directly on the assistance weight — interpreting a weaker session as a **massive strength PR**, pushing `belief` negative and falsely turning off readiness adjustments.
  3. **Bodyweight lifts blow up readiness calibration:** `_topE1rm` skips `weightKg <= 0` (making pure BW lifts invisible). If a lifter progresses from a $0.1\text{ kg}$ placeholder to $2.5\text{ kg}$ added, `now / then - 1` produces a **$+2400\%$ e1RM spike** that completely destroys the workout's mean performance.
  4. **Bodyweight small-load drops trigger false light sessions:** Dropping a weight belt from $10\text{ kg}$ to $7.5\text{ kg}$ is a $-25\%$ raw weight drop (flagged light), even though effective load ($90 \to 87.5\text{ kg}$) only changed $-2.8\%$ *(visible on `Dips` in `synthetic_varied_deload.md`)*.
- **Conceptual fix:** Include `e.loadType` and `e.repsBothSides` in `getCoachWorkingSets()`, and map sets through `BodyLoad` (and `repsPerSide`) before running `lightSessionDates` and `ReadinessModel.performance`.

#### BUG-03 [Critical]: `repsBothSides` Is Ignored in e1RM, `showsOneRepMax`, `repCap`, Progression Rules, and `NextSetPlanner`
- **Location:** `lib/coach/progression_engine.dart:292-308, 410-445`, `lib/coach/next_set.dart:192, 329-420`.
- **Mechanism:** While `CALCULATIONS.md` § 0.5 / D6 fixed Progress charts and Analytics to divide reps by 2 (`repsPerSide`) before Epley, `ProgressionEngine` only applies `repsBothSides` inside `_forGoal`:
  1. **Total blindness above 10 reps/side:** A unilateral lift logged at 11 reps/side ($22$ total reps) calls `estimateOneRepMax(w, 22, maxMeaningfulReps: 20)` → returns **`null`**. Every session has `value = null` and `score = null`: **no trend chart, no 4-week % change, no stall detection, no regression detection, and no deloads — permanently.**
  2. **Wrong e1RM & premature index mode:** At 8 reps/side ($16$ total), `showsOneRepMax = (16 <= 12) = false` hides the 1RM estimate even though 8 reps/side is squarely in the hypertrophy 1RM zone, and Epley computes $w(1+16/30) = 1.533w$ instead of $1.267w$.
  3. **Asymmetric/odd rep targets:** `addReps` targets `r + 1` (asking for `17` total reps = 8.5 reps per arm!), `secondSetSlack = 1` is half a rep per arm, `bigStepExtraReps = 4` adds only 2 reps per arm, and `NextSetPlanner._repsAt` computes inverse Epley on total reps instead of per-side reps (significantly distorting step-down rep targets).
- **Conceptual fix:** Normalize `repsBothSides` into per-side reps for `estimateOneRepMax`, `showsOneRepMax`, `NextSetPlanner._repsAt`, and step `addReps` / `secondSetSlack` / `typicalDrop` in multiples of 2 (or operate per-side internally and double only at the boundary).

#### BUG-04 [Critical]: `BodyLoad` + `NextSetPlanner` Phantom Step-Down Violates "Never Repeat a Missed Target"
- **Location:** `lib/coach/body_load.dart:269-294` (`adviceToLogged`), `lib/coach/next_set.dart:348-358` (`lighter`), `lib/providers/coach_provider.dart:283-310` (`nextSetFor`).
- **Mechanism:** On a bodyweight lift with $0\text{ kg}$ added load ($\text{BW} = 80\text{ kg}$), `NextSetPlanner` runs in effective-load space ($w_0 = 80\text{ kg}$) and has no lower floor at $\text{BW}$.
- **Worked example:** Suppose `lo = 8, hi = 10`, target `BW × 8`, `drop = 1`. The lifter struggles and gets `BW × 6` (missed by 2) or `BW × 4` (`bigMiss`).
  1. `NextSetPlanner` decides to step down to $77.5\text{ kg}$ (or $75\text{ kg}$) — **bypassing the `held()` missed-target cap** because it thinks weight decreased.
  2. It computes inverse Epley reps at the phantom lighter weight: `_repsAt(80, 5, 77.5) = 6` (or `_repsAt(80, 4, 75) = 6`), returning `stepDown 77.5 kg × 6–10`.
  3. `BodyLoad.adviceToLogged` clamps $77.5 - 80 = -2.5 \to \mathbf{0\text{ kg (BW)}}$!
  4. The UI tells the lifter: **"Set 1 got 4 of 8, so go 5 kg lighter: BW × 6–10"** — prescribing the **exact same weight (`BW`)**, claiming it dropped 5 kg, and asking for **more reps** than the lifter just failed to do!
- **Conceptual fix:** Pass a `minWeight` floor (`bodyWeightUnit`) into `LoadGrid` / `NextSetPlanner` (so `_lighter` returns `null` when at `BW` with no added load, cleanly triggering the `hold` + `held(p)` path with no phantom step-down).

#### BUG-05 [High]: `BodyLoad` Collisions with `withReadiness` and `welcomeBack`
- **Location:** `lib/coach/body_load.dart:222-265`, `lib/coach/progression_engine.dart:570-590, 825-848`.
- **Mechanism:** Two distinct failures occur when `BodyLoad._suggestionToLogged` post-processes `engineReport`:
  1. **Phantom readiness cut:** At `BW` (0 added), `withReadiness` shifts effective load $80 \to 77.5\text{ kg}$ and appends `readinessLighter`. `toLogged` clamps $77.5 \to 0\text{ kg (BW)}$. Result: weight did **not** change, yet the workout row says `"Slept badly, so start one step lighter"`. Worse: if the engine planned `addWeight` ($82.5\text{ kg}$) for a `!usedAddedLoad` lift, `withReadiness` shifts it to $80\text{ kg}$ while keeping `action == addWeight`, and `toLogged` converts `addWeight` into `addReps` (`BW × 11`) — **prescribing a rep PR on a bad-sleep day** while claiming it started lighter!
  2. **Layoff rep PR:** On a `!usedAddedLoad` bodyweight lift after hitting `hi = 10` followed by a 20-day break, the engine computes `addWeight` ($82.5\text{ kg}$), then `welcomeBack` cuts it $-5\%$ to $77.5\text{ kg}$ while keeping `action == addWeight`. `toLogged` intercepts `action == addWeight` and turns it into **`addReps` at `BW × 11` (a rep PR after a 20-day layoff!)** while keeping the reason `"20 days since you last trained this, so start 5% lighter"`.
- **Conceptual fix:** Do not convert `addWeight` to `bodyweightMoreReps` when `welcomeBack` or `readinessLighter` fired; and in `withReadiness`, respect the `minWeight` floor so an un-reducible BW lift either drops reps by 1 or leaves the plan unchanged without emitting `readinessLighter`.

#### BUG-06 [High]: Coach's Own "Welcome Back" −10% Cut Is Immediately Rejected on the Next Session (or Misread as a Deload)
- **Location:** `lib/coach/progression_engine.dart:975-1025, 1210-1215`.
- **Mechanism:** Suppose a lifter trains at $100\text{ kg} \times 8$, takes a 30-day layoff, and dutifully follows the coach's `welcomeBack` ($-10\%$) suggestion of $90\text{ kg} \times 8$. On the very next session 3 days later, `_replay` runs:
  1. `prevTops` looks back across the break (unlike `lightSessionDates`, which filters `!afterBreak`), finds `[100, 100, 100, 100]`, sees $90 \le 92.5$, and marks the welcome-back session **`s.light = true`**.
  2. **Case A (was not stalled before break):** `oneOffLight` is true → the coach emits `lightSessionIgnored` (*"Your last session (90 kg) looked like a light day, so the suggestion builds on the one before"*) and **jumps right back to $100\text{ kg}$ or $102.5\text{ kg}$**, ignoring the very session it prescribed!
  3. **Case B (was stalled before break):** Line 977 set `start = i` to clear pre-break history, **but line 1011 calls `_lastNonLight(sessions, i)?.flagged`, and `_lastNonLight` scans back to index `0` without stopping at `start`!** So the pre-break stall leaks across the 30-day layoff, causing `_replay` to misclassify the welcome-back session as a **deload** (potentially prescribing a 2nd deload session at 90 kg)!
- **Conceptual fix:** (a) Exclude sessions before `start` in both `prevTops` and `_lastNonLight` inside `_replay`, matching `lightSessionDates`; (b) reset `deloadDone = 0` on a break reset.

#### BUG-07 [High]: `NextSetPlanner._effort` Applies Set 1's Subjective `rating` to Every Remaining Set of the Workout
- **Location:** `lib/coach/next_set.dart:433-446`.
- **Mechanism:** The post-set-1 rating prompt asks `"How did [session target] feel?"`. When a lifter has RPE off (the default) and rates Set 1 `"Too hard"`, `_effort(k, set)` reads `rating` for **every** $k \in \{0, 1, 2, 3, \dots\}$ — not just $k = 0$ (or sets at the rated weight).
- **Worked example:** Plan is $80\text{ kg} \times 8\text{–}10$. Set 1 gets $80 \times 6$, lifter taps `"Too hard"`.
  - After Set 1 ($k=0$): `effort == hard` → steps down **2 steps** to $75\text{ kg} \times 6\text{–}10$.
  - Set 2 at $75\text{ kg}$ feels comfortable and gets $8$ reps (no RPE).
  - After Set 2 ($k=1$): `_effort(1, set2)` **still returns `_Effort.hard`**! It subtracts an extra rep from $p$, shows `"Set 2 felt harder than usual"`, forces `NextSetRest.long`, and may even trigger a *second* unnecessary weight drop for Set 3!
- **Conceptual fix:** Apply `rating` only when `k == 0` (or when `(w0 - s.weight).abs() < 0.01`).

#### BUG-08 [High]: `CoachProvider.update()` Triggers Redundant Full-Database Scans on Every Single Logged Set + Cache Leak & Generation Race
- **Location:** `lib/main.dart:53-68`, `lib/providers/coach_provider.dart:114-149, 200-220, 355-402, 492-511`.
- **Mechanism:** `CoachProvider` is wired via `ChangeNotifierProxyProvider2<UserProvider, WorkoutProvider, CoachProvider>`. Every call to `WorkoutProvider.notifyListeners()` (every set added/edited, note edited, exercise selected) calls `CoachProvider.update()` → `_refresh()` → `_generation++`. Because `_exercises` is never pruned and `_loadDeloadWeeks()` / `readinessCalibration()` invalidate on `_generation`:
  1. **Every single set logged during an active workout** triggers:
     - Full-table scan #1: `getCoachWorkingSets()` (entire multi-year set history) + `lightSessionDates()` across all exercises (`detectedDeloadWeeks`);
     - Full-table scan #2: `getCoachWorkingSets()` again (`readinessCalibration`);
     - $3N$ SQL queries (`getExerciseProgressData`, `getCoachFeedback`, `getRecentCoachRatings`) for all $N$ exercises ever viewed in the app session — plus `getAllWeightEntries()` for every bodyweight/assisted lift;
     - **Even though 100% of those queries filter `ws.isCompleted = 1` and cannot possibly change until the workout finishes!**
  2. **Generation race on unit/goal change:** If `_load(key)` for generation $g$ is in flight when `settingsChanged` clears `_analyses` and bumps to $g+1$, the microtask for $g+1$ sees `_loading.contains(key)` and aborts immediately; then generation $g$ finishes and writes the **old unit/goal** report into `_analyses[key]`, briefly flashing wrong units/targets.
- **Conceptual fix:** Track a `completedHistoryVersion` (incremented only when a workout completes/edits history/deletes/restores, or when body weight / settings change) instead of bumping `_generation` on every active-workout `WorkoutProvider` notification. Guard `_load` completion with `if (generation != _generation)` or re-kick on mismatch.

---

### 4.2 Medium Severity

#### BUG-09 [Medium]: `stalled == true` with `stallCount == 0` ("Stalled 0 sessions · Deload suggested")
- **Location:** `lib/coach/progression_engine.dart:1032-1056`.
- **Mechanism:** `newBest` (which resets `stallCount = 0`) looks back `bestWindowDays = 84` days, whereas `stalled` compares `recent` vs `before` over `2 * block` sessions with **no 84-day cap**.
- **Worked example:** A lift trained every 10 days (`shortBreak = max(14, 20) = 20`, no break reset): Day 0 score $= 120$; Days 10–80 scores $= 110$; Day 90 score $= 115$.
  - On Day 90, `priorBest` within 84 days (Days 10–80) is $110$. Since $115 > 110 \times 1.005$, **`s.newBest = true` and `s.stallCount = 0`**.
  - Meanwhile `before` (Days 0–40) has max $120$ (from Day 0) and `recent` (Days 50–90) has max $115 \le 120 \times 1.005$, so **`s.stalled = true`**.
  - Result: `CoachStatus.stalled` with `DeloadAdvice(trigger: stalled(sessions: 0))` → UI displays **"Stalled 0 sessions"**.
- **Conceptual fix:** Require `!s.newBest && s.stallCount >= block` (or cap `before` to `bestWindowDays`) before flagging `s.stalled`.

#### BUG-10 [Medium]: Weekly Review Linear Pacing Fires Guaranteed Mid-Week False Alarms on Steady Splits
- **Location:** `lib/coach/weekly_review.dart:269-280`.
- **Proof:** For a muscle group with `sets == 0` so far this week, the volume nudge triggers whenever:
  $$\text{usual} \cdot \frac{\text{elapsed}}{7} > \max(3,\ 0.4 \cdot \text{usual})$$
  Because $3/7 = 0.4286 > 0.40$, **every muscle group trained once per week on Thu/Fri/Sat/Sun with $\text{usual} \ge 8$ sets is mathematically guaranteed to fire a false nudge on Wednesday** (and Thu for $\ge 6$ sets trained Fri–Sun).
- **Evidence in repo:** In `test/fixtures/synthetic_varied_review.md`, on a 100%-consistent 4-day program (Mon Push, Tue Pull, Thu Legs, Sat Shoulders), `Glutes + Quadriceps 0/12 sets → start Legs` fires **every single Wednesday** (58 volume nudges across 219 days).
- **Conceptual fix:** Do not trigger volume nudges until either (a) the lifter is behind their *session* count or past the weekday they usually train that group, or (b) `elapsed >= 5` (Friday+) when a group still has 0 sets, or (c) pace against historical weekday distribution.

#### BUG-11 [Medium]: Deload Weeks and Partial Weeks Drag Down the Weekly Review's "Usual" Baseline
- **Location:** `lib/coach/weekly_review.dart:250-266`.
- **Mechanism:** `usual` averages all previous 4 weeks with $\ge 1$ workout. A deload week (−1/3 sets) or a 1-workout travel/illness week lowers `usual` for the next 4 weeks *(visible in `synthetic_varied_review.md`: after the 2026-02-09 deload week, Triceps usual drops from 21 to 17.8; after the 1-workout week 2026-01-19, usual workouts drops from 4 to 3.3 for a full month)*.
- **Conceptual fix:** Exclude planned/detected `deloadWeeks` from the `usual` denominator, and consider using the **median** (or trimmed mean) of the last 4–6 trained non-deload weeks instead of the arithmetic mean.

#### BUG-12 [Medium]: Barbell Suggestions for `lbs` Users End in `.09 lbs` (`134.09`, `139.09`, `144.09 lbs`)
- **Location:** `lib/coach/load_grid.dart:107-118`, `lib/models/user_profile.dart:12, 108`.
- **Mechanism:** `UserProfile.defaultBarWeightKg` defaults to `20.0 kg`. For an `lbs` user who doesn't manually override the bar weight, `LoadGrid._plateFloor` computes `_round2(20.0 * 2.20462) = 44.09 lbs` (ignoring `PlateDefaults.barWeightLbs = 45.0`). Every 5 lb plate increment lands on `44.09 + 5k` → **`134.09 lbs`, `139.09 lbs`, `144.09 lbs`**.
- **Conceptual fix:** When `unit == 'lbs'` and the bar weight is within tolerance of the default `20.0 kg` Olympic bar (or when the user switched to `lbs` without setting a custom bar), snap to `45.0 lbs` (`PlateDefaults.barWeightLbs`).

#### BUG-13 [Medium]: Trend Chart & 4-Week Headline Delta Include Light/Deload Sessions (and Mislabel Non-4-Week Intervals)
- **Location:** `lib/coach/progression_engine.dart:330-354`, `lib/l10n/app_en.arb:35-53`.
- **Mechanism:** `_replay` and `CoachStatus.progressing` exclude `s.light` sessions, but `valued = sessions.where((s) => s.value != null)` includes every light and deload session. Taking a coach-recommended deload (−10% weight at `lo` reps → ~15–20% lower e1RM) causes the 3-session moving average to plunge and turns the headline **red (`−6% to −10% in 4 weeks`)**, visually punishing the lifter for deloading. Additionally, when history spans only 10 days or has a 6-month gap, `earlier` falls back to `trend.first` while the UI still prints `"+X% in 4 weeks"`.
- **Conceptual fix:** Exclude `s.light` / `s.deload` sessions from the moving average (optionally plotting them as distinct hollow markers), and adjust the label when the span between `earlier` and `last` is outside ~3–5 weeks.

#### BUG-14 [Medium]: `CoachCard` Headline and `WeeklyReviewCard` New Bests Use `formatWeight` Instead of `formatLoad`
- **Location:** `lib/widgets/coach/coach_card.dart:233`, `lib/widgets/coach/weekly_review_card.dart:120`.
- **Impact:**
  - High-rep (`hi > 12`) bodyweight pull-ups on `CoachCard` display `"0 kg × 15"` instead of `"BW × 15"`, and assisted dips show `"25 kg × 15"` instead of `"BW − 25 kg × 15"`.
  - Weekly review New Bests (`WeekRecord` lacks `loadType`) display `"Pull-ups: 0 kg × 12"` (or `"0.1 kg × 12"`) and `"Assisted Pull-ups: 15 kg × 10"`.
- **Conceptual fix:** Use `text.weight(...)` in `CoachCard._Headline` and `formatLoad(..., type: today.library[r.exerciseId]?.loadType ?? LoadType.external)` in `WeeklyReviewCard`.

#### BUG-15 [Medium]: `CoachReasonCode.deloadWeek` `days` Off-by-One Makes `"last day"` Unreachable Dead Code
- **Location:** `lib/coach/progression_engine.dart:377, 540, 560`, `lib/l10n/app_en.arb:1168`.
- **Proof:** `DeloadWindow.end` is exclusive midnight (e.g., Monday Dec 8 00:00 for a Dec 1–Dec 7 week). Whenever `activeWeek.contains(now)` is true, `now` has date $\le$ Dec 7, so `calendarDaysBetween(now, activeWeek.end)` is **always $\ge 1$** (values `7, 6, 5, 4, 3, 2, 1`). On the actual last day (Dec 7), `days == 1` prints `"1 day left"`, and the `=0{last day}` ICU plural branch can **never execute**.
- **Conceptual fix:** Pass `days: calendarDaysBetween(now, activeWeek.end) - 1` (yielding `6..0`, where `0` is the last day and `1` is 1 day left after today).

#### BUG-16 [Medium]: `CoachReasonCode.feedbackAdjusted` Misstates How Many Suggestions Were Rated Too Hard/Easy
- **Location:** `lib/coach/progression_engine.dart:890-916`, `lib/widgets/coach/coach_text.dart:155-164`, `lib/l10n/app_en.arb:422-434`.
- **Mechanism:**
  1. `agreeing` counts `signals` (rating + logged rep delta) matching `value.sign`, NOT actual `tooHard`/`tooEasy` ratings. Three `"About right"` ratings with missed reps produce `value = -1.0, agreeing = 3, counted = 3` → UI states `"You rated 3 of your last 3 suggestions too hard"` when the lifter tapped `"Too hard"` **zero** times.
  2. If the lifter gave 1 `"About right"` rating while `prior = -1.5` pushes `value = -1.0`, `counted = 1` and `agreeing = 0` → `sessions != 0`, so UI states **`"You rated 0 of your last 1 suggestions too hard"`**.
- **Conceptual fix:** Count actual ratings matching the direction (or phrase the reason around "ratings and logged sets"), and fall back to the `prior` wording whenever `agreeing == 0`.

#### BUG-17 [Medium]: `NextSetPlanner` Edge Cases (`_lastGood` Unclamped Reps, Hard-Fail Missed in `_lastGood`, Negative `p` in UI String)
- **Location:** `lib/coach/next_set.dart:366-374, 405-408, 423-428`.
- **Mechanisms:**
  1. **Unclamped `_lastGood` projection:** After a good Set 1 ($100\text{ kg} \times 10$), if Set 2 drops to $40\text{ kg}$ and fails at 2 reps, `_repsAt(100, 9, 40) = 67` with no upper clamp → advises **`40 kg × 67+`**. Conversely, loading $100\text{ kg}$ after $40 \times 10$ and failing at 2 reps gives `_repsAt(40, 9, 100) = -14` → holds **`100 kg × 1+`** instead of stepping down!
  2. **`_lastGood` disagrees with failure definition:** Line 361 defines failure as `2*a < lo || (hard && a <= lo - bigMiss)`, but `_lastGood` (line 425) only checks `2 * sets[j].reps >= lo`, treating a hard-missed failed set as "good".
  3. **Zero or negative `target` in UI string:** Line 406 emits `SetReason(setFatigueExpected, reps: a, target: p)` without clamping `p >= 1`. When `a = 3, drop = 3, hard = true`, `p = -1` → UI prints `"the next set would only reach about -1 reps"`.
  4. **`setOnPlan` ignores hard RPE:** Line 398 (`k == 0 && second != null && a >= planned`) returns `NextSetRest.normal` immediately without checking `effort == _Effort.hard`.

#### BUG-18 [Medium]: Per-Lift Deload + Layoff Double Reduction
- **Location:** `lib/coach/progression_engine.dart:389-410, 570-590`.
- **Mechanism:** Line 571 (`if (status != baseline && activeWeek == null && daysSince > shortBreak)`) skips `activeWeek` deloads but **does not skip per-lift `CoachStatus.deloading`**. Taking a 20-day vacation after 1 session of a 2-session deload ($90\text{ kg}$ after $100\text{ kg}$) applies `welcomeBack` ($-5\%$) **on top of** the deload ($-10\%$), suggesting $85\text{ kg}$ with both `deloadContinue` and `welcomeBack` — contradicting the rule that "the break was the deload".

#### BUG-19 [Medium]: `TodayPlanner.pick` Permanently Starves New or Dormant Templates, and `sessionMatchesTemplate` Leaks Across Templates
- **Location:** `lib/coach/today_plan.dart:168-174, 249-253`.
- **Mechanisms:**
  1. When `rotation == false`, `rotationSet` includes only templates done in the last 56 days. Adding a brand-new template (e.g., `Legs B`) or neglecting a template for 57 days **completely removes it from `candidates`** as long as at least one other template was trained — the coach will never suggest it!
  2. In `sessionMatchesTemplate(s, t)`: if `s.templateId` is non-null and points to Template A (`s.templateId != t.id`), it still falls through to `_coversTemplate(s, t)`. Thus training a Full Body template (A) falsely marks a subset Pull template (B) as "done today".

---

### 4.3 Low Severity & Consistency Issues

| ID | Location | Issue |
|---|---|---|
| **BUG-20** | `lib/coach/body_load.dart:46, 96, 231-265` | (a) `bodyweightMoreReps` is appended *without* removing `hitTopOfRange`, so the Why sheet prints `"Time to add weight"` right above `"Weight goes on once you reach 15"`; (b) uses `last.top` instead of `base.top` when a one-off light session was ignored; (c) `usedAddedLoad` scans all time with no lookback (one weighted test 3 years ago disables the rep ladder forever); (d) `engineKg` becomes $\le 0$ if `assistance >= BW`, silently dropping sets. |
| **BUG-21** | `lib/coach/progression_engine.dart:410-507` | When `bigStepRepsFirst` extends `hi` by +4, `belowRange` (line 475) and `lastRating == tooHard` (line 506) build suggestions with unextended `range.hi`, contradicting the `bigStepRepsFirst(target: hi)` reason already in `reasons`. |
| **BUG-22** | `lib/coach/load_grid.dart:42-43, 84-90` | `LoadGrid.up` ignores `ladder` whenever `steps >= 2` (can land on non-existent stack weights); allowed snap steps omit common commercial increments (`7.5, 10 kg`; `1, 1.5, 7.5, 12.5, 15 lb`). |
| **BUG-23** | `lib/widgets/coach/coach_card.dart:192`, `coach_suggestion_row.dart:159` | Both pass `plateLoaded: exercise.usesPlateCalculator` to `CoachWhySheet`, even though `CoachService.analyse` forces `CoachEquipment.stack()` for bodyweight/assisted lifts — so the Why sheet claims `"Weight step from your plates"` when the engine actually learned a stack step. |
| **BUG-24** | `lib/widgets/coach/coach_tab.dart:28-38`, `coach_today.dart:99-227` | Each of the 4 Coach tab cards calls `CoachToday.of(context)` independently on every build, executing `WeeklyReviewer.review()` **8 times** and `TodayPlanner.pick()` / `DeloadWeekPlanner.recommend()` **4 times** per frame. |
| **BUG-25** | `lib/coach/progression_engine.dart:495-511, 870-917` | (a) Feedback matching uses `calendarDaysBetween == 0` instead of `workoutSessionId`, colliding on two-a-day workouts; (b) `atWeight` tolerance `max(0.3, 0.01·w)` is $2\text{ kg}$ at $200\text{ kg}$, conflating adjacent load steps; (c) `lastRating == tooEasy` overrides `belowRange` (`repeat`) into `addWeight` even after a severe miss; (d) `coachReasonLastTooHard` claims "top of your range" even when `push` triggered `addWeight` at `hi - 1`. |
| **BUG-26** | `deload_week.dart:100-129`, `coach_service.dart:98`, `next_set.dart:120`, `progression_engine.dart:447, 516` | (a) `DeloadWeekPlanner.detect` only checks Monday–Sunday weeks (misses Wed–Tue deloads, confirmed in `synthetic_varied_deload.md`); (b) ending a planned deload on Day 2 triggers a 28-day cooldown; (c) `CoachService.analyse` passes future weigh-ins to `bodyWeightAt` during `asOf` backfills (diverging from `CoachReplay`); (d) `FatigueModel.learn` includes fragments in `usualSets` and `usualRpeAt`; (e) `missedTwice` doesn't ignore prior breaks/deloads/light sessions; (f) `recentLight` compares against `last.date` instead of `now`; (g) `coach_feedback` rows are not invalidated or converted if an exercise's `loadType` changes. |

---

## 5. Deep Critique of the Underlying Sports-Science & Statistical Models

Beyond concrete bugs, several deeper methodological limitations constrain how intelligent and broadly applicable the coach can be across diverse lifters:

### 5.1 Epley Formula Drift & Blindness to RPE/RIR in Session Scoring
- **Non-linear error:** Epley ($w(1 + r/30)$) is linear in reps and systematically **overestimates** 1RM for many lifters at $r \ge 10$ (especially on isolation lifts) while **underestimating** relative intensity shifts at $1\text{–}3$ reps (where $1 + 1/30 = 1.033$ gives a 1RM *higher* than a true 1RM!). Even for a genuine 1-rep max ($r = 1$), `estimateOneRepMax(100, 1)` returns **$103.33\text{ kg}$** instead of $100\text{ kg}$!
- **RPE blindness causes false stalls:** Because `analyze` completely ignores `set.rpe`, a lifter who lifts $100\text{ kg} \times 8$ at RPE 10 in Week 1, RPE 9 in Week 2, RPE 8 in Week 3, and RPE 7 in Week 4 has **identical Epley scores** every week — the coach flags them as **Stalled** when they actually gained ~10% true strength! Conversely, grinding $100 \times 8$ at RPE 10 after doing it at RPE 7.5 shows zero regression to the engine.

### 5.2 Double-Progression Assumptions & Training-Style Blind Spots
- **Fixed straight-set bias:** Checking `top` and `second` at the *exact same weight* works well for classic straight-set double progression (3×8–10 at one load), but breaks down for widely used evidence-based protocols:
  - **Top set + back-off sets** (e.g., 1×6 @ 100 kg, 2×8 @ 85 kg): `second` is `null` every session, so `secondSetSlack` is unused and `s.score` averages the heavy top set with a submaximal back-off set.
  - **Reverse pyramid training (RPT):** Set 2 is intentionally 10% lighter. `NextSetPlanner` has no habit model (explicitly deferred in N1), so it repeatedly tells RPT lifters to hold weight on Set 2.
  - **Ascending pyramids:** The heaviest set is Set 3 or 4, so `second` is always `null` (there is no set *after* `topIndex` at `topWeight`).
  - **Set-count progression:** Adding a 4th set at the same weight and reps is genuine volume overload, yet invisible to `s.score` (which only averages the top 2 sets).

### 5.3 Statistical Fragility of Block-vs-Block Stall Detection
- Comparing $\max(\text{recent block}) \le 1.005 \cdot \max(\text{before block})$ uses **order statistics (maxima)**, which have high variance and strong sensitivity to single-day outliers:
  - One unusually great day (high caffeine, generous ROM, long rest) in `before` creates an artificial ceiling that flags a steady upward climb in `recent` as "Stalled".
  - A **fixed 0.5% margin** ignores exercise-specific noise (a 20 kg lateral raise cannot move by 0.5%; its smallest step is 5%–10%, whereas a 200 kg deadlift can move 1.25%).
  - **Frequency penalty:** Because `block = max(5, count_in_21d)`, a 1×/week lifter must wait **10 weeks** ($2 \times 5$) before a stall can ever be detected, while a 3×/week lifter needs 18 sessions (6 weeks) — neither aligns well with standard 4–6 week fatigue accumulation timescales.

### 5.4 Muscle-Group Volume Accounting & Uniform Recovery Cap
- **Full-credit double-counting:** Every set gives `1.0` full set to every listed muscle group. On default exercises, `Bench Press` (`Chest, Triceps, Shoulders`) + `Incline Bench` + `Dips` + `Overhead Press` + `Tricep Extensions` gives `Triceps` 21+ sets/week even when direct triceps work is only 3 sets (and makes the `"10–20 sets/week"` hint misleading). Sports-science consensus (e.g., Pelland/Schoenfeld fractional volume) counts primary movers as `1.0` and synergists as `0.5`.
- **Flat 7-day recovery cap:** `TodayPlanner` treats 1 set of biceps and 12 heavy sets of quads identically — both linearly recover to 100% at 7 days, with no awareness of how hard or high-volume the last session was.

### 5.5 Backtest Methodology: Imitation vs. Optimality
- The primary validation metrics (`Decision agrees`, `Weight exact`) measure **how closely the coach imitates what an uncoached human happened to do historically**. As `coach_backtest_outcomes.dart` itself notes, *"Agreement is not the same as optimal"*:
  - On `synthetic_history.json`, default session agreement is only **38%** (and 49%–58% on the owner's real logs), largely because humans fluctuate unpredictably.
  - Tuning `CoachConfig` parameters to maximize agreement against a single user's 3-month log risks **overfitting to one lifter's idiosyncrasies** (e.g., the owner always training near RPE 10, leaving 85/86 workouts unnamed, and logging 1 template).
  - The byte-identical CI guard is great for catching accidental regressions, but because any improvement requires bumping `engineVersion` and regenerating 6+ fixtures, it creates **conservatism bias** that led the codebase to avoid fixing known divergences (e.g., D1 uncapped readiness Epley, `repsBothSides` e1RM).

---

## 6. Prioritized Improvements & Algorithmic Upgrades

### Tier 1 — High-Impact Fixes (Correctness & Performance, Zero UX Bloat)
1. **Fix `BodyLoad` across all engines:**
   - Pass `loadType` and `repsBothSides` in `getCoachWorkingSets()` so `detectedDeloadWeeks` and `readinessCalibration` operate on effective load and per-side reps.
   - Add a `minWeight` floor to `LoadGrid` / `NextSetPlanner` / `withReadiness` so bodyweight lifts at `0` added kg never emit phantom step-downs or break the missed-target guard.
   - Stop `BodyLoad._suggestionToLogged` from turning `welcomeBack`/`readinessLighter` cuts into rep PRs, and replace (rather than append after) `hitTopOfRange` with `bodyweightMoreReps`.
   - Use `formatLoad` / `CoachText.weight` in `CoachCard._Headline` and `WeeklyReviewCard`.
2. **Fix `ReadinessModel` calibration confounding:**
   - Compare low-day performance against the **expected target** (or RPE-adjusted e1RM: $w(1 + (r + (10 - \text{RPE}))/30)$ when RPE is logged) rather than raw prior e1RM, and increase `ratingWeight` (or treat `"Too easy"` on a shifted target as strong evidence of $-1.0$) so compliant lifters can actually calibrate `belief` below 0.
3. **Fix `repsBothSides` math end-to-end:**
   - Compute Epley, `showsOneRepMax`, and `NextSetPlanner._repsAt` on per-side reps (`reps / 2`), and step rep targets by `2` for both-sides lifts so the coach never asks for an odd total like `17` reps.
4. **Fix `_replay` layoff & stall edge cases:**
   - Bound `prevTops` and `_lastNonLight` by `start` so welcome-back sessions are never flagged as `lightSessionIgnored` or deloads.
   - Require `!s.newBest && s.stallCount >= block` before flagging `s.stalled`.
   - Skip `welcomeBack` cut during active per-lift `CoachStatus.deloading`.
   - Exclude `s.light` / `s.deload` sessions from the trend moving average and 4-week delta.
5. **Fix `NextSetPlanner` edge cases:**
   - Scope `rating` fallback in `_effort` to `k == 0` (or sets at the session target weight).
   - Clamp `_lastGood` projected reps to `[1, hi]` and align `_lastGood` with the full failure predicate; clamp `target` in `setFatigueExpected` to $\ge 1$.
6. **Fix `CoachProvider` query storm & `CoachToday` recomputation:**
   - Separate `completedHistoryVersion` from active-workout set edits so logging a set only runs pure-Dart `nextSetFor` (0 SQL queries!) instead of scanning the entire database twice.
   - Provide `CoachToday` once at `CoachTab` level (via `InheritedWidget` / `Provider`) instead of calling `CoachToday.of` 4× per build.
   - Fix `lbs` default bar snapping (`45 lbs`), `deloadWeek` `days - 1` off-by-one, `feedbackAdjusted` count wording, and `CoachWhySheet`'s `plateLoaded` flag for BW lifts.

### Tier 2 — Core Algorithmic Upgrades (Still Pure Dart, Offline, Explainable)
1. **RPE-Aware Session e1RM & Autoregulation (Graceful Opt-In):**
   - Fix Epley at $r = 1$: return exact $w$ when $r = 1$ (and consider blending Brzycki/Epley or using the Helms/Zourdos RPE-to-RIR chart).
   - When RPE is consistently logged on an exercise ($\ge 3$ recent sessions), compute **RIR-adjusted e1RM**:
     $$\text{e1RM}_{\text{RIR}} = w \left(1 + \frac{r + \max(0,\ 10 - \text{RPE})}{30}\right)$$
     This immediately distinguishes "stalled at RPE 10" from "getting easier at RPE 7.5" and unlocks **RPE-gated progression** (e.g., hitting `hi - 1` at `RPE <= usual - 1.5` earns an immediate weight bump).
2. **Robust Statistical Stall Detection (Theil-Sen Slope / EWMA):**
   - Replace brittle `max(recent) <= 1.005 * max(before)` with a **Theil-Sen median slope** (resistant to single-day outliers) or **EWMA with noise-scaled deadband** over the last 4–6 weeks (minimum 4 sessions, time-normalized rather than frequency-penalized).
   - Scale the significance threshold to the lift's empirical session-to-session noise (MAD of residuals) and minimum relative load step (`step / W`), so a 200 kg squat and a 10 kg lateral raise aren't judged by the same 0.5% bar.
3. **Smarter Weekly Review Pacing & Deload-Free Usual:**
   - Compute `usual` as the **median** of the last 4–6 trained *non-deload* weeks.
   - Fix Wednesday false alarms by either (a) learning each muscle group's typical training weekday(s) from the 56-day window, or (b) evaluating volume nudges relative to *remaining typical training days* (`remainingSessions * typicalSetsPerSession < deficit`) rather than linear `elapsed / 7`.
4. **Stimulus-Weighted Recovery & Fractional Muscle Volume:**
   - Allow optional primary/secondary muscle tagging (1.0 / 0.5 set credit), or weight recovery time by recent set volume: e.g., $T_{\text{recover}}(g) = \text{clamp}(1.5 + 0.35 \cdot \text{lastSessionSets}_g,\ 2,\ 6)\text{ days}$ instead of a flat 7-day cap.
5. **Sliding-Window Historical Deload Detection:**
   - Replace Monday–Sunday calendar bucketing in `DeloadWeekPlanner.detect` with a **7-day sliding window** starting at each light-session date, catching Wed–Tue deloads cleanly on restored backups.
6. **Per-Exercise Overrides & Progression Styles:**
   - Let users optionally pin a **custom rep range** (e.g., 3–5 on Deadlift, 12–15 on Lateral Raises), **custom load increment** (for 7.5 kg Technogym stacks or 1 lb fractional plates), and **progression model**:
     - *Double Progression* (current default),
     - *Top-Set + Back-Off* (progresses Set 1 independently; prescribes Set 2+ at $-10\%\text{ to }-15\%$),
     - *Linear / Wave Loading* (ideal for beginners or Strength blocks),
     - *RPE-Targeted* (maintain load within an RPE band like 7.5–8.5).
7. **Fix `TodayPlanner` Template Starvation:**
   - Include *all* usable templates in `candidates` (giving recently-unused templates a bounded score bonus or recency decay rather than hard-excluding them), and make `sessionMatchesTemplate` return `false` when `s.templateId != null && s.templateId != t.id`.

### Tier 3 — Backtest & Verification Upgrades
- **Outcome-oriented metrics:** Alongside imitation agreement, evaluate **downstream training outcomes**: % of `addWeight` calls where the lifter hit `>= lo` next session, % of `stalled` calls followed by real plateau vs. immediate PR, calibration reliability curves for `ReadinessModel`, and flip-flop rate across all goals.
- **Expanded synthetic personas:** Add CI fixtures for `lbs` barbell lifters, RPT/top-set-backoff lifters, pure bodyweight calisthenics athletes, high-rep both-sides lifters (12–15 reps/side), and Wed–Tue deloaders.

---

## 7. New Ways to Use & Expand the Virtual Coach

PlateLog already has rich surrounding infrastructure (`WarmupGenerator`, `PlateCalculator`, `WeightGoal`, `WorkoutExerciseGroup` supersets, `MuscleGroupBalance`, `ProgressScreen`, `HomeBlock`, `HomeWidgetService`, `RestTimerController`) that currently operate in isolation from the Coach. Connecting them unlocks high-value features with minimal added UI complexity:

1. **Coach-Driven Smart Warm-Up Ramp:**
   - Wire `CoachReport.suggestion` (already known before Set 1!) directly into the existing `WarmupGenerator` (`lib/utils/warmup_generator.dart`), adding a one-tap `"Warm up to 92.5 kg"` action inside `CoachSuggestionRow` so lifters never have to manually calculate ramp sets for a newly progressed weight.
2. **Inline Plate-Loading Preview on Targets:**
   - For `usesPlateCalculator` lifts, run `PlateCalculator.calculate` on `suggestion.weight` / `NextSetAdvice.weight` and show a compact chip (`"20 + 10 + 2.5 / side"`) right under the target — especially helpful when `nextSet` steps down mid-workout (`"Take off 1.25 / side"`!).
3. **Workout-Context & Pre-Fatigue Awareness (`WorkoutPlace`):**
   - `tool/backtest_data.dart` *already* computes `WorkoutPlace(position, sameMuscleSets)` — how many working sets for shared muscle groups were already done earlier in the workout!
   - Bringing this into live coaching solves a classic gym problem: if you normally do Incline Bench 1st (0 prior chest sets) and today you do it 3rd after Flat Bench + Dips (6 prior chest sets), the coach can recognize the pre-fatigue context — tempering Set 1 expectations (`−1 step` or `−1 rep`) and avoiding false `"belowRange"` / `"regressed"` flags!
4. **True Periodized Mesocycle Builder (Upgrading `TrainingBlock`):**
   - Currently, `TrainingBlock` is just a countdown timer to a deload week — Weeks 1 through $N-1$ run identical rules.
   - Upgrade it into real periodization using the existing engine primitives:
     - **Hypertrophy Accumulation (MEV → MRV):** Week 1 starts at `usualSets - 1` (target RPE 7.5), adding volume/effort across Weeks 2–4, culminating in Week 5 deload.
     - **Strength Peaking:** Gradually narrows/lowers rep range across the block (e.g., W1: 6–8 → W2: 5–7 → W3: 4–6 → W4: 3–5 → W5: deload/test).
     - **End-of-Block Review:** Automatic mesocycle summary comparing block start vs. end e1RM, total volume, PRs, and suggesting the next block's focus.
5. **Body-Weight Trend / Cut-vs-Bulk Awareness:**
   - PlateLog already tracks `weight_entries` and `WeightGoal` (`targetWeight`, `targetWeightStart`).
   - Computing the 4-week body-weight rate of change (e.g., losing $> 0.5\%\text{ BW/week}$ = cutting; gaining $> 0.25\%\text{ BW/week}$ = bulking) lets the coach:
     - Automatically temper progression aggressiveness & extend stall windows during a **cut** (preventing demoralizing "Stalled" flags when maintaining strength in a deficit is actually a win);
     - Surface relative strength ($\text{e1RM} / \text{BW}$) on the Coach card and Lift Board so lifters cutting weight see their **relative strength rising** even when absolute load holds steady.
6. **Plateau-Breaker & Exercise-Swap Advisor:**
   - When an exercise triggers a 2nd consecutive stall cycle (or fails to beat pre-deload scores within 3 sessions after a deload), offer a `"Break this plateau"` card in the Why sheet:
     - Suggest biomechanical variations already in the user's library sharing the same primary muscle groups (e.g., *Barbell Bench Press* → *Incline Dumbbell Press* or *Close-Grip Bench*), or
     - Offer a 4-week rep-range pivot (e.g., temporarily shift a stalled 6–8 lift into 10–12 for hypertrophy stimulus).
7. **Flexible Readiness Modulation Strategies:**
   - Instead of hard-coding "always drop 1 weight step" on low-readiness days (which many lifters dislike because it loses heavy neurological touch), offer a user preference or quick choice on the check-in card:
     - **Lighter load:** −1 step, same reps (current);
     - **Lower volume:** keep top-set weight, reduce planned sets by 1 (often superior for maintaining strength on low-sleep days);
     - **RPE cap:** keep weight, cap effort at `usualRpe - 1`.
8. **Post-Workout Coach Debrief:**
   - Show a compact recap on workout completion: PRs achieved, lifts that just unlocked `"Add weight next time"`, any newly emerging stalls, updated weekly muscle-group completion bars, and quick one-tap ratings for any unrated exercises.
9. **Progress Charts & Home Dashboard Integration:**
   - **Progress tab:** Overlay the coach's 3-session moving average, shaded deload windows, training-block boundaries, and a `"Next target"` dot on `ExerciseProgressTab`.
   - **Home screen (`HomeBlock`):** Add an optional `"Coach Today"` dashboard block showing today's recommended workout + block week + any active deload/stall alerts, and optionally expose it on an Android home-screen widget.
10. **Superset-Aware & Auto-Start Rest Timer:**
    - When two exercises share a `WorkoutExerciseGroup` (superset), halve or offset `suggestedRestSeconds` for antagonist pairs (e.g., Chest + Back) while keeping full rest for agonist/compound pairs; add an opt-in `"Auto-start coach rest"` toggle.
11. **Long-Term Structural Balance Coaching:**
    - Connect `classifyMuscleGroupBalance` (`lib/models/analytics.dart`, already computed for Analytics!) to `WeeklyReviewer`: if Push:Pull or Quad:Hamstring set ratios stay skewed ($> 1.5\times$ or $< 0.5\times$) over 4+ weeks, surface a gentle template-balance suggestion on the Coach tab.
12. **Coach Telemetry & Calibration Dashboard:**
    - A dedicated `"Coach Insights"` modal (accessible from the Coach tab AppBar) showing:
      - Per-lift calibration bias (`Push` / `Standard` / `Careful`) with one-tap reset;
      - Readiness calibration curve (*"On your 5 low-sleep days, your e1RM averaged −1.2% vs. normal days"*);
      - Historical adherence (*"You followed the coach's target within ±1 step on 86% of sets this month"*);
      - Estimated 4-week strength velocity across the top 6 main lifts.
