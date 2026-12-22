# Coach backtest

Engine version: 2.

Backup: `test/fixtures/synthetic_history.json` (exported 2026-06-30T21:00:00.000).
Scored sessions: 2026-03-30 to 2026-06-30; earlier sessions are history only.

## Variants

| Variant | Sessions | Decision agrees | Weight exact | Weight ±1 step | Reps in target ±1 | Stall/deload calls (sessions) |
|---|---|---|---|---|---|---|
| default | 196 | 38% | 31% | 70% | 83% | 28 (15 episodes) |
| 2nd set slack 2 | 196 | 37% | 30% | 70% | 83% | 24 (14 episodes) |
| 2nd set slack 0 | 196 | 39% | 32% | 71% | 82% | 31 (17 episodes) |
| range p50 | 196 | 37% | 27% | 68% | 83% | 14 (11 episodes) |
| range p90 | 196 | 37% | 29% | 68% | 47% | 38 (18 episodes) |
| stall after 5 | 196 | 38% | 31% | 70% | 83% | 28 (15 episodes) |
| stall blocks 28 days | 196 | 38% | 31% | 70% | 83% | 28 (15 episodes) |
| stall blocks 28 days, min 4 | 196 | 38% | 31% | 70% | 83% | 38 (18 episodes) |
| big step 10% | 196 | 37% | 30% | 70% | 83% | 28 (15 episodes) |
| big step off | 196 | 38% | 31% | 70% | 83% | 28 (15 episodes) |

## Default rules: suggested vs actual decision

| Suggested \ actual | up | hold | down |
|---|---|---|---|
| up | 26 | 25 | 12 |
| hold | 37 | 46 | 46 |
| down | 0 | 2 | 2 |

## Default rules: by deciding rule

| Rule | Sessions | Actual up | Actual hold | Actual down | Went up and still hit the range |
|---|---|---|---|---|---|
| belowRange | 7 | 0 | 3 | 4 | - |
| climbingReps | 88 | 31 | 26 | 31 | 97% |
| hitTopOfRange | 54 | 17 | 25 | 12 | 94% |
| secondSetShort | 42 | 12 | 17 | 13 | 92% |
| missedTwice | 2 | 0 | 2 | 0 | - |
| deloadContinue | 2 | 2 | 0 | 0 | 100% |
| deloadDone | 1 | 1 | 0 | 0 | 100% |

## Per exercise

| Exercise | Sessions | Range | Step | Decision agrees | Weight exact |
|---|---|---|---|---|---|
| Dumbbell Press | 14 | 7-9 | 2.5 | 29% | 29% |
| Overhead Press | 14 | 6-8 | 2.5 | 21% | 14% |
| Dips | 14 | 7-9 | 2.5 | 29% | 21% |
| Bench Press | 14 | 7-9 | 2.5 | 36% | 29% |
| Deadlift | 14 | 7-9 | 2.5 | 50% | 36% |
| Lat Pulldown | 14 | 7-9 | 5 | 43% | 36% |
| Bent-over Row | 14 | 7-9 | 2.5 | 43% | 29% |
| Face Pulls | 14 | 9-11 | 2.5 | 57% | 50% |
| Squat | 14 | 7-9 | 2.5 | 21% | 7% |
| Leg Press | 14 | 7-9 | 5 | 21% | 14% |
| Romanian Deadlift | 14 | 7-9 | 2.5 | 14% | 7% |
| Leg Curl | 14 | 7-9 | 2.5 | 57% | 50% |
| Tricep Extensions | 12 | 8-10 | 2.5 | 50% | 50% |
| Calf Raises | 9 | 6-8 | 5 | 56% | 56% |
| Bicep Curls | 7 | 8-10 | 2.5 | 57% | 57% |

## Stall and deload calls (with the next two sessions)

