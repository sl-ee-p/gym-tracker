# Coach backtest: next set

Engine version: 1.

Backup: `test/fixtures/synthetic_history.json` (exported 2026-06-30T21:00:00.000).
Scored workouts: 2026-03-30 to 2026-06-30; earlier sessions are history only.

Each row is one transition: after working set k the coach advises set k+1 from the plan the app showed that day and the sets so far, and the advice is compared with the set the lifter actually did. 274 transitions, 73% of them after a set with an RPE. Skipped workouts: 2 deloads, 0 without a plan (first session, bodyweight).

Columns:
- **Decision agrees**: the advice and the lifter both went lighter, stayed, or went heavier than the set before.
- **Weight exact / ±1 step**: the advised weight versus the weight lifted next.
- **Reps ±1** and **reps met**, at the exact weight only: open targets ("8+") count as close within a rep of the number, ranges within a rep of either end; "met" means at least the target.
- **Lighter advised (followed)**: how often the advice was to go lighter, and how often the lifter went lighter too.
- **Repeated misses**: the set was done at its target weight and missed it by more than a rep, and the next advice asked for the same again. Must be 0.

## Variants

| Variant | Transitions | Decision agrees | Weight exact | Weight ±1 step | Reps ±1 | Reps met | Lighter advised (followed) | Repeated misses |
|---|---|---|---|---|---|---|---|---|
| *v1 row (shown today)* | 274 | 27% | 24% | 64% | 52% | 37% | 62 (40%) | 15 |
| default | 274 | 58% | 58% | 99% | 77% | 56% | 76 (41%) | 0 |
| A3 table as first written | 274 | 59% | 59% | 99% | 69% | 41% | 29 (34%) | 0 |
| targets never under the range | 274 | 58% | 58% | 99% | 72% | 46% | 76 (41%) | 0 |
| lighter only after a set under the range | 274 | 59% | 59% | 99% | 70% | 56% | 29 (34%) | 0 |
| failed sets two steps lighter | 274 | 58% | 58% | 99% | 77% | 56% | 76 (41%) | 0 |
| Epley steps | 274 | 58% | 51% | 84% | 73% | 52% | 76 (41%) | 0 |
| hold slack 0 | 274 | 53% | 53% | 99% | 76% | 56% | 124 (40%) | 0 |
| hold slack 2 | 274 | 62% | 62% | 99% | 72% | 56% | 29 (45%) | 0 |
| 2 steps from 3 short | 274 | 58% | 58% | 99% | 77% | 56% | 76 (41%) | 0 |
| RPE ignored | 274 | 57% | 57% | 99% | 76% | 55% | 75 (40%) | 0 |
| RPE never hard | 274 | 58% | 58% | 100% | 75% | 56% | 74 (41%) | 0 |
| fatigue not learned | 274 | 61% | 61% | 99% | 66% | 43% | 36 (42%) | 0 |
| fatigue window 6 | 274 | 57% | 57% | 99% | 74% | 57% | 81 (41%) | 0 |

## Default: advised vs actual decision

| Advised \ actual | heavier | same | lighter |
|---|---|---|---|
| heavier | 0 | 0 | 0 |
| same | 0 | 127 | 71 |
| lighter | 0 | 45 | 31 |

## Default: by deciding rule

| Rule | Transitions | Actual heavier | Actual same | Actual lighter | Weight exact | Reps ±1 | Reps met |
|---|---|---|---|---|---|---|---|
| short, lighter | 36 | 0 | 23 | 13 | 36% | 100% | 92% |
| short, same | 5 | 0 | 1 | 4 | 20% | 0% | 0% |
| next set predicted short, lighter | 40 | 0 | 22 | 18 | 45% | 89% | 89% |
| setFatigueExpected | 176 | 0 | 114 | 62 | 65% | 74% | 49% |
| setFeltHard | 5 | 0 | 4 | 1 | 80% | 100% | 75% |
| setFeltEasy | 4 | 0 | 3 | 1 | 75% | 67% | 33% |
| setOnPlan | 8 | 0 | 5 | 3 | 63% | 40% | 20% |

## Sets that landed 2+ reps short of their target

19 transitions. The v1 row repeated the same target 6 times; the new advice 0 times. After these sets the lifter went lighter 8 times and stayed 11 times.

