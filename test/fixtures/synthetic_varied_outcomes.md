# Coach backtest: outcomes

Engine version: 6.

Backup: `synthetic_varied.json`. 450 scored sessions (one lift in one workout) from 2025-11-24 to 2026-06-30. Left out: 36 still building a baseline, 38 in a deload, 18 without a target or a working set.

Each target is **today's engine**, given only what was logged before that workout and its check-in. It is not always what the app showed: the goal of the time (Balanced is assumed), whether "Use" was tapped and the engine version are not stored.

- **Decision agrees:** lighter, the same or heavier than the last top set, like the target.
- **Reps in target ±1:** of the sessions at the exact weight.
- **Too hard:** 2+ reps under the target, at its weight or a lighter one, or rated too hard.
- **Too easy:** target reached at RPE 7 or less, or rated too easy.

## All sessions

Every scored session. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Group | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| All | 450 | 59% | 53% | 79% | 49 (11%) | 4 (1%) |

## By month

Whether the targets get better as the history grows. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Month | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| 2025-12 | 51 | 57% | 53% | 78% | 7 (14%) | 0 |
| 2026-01 | 71 | 52% | 49% | 80% | 8 (11%) | 1 (1%) |
| 2026-02 | 57 | 61% | 46% | 85% | 6 (11%) | 0 |
| 2026-03 | 48 | 69% | 54% | 85% | 2 (4%) | 0 |
| 2026-04 | 76 | 57% | 57% | 79% | 9 (12%) | 1 (1%) |
| 2026-05 | 80 | 56% | 55% | 80% | 9 (11%) | 0 |
| 2026-06 | 67 | 67% | 54% | 72% | 8 (12%) | 2 (3%) |

## By workout context

Where the lift came in its workout, and the working sets already done for a muscle it shares. The target knows neither. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Position | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| 1 | 96 | 58% | 48% | 87% | 5 (5%) | 0 |
| 2 | 95 | 55% | 48% | 72% | 8 (8%) | 0 |
| 3 | 94 | 52% | 44% | 78% | 14 (15%) | 1 (1%) |
| 4 | 71 | 76% | 70% | 74% | 12 (17%) | 2 (3%) |
| 5 or later | 94 | 60% | 57% | 85% | 10 (11%) | 1 (1%) |

| Earlier same-muscle sets | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| 0 | 164 | 63% | 55% | 88% | 14 (9%) | 1 (1%) |
| 1–3 | 95 | 55% | 47% | 71% | 8 (8%) | 0 |
| 4–6 | 71 | 51% | 44% | 74% | 11 (15%) | 0 |
| 7–9 | 71 | 76% | 70% | 74% | 12 (17%) | 2 (3%) |
| 10 or more | 49 | 45% | 43% | 81% | 4 (8%) | 1 (2%) |

## After a break

Days since the lift's own previous session, not since the last workout. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Break | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| Under 14 days | 414 | 59% | 54% | 79% | 48 (12%) | 4 (1%) |
| 14–27 days | 36 | 64% | 42% | 87% | 1 (3%) | 0 |
| 28+ days | 0 | - | - | - | 0 | 0 |

## By check-in

A low day starts one step lighter while the past low days say it helps. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Check-in | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| None | 148 | 57% | 51% | 79% | 17 (11%) | 2 (1%) |
| Not low | 256 | 65% | 58% | 79% | 29 (11%) | 2 (1%) |
| Low, one step lighter | 42 | 29% | 19% | 88% | 2 (5%) | 0 |
| Low, not changed | 4 | 100% | 100% | 75% | 1 (25%) | 0 |

## By action

What the target asked for. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Action | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| addWeight | 138 | 34% | 30% | 81% | 15 (11%) | 1 (1%) |
| addReps | 161 | 73% | 70% | 76% | 24 (15%) | 2 (1%) |
| repeat | 98 | 65% | 64% | 84% | 10 (10%) | 1 (1%) |
| stepBack | 18 | 44% | 28% | 60% | 0 | 0 |
| resume | 35 | 86% | 43% | 87% | 0 | 0 |

