# Plan 15: a set that completes the one before it

**Status:** written and built 2027-01-02, 1.48.0+96, branch `p15/joined-sets` on top of `p14/m2-coach-in-workout` (1.47.0+95). Merged into `main` on the owner's word, 2 Jan 2027, with **schema v21**.
**Asked for (2 Jan 2027):** "Say I fail 100 kg × 6 and I do 3. I want the next 3 with a lower weight to count as an integration to the first set instead of an independent set."

## What it is
- After a working set the form has a chip, **"Completes last set"**. With it on, the set being added finishes the last one; the chip goes off by itself afterwards. Several can follow (a drop set).
- In the exercise's card it is a row with "+" for a number, and under it "Completes set 1 · 6 reps in all". The next set is number 2.
- "Last time" shows the two as one: "100 kg × 3 + 80 kg × 3".
- A set already logged can be changed either way: its ⋮ → Edit → "Completes the set before". In finished workouts too.
- Settings → Workout screen has a switch for the chip (plan 14), on by default.

## What it counts as
| Figure | Rule |
|---|---|
| Sets, everywhere (workout, History, Analytics, muscles, Body, templates, planned sets, PDF, CSV of workouts) | the two are **one** |
| Volume, reps | both count |
| Records, e1RM, rep maxes | each by itself, as before: 100 × 3 + 80 × 3 is never a 100 × 6 |
| The coach | sees the first only, **100 kg × 3**: taken as 6 reps it would raise a weight that was failed, and taken as a second set the 80 kg would read as a lighter one. The live target stays at the next whole set |
| Rep ranges (Analytics) | the set is in the range of its first part; the kilos of each part in the range of its own reps |

## How it is stored
- `exercise_sets.continuesSet` (0/1, default 0), **schema v21**. Not the id of the other set: ids change in a merge or a restore.
- It belongs to the working set of the same exercise before it. So that it never ends up under another one, what completed a set that is deleted, or made a warm-up, becomes a set of its own (`WorkoutRepository._promotePartOf`); Undo in a finished workout puts it back.
- The rule for counting is `isCountedSet` / `setCountSql` in `lib/metrics/metrics.dart`, and `ExerciseSet.countsAsSet`.
- A backup from before has none. Apps before 1.48.0 refuse backups made with it, as with every schema change, and a phone that has opened 1.48.0 can't go back.

## Choices made, easy to change
1. **The coach sees only the first part.** The alternative, a hint such as "you finished it with 80 kg", would be a new coach rule.
2. **The chip doesn't come on by itself** after a failed set: the form never fills itself in.
3. **The weight is the lifter's to type**; "Same as last" stays the weight of the whole set, and the coach's "Use" is for the next whole set, so it takes the chip off.

## Progress
| | State |
|---|---|
| Built | 1.48.0+96 |
| Checks | see `HANDOFF.md` |
