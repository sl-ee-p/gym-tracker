# Coach backtest: outcomes

Engine version: 3.

Backup: `synthetic_history.json`. 589 scored sessions (one lift in one workout) from 2025-08-01 to 2026-06-30. Left out: 30 still building a baseline, 73 in a deload, 15 without a target or a working set.

Each target is **today's engine**, given only what was logged before that workout and its check-in. It is not always what the app showed: the goal of the time (Balanced is assumed), whether "Use" was tapped and the engine version are not stored.

- **Decision agrees:** lighter, the same or heavier than the last top set, like the target.
- **Reps in target ±1:** of the sessions at the exact weight.
- **Too hard:** 2+ reps under the target, at its weight or a lighter one, or rated too hard.
- **Too easy:** target reached at RPE 7 or less, or rated too easy.

## All sessions

Every scored session. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Group | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| All | 589 | 47% | 40% | 83% | 55 (9%) | 2 (0%) |

## By month

Whether the targets get better as the history grows. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Month | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| 2025-08 | 20 | 40% | 40% | 88% | 1 (5%) | 0 |
| 2025-09 | 33 | 48% | 39% | 92% | 2 (6%) | 0 |
| 2025-10 | 73 | 55% | 49% | 72% | 11 (15%) | 1 (1%) |
| 2025-11 | 49 | 53% | 45% | 91% | 2 (4%) | 0 |
| 2025-12 | 77 | 47% | 45% | 83% | 9 (12%) | 0 |
| 2026-01 | 56 | 52% | 46% | 77% | 6 (11%) | 0 |
| 2026-02 | 64 | 44% | 41% | 85% | 8 (13%) | 0 |
| 2026-03 | 59 | 53% | 36% | 81% | 5 (8%) | 0 |
| 2026-04 | 66 | 27% | 26% | 94% | 5 (8%) | 0 |
| 2026-05 | 43 | 53% | 37% | 88% | 2 (5%) | 0 |
| 2026-06 | 49 | 41% | 35% | 76% | 4 (8%) | 1 (2%) |

## By workout context

Where the lift came in its workout, and the working sets already done for a muscle it shares. The target knows neither. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Position | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| 1 | 126 | 31% | 18% | 78% | 8 (6%) | 2 (2%) |
| 2 | 126 | 47% | 43% | 80% | 14 (11%) | 0 |
| 3 | 126 | 40% | 33% | 90% | 9 (7%) | 0 |
| 4 | 125 | 54% | 51% | 80% | 15 (12%) | 0 |
| 5 or later | 86 | 69% | 64% | 85% | 9 (10%) | 0 |

| Earlier same-muscle sets | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| 0 | 151 | 36% | 24% | 78% | 10 (7%) | 2 (1%) |
| 1–3 | 167 | 50% | 47% | 81% | 18 (11%) | 0 |
| 4–6 | 171 | 43% | 37% | 86% | 14 (8%) | 0 |
| 7–9 | 78 | 59% | 55% | 79% | 11 (14%) | 0 |
| 10 or more | 22 | 77% | 77% | 100% | 2 (9%) | 0 |

## After a break

Days since the lift's own previous session, not since the last workout. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Break | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| Under 14 days | 568 | 47% | 41% | 82% | 54 (10%) | 2 (0%) |
| 14–27 days | 21 | 33% | 29% | 100% | 1 (5%) | 0 |
| 28+ days | 0 | - | - | - | 0 | 0 |

## By check-in

A low day starts one step lighter while the past low days say it helps. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Check-in | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| None | 589 | 47% | 40% | 83% | 55 (9%) | 2 (0%) |
| Not low | 0 | - | - | - | 0 | 0 |
| Low, one step lighter | 0 | - | - | - | 0 | 0 |
| Low, not changed | 0 | - | - | - | 0 | 0 |

## By action