- 2026-04-04 **Bench Press**: stalled (7 sessions) → deload 67.5×7 for 2. Last top 77.5×8. Actually: 2026-04-04 75×8; 2026-04-09 80×8
- 2026-04-09 **Bench Press**: stalled (8 sessions) → deload 67.5×7 for 2. Last top 75×8. Actually: 2026-04-09 80×8; 2026-04-15 82.5×8
- 2026-04-09 **Dumbbell Press**: regressed (6.5%) → deload 25×7 for 2. Last top 30×8. Actually: 2026-04-09 32.5×7; 2026-04-15 30×7
- 2026-04-11 **Deadlift**: stalled (5 sessions) → deload 112.5×7 for 2. Last top 125×8. Actually: 2026-04-11 122.5×7; 2026-04-17 127.5×7
- 2026-04-13 **Romanian Deadlift**: stalled (8 sessions) → deload 77.5×7 for 2. Last top 87.5×9. Actually: 2026-04-13 87.5×8; 2026-04-20 95×7
- 2026-04-15 **Bench Press**: stalled (9 sessions) → deload 70×7 for 2. Last top 80×8. Actually: 2026-04-15 82.5×8; 2026-04-22 82.5×8
- 2026-04-15 **Dumbbell Press**: stalled (5 sessions) → deload 27.5×6 for 2. Last top 32.5×7. Actually: 2026-04-15 30×7; 2026-04-22 32.5×8
- 2026-04-15 **Dips**: regressed (5.5%) → deload 22.5×8 for 2. Last top 25×7. Actually: 2026-04-15 25×9; 2026-04-22 25×9
- 2026-04-17 **Deadlift**: stalled (6 sessions) → deload 110×7 for 2. Last top 122.5×7. Actually: 2026-04-17 127.5×7; 2026-04-24 132.5×8
- 2026-04-20 **Romanian Deadlift**: stalled (9 sessions) → deload 77.5×7 for 2. Last top 87.5×8. Actually: 2026-04-20 95×7; 2026-04-27 100×9
- 2026-04-22 **Dips**: regressed (5.3%) → deload 22.5×8 for 2. Last top 25×9. Actually: 2026-04-22 25×9; 2026-04-29 27.5×7
- 2026-04-22 **Dumbbell Press**: stalled (6 sessions) → deload 25×6 for 2. Last top 30×7. Actually: 2026-04-22 32.5×8; 2026-04-29 30×9
- 2026-04-22 **Bench Press**: stalled (10 sessions) → deload 72.5×6 for 2. Last top 82.5×8. Actually: 2026-04-22 82.5×8; 2026-04-29 82.5×9
- 2026-04-24 **Deadlift**: stalled (7 sessions) → deload 112.5×6 for 2. Last top 127.5×7. Actually: 2026-04-24 132.5×8; 2026-05-01 107.5×12
- 2026-04-29 **Tricep Extensions**: stalled (6 sessions) → deload 22.5×7 for 1. Last top 27.5×7. Actually: 2026-04-29 30×7; 2026-05-05 22.5×15
- 2026-04-29 **Dips**: stalled (5 sessions) → deload 22.5×7 for 2. Last top 25×9. Actually: 2026-04-29 27.5×7; 2026-05-05 22.5×11
- 2026-05-01 **Lat Pulldown**: stalled (6 sessions) → deload 60×7 for 2. Last top 70×7. Actually: 2026-05-01 60×9; 2026-05-07 65×11
- 2026-05-04 **Leg Press**: stalled (5 sessions) → deload 165×6 for 2. Last top 185×8. Actually: 2026-05-04 160×13; 2026-05-09 180×7
- 2026-05-05 **Tricep Extensions**: stalled (7 sessions) → deload 25×7 for 1. Last top 30×7. Actually: 2026-05-05 22.5×15; 2026-05-11 27.5×8
- 2026-06-01 **Squat**: stalled (5 sessions) → deload 92.5×7 for 2. Last top 105×8. Actually: 2026-06-01 112.5×9; 2026-06-06 107.5×8
- 2026-06-01 **Leg Curl**: stalled (5 sessions) → deload 40×7 for 2. Last top 45×8. Actually: 2026-06-01 47.5×10; 2026-06-06 47.5×9
- 2026-06-02 **Overhead Press**: stalled (7 sessions) → deload 45×6 for 2. Last top 52.5×7. Actually: 2026-06-02 55×8; 2026-06-15 55×10
- 2026-06-15 **Dumbbell Press**: stalled (5 sessions) → deload 25×7 for 1. Last top 30×9. Actually: 2026-06-15 32.5×8; 2026-06-20 32.5×8
- 2026-06-20 **Bench Press**: stalled (17 sessions) → deload 67.5×7 for 1. Last top 77.5×9. Actually: 2026-06-20 85×7; 2026-06-26 72.5×10
- 2026-06-20 **Dips**: stalled (5 sessions) → deload 22.5×7 for 1. Last top 27.5×6. Actually: 2026-06-20 25×9; 2026-06-26 22.5×10
- 2026-06-26 **Bench Press**: stalled (18 sessions) → deload 75×7 for 1. Last top 85×7. Actually: 2026-06-26 72.5×10
- 2026-06-26 **Dips**: stalled (6 sessions) → deload 22.5×7 for 1. Last top 25×9. Actually: 2026-06-26 22.5×10
- 2026-06-29 **Bent-over Row**: stalled (5 sessions) → deload 65×7 for 1. Last top 72.5×8. Actually: 2026-06-29 62.5×12