| Date | Exercise | Set | Asked | Done | v1 row next | Advice next | Actually next |
|---|---|---|---|---|---|---|---|
| 2026-03-31 | Face Pulls | 1 | 25×9–10 | 25×7@9 | 25×9–10 | 22.5×10 | 25×4@8.5 |
| 2026-04-04 | Dips | 1 | 25×8–10 | 25×6@8.5 | 25×8–10 | 22.5×10 | 25×7@9.5 |
| 2026-04-07 | Romanian Deadlift | 2 | 87.5×8+ | 87.5×6@9.5 | 90×7–9 | 85×6–9 | 87.5×4@9.5 |
| 2026-04-09 | Bench Press | 2 | 80×7+ | 80×5 | 75×9 | 77.5×4–9 | 77.5×5@9.5 |
| 2026-04-27 | Romanian Deadlift | 2 | 100×8+ | 100×5 | 95×8–9 | 97.5×5–9 | 100×5@9 |
| 2026-04-27 | Squat | 2 | 102.5×7+ | 102.5×5@8.5 | 110×9 | 100×5–9 | 102.5×6@9 |
| 2026-05-12 | Lat Pulldown | 2 | 75×8+ | 75×5@9 | 70×7–9 | 70×4–9 | 70×7@9.5 |
| 2026-05-14 | Leg Curl | 1 | 45×9 | 45×6 | 45×9 | 42.5×7–9 | 42.5×9@9.5 |
| 2026-05-18 | Bent-over Row | 2 | 75×7+ | 75×5@9.5 | 77.5×9 | 72.5×4–9 | 72.5×7@9 |
| 2026-05-21 | Bench Press | 1 | 80×9 | 80×7@8 | 80×7 | 77.5×5–9 | 77.5×8@9 |
| 2026-05-21 | Tricep Extensions | 2 | 27.5×9+ | 27.5×7 | 27.5×9 | 25×8–9 | 25×9 |
| 2026-05-23 | Bicep Curls | 2 | 25×10 | 25×8 | 30×8–10 | 22.5×10 | 25×9@9.5 |
| 2026-06-15 | Bench Press | 2 | 77.5×9+ | 77.5×7@8.5 | 77.5×8–9 | 75×6–9 | 77.5×4@10 |
| 2026-06-16 | Lat Pulldown | 1 | 75×9–10 | 75×7@8.5 | 75×9–10 | 70×7–10 | 70×8@9.5 |
| 2026-06-18 | Leg Curl | 2 | 47.5×8+ | 47.5×6 | 47.5×9 | 45×6–9 | 47.5×5@10 |
| 2026-06-20 | Dips | 2 | 25×9+ | 25×7@9 | 27.5×7–9 | 22.5×8–9 | 25×6 |
| 2026-06-22 | Deadlift | 1 | 132.5×9 | 132.5×7@8 | 132.5×7 | 130×6–9 | 132.5×7@9 |
| 2026-06-22 | Face Pulls | 2 | 25×10+ | 25×7 | 27.5×9–11 | 22.5×10–11 | 25×6@10 |
| 2026-06-24 | Leg Curl | 1 | 47.5×9 | 47.5×7 | 47.5×7 | 45×7–9 | 45×7@8.5 |

## Going lighter

- Advised lighter: 76; the lifter went lighter in 31, to exactly the advised weight in 31.
- The lifter went lighter: 102; the advice had said so in 31.
- How far the lifter went, in steps: 1: 102.

## RPE

An RPE is easy at 2.0 or more under the lifter's usual for that set (the median of the last 12 sessions), hard at 1.0 or more over it.

| Effort | Transitions | Decision agrees | Weight exact | Reps ±1 |
|---|---|---|---|---|
| easy | 1 | 100% | 100% | 100% |
| normal | 190 | 56% | 56% | 76% |
| hard | 9 | 56% | 56% | 100% |
| no RPE | 74 | 62% | 62% | 74% |

## Back-off habits (measured, not used)

How often the lifter went lighter after this set number in the exercise's recent sessions (3 or more), against today's transition. A habit-aware rule ("you usually go lighter for set 2") is not part of the engine; this shows whether one would help.

| Habit | Transitions | Advice lighter | Lifter lighter | Decision agrees |
|---|---|---|---|---|
| usually lighter (≥ 2/3) | 21 | 19% | 38% | 52% |
| mixed | 120 | 25% | 36% | 63% |
| usually same (≤ 1/3) | 127 | 30% | 39% | 54% |

## Sets past the usual count

48 transitions went past the usual number of sets (the advice says "planned sets done" and offers the extra set). Decision agrees 46%, weight exact 46%.

## Per exercise

