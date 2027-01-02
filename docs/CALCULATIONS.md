# PlateLog calculations

Roadmap P2-M1. One definition per number the app shows, written before any code moves (P2-M2). The places where two parts of the app compute the same thing differently are numbered **D1–D13** at the end; they feed P2-M3.

Written 2026-12-16 against `main` 1.12.0+44 (schema v17). Line numbers drift, so the function names are the reference.

**Since P2-M2 (1.12.1+45)** the shared rules live in `lib/metrics/metrics.dart` (pure Dart): `volumeWeightSql` / `volumeWeightOfStored` / `setVolume` (§ 1), `isWorkingSet` (§ 0.3), `estimateOneRepMax` (§ 3), `addedLoad` / `effectiveLoad` (§ 0.6), `recordWeight` / `repMaxWeight` (§ 4). The places named below call them; `test/services/metrics_golden_test.dart` pins every figure on the synthetic history. The coach keeps its own copies (D1).

## 0. Shared rules

### 0.1 Storage and units
- Weights are stored in **kg**, as the user typed them converted once (`utils/weight_format.dart: unitToKg`). The stored number is never rounded.
- Display: `kgToUnit` multiplies by `lbsPerKg = 2.20462`; `formatDecimal` shows at most two decimals with trailing zeros dropped, using the app language's decimal separator ("92,5" in Italian). `formatWeight` adds the unit.
- Exports (CSV, JSON) write the raw stored kg numbers, never formatted.
- Every total below is computed in kg and converted only for display.

### 0.2 Load types (`models/exercise.dart: LoadType`, schema v17)
What the logged `weight` means:
- `external`: the load lifted.
- `bodyweight`: the added load (a belt, a vest). Under `BodyLoad.placeholderKg` (1 kg) it is a placeholder for "none" (the owner logged pull-ups as 0.1 kg).
- `assisted`: the assistance (machine counterweight, band). Less is harder.

Display: `l10n/load_format.dart: formatLoad`: "92.5 kg", "BW + 10 kg" / "BW" (under 1 kg), "BW − 25 kg" / "BW" (0 or less).

### 0.3 Working sets
A **working set** is one with `isWarmup = 0`. Every volume, rep, e1RM and record figure uses working sets only, except where D2/D3 say otherwise. Where a query also needs the workout to be finished it says `isCompleted = 1`.

### 0.4 Partial reps
`exercise_sets.partialReps` (schema v12) is shown next to the reps ("8 +2") and exported, but **never counted**: volume, reps, e1RM, records and the coach use full reps (`ExerciseSet.volume`).

### 0.5 Both-sides exercises
`Exercise.repsBothSides`: the logged reps are the total for both sides (16 = 8 a side). The coach's rep ranges are per side (`ProgressionEngine._forGoal`, `sides = 2`); since P2-M3 so are e1RM (Progress) and the rep-range bands (`repsPerSide` / `repsPerSideSql`, an odd total floors). Volume, reps totals and records use the logged total: the same lift is always compared with itself, so the factor cancels.

### 0.6 Body weight at a date
`coach/body_load.dart: BodyLoad.bodyWeightAt(at, entries, fallbackKg, windowDays = 14)`: the body-weight entry nearest `at` within 14 days; otherwise the latest entry up to `at`; otherwise the nearest at all; otherwise `fallbackKg`. Entries of 0 kg or less are ignored.

**Effective load** (what a bodyweight or assisted set really moved): body weight + added load, or body weight − assistance (never under 0). A bodyweight placeholder under 1 kg counts as 0.

### 0.7 Sets that complete another (schema v21, plan 15)
`exercise_sets.continuesSet = 1`: the set finishes the working set of the same exercise before it (100 kg × 3 of a planned 6, then 80 kg × 3). It is a working set in every sum and maximum (volume, reps, e1RM, records), but **not one more set** in a count of sets (`isCountedSet`, `setCountSql`, `ExerciseSet.countsAsSet`). The coach doesn't read it at all.

## 1. Volume

**Definition:** sum over working sets of `volume weight × reps` (full reps; a set with no reps adds 0).

