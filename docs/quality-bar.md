# Quality bar

The permanent gate for every milestone and every release. Device checks are listed in [`device-checks.md`](device-checks.md). The invariants that must never break are in the roadmap's section F (`docs/roadmap-2026-12.md`).

Evidence (screenshots, notes, backtest reports, backups) goes in `~/scratch/<release or milestone>/` on the dev box, **never in the repo**.

## Every milestone

| Gate | Who | How | Evidence |
|---|---|---|---|
| Static analysis | Claude | `flutter analyze --fatal-infos`: zero issues, infos included | the command's output in the summary |
| Full test suite | Claude | `flutter test`, the whole suite. Say so if only part of it was re-run | the pass count in the summary |
| Coach guard | Claude + CI | CI synthetic reports byte-identical; `~/scratch/plan7/guard.sh` on the real data byte-identical. A milestone that moves the coach on purpose regenerates the fixtures in the same commit and bumps `engineVersion` | CI run; guard output |
| ARB parity | CI | `arb_parity_test`, `italian_smoke_test` | CI run |
| Device pass | Claude, owner pairs the phone | a fresh debug APK on the real phone, every changed screen in EN and IT; the groups of `device-checks.md` that the diff touches | `~/scratch/<milestone>/` |
| Version, docs | Claude | `pubspec.yaml` bumped; the roadmap status (section H) and the plan updated | the commit |
| Commit and push | Claude | after each sub-feature passes; CI green on the pushed commit | CI run |
| Not verified | Claude | every skipped item above is listed under "Not verified" in the summary and in `HANDOFF.md` | `HANDOFF.md` |

A milestone with UI changes is not done on green unit tests alone.

## Performance budgets

Five years of training: 1,300 workouts and about 30,000 sets, made up by `tool/synthetic_history.dart`, and since 1.35.0 as many days of habits, weigh-ins and food (9,000 entries). `test/performance/long_history_test.dart` times it on real SQLite with the full suite, so CI enforces it. Each step has three tries and the best one counts.

| Step | Budget | Dev box, 2026-12-22 (the diary's, exports and backups, and what plan 12 changed 2026-12-30) |
|---|---|---|
| History: first page with its sets | 250 ms | 18 ms |
| History: month counts | 250 ms | 1 ms |
| History: every page to the first workout | 4 s | 0.34 s |
| History: a search or filter, with its month counts | 250 ms | 3–12 ms |
| Workout: the last three sessions of a lift | 100 ms | 4 ms |
| Analytics, all time | 10 s | 0.13 s |
| Key lifts, 3, 6 and 12 months | 250 ms | 0.06 s |
| Coach: the order of every past workout and its cost | 3 s | 0.33 s |
| Coach tab: a report for every lift | 5 s | 0.3 s |
| Export (JSON) | 5 s | 1.3 s |
| Read and inspect a backup | 5 s | 1.1 s |
| Trial restore | 30 s | 4.9 s |
| Body screen: everything it reads | 1 s | 0.07 s |
| Half a year of habits, read again | 1 s | 0.12 s |
| Energy estimate | 50 ms | 4 ms |
| Habits or food as CSV | 2 s | 0.04–0.08 s |
| Consistency check, quick or full integrity | 500 ms | 42–60 ms |

The margins are wide so that a slow runner passes: a failure means that the work grew, not that the machine was busy. Find the cause before raising a budget. These are computer times and promise nothing about a phone. For that, run `integration_test/perf_test.dart` on the phone once per phase (`device-checks.md`).

A step can be quick and still freeze the screen: what counts there is the longest time the app's own isolate is held up. Plan 12 measured that on the same history (`docs/plans/12-audit-2026-12-30.md`, section 0).

## Every release (P1 exit and later)

| Gate | Who | Evidence |
|---|---|---|
| A tagged build from a clean commit on `main`, CI green | Claude | the tag, `docs/RELEASES.md` |
| `release_check.sh` green (P1-M6): no INTERNET in the merged release manifest, signing, mapping, version | Claude | its output in `~/scratch/<release>/` |
| A full `device-checks.md` run, including the upgrade group from the oldest installed schema | Claude + owner | `~/scratch/<release>/NOTES.md` |
| No open High or Medium finding; the known Lows listed in `RELEASES.md` | Claude | `docs/RELEASES.md` |
| The privacy policy and the Play listing match the merged manifest and the app | owner publishes | gh-pages commit, Console |
| The AAB's SHA-256 and commit recorded | Claude | `docs/RELEASES.md` |

## Branches

- `main` is the CI-green integration branch. Work branches start from it and fast-forward back into it.
- A release tag means "verified": it is set only after the release gates above pass.