| Exercise | Transitions | Drop 1→2 | Drop 2→3 | Usual sets | Usual RPE 1, 2 | Decision agrees | Weight exact | Reps ±1 |
|---|---|---|---|---|---|---|---|---|
| Leg Curl | 23 | 2 | 1.5 | 3 | 8.5, 8.5 | 74% | 74% | 88% |
| Bench Press | 22 | 2 | 2 | 3 | 8, 8.5 | 55% | 55% | 67% |
| Dips | 20 | 1 | 1.5 | 2 | 8, 9 | 50% | 50% | 50% |
| Face Pulls | 20 | 1 | 1 | 3 | 8.5, 8.5 | 40% | 40% | 50% |
| Leg Press | 20 | 0 | 3 | 3 | 9, 8.5 | 40% | 40% | 88% |
| Overhead Press | 19 | 1 | 2 | 2 | 8.5, 9 | 63% | 63% | 92% |
| Bent-over Row | 19 | 2.5 | 3 | 3 | 8.25, 8.5 | 68% | 68% | 85% |
| Lat Pulldown | 19 | 2 | 2 | 3 | 8, 9.25 | 53% | 53% | 80% |
| Squat | 19 | 2 | 0 | 2 | 8, 8.75 | 53% | 53% | 70% |
| Deadlift | 18 | 2 | 1 | 2 | 8, 9 | 50% | 50% | 100% |
| Romanian Deadlift | 17 | 2 | 2 | 2 | 8, 8.5 | 71% | 71% | 67% |
| Dumbbell Press | 16 | 2 | 2 | 2 | 8.5, 8.5 | 63% | 63% | 80% |
| Tricep Extensions | 16 | 2.5 | 2.5 | 3 | 8.25, 9.25 | 75% | 75% | 92% |
| Calf Raises | 15 | 1 | 2.5 | 3 | 8.5, 8.75 | 80% | 80% | 58% |
| Bicep Curls | 11 | 1 | 1 | 3 | 8.25, 8.5 | 27% | 27% | 67% |

## Next-session signals (measured, not applied)

COACH_V2 A3/A5 propose two inputs for the next session: a set at the plan weight 2+ reps short followed by a lighter set counts as an implicit "too hard" (half weight), and a set that hit the plan at an easy RPE counts as a +0.25 push. They would change the session suggestions (the byte-identical guard), so they are only listed here.

### Had to go lighter (9)

| Date | Exercise | Plan | Sets | Next session's plan (unchanged) | What came next |
|---|---|---|---|---|---|
| 2026-05-21 | Bench Press | 80×9 | 80×7@8 77.5×8@9 75×8@9.5 | addReps 80×8–9 | 2026-06-02: 77.5×7 75×8@9 72.5×9@10 |
| 2026-04-06 | Lat Pulldown | 70×9 | 70×8 70×7@8.5 65×9@10 | addReps 70×9 | 2026-04-11: 70×9@8.5 65×8 |
| 2026-06-16 | Lat Pulldown | 75×9–10 | 75×7@8.5 70×8@9.5 | addReps 75×8–9 | 2026-06-22: 70×9@8 70×7@9 70×6@9.5 |
| 2026-06-04 | Face Pulls | 25×10–11 | 25×9@9 25×8 22.5×10@9.5 | addReps 25×10–11 | 2026-06-16: 27.5×8@8 27.5×5@8.5 |
| 2026-04-27 | Leg Press | 185×8–9 | 185×8 185×5@9.5 180×6@10 | repeat 185×8 | 2026-05-04: 160×13 155×11@7 |
| 2026-05-14 | Leg Curl | 45×9 | 45×6 42.5×9@9.5 42.5×7@9.5 | repeat 45×7–9 | 2026-05-19: 45×8@8.5 45×7 45×4@9.5 |
| 2026-06-06 | Leg Curl | 47.5×10 | 47.5×9@8.5 47.5×7 45×6@9 | repeat 47.5×9 | 2026-06-18: 47.5×9 47.5×6 47.5×5@10 |
| 2026-06-24 | Leg Curl | 47.5×9 | 47.5×7 45×7@8.5 45×7 | addReps 47.5×8–9 | 2026-06-30: 40×10@7 37.5×11 |
| 2026-05-21 | Tricep Extensions | 27.5×9 | 27.5×10 27.5×7 25×9 | repeat 27.5×10 | 2026-06-02: 27.5×9@8 27.5×7 |

### Hit the plan at an easy RPE (0)

| Date | Exercise | Plan | Sets | Next session's plan (unchanged) | What came next |
|---|---|---|---|---|---|

## Disagreements (default)

Transitions where the decision differs, the weight is more than a step off, or the reps are more than a rep off the target.