What the target asked for. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Action | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| addWeight | 137 | 30% | 20% | 93% | 6 (4%) | 2 (1%) |
| addReps | 264 | 45% | 45% | 80% | 32 (12%) | 0 |
| repeat | 142 | 53% | 52% | 80% | 16 (11%) | 0 |
| stepBack | 9 | 33% | 22% | 100% | 0 | 0 |
| resume | 37 | 97% | 41% | 100% | 1 (3%) | 0 |

## By confidence level

What the app shows next to the target (docs/COACH.md § 17). The 30 baseline sessions count here and nowhere else: they are most of Low. Reps in target should fall from high to low and too hard should rise; when they stop doing so, the thresholds move. Weight exact follows the action more than the level: a baseline only repeats the last weight. A session can have more than one reason. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Confidence | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| high | 349 | 42% | 35% | 83% | 31 (9%) | 0 |
| moderate | 235 | 54% | 48% | 82% | 24 (10%) | 2 (1%) |
| low | 35 | 43% | 43% | 47% | 7 (20%) | 0 |

| Reason | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| baseline | 30 | 40% | 40% | 33% | 7 (23%) | 0 |
| welcomeBack | 4 | 50% | 50% | 100% | 0 | 0 |
| loggingChanged | 1 | 100% | 100% | 100% | 0 | 0 |
| fewSessions | 224 | 54% | 48% | 81% | 23 (10%) | 1 (0%) |
| ratingDisagrees | 15 | 40% | 33% | 100% | 1 (7%) | 1 (7%) |
| steadyHistory | 349 | 42% | 35% | 83% | 31 (9%) | 0 |

## Too hard

