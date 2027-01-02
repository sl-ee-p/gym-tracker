# PlateLog improvement plans (after 1.6.2+31)

Written 2026-12-13. Everything in `docs/COACH_V2.md` (N0–N9) and `docs/FLUTTER_UPGRADE.md` is done and merged into `main` (1.6.2+31, Flutter 3.50.3, schema v14, 697 tests). These plans cover what comes next. Each one stands on its own, has milestones with an effort level for each, and lists its open questions with a default already chosen.

| # | Plan | Why now | Size | Schema |
|---|---|---|---|---|
| 1 | [Verification debt and polish](01-verification-and-polish.md) | **V2 fixes built (1.10.1+38, `fix/polish` on top of `feature/bodyweight`, merged and in production); V1 phone pass to do.** N3–N7 were only checked on the emulator. Fixes the "Seen, not changed" list | 3 milestones, medium | none |
| 2 | [Data safety](02-data-safety.md) | **Built (1.8.0+35, `feature/data-safety`, merged and in production); device pass to do.** Dated backups, snapshots + Undo, safe mode, archive and merge, coach prefs in backups | 5 milestones, high | v16 |
| 3 | [History management](03-history-management.md) | **Built (1.9.0+36, `feature/history` on top of `feature/data-safety`, merged and in production); device pass to do.** Edit/delete past workouts with Undo, derived names, log a past workout, search | 4 milestones, medium | none |
| 4 | [Templates and programs](04-templates-and-programs.md) | **Done and merged into `main` (1.7.0+32); emulator pass, phone pass to do** | 5 milestones, medium–high | v15 |
| 5 | [Bodyweight and assisted lifts](05-bodyweight-lifts.md) | **Built (1.10.0+37, `feature/bodyweight` on top of `feature/history`, merged and in production); device pass to do.** Load type per exercise, the coach on effective load, charts/records/volume/exports | 4 milestones, high–xhigh | v17 |
| 6 | [Pro unlock and the first production release](06-pro-and-release.md) | **Superseded: nothing goes behind Pro (2026-12-14); `feature/pro-unlock` archived as a bundle (2026-12-15); release work is roadmap P1.** 1.0.0+8 is still only on internal/closed testing | 6 milestones, high | none |
| 7 | [Code health](07-code-health.md) | **Done and merged into `main` (1.7.2+34)**: analyze at 0 with fatal infos, CI coach guard, docs, LF, screens split, plugin watch, perf checked on the phone | 5 milestones, low–medium | none |
| 8 | [Whole-app audit, 2026-12-15](08-audit-2026-12.md) | **A1–A17 fixed (1.10.2+39, `fix/audit` on top of `fix/polish`, merged and in production); device pass to do.** I1–I5 (improvements) not started | 6 fix milestones, low–medium | none |
| 10 | [Second whole-app audit, 2026-12-29](10-audit-2026-12-29.md) | **Done and merged, 1.27.0+67.** Bugs and performance; device pass on the spare Redmi, the owner's phone to do | done | none |
| 11 | [Body and habits, expanded](11-body-and-habits-expansion.md) | **H1–H7 built and checked on the spare Redmi (1.35.1+76, `feature/body-habits`, merged and in production); H8 parked by the owner.** Checked first: section 0 lists what was wrong in it. H8 (Health Connect) waits for the owner | 8 milestones, medium–high | v19 |
| 12 | [Third whole-app audit, 2026-12-30](12-audit-2026-12-30.md) | **W1 to W3 done, merged and in production, 1.39.0+80.** W4 (features) and W5 (coach rules, schema) became plan 13 | 5 waves | none (v20 only for F21, F22) |
| 13 | [Every feature of the third audit, F1 to F22](13-features-2026-12-31.md) | **Releases A to E on `main` and in production on Play (1.44.0+89) since 1 Jan 2027; release G (1.45.1+92) too, since the same day: finished** ([review](13-review-2026-12-31.md)). Six releases, A to E and G; section 2 lists what was wrong in plan 12's text | 31 milestones, low–high | v20 (release G only) |
| 14 | [Features the lifter can shape](14-customisation.md) | **M1 and M2 on `main`; M3, the rest timer, built (1.49.0+97, `p14/m3-rest-timer`, not merged).** Settings for the newer features, each with the kind that fits: choices, numbers, order, not only on and off | 9 milestones in 3 releases, small–high | none (v22 only for M9) |
| 15 | [A set that completes the one before it](15-joined-sets.md) | **Done, on `main` since 2 Jan 2027 (1.48.0+96).** A failed set finished with less weight counts as one set | 1 milestone, high | **v21** |
| — | [Roadmap, 2026-12-15](../roadmap-2026-12.md) | **Plan of record from now on.** Four phases (trust and release, data integrity, coach evaluation, daily tracking), 34 milestones, current-state assessment | 4 phases | none planned (v18 only if P3-M8) |

## Recommended order
**Superseded on 2026-12-15 by [`docs/roadmap-2026-12.md`](../roadmap-2026-12.md)**, the four-phase plan of record. The order below is kept as history.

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
- Schema numbers: plan 4 went first and took **v15**, plan 2 took **v16** (`archivedAt`). Plan 5 took **v17** (`loadType`); v18 was plan 9, v19 plan 11, v20 plan 13 (G1), v21 plan 15; the next change is v22.
