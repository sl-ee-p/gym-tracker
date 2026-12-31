# Coach backtest: workout context

Engine version: 6.

Backup: `synthetic_varied.json`. Tuning 2025-11-24 to 2026-05-06, holdout 2026-05-07 to 2026-06-30.

Earlier sets are the working sets before the lift started that share a muscle group with it, weighted by the share of its groups they trained. Light sessions and deload weeks are left out.

## Variation

"Different" is 1.5+ earlier sets away from the lift's last 3 sessions.

| Exercise | Sessions | Positions | Earlier sets | Compared | Different | Change per set |
|---|---|---|---|---|---|---|
| Bench Press | 54 | 1, 2, 3 | 0.0–5.0 | 53 | 13 | -1.0% |
| Incline Bench Press | 28 | 1, 2, 3 | 0.0–5.0 | 27 | 8 | -1.6% |
| Dips | 28 | 1, 2, 3 | 0.0–6.0 | 27 | 13 | -1.4% |
| Push-ups | 28 | 4 | 8.0–8.0 | 27 | 0 | -1.3% |
| Tricep Extensions | 28 | 5 | 12.0–12.0 | 27 | 0 | -1.3% |
| Pull-ups | 27 | 1, 2, 3 | 0.0–6.0 | 26 | 19 | -1.2% |
| Lat Pulldown | 23 | 1, 2, 3 | 0.0–6.0 | 22 | 14 | -1.4% |
| Bicep Curls | 25 | 5 | 12.0–12.0 | 24 | 0 | -1.3% |
| Assisted Pull-up | 25 | 4 | 9.0–9.0 | 24 | 0 | -1.3% |
| Single-arm Row | 27 | 1, 2, 3 | 0.0–6.0 | 26 | 9 | -1.5% |
| Overhead Press | 26 | 1, 2, 3 | 0.0–3.0 | 25 | 4 | -1.2% |
| Face Pulls | 26 | 1, 2, 3 | 0.0–0.0 | 25 | 0 | -1.3% |
| Barbell Curl | 26 | 6 | 0.0–0.0 | 25 | 0 | -1.3% |
| Squat | 25 | 1, 2, 3 | 0.0–6.0 | 24 | 16 | -1.4% |
| Romanian Deadlift | 25 | 4 | 4.5–4.5 | 24 | 0 | -1.3% |
| Leg Press | 25 | 1, 2, 3 | 0.0–6.0 | 24 | 6 | -1.4% |
| Calf Raises | 25 | 5 | 0.0–0.0 | 24 | 0 | -1.3% |
| Bulgarian Split Squat | 24 | 1, 2, 3 | 0.0–6.0 | 23 | 18 | -1.3% |

## Effect

The top set's e1RM against the lift's recent level, by how many more (or fewer) earlier sets came before it.

| Earlier sets | Sessions | Mean change |
|---|---|---|
| 4.5+ fewer | 4 | 7.6% |
| 1.5–4.5 fewer | 58 | 4.5% |
| about the same | 357 | 0.5% |
| 1.5–4.5 more | 50 | -3.2% |
| 4.5+ more | 8 | -6.0% |

| History up to | Change per set | Std errors | Different | Shifts |
|---|---|---|---|---|
| the holdout | -1.3% | 16.0 | 93 | yes |
| the end | -1.3% | 17.3 | 120 | yes |

## Targets

**Fits, too hard, too light:** the reps the top set was worth at the target's weight, against the target ±1. Weight exact follows habit: the lifter was not shown these targets. "Moved" rows score only the sessions the shift changes, before and after it.

### Tuning