## By confidence level

What the app shows next to the target (docs/COACH.md § 17). The 36 baseline sessions count here and nowhere else: they are most of Low. Reps in target should fall from high to low and too hard should rise; when they stop doing so, the thresholds move. Weight exact follows the action more than the level: a baseline only repeats the last weight. A session can have more than one reason. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Confidence | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| high | 84 | 54% | 46% | 85% | 7 (8%) | 2 (2%) |
| moderate | 347 | 60% | 55% | 78% | 42 (12%) | 2 (1%) |
| low | 55 | 78% | 65% | 64% | 11 (20%) | 0 |

| Reason | Sessions | Decision agrees | Weight exact | Reps in target ±1 | Too hard | Too easy |
|---|---|---|---|---|---|---|
| baseline | 36 | 78% | 78% | 57% | 11 (31%) | 0 |
| welcomeBack | 18 | 83% | 44% | 88% | 0 | 0 |
| loggingChanged | 1 | 0% | 0% | - | 0 | 0 |
| fewSessions | 345 | 59% | 54% | 78% | 42 (12%) | 2 (1%) |
| ratingDisagrees | 13 | 77% | 77% | 70% | 1 (8%) | 0 |
| steadyHistory | 84 | 54% | 46% | 85% | 7 (8%) | 2 (2%) |

## Too hard