## Disagreements (default rules)

| Date | Exercise | Last top set | Suggested | Actual top set | Reasons |
|---|---|---|---|---|---|
| 2026-03-30 | Dumbbell Press | 32.5×6 | repeat 32.5×8–10 | 30×7 | belowRange |
| 2026-03-30 | Dips | 25×10 | addWeight 27.5×8–10 | 25×7 | hitTopOfRange |
| 2026-04-02 | Squat | 100×7 | addReps 100×8 | 102.5×8 | climbingReps |
| 2026-04-02 | Leg Press | 190×8 | addReps 190×9 | 180×7 | climbingReps |
| 2026-04-02 | Romanian Deadlift | 87.5×9 | addWeight 90×7–9 | 87.5×9 | hitTopOfRange |
| 2026-04-02 | Leg Curl | 45×9 | addWeight 47.5×6–8 | 45×9 | hitTopOfRange |
| 2026-04-04 | Bench Press | 77.5×8 | addReps 77.5×9 | 75×8 | climbingReps |
| 2026-04-04 | Overhead Press | 50×7 | addReps 50×8–9 | 55×8 | climbingReps |
| 2026-04-07 | Leg Curl | 45×9 | addWeight 47.5×7–9 | 42.5×9 | hitTopOfRange |
| 2026-04-07 | Romanian Deadlift | 87.5×9 | addWeight 90×7–9 | 87.5×9 | hitTopOfRange |
| 2026-04-07 | Leg Press | 180×7 | addReps 180×8–9 | 190×9 | climbingReps |
| 2026-04-07 | Squat | 102.5×8 | addWeight 105×6–8 | 102.5×9 | hitTopOfRange |
| 2026-04-09 | Bench Press | 75×8 | addReps 75×9 | 80×8 | climbingReps |
| 2026-04-09 | Dips | 25×6 | stepBack 22.5×9 | 25×7 | missedTwice |
| 2026-04-09 | Dumbbell Press | 30×8 | addReps 30×9 | 32.5×7 | climbingReps |
| 2026-04-09 | Overhead Press | 55×8 | addReps 55×9 | 50×8 | climbingReps |
| 2026-04-11 | Bent-over Row | 75×8 | repeat 75×8, 2nd ×7 | 70×7 | secondSetShort |
| 2026-04-11 | Bicep Curls | 27.5×7 | addReps 27.5×8 | 25×10 | climbingReps |
| 2026-04-11 | Deadlift | 125×8 | addReps 125×9 | 122.5×7 | climbingReps |
| 2026-04-11 | Face Pulls | 25×8 | addWeight 27.5×6–8 | 25×8 | hitTopOfRange |
| 2026-04-13 | Calf Raises | 70×8 | addReps 70×9 | 75×8 | climbingReps |
| 2026-04-13 | Squat | 102.5×9 | repeat 102.5×9, 2nd ×8 | 107.5×9 | secondSetShort |
| 2026-04-13 | Leg Press | 190×9 | repeat 190×9, 2nd ×6 | 180×7 | secondSetShort |
| 2026-04-15 | Tricep Extensions | 30×6 | repeat 30×7–9 | 27.5×9 | belowRange |
| 2026-04-15 | Bench Press | 80×8 | addReps 80×9 | 82.5×8 | climbingReps |
| 2026-04-15 | Overhead Press | 50×8 | addWeight 52.5×6–8 | 50×8 | hitTopOfRange |
| 2026-04-15 | Dumbbell Press | 32.5×7 | addReps 32.5×8 | 30×7 | climbingReps |
| 2026-04-15 | Dips | 25×7 | stepBack 22.5×9 | 25×9 | missedTwice |
| 2026-04-17 | Bent-over Row | 70×7 | addReps 70×8 | 75×9 | climbingReps |
| 2026-04-17 | Lat Pulldown | 70×9 | addWeight 75×7–9 | 70×10 | hitTopOfRange |
| 2026-04-17 | Deadlift | 122.5×7 | addReps 122.5×8–9 | 127.5×7 | climbingReps |
| 2026-04-17 | Face Pulls | 25×8 | addWeight 27.5×6–8 | 25×8 | hitTopOfRange |
| 2026-04-20 | Leg Curl | 45×10 | addWeight 47.5×7–9 | 42.5×8 | hitTopOfRange |
| 2026-04-20 | Squat | 107.5×9 | repeat 107.5×9, 2nd ×8 | 110×9 | secondSetShort |
| 2026-04-20 | Leg Press | 180×7 | addReps 180×8–9 | 185×7 | climbingReps |
| 2026-04-20 | Romanian Deadlift | 87.5×8 | addReps 87.5×9 | 95×7 | climbingReps |
| 2026-04-22 | Overhead Press | 50×8 | addWeight 52.5×6–8 | 50×7 | hitTopOfRange |
| 2026-04-22 | Dumbbell Press | 30×7 | addReps 30×8 | 32.5×8 | climbingReps |
| 2026-04-22 | Tricep Extensions | 27.5×9 | addWeight 30×7–9 | 27.5×7 | hitTopOfRange |
| 2026-04-24 | Deadlift | 127.5×7 | addReps 127.5×8 | 132.5×8 | climbingReps |
| 2026-04-24 | Lat Pulldown | 70×10 | addWeight 75×8–10 | 70×7 | hitTopOfRange |
| 2026-04-24 | Bent-over Row | 75×9 | addWeight 77.5×7–9 | 75×7 | hitTopOfRange |
| 2026-04-24 | Face Pulls | 25×8 | addWeight 27.5×6–8 | 25×11 | hitTopOfRange |
| 2026-04-27 | Romanian Deadlift | 95×7 | addReps 95×8–9 | 100×9 | climbingReps |
| 2026-04-27 | Calf Raises | 75×8 | addWeight 80×6–8 | 75×8 | hitTopOfRange |
| 2026-04-27 | Squat | 110×9 | repeat 110×9, 2nd ×6 | 102.5×9 | secondSetShort |
| 2026-04-29 | Overhead Press | 50×7 | addReps 50×8 | 52.5×7 | climbingReps |
| 2026-04-29 | Bench Press | 82.5×8 | addWeight 85×6–8 | 82.5×9 | hitTopOfRange |
| 2026-04-29 | Dumbbell Press | 32.5×8 | addWeight 35×6–8 | 30×9 | hitTopOfRange |
| 2026-04-29 | Tricep Extensions | 27.5×7 | addReps 27.5×8–9 | 30×7 | climbingReps |
| 2026-04-29 | Dips | 25×9 | repeat 25×9, 2nd ×7 | 27.5×7 | secondSetShort |
| 2026-05-01 | Lat Pulldown | 70×7 | addReps 70×8–9 | 60×9 | climbingReps |
| 2026-05-01 | Bent-over Row | 75×7 | addReps 75×8 | 62.5×12 | climbingReps |
| 2026-05-01 | Bicep Curls | 27.5×8 | addWeight 30×6–8 | 22.5×12 | hitTopOfRange |
| 2026-05-01 | Deadlift | 132.5×8 | repeat 132.5×8, 2nd ×6 | 107.5×12 | secondSetShort |
| 2026-05-01 | Face Pulls | 25×11 | addWeight 30×6–8 | 20×13 | hitTopOfRange |
| 2026-05-04 | Leg Curl | 42.5×9 | repeat 42.5×9, 2nd ×8 | 37.5×11 | secondSetShort |
| 2026-05-04 | Romanian Deadlift | 100×9 | repeat 100×9, 2nd ×6 | 82.5×11 | secondSetShort |
| 2026-05-04 | Leg Press | 185×8 | repeat 185×8, 2nd ×6 | 160×13 | secondSetShort |
| 2026-05-04 | Squat | 102.5×9 | repeat 102.5×9, 2nd ×6 | 92.5×12 | secondSetShort |
| 2026-05-05 | Overhead Press | 52.5×7 | addReps 52.5×8 | 45×13 | climbingReps |
| 2026-05-05 | Dumbbell Press | 30×9 | addWeight 32.5×6–8 | 25×13 | hitTopOfRange |
| 2026-05-05 | Tricep Extensions | 30×7 | addReps 30×8–9 | 22.5×15 | climbingReps |
| 2026-05-05 | Bench Press | 82.5×9 | addWeight 85×6–8 | 67.5×13 | hitTopOfRange |
| 2026-05-05 | Dips | 27.5×7 | addReps 27.5×8–9 | 22.5×11 | climbingReps |
| 2026-05-07 | Lat Pulldown | 60×9 | deload 60×7 | 65×11 | deloadContinue |
| 2026-05-07 | Bent-over Row | 62.5×12 | addReps 75×8–9 | 62.5×13 | lightSessionIgnored, climbingReps |
| 2026-05-07 | Face Pulls | 20×13 | addWeight 30×6–8 | 22.5×13 | lightSessionIgnored, hitTopOfRange |
| 2026-05-07 | Deadlift | 107.5×12 | repeat 132.5×8, 2nd ×6 | 115×13 | lightSessionIgnored, secondSetShort |
| 2026-05-09 | Leg Press | 160×13 | deload 160×6 | 180×7 | deloadContinue |
| 2026-05-09 | Romanian Deadlift | 82.5×11 | repeat 100×9, 2nd ×6 | 92.5×9 | lightSessionIgnored, secondSetShort |
| 2026-05-09 | Squat | 92.5×12 | repeat 102.5×9, 2nd ×6 | 107.5×7 | lightSessionIgnored, secondSetShort |
| 2026-05-12 | Bent-over Row | 62.5×13 | addWeight 67.5×7–9 | 77.5×8 | hitTopOfRange |
| 2026-05-12 | Deadlift | 115×13 | addWeight 120×7–9 | 137.5×7 | hitTopOfRange |
| 2026-05-14 | Romanian Deadlift | 92.5×9 | repeat 92.5×9, 2nd ×7 | 97.5×7 | secondSetShort |
| 2026-05-14 | Calf Raises | 80×10 | addWeight 85×6–8 | 75×8 | hitTopOfRange |
| 2026-05-14 | Leg Press | 180×7 | addReps 180×8 | 185×8 | climbingReps |
| 2026-05-16 | Dips | 25×9 | addWeight 27.5×7–9 | 25×9 | hitTopOfRange |
| 2026-05-16 | Dumbbell Press | 32.5×6 | addReps 32.5×7–8 | 30×8 | climbingReps |
| 2026-05-16 | Overhead Press | 55×7 | addReps 55×8 | 50×8 | climbingReps |
| 2026-05-16 | Bench Press | 82.5×9 | repeat 82.5×9, 2nd ×6 | 80×9 | secondSetShort |
| 2026-05-18 | Bent-over Row | 77.5×8 | addReps 77.5×9 | 75×9 | climbingReps |
| 2026-05-19 | Squat | 107.5×7 | addReps 107.5×8–9 | 105×8 | climbingReps |
| 2026-05-19 | Romanian Deadlift | 97.5×7 | addReps 97.5×8–9 | 100×7 | climbingReps |
| 2026-05-19 | Leg Press | 185×8 | addWeight 190×6–8 | 185×8 | hitTopOfRange |
| 2026-05-21 | Dumbbell Press | 30×8 | addWeight 32.5×6–8 | 30×9 | hitTopOfRange |
| 2026-05-21 | Tricep Extensions | 27.5×10 | addWeight 30×7–9 | 27.5×10 | hitTopOfRange |
| 2026-05-21 | Dips | 25×9 | addWeight 27.5×7–9 | 25×7 | hitTopOfRange |
| 2026-05-23 | Bicep Curls | 27.5×10 | addWeight 30×8–10 | 27.5×8 | hitTopOfRange |
| 2026-05-23 | Lat Pulldown | 75×9 | repeat 75×9, 2nd ×6 | 70×10 | secondSetShort |
| 2026-06-01 | Squat | 105×8 | addReps 105×9 | 112.5×9 | climbingReps |
| 2026-06-01 | Romanian Deadlift | 100×7 | addReps 100×8–9 | 97.5×8 | climbingReps |
| 2026-06-01 | Leg Curl | 45×8 | addReps 45×9 | 47.5×10 | climbingReps |
| 2026-06-02 | Bench Press | 80×7 | addReps 80×8–9 | 77.5×7 | climbingReps |
| 2026-06-02 | Overhead Press | 52.5×7 | addReps 52.5×8 | 55×8 | climbingReps |
| 2026-06-04 | Lat Pulldown | 70×10 | repeat 70×10, 2nd ×9 | 75×8 | secondSetShort |
| 2026-06-04 | Bent-over Row | 75×8 | addReps 75×9 | 72.5×9 | climbingReps |
| 2026-06-04 | Deadlift | 137.5×9 | addWeight 140×7–9 | 130×7 | hitTopOfRange |
| 2026-06-06 | Squat | 112.5×9 | addWeight 115×7–9 | 107.5×8 | hitTopOfRange |
| 2026-06-06 | Romanian Deadlift | 97.5×8 | addReps 97.5×9 | 100×8 | climbingReps |
| 2026-06-15 | Dumbbell Press | 30×9 | repeat 30×9, 2nd ×8 | 32.5×8 | secondSetShort |
| 2026-06-15 | Tricep Extensions | 27.5×9 | addReps 27.5×10 | 30×10 | climbingReps |
| 2026-06-15 | Overhead Press | 55×8 | addWeight 57.5×6–8 | 55×10 | hitTopOfRange |
| 2026-06-15 | Dips | 25×9 | repeat 25×9, 2nd ×7 | 27.5×6 | secondSetShort |
| 2026-06-16 | Face Pulls | 25×9 | addReps 25×10–11 | 27.5×8 | climbingReps |
| 2026-06-16 | Deadlift | 130×7 | addReps 130×8–9 | 132.5×9 | climbingReps |
| 2026-06-18 | Squat | 107.5×8 | addReps 107.5×9 | 105×9 | climbingReps |
| 2026-06-18 | Leg Press | 195×9 | addWeight 200×7–9 | 190×7 | hitTopOfRange |
| 2026-06-18 | Romanian Deadlift | 100×8 | addReps 100×9 | 102.5×8 | climbingReps |
| 2026-06-20 | Bench Press | 77.5×9 | repeat 77.5×9, 2nd ×8 | 85×7 | secondSetShort |
| 2026-06-20 | Overhead Press | 55×10 | addWeight 57.5×6–8 | 55×7 | hitTopOfRange |
| 2026-06-20 | Dips | 27.5×6 | repeat 27.5×7–9 | 25×9 | belowRange |
| 2026-06-22 | Lat Pulldown | 75×7 | addReps 75×8–9 | 70×9 | climbingReps |
| 2026-06-22 | Face Pulls | 27.5×8 | repeat 27.5×9–11 | 25×11 | belowRange |
| 2026-06-24 | Romanian Deadlift | 102.5×8 | addReps 102.5×9 | 100×9 | climbingReps |
| 2026-06-24 | Leg Press | 190×7 | addReps 190×8–9 | 195×7 | climbingReps |
| 2026-06-24 | Squat | 105×9 | addWeight 107.5×7–9 | 115×7 | hitTopOfRange |
| 2026-06-26 | Overhead Press | 55×7 | addReps 55×8 | 47.5×12 | climbingReps |
| 2026-06-26 | Dumbbell Press | 32.5×8 | addReps 32.5×9 | 27.5×13 | climbingReps |
| 2026-06-26 | Bench Press | 85×7 | addReps 85×8–9 | 72.5×10 | climbingReps |
| 2026-06-26 | Dips | 25×9 | repeat 25×9, 2nd ×8 | 22.5×10 | secondSetShort |
| 2026-06-29 | Deadlift | 132.5×7 | addReps 132.5×8–9 | 117.5×12 | climbingReps |
| 2026-06-29 | Bent-over Row | 72.5×8 | addReps 72.5×9 | 62.5×12 | climbingReps |
| 2026-06-29 | Lat Pulldown | 70×9 | repeat 70×9, 2nd ×8 | 60×12 | secondSetShort |
| 2026-06-30 | Calf Raises | 80×10 | addWeight 85×6–8 | 70×11 | hitTopOfRange |
| 2026-06-30 | Romanian Deadlift | 100×9 | repeat 100×9, 2nd ×8 | 85×11 | secondSetShort |
| 2026-06-30 | Leg Curl | 47.5×7 | addReps 47.5×8–9 | 40×10 | climbingReps |
| 2026-06-30 | Leg Press | 195×7 | addReps 195×8–9 | 170×11 | climbingReps |
| 2026-06-30 | Squat | 115×7 | addReps 115×8–9 | 97.5×12 | climbingReps |