55 sessions: 44 missed by 2+ reps, 13 rated too hard (of 16 rated so). A rating counts only when today's engine asks for at least what was rated, to within a rep. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Date | Exercise | Before | Target | Lifted | Sign | Reasons |
|---|---|---|---|---|---|---|
| 2025-08-20 | Overhead Press | 40×7 @8.5 | addReps 40×8 | 40×6 @8.5 | missed by 2 | climbingReps |
| 2025-09-01 | Romanian Deadlift | 80×8 @9 | addReps 80×9 | 80×7 @8 | missed by 2 | climbingReps |
| 2025-09-17 | Overhead Press | 42.5×8 | addWeight 45×6–8 | 42.5×7 @8.5 | rated | hitTopOfRange |
| 2025-10-07 | Overhead Press | 42.5×9 | repeat 42.5×8 | 42.5×6 @9 | missed by 2 | secondSetShort |
| 2025-10-07 | Tricep Extensions | 25×7 | addReps 25×8–9 | 25×5 @8.5 | missed by 3 | climbingReps, contextIgnored |
| 2025-10-09 | Deadlift | 115×8 | addReps 115×9 | 115×7 @8 | missed by 2 | climbingReps |
| 2025-10-09 | Face Pulls | 20×9 @8.5 | addWeight 22.5×7–9 | 22.5×5 @8.5 | missed by 2, rated | hitTopOfRange |
| 2025-10-15 | Face Pulls | 22.5×5 @8.5 | repeat 22.5×7–9 | 22.5×5 @9 | missed by 2 | belowRange |
| 2025-10-17 | Leg Press | 145×8 | addReps 145×9 | 145×7 @8.5 | missed by 2 | climbingReps |
| 2025-10-20 | Dips | 20×9 @8.5 | addReps 20×10 | 20×8 @8 | missed by 2 | climbingReps |
| 2025-10-24 | Leg Press | 145×7 @8.5 | addReps 145×8–9 | 145×7 @9 | rated | climbingReps |
| 2025-10-27 | Tricep Extensions | 25×9 | addWeight 27.5×6–8 | 25×7 @8.5 | rated | hitTopOfRange, contextIgnored |
| 2025-10-29 | Bicep Curls | 25×9 @8 | repeat 25×8 | 25×6 @8 | missed by 2 | secondSetShort |
| 2025-10-31 | Leg Curl | 37.5×9 @8.5 | repeat 37.5×9 | 37.5×7 @8 | missed by 2 | secondSetShort |
| 2025-11-04 | Deadlift | 115×8 | addReps 115×9 | 112.5×7 @9 | missed by 2 | climbingReps |
| 2025-11-06 | Squat | 85×8 | addReps 85×9 | 85×7 @8 | missed by 2 | climbingReps |
| 2025-12-01 | Lat Pulldown | 60×7 @8 | addReps 60×8–9 | 60×8 | rated | climbingReps |
| 2025-12-11 | Dips | 22.5×7 @9 | addReps 22.5×8–9 | 22.5×5 @9 | missed by 3 | climbingReps |
| 2025-12-13 | Bicep Curls | 25×10 | repeat 25×10 | 25×7 @8 | missed by 3 | secondSetShort |
| 2025-12-17 | Overhead Press | 45×9 | addReps 45×10 | 45×8 @8.5 | missed by 2 | climbingReps |
| 2025-12-19 | Bicep Curls | 25×7 @8 | repeat 25×8–10 | 25×6 @9 | missed by 2 | belowRange |
| 2025-12-22 | Romanian Deadlift | 85×9 | repeat 85×9 | 82.5×7 @8.5 | missed by 2 | secondSetShort |
| 2025-12-27 | Calf Raises | 75×8 | addReps 75×9–10 | 75×7 @8.5 | missed by 2 | climbingReps |
| 2025-12-27 | Leg Press | 160×8 | addReps 160×9 | 160×7 @8 | missed by 2 | climbingReps, contextIgnored |
| 2025-12-30 | Face Pulls | 22.5×8 @8 | addWeight 25×7–9 | 22.5×7 @9 | rated | lastRating |
| 2026-01-03 | Dumbbell Press | 27.5×8 @8.5 | addReps 27.5×9 | 27.5×7 @8 | missed by 2 | climbingReps, contextIgnored |
| 2026-01-06 | Romanian Deadlift | 85×8 @8 | addReps 85×9 | 85×7 @8 | missed by 2 | climbingReps |
| 2026-01-23 | Face Pulls | 20×10 @7 | addReps 22.5×9 | 22.5×7 | missed by 2 | lightSessionIgnored, climbingReps |
| 2026-01-26 | Romanian Deadlift | 85×9 | repeat 85×9 | 85×7 @8 | missed by 2 | secondSetShort |
| 2026-01-30 | Bicep Curls | 27.5×8 | addReps 27.5×9 | 27.5×5 | missed by 4 | climbingReps |
| 2026-01-30 | Lat Pulldown | 65×9 @9 | repeat 65×9 | 65×7 @8.5 | missed by 2 | secondSetShort |
| 2026-02-03 | Tricep Extensions | 27.5×9 | addWeight 30×6–8 | 27.5×8 @8 | rated | hitTopOfRange |
| 2026-02-07 | Romanian Deadlift | 85×9 @8.5 | repeat 85×9 | 82.5×7 @8 | missed by 2 | secondSetShort |
| 2026-02-12 | Leg Curl | 42.5×8 @8 | addReps 42.5×9 | 42.5×7 @9 | missed by 2 | climbingReps |
| 2026-02-14 | Bench Press | 80×9 @8 | addWeight 82.5×6–8 | 77.5×7 @8.5 | rated | hitTopOfRange |
| 2026-02-14 | Dumbbell Press | 27.5×10 @8.5 | addReps 30×7–8 | 30×7 @8.5 | rated | lightSessionIgnored, climbingReps |
| 2026-02-18 | Calf Raises | 75×9 | addReps 75×10 | 75×8 | missed by 2 | climbingReps |
| 2026-02-27 | Dips | 22.5×9 | addReps 25×8–9 | 25×5 | missed by 3 | lightSessionIgnored, climbingReps |
| 2026-02-27 | Overhead Press | 52.5×9 @8 | addReps 52.5×10 | 52.5×7 @9 | missed by 3 | climbingReps |
| 2026-03-03 | Leg Press | 180×8 @8 | addReps 180×9 | 175×7 @9 | missed by 2 | climbingReps |
| 2026-03-16 | Squat | 80×12 @7 | resume 100×6–8 | 95×8 @8.5 | rated | deloadWeekDone |
| 2026-03-19 | Face Pulls | 25×10 @8.5 | repeat 25×10 | 25×7 @9 | missed by 3 | secondSetShort |
| 2026-03-23 | Overhead Press | 50×8 @8.5 | addReps 50×9–10 | 50×7 | missed by 2 | climbingReps |
| 2026-03-31 | Face Pulls | 25×8 | addReps 25×9–10 | 25×7 @9 | missed by 2 | climbingReps |
| 2026-04-02 | Leg Press | 190×8 @8.5 | addReps 190×9 | 180×7 @9 | missed by 2 | climbingReps |
| 2026-04-04 | Dips | 25×7 @8 | repeat 25×8–10 | 25×6 @8.5 | missed by 2, rated | belowRange |
| 2026-04-04 | Dumbbell Press | 30×7 @8.5 | addReps 30×8–9 | 30×8 @8 | rated | climbingReps |
| 2026-04-11 | Deadlift | 125×8 @8.5 | addReps 125×9 | 122.5×7 | missed by 2 | climbingReps |
| 2026-04-13 | Leg Press | 190×9 @9 | repeat 190×9 | 180×7 @8.5 | missed by 2 | secondSetShort, contextIgnored |
| 2026-05-14 | Leg Curl | 45×8 @9 | addReps 45×9 | 45×6 | missed by 3 | climbingReps |
| 2026-05-21 | Bench Press | 80×9 @8.5 | repeat 80×9 | 80×7 @8 | missed by 2 | secondSetShort |
| 2026-06-02 | Dips | 25×7 | addReps 25×8–9 | 25×9 @8.5 | rated | climbingReps |
| 2026-06-16 | Lat Pulldown | 75×8 | addReps 75×9–10 | 75×7 @8.5 | missed by 2 | climbingReps |
| 2026-06-22 | Deadlift | 132.5×9 | repeat 132.5×9 | 132.5×7 @8 | missed by 2 | feedbackAdjusted, secondSetShort |
| 2026-06-24 | Leg Curl | 47.5×9 | repeat 47.5×9 | 47.5×7 | missed by 2 | secondSetShort |