49 sessions: 39 missed by 2+ reps, 13 rated too hard (of 19 rated so). A rating counts only when today's engine asks for at least what was rated, to within a rep. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Date | Exercise | Before | Target | Lifted | Sign | Reasons |
|---|---|---|---|---|---|---|
| 2025-12-15 | Tricep Extensions | 25×7 @8 | addReps 25×8 | 25×6 @8 | missed by 2 | climbingReps |
| 2025-12-16 | Single-arm Row | 30×16 @8 | repeat 30×18–22 | 30×16 @8 | missed by 2, rated | belowRange |
| 2025-12-22 | Bench Press | 70×8 @9 | addReps 70×9 | 70×7 @9 | missed by 2 | climbingReps |
| 2025-12-22 | Push-ups | 0×8 @8 | addReps 0×9 | 0×7 @8 | missed by 2 | bodyweightMoreReps |
| 2025-12-23 | Bicep Curls | 22.5×10 @9 | addWeight 25×7–9 | 25×5 @8 | missed by 2 | hitTopOfRange |
| 2025-12-23 | Pull-ups | 0×6 @9 | addReps 0×7–8 | 0×5 | missed by 2 | climbingReps |
| 2025-12-29 | Dips | 7.5×9 @8 | addWeight 7.5×7–9 | 7.5×7 @9 | rated | hitTopOfRange, contextLighter |
| 2026-01-05 | Dips | 7.5×7 @9 | addReps 7.5×8–9 | 7.5×6 @8 | missed by 2 | climbingReps |
| 2026-01-05 | Push-ups | 0×9 @9 | addReps 0×10 | 0×8 @8 | missed by 2 | bodyweightMoreReps |
| 2026-01-10 | Overhead Press | 42.5×9 @8 | addWeight 42.5×7–9 | 42.5×7 @8 | rated | hitTopOfRange, readinessLighter |
| 2026-01-13 | Bicep Curls | 22.5×10 @8 | addWeight 25×8–10 | 25×6 @8 | missed by 2 | hitTopOfRange |
| 2026-01-13 | Lat Pulldown | 60×6 @8 | repeat 60×7–9 | 60×5 @8 | missed by 2 | belowRange |
| 2026-01-13 | Single-arm Row | 30×20 @8 | addWeight 32.5×16–20 | 32×14 @8 | missed by 2 | hitTopOfRange |
| 2026-01-26 | Push-ups | 0×10 @9 | addReps 0×11 | 0×9 @8 | missed by 2 | bodyweightMoreReps |
| 2026-01-31 | Overhead Press | 42.5×11 @9 | addWeight 45×7–9 | 45×7 @8 | rated | hitTopOfRange |
| 2026-02-02 | Bench Press | 72.5×9 @9 | repeat 72.5×9 | 72.5×7 @8 | missed by 2 | secondSetShort, contextIgnored |
| 2026-02-02 | Push-ups | 0×9 @8 | addReps 0×10 | 0×8 @8 | missed by 2 | bodyweightMoreReps |
| 2026-02-03 | Assisted Pull-up | 30×7 @9 | addReps 30×8 | 30×6 @8 | missed by 2 | climbingReps |
| 2026-02-05 | Calf Raises | 80×7 @8 | addReps 80×8 | 80×7 @8 | rated | climbingReps |
| 2026-02-23 | Dips | 7.5×6 @8 | addReps 7.5×7–8 | 7.5×7 @9 | rated | climbingReps |
| 2026-02-26 | Leg Press | 160×7 @9 | addReps 160×8–9 | 160×6 | missed by 2 | climbingReps |
| 2026-03-07 | Face Pulls | 25×10 @9 | addWeight 27.5×7–9 | 27.5×5 | missed by 2 | hitTopOfRange |
| 2026-03-31 | Assisted Pull-up | 35×10 | addWeight 30×8–10 | 30×6 @8 | missed by 2, rated | hitTopOfRange |
| 2026-04-02 | Calf Raises | 75×10 | addWeight 80×6–8 | 80×6 | rated | hitTopOfRange |
| 2026-04-02 | Romanian Deadlift | 85×8 @9 | addReps 85×9 | 85×7 @8 | missed by 2 | climbingReps |
| 2026-04-07 | Single-arm Row | 30×16 | addReps 30×18 | 30×16 @8 | missed by 2 | feedbackAdjusted, climbingReps, contextIgnored |
| 2026-04-11 | Barbell Curl | 20×13 | repeat 20×13 | 20×11 | missed by 2 | secondSetShort |
| 2026-04-13 | Bench Press | 72.5×9 @8 | addWeight 72.5×7–9 | 72.5×8 @9 | rated | hitTopOfRange, contextLighter |
| 2026-04-20 | Push-ups | 0×11 @9 | addReps 0×12 | 0×9 @8 | missed by 3 | bodyweightMoreReps |
| 2026-04-21 | Lat Pulldown | 60×6 @9 | repeat 60×8–10 | 60×6 | missed by 2 | belowRange |
| 2026-04-25 | Face Pulls | 25×9 | addWeight 27.5×7–9 | 25×9 @8 | rated | hitTopOfRange |
| 2026-04-28 | Single-arm Row | 30×20 @9 | addWeight 32×14–18 | 32×12 @8 | missed by 2 | feedbackAdjusted, hitTopOfRange |
| 2026-05-02 | Barbell Curl | 20×13 | repeat 20×13 | 20×11 | missed by 2 | secondSetShort |
| 2026-05-05 | Assisted Pull-up | 30×6 | addReps 30×7 | 30×5 | missed by 2 | climbingReps |
| 2026-05-05 | Bicep Curls | 25×7 @9 | repeat 25×7 | 25×5 @9 | missed by 2 | secondSetShort |
| 2026-05-11 | Dips | 10×7 | addReps 10×8–9 | 10×6 @8 | missed by 2 | climbingReps |
| 2026-05-11 | Incline Bench Press | 57.5×8 | addReps 57.5×9 | 57.5×7 @8 | missed by 2 | climbingReps |
| 2026-05-18 | Dips | 10×6 @8 | repeat 10×7–9 | 10×6 | rated | belowRange |
| 2026-05-18 | Push-ups | 0×11 @9 | addReps 0×12 | 0×10 @8 | missed by 2 | bodyweightMoreReps |
| 2026-05-21 | Bulgarian Split Squat | 22×16 @8 | addWeight 22×12–16 | 22×8 @8 | missed by 4 | hitTopOfRange, contextLighter |
| 2026-05-23 | Barbell Curl | 20×12 | addReps 20×13 | 20×11 | missed by 2 | climbingReps |
| 2026-06-01 | Push-ups | 0×10 @9 | addReps 0×11 | 0×9 @8 | missed by 2 | climbingReps |
| 2026-06-15 | Bench Press | 75×8 @8 | addReps 75×9 | 75×7 | missed by 2 | climbingReps, contextIgnored |
| 2026-06-18 | Bulgarian Split Squat | 20×20 @9 | addWeight 22×16–20 | 22×14 | missed by 2 | hitTopOfRange, contextIgnored |
| 2026-06-18 | Calf Raises | 80×7 @8 | addReps 80×8 | 80×6 | missed by 2, rated | climbingReps |
| 2026-06-23 | Lat Pulldown | 55×12 @8 | addWeight 60×8–10 | 60×6 @8 | missed by 2 | feedbackAdjusted, hitTopOfRange, contextIgnored |
| 2026-06-25 | Bulgarian Split Squat | 22×14 | repeat 22×16–20 | 22×14 @8 | missed by 2 | belowRange |
| 2026-06-27 | Face Pulls | 27.5×5 @9 | repeat 25×7–9 | 25×7 @8 | rated | belowRange, readinessLighter |
| 2026-06-30 | Assisted Pull-up | 30×8 @9 | addReps 30×9–10 | 30×7 @8 | missed by 2 | climbingReps |

