# PlateLog improvement plans (after 1.6.2+31)

Written 2026-12-13. Everything in `docs/COACH_V2.md` (N0–N9) and `docs/FLUTTER_UPGRADE.md` is done and merged into `main` (1.6.2+31, Flutter 3.50.3, schema v14, 697 tests). These plans cover what comes next. Each one stands on its own, has milestones with an effort level for each, and lists its open questions with a default already chosen.

| # | Plan | Why now | Size | Schema |
|---|---|---|---|---|
| 1 | [Verification debt and polish](01-verification-and-polish.md) | N3–N7 were only checked on the emulator. Fixes the "Seen, not changed" list | 3 milestones, medium | none |
| 2 | [Data safety](02-data-safety.md) | The one auto-backup file is overwritten after every workout. Deleting an exercise orphans its sets | 5 milestones, high | +1 (exercise archive) |
| 3 | [History management](03-history-management.md) | A finished workout can't be deleted, renamed or redated, and history has no search | 4 milestones, medium | none |
| 4 | [Templates and programs](04-templates-and-programs.md) | Templates can only be created and deleted. The coach's open questions 8, 9 and 11 all trace back to this | 5 milestones, medium–high | +1 (set counts) |
| 5 | [Bodyweight and assisted lifts](05-bodyweight-lifts.md) | The owner's pull-ups (logged as 0.1 kg) are "unsupported" by the coach | 5 milestones, high–xhigh | +1 (load type) |
| 6 | [Pro unlock and the first production release](06-pro-and-release.md) | `feature/pro-unlock` sits on a 1.0.0 base. 1.0.0+8 is still only on internal/closed testing | 6 milestones, high | none |
| 7 | [Code health](07-code-health.md) | 89 analyzer infos, stale docs, CI comment, three screen files over 1,300 lines | 5 milestones, low–medium | none |

## Recommended order
1. **Plan 1 first.** It is cheap, it finds bugs before more code piles on, and it needs the phone (ask for it to be unlocked, with wireless debugging on).
2. **Plan 2 next.** It protects the owner's real data (86+ workouts) before features that touch the schema land.
3. **Plans 3 and 4** go together well: both touch the workout and template screens. Do 3 first, because it is smaller.
4. **Plan 5** is the most algorithmic. Run the backtests from `~/scratch/coach-v2/` against it the same way as N1.
5. **Plan 6** is a product decision (what's paid, when to go public). It can move to the front if the owner wants the Play release sooner. It conflicts most with plans 3 and 4 (settings, templates), so rebasing it early saves work.
6. **Plan 7's Q1** (the material_ui sweep) is mechanical. Run it between plans, never in the middle of one: it touches about 80 files and would conflict with everything.

## Rules that apply to every plan
- The Definition of Done comes from `~/.claude/CLAUDE.md`: analyze clean, the full suite green, a device pass on the real phone with screenshots, a version bump, docs, then commit and push.
- Every new string goes into `app_en.arb` and `app_it.arb`. The parity test enforces this.
- Schema changes add a new `_upgradeToVN`. Shipped migrations are never edited. Each change gets a frozen migration test and a test that an old backup still restores.
- Coach guard: the session reports in `~/scratch/coach-feedback/base-{tune,holdout}.md` and `~/scratch/coach-v2/base-2026-12-10.md` must stay byte-identical unless a plan says on purpose that they change.
- Personal data (backups, backtest reports) stays in `~/scratch/`, never in the repo.
- Schema numbers below assume the plans land in the recommended order (v15 = plan 2, v16 = plan 4, v17 = plan 5). Renumber if the order changes.