| Date | Exercise | Set | Asked | Done | Advice next | Actually next | Reasons |
|---|---|---|---|---|---|---|---|
| 2026-03-30 | Dumbbell Press | 1 | 32.5×8–10 | 30×7@8.5 | 27.5×9–10 | 30×6 | setTooHard, setStepDown |
| 2026-03-30 | Dips | 1 | 27.5×8–10 | 25×7@8 | 25×7+ | 22.5×11@9.5 | setTooHard |
| 2026-03-30 | Overhead Press | 1 | 50×8–9 | 50×7 | 47.5×7–9 | 50×8@9.5 | setFatigueExpected, setStepDown |
| 2026-03-30 | Tricep Extensions | 1 | 27.5×9 | 27.5×9@8.5 | 27.5×7+ | 25×12@9.5 | setFatigueExpected |
| 2026-03-30 | Bench Press | 1 | 77.5×7–9 | 77.5×8@9 | 77.5×7+ | 75×6 | setFatigueExpected |
| 2026-03-30 | Overhead Press | 2 | 47.5×7–9 | 50×8@9.5 | 50×7+ | 47.5×8@10 | setFatigueExpected |
| 2026-03-31 | Face Pulls | 1 | 25×9–10 | 25×7@9 | 22.5×10 | 25×4@8.5 | setTooHard, setStepDown |
| 2026-03-31 | Lat Pulldown | 1 | 70×7–9 | 70×8@8.5 | 70×7+ | 65×11@8.5 | setFatigueExpected |
| 2026-03-31 | Face Pulls | 2 | 22.5×10 | 25×4@8.5 | 20×10 | 25×2@9 | plannedSetsDone, setTooHard, setStepDown |
| 2026-04-02 | Leg Press | 1 | 190×9 | 180×7@9 (hard) | 175×5–9 | 180×6@9 | setFatigueExpected, setStepDown |
| 2026-04-02 | Romanian Deadlift | 1 | 90×7–9 | 87.5×9@8.5 | 87.5×8+ | 85×8@8.5 | setFatigueExpected |
| 2026-04-02 | Squat | 1 | 100×8 | 102.5×8@8.5 | 102.5×7+ | 100×6 | setFatigueExpected |
| 2026-04-02 | Leg Curl | 2 | 45×7+ | 45×8@8.5 | 45×6+ | 42.5×9@10 | plannedSetsDone, setFatigueExpected |
| 2026-04-04 | Dips | 1 | 25×8–10 | 25×6@8.5 | 22.5×10 | 25×7@9.5 | setTooHard, setStepDown |
| 2026-04-04 | Bench Press | 1 | 77.5×9 | 75×8 | 75×7+ | 72.5×9 | setFatigueExpected |
| 2026-04-04 | Dumbbell Press | 1 | 30×8–9 | 30×8@8 | 30×7+ | 27.5×9@9.5 | setFatigueExpected |
| 2026-04-04 | Dips | 2 | 22.5×10 | 25×7@9.5 | 25×7+ | 25×4@10 | plannedSetsDone, setTooHard |
| 2026-04-07 | Calf Raises | 1 | 70×9 | 70×8@8.5 | 70×6+ | 70×9@8.5 | setFatigueExpected |
| 2026-04-07 | Romanian Deadlift | 1 | 90×7–9 | 87.5×9 | 87.5×8+ | 87.5×6@9.5 | setFatigueExpected |
| 2026-04-07 | Squat | 2 | 102.5×8+ | 102.5×7@9.5 | 102.5×6+ | 100×6@10 | setFatigueExpected |
| 2026-04-07 | Romanian Deadlift | 2 | 87.5×8+ | 87.5×6@9.5 | 85×6–9 | 87.5×4@9.5 | plannedSetsDone, setTooHard, setStepDown |
| 2026-04-09 | Dips | 1 | 22.5×9 | 25×7 | 25×7+ | 22.5×10@8.5 | setTooHard |
| 2026-04-09 | Overhead Press | 1 | 55×9 | 50×8@9 | 50×7+ | 47.5×10@9 | setFatigueExpected |
| 2026-04-09 | Dumbbell Press | 1 | 30×9 | 32.5×7@9 | 32.5×6+ | 30×8@8.5 | setFatigueExpected |
| 2026-04-09 | Bench Press | 1 | 75×9 | 80×8@8 | 80×7+ | 80×5 | setFatigueExpected |
| 2026-04-11 | Bicep Curls | 1 | 27.5×8 | 25×10@8 | 25×8+ | 22.5×13@9.5 | setFatigueExpected |
| 2026-04-11 | Lat Pulldown | 1 | 70×9 | 70×9@8.5 | 70×8+ | 65×8 | setFatigueExpected |
| 2026-04-11 | Face Pulls | 2 | 25×6+ | 25×7@8.5 | 25×5+ | 22.5×9@10 | plannedSetsDone, setFatigueExpected |
| 2026-04-11 | Bicep Curls | 2 | 25×8+ | 22.5×13@9.5 | 22.5×12+ | 20×16@10 | plannedSetsDone, setFatigueExpected |
| 2026-04-13 | Leg Press | 1 | 190×9 | 180×7@8.5 | 175×6–9 | 180×8@8.5 | setFatigueExpected, setStepDown |
| 2026-04-15 | Dips | 1 | 22.5×9 | 25×9 | 25×9+ | 22.5×9@9.5 | setFatigueExpected |
| 2026-04-15 | Dips | 2 | 25×9+ | 22.5×9@9.5 (hard) | 22.5×7+ | 20×14@9 | setFeltHard |
| 2026-04-15 | Bench Press | 2 | 82.5×6+ | 82.5×6@9 | 80×5–9 | 82.5×4@9.5 | plannedSetsDone, setTooHard, setStepDown |
| 2026-04-17 | Deadlift | 1 | 122.5×8–9 | 127.5×7@8 | 125×6–9 | 127.5×5@9.5 | setFatigueExpected, setStepDown |
| 2026-04-17 | Bent-over Row | 1 | 70×8 | 75×9 | 75×7+ | 72.5×8@9.5 | setFatigueExpected |
| 2026-04-17 | Bicep Curls | 1 | 27.5×8 | 27.5×8 | 27.5×6+ | 25×9@9.5 | setFatigueExpected |
| 2026-04-17 | Lat Pulldown | 1 | 75×7–9 | 70×10@9 | 70×9+ | 65×10@9.5 | setFatigueExpected |
| 2026-04-17 | Bicep Curls | 2 | 27.5×6+ | 25×9@9.5 | 25×9+ | 22.5×12@10 | plannedSetsDone, setFatigueExpected |
| 2026-04-17 | Deadlift | 2 | 125×6–9 | 127.5×5@9.5 | 125×4–9 | 127.5×6@9 | plannedSetsDone, setTooHard, setStepDown |
| 2026-04-20 | Squat | 1 | 107.5×9 | 110×9@9 | 110×8+ | 110×5 | setFatigueExpected |
| 2026-04-20 | Leg Press | 1 | 180×8–9 | 185×7 | 180×6–9 | 185×7 | setFatigueExpected, setStepDown |
| 2026-04-20 | Calf Raises | 1 | 75×9 | 75×8@9 | 75×7+ | 70×9@8.5 | setFatigueExpected |
| 2026-04-20 | Romanian Deadlift | 2 | 95×6+ | 95×6 | 92.5×6–9 | 95×4@9 | plannedSetsDone, setTooHard, setStepDown |
| 2026-04-20 | Leg Press | 2 | 180×6–9 | 185×7 | 180×5–9 | 185×4@9 | plannedSetsDone, setFatigueExpected, setStepDown |
| 2026-04-22 | Dips | 1 | 25×10 | 25×9@9 | 25×9+ | 25×6@9 | setFatigueExpected |
| 2026-04-22 | Dumbbell Press | 1 | 30×8 | 32.5×8@8 | 32.5×7+ | 30×9 | setFatigueExpected |
| 2026-04-22 | Bench Press | 2 | 82.5×7+ | 82.5×7 | 82.5×5+ | 80×6@9.5 | plannedSetsDone, setFatigueExpected |
| 2026-04-24 | Face Pulls | 1 | 27.5×6–8 | 25×11@8.5 | 25×9+ | 25×7@9 | setFatigueExpected |
| 2026-04-24 | Lat Pulldown | 1 | 75×8–10 | 70×7@8.5 | 65×9–10 | 70×7@8.5 | setTooHard, setStepDown |
| 2026-04-27 | Squat | 1 | 110×9 | 102.5×9 | 102.5×7+ | 102.5×5@8.5 | setFatigueExpected |
| 2026-04-27 | Romanian Deadlift | 1 | 95×8–9 | 100×9@8.5 | 100×8+ | 100×5 | setFatigueExpected |
| 2026-04-27 | Romanian Deadlift | 2 | 100×8+ | 100×5 | 97.5×5–9 | 100×5@9 | plannedSetsDone, setTooHard, setStepDown |
| 2026-04-27 | Calf Raises | 2 | 75×7+ | 75×8@9.5 | 75×6+ | 75×4@9 | setFatigueExpected |
| 2026-04-27 | Squat | 2 | 102.5×7+ | 102.5×5@8.5 | 100×5–9 | 102.5×6@9 | setTooHard, setStepDown |
| 2026-04-29 | Bench Press | 1 | 85×6–8 | 82.5×9 | 82.5×7+ | 80×8 | setFatigueExpected |
| 2026-04-29 | Dips | 1 | 25×9 | 27.5×7@8 | 27.5×6+ | 25×8 | setFatigueExpected |
| 2026-04-29 | Tricep Extensions | 2 | 27.5×8–9 | 27.5×8@9 | 27.5×7+ | 25×10@9.5 | plannedSetsDone, setFatigueExpected |
| 2026-05-01 | Bent-over Row | 1 | 75×8 | 62.5×12@7 | 62.5×11+ | 60×14@7 | setFatigueExpected |
| 2026-05-01 | Deadlift | 1 | 132.5×8 | 107.5×12 | 107.5×10+ | 105×11@7 | setFatigueExpected |
| 2026-05-01 | Lat Pulldown | 1 | 70×8–9 | 60×9@7 | 60×8+ | 55×11@7 | setFatigueExpected |
| 2026-05-01 | Face Pulls | 1 | 30×6–8 | 20×13@7 | 20×11+ | 20×13@7 | setFatigueExpected |
| 2026-05-04 | Leg Curl | 1 | 42.5×9 | 37.5×11@7 | 37.5×9+ | 37.5×11@7 | setFatigueExpected |
| 2026-05-04 | Leg Press | 1 | 185×8 | 160×13 | 160×11+ | 155×11@7 | setFatigueExpected |
| 2026-05-05 | Tricep Extensions | 1 | 30×8–9 | 22.5×15@7 | 22.5×13+ | 20×17@7 | setFatigueExpected |
| 2026-05-05 | Bench Press | 1 | 85×6–8 | 67.5×13 | 67.5×11+ | 67.5×9@7 | setFatigueExpected |
| 2026-05-07 | Deadlift | 1 | 132.5×8 | 115×13 | 115×11+ | 112.5×10@7 | setFatigueExpected |
| 2026-05-07 | Face Pulls | 1 | 30×6–8 | 22.5×13@7 | 22.5×11+ | 20×17@7 | setFatigueExpected |
| 2026-05-09 | Leg Curl | 1 | 42.5×9 | 45×8@9 | 45×7+ | 42.5×10@8.5 | setFatigueExpected |
| 2026-05-09 | Calf Raises | 1 | 80×6–8 | 80×10@9 | 80×10+ | 80×8@8.5 | setFatigueExpected |
| 2026-05-09 | Squat | 2 | 105×6–9 | 105×8 | 105×8+ | 105×5 | setFatigueExpected |
| 2026-05-11 | Dips | 1 | 27.5×8–9 | 25×9@8.5 | 25×9+ | 22.5×12@9.5 | setFatigueExpected |
| 2026-05-11 | Overhead Press | 1 | 52.5×8 | 55×7@9 | 55×6+ | 52.5×8 | setFatigueExpected |
| 2026-05-11 | Dumbbell Press | 1 | 30×8 | 32.5×6 | 32.5×5+ | 30×8@9 | setFatigueExpected |
| 2026-05-12 | Face Pulls | 1 | 27.5×9–11 | 25×9@8.5 | 22.5×11 | 22.5×13 | setFatigueExpected, setStepDown |
| 2026-05-12 | Lat Pulldown | 1 | 70×7–9 | 75×9@8.5 | 75×8+ | 75×5@9 | setFatigueExpected |
| 2026-05-12 | Bicep Curls | 1 | 27.5×9 | 27.5×10@8.5 | 27.5×8+ | 25×11 | setFatigueExpected |
| 2026-05-12 | Bicep Curls | 2 | 27.5×8+ | 25×11 | 25×9+ | 22.5×12 | plannedSetsDone, setFatigueExpected |
| 2026-05-14 | Squat | 1 | 107.5×8–9 | 107.5×7@8 | 105×6–9 | 107.5×5 | setFatigueExpected, setStepDown |
| 2026-05-14 | Leg Press | 1 | 180×8 | 185×8@9 | 185×6+ | 180×8@9 | setFatigueExpected |
| 2026-05-14 | Calf Raises | 2 | 75×8+ | 75×7@9.5 | 75×5+ | 70×8 | setFatigueExpected |
| 2026-05-14 | Squat | 2 | 105×6–9 | 107.5×5 | 105×6–9 | 107.5×5@9.5 | setTooHard, setStepDown |
| 2026-05-14 | Leg Press | 2 | 185×6+ | 180×8@9 | 180×6+ | 175×6@9.5 | plannedSetsDone, setFatigueExpected |
| 2026-05-16 | Dumbbell Press | 1 | 32.5×7–8 | 30×8@8.5 | 30×7+ | 27.5×9 | setFatigueExpected |
| 2026-05-16 | Dips | 1 | 27.5×7–9 | 25×9@9 | 25×9+ | 22.5×13@8.5 | setFatigueExpected |
| 2026-05-16 | Overhead Press | 2 | 50×7+ | 50×8 | 50×7+ | 50×4@10 | plannedSetsDone, setFatigueExpected |
| 2026-05-16 | Bench Press | 2 | 80×6+ | 80×6@8.5 | 77.5×5–9 | 80×5 | setTooHard, setStepDown |
| 2026-05-16 | Dips | 2 | 25×9+ | 22.5×13@8.5 | 22.5×12+ | 22.5×9@9 | plannedSetsDone, setFatigueExpected |
| 2026-05-18 | Face Pulls | 1 | 25×10–11 | 25×9@9 | 22.5×11 | 25×8 | setFatigueExpected, setStepDown |
| 2026-05-18 | Bent-over Row | 1 | 77.5×9 | 75×9@8.5 | 75×7+ | 75×5@9.5 | setFatigueExpected |
| 2026-05-18 | Lat Pulldown | 1 | 75×9 | 75×9@8 | 75×8+ | 75×5 | setOnPlan |
| 2026-05-18 | Face Pulls | 2 | 22.5×11 | 25×8 | 22.5×10–11 | 25×5@10 | plannedSetsDone, setTooHard, setStepDown |
| 2026-05-19 | Leg Press | 1 | 190×6–8 | 185×8@8 | 185×6+ | 180×8@8.5 | setFatigueExpected |
| 2026-05-19 | Romanian Deadlift | 1 | 97.5×8–9 | 100×7@8 | 97.5×6–9 | 100×8@9 | setFatigueExpected, setStepDown |
| 2026-05-19 | Leg Curl | 2 | 45×7+ | 45×7 | 42.5×7–9 | 45×4@9.5 | setFatigueExpected, setStepDown |
| 2026-05-21 | Overhead Press | 1 | 52.5×6–8 | 52.5×7@9 | 52.5×6+ | 50×9@8.5 | setFatigueExpected |
| 2026-05-21 | Tricep Extensions | 1 | 27.5×9 | 27.5×10 | 27.5×9+ | 27.5×7 | setOnPlan |
| 2026-05-21 | Dumbbell Press | 1 | 32.5×6–8 | 30×9@8.5 | 30×8+ | 30×5@8.5 | setFatigueExpected |
| 2026-05-21 | Bench Press | 2 | 77.5×5–9 | 77.5×8@9 | 77.5×6+ | 75×8@9.5 | setFatigueExpected |
| 2026-05-23 | Face Pulls | 1 | 25×10–11 | 25×9@9 | 22.5×11 | 25×7@9.5 | setFatigueExpected, setStepDown |
| 2026-05-23 | Bent-over Row | 1 | 75×9 | 75×8 | 75×6+ | 72.5×9@9 | setFatigueExpected |
| 2026-05-23 | Deadlift | 1 | 137.5×9 | 137.5×9@8 | 137.5×8+ | 135×7@9.5 | setOnPlan |
| 2026-05-23 | Bicep Curls | 1 | 30×8–10 | 27.5×8 | 25×10 | 25×8 | setFatigueExpected, setStepDown |
| 2026-05-23 | Lat Pulldown | 2 | 70×9+ | 70×8@9.5 | 70×7+ | 65×8@9.5 | plannedSetsDone, setFatigueExpected |
| 2026-05-23 | Face Pulls | 2 | 22.5×11 | 25×7@9.5 (hard) | 20×11 | 25×7@9.5 | plannedSetsDone, setTooHard, setStepDown |
| 2026-05-23 | Deadlift | 2 | 137.5×8+ | 135×7@9.5 | 132.5×6–9 | 135×6@9 | plannedSetsDone, setFatigueExpected, setStepDown |
| 2026-05-23 | Bicep Curls | 2 | 25×10 | 25×8 | 22.5×10 | 25×9@9.5 | setTooHard, setStepDown |
| 2026-06-01 | Squat | 1 | 105×9 | 112.5×9@8 | 112.5×7+ | 110×6 | setFatigueExpected |
| 2026-06-01 | Romanian Deadlift | 1 | 100×8–9 | 97.5×8@8.5 | 97.5×6+ | 97.5×8@9.5 | setFatigueExpected |
| 2026-06-02 | Overhead Press | 1 | 52.5×8 | 55×8@8.5 | 55×7+ | 52.5×8 | setFatigueExpected |
| 2026-06-02 | Dips | 1 | 25×8–9 | 25×9@8.5 | 25×9+ | 25×6 | setFatigueExpected |
| 2026-06-02 | Bench Press | 2 | 75×5–9 | 75×8@9 | 75×6+ | 72.5×9@10 | setFatigueExpected |
| 2026-06-04 | Lat Pulldown | 1 | 70×10 | 75×8 | 70×9–10 | 75×5@9.5 | setFatigueExpected, setStepDown |
| 2026-06-04 | Bent-over Row | 1 | 75×9 | 72.5×9@8.5 | 72.5×7+ | 72.5×5 | setFatigueExpected |
| 2026-06-04 | Deadlift | 1 | 140×7–9 | 130×7@9 | 127.5×6–9 | 130×7@8.5 | setFatigueExpected, setStepDown |
| 2026-06-04 | Face Pulls | 1 | 25×10–11 | 25×9@9 | 22.5×11 | 25×8 | setFatigueExpected, setStepDown |
| 2026-06-04 | Lat Pulldown | 2 | 70×9–10 | 75×5@9.5 | 70×5–10 | 75×6@9.5 | plannedSetsDone, setTooHard, setStepDown |
| 2026-06-06 | Calf Raises | 1 | 75×6–8 | 75×8@8 | 75×8+ | 70×10@8.5 | setFatigueExpected |
| 2026-06-06 | Leg Press | 1 | 195×8 | 195×9@9 | 195×7+ | 190×8@8.5 | setOnPlan |
| 2026-06-06 | Squat | 1 | 115×7–9 | 107.5×8@9 (hard) | 105×6–9 | 107.5×8@9 | setFatigueExpected, setStepDown |
| 2026-06-06 | Leg Press | 2 | 195×7+ | 190×8@8.5 | 190×6+ | 185×8 | setFatigueExpected |
| 2026-06-06 | Calf Raises | 2 | 75×8+ | 70×10@8.5 | 70×8+ | 70×6@9 | setFatigueExpected |
| 2026-06-15 | Dumbbell Press | 1 | 30×9 | 32.5×8@9 | 32.5×6+ | 32.5×8 | setFatigueExpected |
| 2026-06-15 | Bench Press | 1 | 77.5×8–9 | 77.5×9 | 77.5×9+ | 77.5×7@8.5 | setFeltEasy |
| 2026-06-15 | Dips | 1 | 25×9 | 27.5×6@8 | 27.5×6+ | 25×10@9.5 | setTooHard |
| 2026-06-15 | Bench Press | 2 | 77.5×9+ | 77.5×7@8.5 | 75×6–9 | 77.5×4@10 | setTooHard, setStepDown |
| 2026-06-16 | Bent-over Row | 1 | 72.5×9 | 72.5×8@8.5 | 72.5×6+ | 70×7@8.5 | setFatigueExpected |
| 2026-06-16 | Face Pulls | 1 | 25×10–11 | 27.5×8@8 | 25×11 | 27.5×5@8.5 | setTooHard, setStepDown |
| 2026-06-16 | Bent-over Row | 2 | 72.5×6+ | 70×7@8.5 | 67.5×6–9 | 70×6 | plannedSetsDone, setFatigueExpected, setStepDown |
| 2026-06-18 | Leg Curl | 1 | 47.5×9 | 47.5×9 | 47.5×8+ | 47.5×6 | setOnPlan |
| 2026-06-18 | Leg Press | 1 | 200×7–9 | 190×7 | 185×6–9 | 190×7@8.5 | setFatigueExpected, setStepDown |
| 2026-06-18 | Calf Raises | 1 | 80×6–8 | 80×10@9 | 80×10+ | 80×7@9.5 | setFatigueExpected |
| 2026-06-18 | Squat | 1 | 107.5×9 | 105×9 | 105×9+ | 102.5×9 | setFeltEasy |
| 2026-06-18 | Leg Curl | 2 | 47.5×8+ | 47.5×6 | 45×6–9 | 47.5×5@10 | setTooHard, setStepDown |
| 2026-06-20 | Tricep Extensions | 1 | 30×10 | 30×9@8.5 | 30×7+ | 27.5×10@9.5 | setFatigueExpected |
| 2026-06-20 | Bench Press | 1 | 80×7–9 | 85×7@8 | 82.5×5–9 | 85×6@9.5 | setFatigueExpected, setStepDown |
| 2026-06-20 | Overhead Press | 1 | 57.5×6–8 | 55×7@8 | 55×6+ | 52.5×9@9 | setFatigueExpected |
| 2026-06-20 | Dips | 1 | 27.5×7–9 | 25×9@8 | 25×9+ | 25×7@9 | setFatigueExpected |
| 2026-06-20 | Dips | 2 | 25×9+ | 25×7@9 | 22.5×8–9 | 25×6 | plannedSetsDone, setTooHard, setStepDown |
| 2026-06-22 | Deadlift | 1 | 132.5×9 | 132.5×7@8 | 130×6–9 | 132.5×7@9 | setTooHard, setStepDown |
| 2026-06-22 | Face Pulls | 1 | 27.5×9–11 | 25×11 | 25×10+ | 25×7 | setFatigueExpected |
| 2026-06-22 | Bent-over Row | 1 | 72.5×9 | 72.5×8@8 | 72.5×6+ | 70×9@8.5 | setFatigueExpected |
| 2026-06-22 | Deadlift | 2 | 130×6–9 | 132.5×7@9 | 130×6–9 | 132.5×4@9.5 | plannedSetsDone, setFatigueExpected, setStepDown |
| 2026-06-22 | Face Pulls | 2 | 25×10+ | 25×7 | 22.5×10–11 | 25×6@10 | plannedSetsDone, setTooHard, setStepDown |
| 2026-06-22 | Lat Pulldown | 2 | 70×6+ | 70×7@9 | 65×7–9 | 70×6@9.5 | plannedSetsDone, setFatigueExpected, setStepDown |
| 2026-06-24 | Leg Press | 1 | 190×8–9 | 195×7@9 | 195×6+ | 190×9@8.5 | setFatigueExpected |
| 2026-06-24 | Leg Curl | 2 | 45×7–9 | 45×7@8.5 | 42.5×7–9 | 45×7 | setFatigueExpected, setStepDown |
| 2026-06-24 | Squat | 2 | 112.5×6–9 | 112.5×6@9 | 112.5×6+ | 110×5@10 | plannedSetsDone, setTooHard |
| 2026-06-26 | Bench Press | 1 | 87.5×7–9 | 72.5×10 | 72.5×7+ | 72.5×9@7 | setFatigueExpected |
| 2026-06-29 | Bicep Curls | 1 | 22.5×9–10 | 22.5×12 | 22.5×10+ | 20×14@7 | setFatigueExpected |
| 2026-06-29 | Face Pulls | 1 | 25×11 | 25×11@7 | 25×10+ | 22.5×14 | setOnPlan |
| 2026-06-30 | Romanian Deadlift | 1 | 100×9 | 85×11@7 | 85×9+ | 85×11@7 | setFatigueExpected |
| 2026-06-30 | Leg Press | 1 | 195×8–9 | 170×11 | 170×9+ | 170×11 | setFatigueExpected |
| 2026-06-30 | Leg Curl | 1 | 47.5×8–9 | 40×10@7 | 40×8+ | 37.5×11 | setFatigueExpected |