## Too easy

4 sessions: 0 reached at RPE 7 or less, 4 rated too easy (of 10 rated so). A rating counts only when today's engine asks for at most what was rated, to within a rep. The top set has an RPE in 325 of 450 sessions; without one, an easy set does not show. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Date | Exercise | Before | Target | Lifted | Sign | Reasons |
|---|---|---|---|---|---|---|
| 2026-01-12 | Tricep Extensions | 25×8 @9 | repeat 25×8 | 25×8 @8 | rated | secondSetShort |
| 2026-04-04 | Face Pulls | 22.5×11 @8 | addWeight 25×8–10 | 25×9 | rated | hitTopOfRange |
| 2026-06-22 | Push-ups | 0×9 @9 | addReps 0×10 | 0×10 @8 | rated | climbingReps |
| 2026-06-29 | Push-ups | 0×10 @8 | addReps 0×11 | 0×12 | rated | feedbackAdjusted, bodyweightMoreReps |

## Stability

Three sessions in a row of a lift whose targets went up, down and up again: 2 of 342. Agreement is not the same as optimal: it says what the lifter did, not what would have worked better.

| Exercise | Session | Before | Target | Lifted | Reasons |
|---|---|---|---|---|---|
| Bench Press | 2026-01-05 | 70×9 | addWeight 72.5×7–9 | 70×9 @9 | hitTopOfRange, contextIgnored |
| Bench Press | 2026-01-10 | 70×9 @9 | repeat 65×9 | 70×8 @9 | secondSetShort, readinessLighter, contextLighter |
| Bench Press | 2026-01-12 | 70×8 @9 | addWeight 72.5×6–8 | 70×10 @9 | hitTopOfRange, contextIgnored |
| Face Pulls | 2026-03-07 | 25×10 @9 | addWeight 27.5×7–9 | 27.5×5 | hitTopOfRange |
| Face Pulls | 2026-03-28 | 27.5×5 | repeat 25×7–9 | 22.5×11 @8 | belowRange, welcomeBack |
| Face Pulls | 2026-04-04 | 22.5×11 @8 | addWeight 25×8–10 | 25×9 | hitTopOfRange |