**Volume weight** (the analytics rule): the logged weight for an `external` lift (null weight = 0); **0 for bodyweight and assisted** lifts, which count only by sets. A set whose exercise row is gone counts as external.

Computed in:
- SQL: `services/analytics_service.dart: AnalyticsService._volumeWeight` (and an inline copy in `DatabaseHelper.exportWorkoutsAsCsv`, D12), used by `periodSummary`, `categoryVolume`, `workoutTotals`, `repRangeBreakdown`.
- Dart, same rule: `models/exercise_set.dart: ExerciseSet.volumeFor(LoadType)`, used by the Workout Details header (`workout_detail_screen.dart`), the History list (`workout_history_screen.dart`) and the PDF totals (`pdf_report_service.dart`).

**Exception, Progress:** the exercise chart (`providers/progress_provider.dart`) uses the logged weight for an external lift and the **effective load** for bodyweight/assisted ones (`_bodyLoadDay`), so a pull-up day has volume there and none in Analytics. Deliberate (it charts one lift's work), but see D4.

**Muscle groups:** `muscleGroupVolume` and `muscleGroupBalance` give a set's full volume (and, for balance, one set) to **each** tagged group; an exercise with no group goes to "Untagged" (volume) or is skipped (balance). A lift that adds no volume (bodyweight, assisted, no weight logged) has no entry in the volume card, and a week of nothing else isn't on it; the balance counts its sets. The group totals can sum to more than the workout total (D7).

## 2. Sets and reps
- **Sets:** the count of working sets, without those that complete another (§ 0.7), everywhere: Analytics, History, Workout Details, the PDF, the Progress chart and the workouts CSV (since P2-M3; D2, D3).
- **Reps:** the sum of full reps of working sets (`periodSummary`, `workoutTotals`, Progress `totalReps`), logged with a weight or without. A lift logged by reps alone (Crunches) has no top set, volume or e1RM in Progress, only these.
- **Average weight** (Progress, external): `totalVolume / totalReps`.
- **Rep-range bands** (`AnalyticsService.repRangeBreakdown`, `models/analytics.dart: RepRangeBand`): 1–5 strength, 6–12 hypertrophy, 13+ endurance, by reps per side (§ 0.5; sets with 0 or no logged reps are left out); completed workouts only. Deload weeks are left out (§ 5).

## 3. Estimated one-rep max (e1RM)

**Definition:** Epley, `w × (1 + reps / 30)`, for `1 ≤ reps ≤ 12` (reps per side, § 0.5); null above 12 (the formula drifts) and for 0 reps. Per day, the best working set's estimate.

Computed in:
- `metrics/metrics.dart: estimateOneRepMax(weightKg, reps, {maxMeaningfulReps = 12})`: the Progress chart (external: logged weight; bodyweight/assisted: effective load, from the nearest weigh-in or else the profile body weight; null when neither is known).
- Coach engine: `coach/progression_engine.dart` calls `estimateOneRepMax` with `maxMeaningfulReps: repCap` (the coach's config).
- Coach readiness: `coach/readiness.dart: _topE1rm`, its own copy, **uncapped** (D1).
- Coach next set: `coach/next_set.dart` uses the inverse (reps at a new weight, the `epleySteps` weight step); deliberate, the coach keeps its formulas so the guard stays identical.

## 4. Personal records and rep maxes

**Record ("New best"):** `utils/personal_records.dart: findRepRecords`: a working set with weight and reps is a record when no earlier set of the exercise matched it on both weight (≥) and reps (≥). The first set ever is not a record. Live check before insert: `services/workout_repository.dart: isRepPersonalRecord`; full replay after an edit or delete: `recalculatePersonalRecords`. Both look at every workout, finished or not, so a set must beat ones minutes earlier in the same workout. Stored in `exercise_sets.isPersonalRecord`; Analytics' latest five (`personalRecordHistory`) and the Records page (`getRecentPersonalRecords`, 50 at a time) read that flag from completed workouts.
- **Assisted:** the rule runs on the negated weight (less help = heavier), `<=` in the SQL.
- **Bodyweight:** the added load, a placeholder (< 1 kg) counting as none (since P2-M4, D5; `recordWeight` / `recordWeightSql`). Stored flags from the old rule are recalculated once at startup (`WorkoutRepository.ensureRecordRuleCurrent`, `recordRuleVersion` 2).

**Rep-max table** (Progress): `computeRepMaxes`: the heaviest weight done for **at least** N reps (N in the table's targets), ties keep the earliest date; completed workouts only (`getRepMaxSets`). Per load type in `ProgressProvider._repMaxesFor`: bodyweight placeholders count as 0; assisted uses the negated weight (least assistance).

**Max weight** (Progress chart): the heaviest working set of the day (external, bodyweight: added load); for assisted, the **least** assistance. "All-time" beside it (`getExercisePersonalRecords`) is the same over the whole history, on `recordWeightSql` for every load type (since 1.43.0; before, external only), and shows only when better than what the chart covers.

**Round totals** (Records page, since 1.43.0; `utils/round_totals.dart`): completed workouts, working sets (§ 2) and volume (§ 1), each dated to the workout that crossed the number. Volume is counted in the lifter's own unit, since a round number of kilos isn't one of pounds. Nothing is stored: a workout added to the past or deleted moves a total or takes it away.

## 5. Other figures
- **Workouts / streaks / heatmap / weekly goal:** counts of completed workouts per day or Monday-based week (`startOfWeek`, `workoutTotals`, `weeklyGoalAdherence`, `WorkoutHeatmapCard`). No weights involved.
- **Duration:** `WorkoutSession.duration`, whole minutes summed in the PDF.
- **Week over week** (Analytics): `periodSummary` for this and last Monday-based week, half-open `[start, end)`. When only one of the two was a deload week, the tiles show last week's figure instead of a percentage and a note says why (since P3-M5).
- **Deload weeks** (since P3-M5): Analytics, the strength chart and the heatmap use the coach's own set, planned and detected (`CoachProvider.deloadWeeks` / `loadDeloadWeeks`, `COACH.md` § 13); none while the coach is off.
  - *Left out, by day* (`DeloadWindow.contains`): muscle balance, rep ranges and key lifts. The balance and rep-range cards say so.
  - *Marked only:* the training trend by week, the strength chart (its line passes over them) and the heatmap.
  - *Counted as any other week:* totals, volume by muscle and tag, streaks, the weekly goal, records.
  - A whole calendar week is a deload week when at least 4 of its days are in one (`coach/deload_week.dart: isDeloadWeek`, shared with the weekly review).
- **Key lifts** (Analytics, `metrics/key_lifts.dart`, Plan 13 A6 / P4-M6): compares up to 6 lifts across 3, 6 or 12 months.
  - *Windows:* two inclusive 21-day calendar spans (`[end − 20d .. end]`): "now" ends today, "then" ends 3, 6 or 12 calendar months earlier (`addCalendarMonths`, month-end clamped). All boundary checks use UTC-anchored `epochDay` (`utils/app_date.dart`) so DST transitions never shift a window.
  - *Qualifying sessions:* completed workouts outside `deloadWeeks` (by calendar day), counting only working sets (`isWorkingSet`) with at least 1 rep (per side when `repsBothSides`). Each lift's best session in a window is compared, and a change is shown only when **both** windows have at least **2 qualifying sessions**; otherwise the lift reports *Not enough then*, *Not enough now* or *Not enough data*.
  - *Per-lift terms* (reusing `metrics.dart`; never averaged across lifts, never ranked):
    - *External:* best e1RM (`estimateOneRepMax`) and best weight. When a session's heaviest set has > 12 reps (per side), no e1RM is computed and the lift compares by best set only. External lifts logged without weights (or only `< 1 kg` placeholders) compare by most reps.
    - *Bodyweight:* best added load (`addedLoad`, `< 1 kg` = 0, displayed via `formatLoad`) and most reps.
    - *Assisted:* least assistance (`recordWeight(LoadType.assisted, w) = −w`; less assistance is improvement, and sparklines plot negated assistance so up is always better).
    - *Both-sides (`repsBothSides`):* reps are per side (`repsPerSide`, odd totals floor).
  - *Weights in one window only* (an external lift): there is nothing to subtract, so *Logging changed* is all it says.
  - *A jump:* a change of load type or "both sides" isn't dated, so its trace is looked for in the numbers: the coach's own rule (`ConfidenceModel.loggingChanged`, `COACH.md` § 17) over the whole period with 2 sessions on each side of the split, on effective load for bodyweight and assisted lifts (skipped without a body weight). For a bodyweight lift also: added load in every session then, none in some session now, and a lower best (assistance logged before the lift became a bodyweight one). It is a guess, and a beginner's first weeks look the same: **the figures and the change are always shown**, only not in green or red, with a line that says when they compare.
  - *Period availability (V4):* a period unlocks on `addCalendarMonths(firstWorkoutDate, months)`; before then it is greyed out with that date.
  - *Lift selection:* up to 6 pinned lifts (`key_lift_ids`, carried in `BackupService.backedUpPrefs`, with unknown ids dropped on restore), or by default the coach's main lifts (`DeloadWeekPlanner.mainLifts`, 56-day window, falling back to the 12-month dataset after a break).
- **Body weight goal** (Home `WeightGoalCard`): the latest body-weight entry against the goal; shown in the display unit.
- **Plate calculator** (`utils/plate_calculator.dart`): (target − bar) / 2 per side, greedy largest plates first, scaled to integers to avoid float error; the remainder is shown.
- **Sets CSV** (`database_helper.dart`): one row per set, raw stored values, `loadType` last; no derived numbers. **JSON:** the raw tables.
- **Workouts CSV** (`DatabaseHelper.exportWorkoutsAsCsv`): one row per completed workout; `sets` = working sets, `totalVolumeKg` = § 1 (external lifts only), `exercises` = distinct exercise ids, then (since P2-M3, last so older positions hold) `warmupSets` and `bodyLoadSets` (bodyweight/assisted working sets, which volume leaves out).
- **PDF** (`pdf_report_service.dart`): the last 30 or 90 days, a year, or everything (since 1.43.0; before, the newest 100 workouts without saying so); workouts, sets (all, D2), volume (§1 rule), minutes; per-set lines use `formatLoad`. The lifter's own habits count as on the Habits page (`recentDays`), never before the period's first day.
- **Body screen** (`body/body_math.dart`, `widgets/body/body_state.dart`; the figure and body fat are in `BODY.md`):
  - *Sets per muscle:* working sets, each counted once for every muscle the exercise lists (D7). A muscle shows from its first set and is at full colour at 6 sets today, 14 in 7 days, 56 in 30 days.
  - *The day out of 100:* 60 × sets done / planned (at most 1) + 40 × the mean progress of the habits. On a rest day, or with nothing planned, the habits are all of it.
  - *Behind this week:* the muscles under 5 sets in 7 days, most behind first; shins, adductors and traps never count.
  - *An open workout:* its sets count as today's when it began today or in the last 12 hours; otherwise each set counts on the day it was done, so one forgotten for days leaves today empty.
  - *Active weeks:* seven-day spans back from today with a completed workout, over the whole history, like the other streaks also when no set was logged.
- **Coach:** spec in `COACH.md` / `COACH_V2.md`. Effective load from `BodyLoad`; body weight from `bodyWeightAt` at the plan date with the **profile body weight as fallback** (`coach_service.dart`), one value per plan; targets in lb are weights that can be loaded (D9, `COACH.md` § 5).

## 6. Divergences (input to P2-M3)

After P2-M3 (1.13.0+46) none is open in this module: each is fixed or marked deliberate with its reason.

| # | What differs | Where | Note |
|---|---|---|---|
| D1 | Epley is written three times; readiness's copy has no 12-rep cap, so a 20-rep set can be its "top e1RM". | `analytics.dart: estimateOneRepMax`, `readiness.dart: _topE1rm`, `next_set.dart` (inverse) | **Deliberate:** the coach keeps its copies so the guard can't move; readiness compares a lift with itself, where the cap matters little. |
| D2 | Sets count: History, the PDF and the workouts CSV count warm-ups, Analytics doesn't. | `workout_history_screen.dart` (`sets.length`), `pdf_report_service.dart` (`totalSets += sets.length`) vs `periodSummary` | **Fixed in P2-M3.** |
| D3 | Progress chart's `totalSets` counts warm-ups (`sets.length`) while its volume, reps and e1RM skip them. | `progress_provider.dart` (both the external path and `_bodyLoadDay`) | **Fixed in P2-M3.** |
| D4 | Bodyweight/assisted volume: effective load × reps on Progress, 0 in Analytics, History, Details and the PDF. | `_bodyLoadDay` vs `_volumeWeight` / `volumeFor` | **Deliberate:** Progress charts one lift's work, where effective load is the honest number; cross-lift totals would be dominated by body weight × reps, so they count these lifts by sets (`bodyLoadSets` in the workouts CSV). |
| D5 | Bodyweight placeholder (< 1 kg) is 0 in the rep-max table and Progress, but its raw value in the record rule, so 0.1 kg × 8 beats 0 kg × 8. | `findRepRecords` / `isRepPersonalRecord` vs `_repMaxesFor`, `_bodyLoadDay` | **Fixed in P2-M4** (live check, replay and a one-time recalculation of the stored flags). |
| D6 | Both-sides reps are per side only in the coach; e1RM, rep-range bands and records use the total, so 16 (8 a side) estimates a far higher 1RM and is put in "endurance". | `estimateOneRepMax` callers, `repRangeBreakdown` vs `_forGoal` | **Fixed in P2-M3** (e1RM and bands; volume and records keep the total, see § 0.5). |
| D7 | Muscle-group volume and balance give the full set to every tagged group, so group totals exceed the workout total. | `muscleGroupVolume`, `muscleGroupBalance` | **Deliberate:** each group did the work; the card is per group, not a share of the workout. |
| D8 | Body weight for a date: Progress has no fallback (no entry = no effective load, no e1RM); the coach falls back to the profile body weight. | `_bodyLoadDay` vs `coach_service.dart` | **Fixed in P2-M3** (Progress falls back to the profile). One value per plan (coach) vs per date (Progress) stays: the coach plans one session. |
| D9 | lb display of coach targets isn't rounded to a loadable step (P1-M7 Low). | coach target formatting via `formatWeight` | **Fixed in plan 13, B3** (engine version 6): a target worked out from kilograms is the nearest weight that pounds can load. |
| D10 | Record list and rep-max table read completed workouts only; the live record flag sees unfinished ones. | `personalRecordHistory`, `getRepMaxSets` vs `isRepPersonalRecord` | **Deliberate, checked in P2-M3:** `deleteWorkout` (cancel, discard) and the restore/shift paths call `recalculatePersonalRecords`. |
| D11 | Range ends: `periodSummary` is half-open `[start, end)`; `categoryVolume`, `workoutTotals`, `repRangeBreakdown` and balance use `ws.date <= end`. | `analytics_service.dart` | **Deliberate:** `periodSummary` buckets adjacent weeks, so it must be half-open; the range filters are the user's inclusive picker range. |
| D12 | The volume rule was written in SQL twice (`_volumeWeight` and inline in the workouts CSV) and in Dart twice (`_rowVolumeWeight`, `volumeFor`). | `analytics_service.dart`, `database_helper.dart`, `exercise_set.dart` | **Closed in P2-M2:** one `volumeWeightSql`, one Dart rule, a seeded parity test. |
| D13 | An unknown stored `loadType` (a corrupt row): SQL and `volumeWeightOfStored` read it as 0, `LoadType.fromStored` (so `volumeFor`) as external. | `metrics.dart` | **Deliberate:** only a corrupt row reaches it; the stored-type reader matches SQL. |

## 7. Coverage
Every figure maps to a section: Home (§5 heatmap, weight goal; coach card → §5 Coach), History (§1, §2 D2), Details (§1, §2, §4 flags), Progress (§1 exception, §2, §3, §4), Analytics (§1, §2, §4 list, §5), the PDF (§1, §2, §5), the CSVs and JSON (§5), the coach (§3, §5, `COACH.md`).