## Too easy

2 sessions: 0 reached at RPE 7 or less, 2 rated too easy (of 10 rated so). A rating counts only when today's engine asks for at most what was rated, to within a rep. The top set has an RPE in 431 of 589 sessions; without one, an easy set does not show. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Date | Exercise | Before | Target | Lifted | Sign | Reasons |
|---|---|---|---|---|---|---|
| 2025-10-24 | Squat | 85×9 | addWeight 87.5×7–9 | 90×7 @9 | rated | hitTopOfRange |
| 2026-06-20 | Bench Press | 77.5×9 | addWeight 80×7–9 | 85×7 @8 | rated | lastRating |

## Stability

Three sessions in a row of a lift whose targets went up, down and up again: 1 of 445. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Exercise | Session | Before | Target | Lifted | Reasons |
|---|---|---|---|---|---|
| Tricep Extensions | 2026-04-09 | 27.5×9 @8.5 | addWeight 30×7–9 | 30×6 @8 | feedbackAdjusted, hitTopOfRange, contextIgnored |
| Tricep Extensions | 2026-04-15 | 30×6 @8 | stepBack 27.5×8 | 27.5×9 @9 | feedbackAdjusted, missedEaseOff |
| Tricep Extensions | 2026-04-22 | 27.5×9 @9 | addWeight 30×7–9 | 27.5×7 @8.5 | feedbackAdjusted, hitTopOfRange |