| Shift | Sessions | Lighter | Heavier | Weight exact | Reps in target ±1 | Fits | Too hard | Too light |
|---|---|---|---|---|---|---|---|---|
| off | 317 | 0 | 0 | 55% | 76% | 76% | 18% | 6% |
| **on** | 317 | 40 | 10 | 49% | 81% | 77% | 16% | 8% |
| - moved lighter, before | 40 | 0 | 0 | 60% | 50% | 65% | 35% | 0% |
| - moved lighter, after | 40 | 40 | 0 | 25% | 100% | 68% | 18% | 15% |
| - moved heavier, before | 10 | 0 | 0 | 50% | 80% | 80% | 0% | 20% |
| - moved heavier, after | 10 | 0 | 10 | 0% | - | 90% | 10% | 0% |
| lighter at 0.75 step | 317 | 30 | 10 | 50% | 80% | 77% | 16% | 7% |
| - moved lighter, before | 30 | 0 | 0 | 60% | 44% | 60% | 40% | 0% |
| - moved lighter, after | 30 | 30 | 0 | 27% | 100% | 67% | 23% | 10% |
| - moved heavier, before | 10 | 0 | 0 | 50% | 80% | 80% | 0% | 20% |
| - moved heavier, after | 10 | 0 | 10 | 0% | - | 90% | 10% | 0% |
| lighter at 1 step | 317 | 20 | 10 | 52% | 79% | 76% | 17% | 6% |
| - moved lighter, before | 20 | 0 | 0 | 50% | 30% | 55% | 45% | 0% |
| - moved lighter, after | 20 | 20 | 0 | 35% | 100% | 55% | 35% | 10% |
| - moved heavier, before | 10 | 0 | 0 | 50% | 80% | 80% | 0% | 20% |
| - moved heavier, after | 10 | 0 | 10 | 0% | - | 90% | 10% | 0% |
| heavier at 0.5 step | 317 | 40 | 31 | 43% | 82% | 75% | 18% | 7% |
| - moved lighter, before | 40 | 0 | 0 | 60% | 50% | 65% | 35% | 0% |
| - moved lighter, after | 40 | 40 | 0 | 25% | 100% | 68% | 18% | 15% |
| - moved heavier, before | 31 | 0 | 0 | 71% | 77% | 81% | 6% | 13% |
| - moved heavier, after | 31 | 0 | 31 | 0% | - | 65% | 35% | 0% |
| heavier at 0.75 step | 317 | 40 | 20 | 46% | 82% | 76% | 17% | 7% |
| - moved lighter, before | 40 | 0 | 0 | 60% | 50% | 65% | 35% | 0% |
| - moved lighter, after | 40 | 40 | 0 | 25% | 100% | 68% | 18% | 15% |
| - moved heavier, before | 20 | 0 | 0 | 65% | 69% | 75% | 5% | 20% |
| - moved heavier, after | 20 | 0 | 20 | 0% | - | 75% | 25% | 0% |

### Holdout

| Shift | Sessions | Lighter | Heavier | Weight exact | Reps in target ±1 | Fits | Too hard | Too light |
|---|---|---|---|---|---|---|---|---|
| off | 133 | 0 | 0 | 58% | 75% | 72% | 20% | 8% |
| **on** | 133 | 16 | 3 | 52% | 78% | 73% | 17% | 10% |
| - moved lighter, before | 16 | 0 | 0 | 50% | 63% | 63% | 38% | 0% |
| - moved lighter, after | 16 | 16 | 0 | 19% | 67% | 63% | 19% | 19% |
| - moved heavier, before | 3 | 0 | 0 | 100% | 33% | 33% | 0% | 67% |
| - moved heavier, after | 3 | 0 | 3 | 0% | - | 67% | 0% | 33% |
| lighter at 0.75 step | 133 | 7 | 3 | 55% | 79% | 74% | 18% | 8% |
| - moved lighter, before | 7 | 0 | 0 | 43% | 0% | 29% | 71% | 0% |
| - moved lighter, after | 7 | 7 | 0 | 29% | 50% | 57% | 43% | 0% |
| - moved heavier, before | 3 | 0 | 0 | 100% | 33% | 33% | 0% | 67% |
| - moved heavier, after | 3 | 0 | 3 | 0% | - | 67% | 0% | 33% |
| lighter at 1 step | 133 | 4 | 3 | 55% | 79% | 74% | 19% | 8% |
| - moved lighter, before | 4 | 0 | 0 | 50% | 0% | 25% | 75% | 0% |
| - moved lighter, after | 4 | 4 | 0 | 25% | 100% | 50% | 50% | 0% |
| - moved heavier, before | 3 | 0 | 0 | 100% | 33% | 33% | 0% | 67% |
| - moved heavier, after | 3 | 0 | 3 | 0% | - | 67% | 0% | 33% |
| heavier at 0.5 step | 133 | 16 | 11 | 49% | 80% | 73% | 18% | 9% |
| - moved lighter, before | 16 | 0 | 0 | 50% | 63% | 63% | 38% | 0% |
| - moved lighter, after | 16 | 16 | 0 | 19% | 67% | 63% | 19% | 19% |
| - moved heavier, before | 11 | 0 | 0 | 73% | 50% | 64% | 9% | 27% |
| - moved heavier, after | 11 | 0 | 11 | 9% | 100% | 73% | 18% | 9% |
| heavier at 0.75 step | 133 | 16 | 5 | 52% | 78% | 72% | 18% | 10% |
| - moved lighter, before | 16 | 0 | 0 | 50% | 63% | 63% | 38% | 0% |
| - moved lighter, after | 16 | 16 | 0 | 19% | 67% | 63% | 19% | 19% |
| - moved heavier, before | 5 | 0 | 0 | 80% | 50% | 60% | 0% | 40% |
| - moved heavier, after | 5 | 0 | 5 | 20% | 100% | 60% | 20% | 20% |
