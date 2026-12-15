# Plan 6: Pro unlock and the first production release

> **Superseded (2026-12-15).** Nothing goes behind Pro (owner, 2026-12-14); `feature/pro-unlock` is archived as a bundle outside the repo. The release work moved to `docs/roadmap-2026-12.md` phase 1 (P1-M6 to P1-M9). Kept for the record.

**Goal:** bring the 2026-10-21 Pro unlock onto today's app (coach v2, Italian, Flutter 3.50), decide where the coach sits in the split, test a real purchase, and take PlateLog from internal/closed testing to production.

**Version:** 2.0.0 (the first public release). **Schema:** none (the entitlement lives in SharedPreferences).

## What happens today (checked 2026-12-13)
- **The branch:** `feature/pro-unlock` (10 commits, local only, never pushed) branches from `748b039`, the 1.0.0 era with schema v8. Its diff against main covers 26 files, +2,796/−682, including a 1,110-line churn in `home_screen.dart` (probably the format hook reflowing the file, not real changes).
- **Its contents:**
  - `ProFeature` (analytics, muscle map, PDF, CSV, home widget, custom colours, home layout, unlimited templates, full chart history);
  - `EntitlementProvider` + `BillingSource` (Play Billing), the paywall screen, `ProGate`, the soft prompt after the 10th workout;
  - the docs `MONETIZATION.md` and `PLAY_SETUP.md`.
- **Its strings are English literals.** The `ProFeature` titles are inside the enum. That breaks the N7 rule.
- **The coach**, the main reason to buy the app now, didn't exist when the split was decided. The memory note says: "once pro-unlock merges: add ProFeature.coach".
- **Play:** 1.0.0+8 is on internal/closed testing. AABs up to 1.2.1+18 were built and never uploaded beyond that. The Play listing (EN + IT texts, screenshots without the Coach tab) is in `~/platelog-store/`.
- **Release manifest rule:** no INTERNET (billing's datatransport is removed with `tools:node="remove"`, commit `188a0a1`). The privacy policy relies on it.

## Owner's decision (2026-12-14)
**Nothing goes behind Pro for now.** R1–R4 are on hold, and `feature/pro-unlock` stays unmerged. The first production release (R5–R6) can go ahead without billing, which also keeps the release manifest free of INTERNET with nothing to strip.

## R1: decide the split (owner's call, before any code)
**A proposal to put to the owner, with the default to take if they don't answer:**

| Area | Free | Pro |
|---|---|---|
| Logging, history, templates (3), backups, JSON export, timer, records | ✔ | |
| Coach v1: next session target on the workout screen, ratings | ✔ | |
| Coach v2: live `nextSet` row, Coach tab (Today hub, lift board, weekly review), deload weeks, readiness, goals and blocks | | ✔ |
| Everything already Pro in `pro_feature.dart` | | ✔ |

- **Why this line:** a free user still sees the coach working (the session target), which sells the upgrade, and nothing they log is locked.
- **The other choice:** the whole coach stays free, and Pro stays the October split. That is simpler, but leaves the biggest feature unpaid.
- **Price:** keep €2.99. Consider €3.99 because of the coach (the experiment `MONETIZATION.md` already mentions).
- **The Coach tab for free users:** it shows the Today hub's next-workout card, with targets, and a locked preview of the lift board and the review. Not a blank paywall.

## R2: port the branch onto main (high)
- **Don't rebase 10 commits through eight schema versions.** Create `feature/pro-v2` from main and port each original commit by hand, in order (`git show <sha>` as the reference). Reuse its tests. Push the old branch first as `archive/pro-unlock-2026-10` so it isn't only local.
- **Conflicts to expect:**
  - `home_screen.dart`, `settings_screen.dart`, `progress_screen.dart`, `templates_screen.dart`, `customize_home_screen.dart`, `muscle_map_screen.dart` and `main.dart`, all heavily changed since. Re-apply the gates where they now belong. Use python for the CRLF files and the files the format hook reflows (see the memory note).
  - `pubspec.yaml`: `in_app_purchase` and `shared_preferences`. Main already has `^2.5.6`, the same constraint.
  - Check that billing still builds on AGP 9.1.1 and Flutter 3.50.3.
- **Localise everything:** move the `ProFeature` titles and descriptions to ARB through an `enum_labels.dart` mapping, plus the paywall, the soft prompt and the gate texts in EN + IT. The Italian smoke test must also walk the paywall.
- **Tests:** the original 5 test files ported, plus the arb parity test.

## R3: gate the coach (high)
- Add `ProFeature.coachPlus`. Gate:
  - the `nextSet` row in `coach_suggestion_row.dart`, which falls back to the v1 session target;
  - the Coach tab's lift board, weekly review, deload planner, training block card and goal picker;
  - the readiness check-in switch.
- **Downgrade rule** (principle 4): a refund keeps the data (ratings, check-ins, goal) but hides the Pro views. A block or deload week that is running finishes silently, and the engine still applies a stored deload week, so the targets don't jump.
- **The engine stays ungated:** `analyze` and `nextSet` never read the entitlement. Only the UI does. The backtests don't move.
- **Tests:** a free user sees the v1 target and no live row, Pro sees both, and a refund mid-block shows no crash and no data change.

## R4: real-device purchase test (medium, the phone + Play Console)
- `docs/PLAY_SETUP.md` steps: create `platelog_pro` (needs an AAB with billing uploaded to internal testing first), license testers (the owner's account).
- **Build an AAB** (when the owner asks; standing rule) and upload it to internal testing. Install from the Play internal link on the phone.
- **Check:**
  - purchase with the test card (approved, then declined);
  - restore after reinstalling;
  - refund from the Play Console, then reopen: Pro is gone and the data is intact;
  - the purchase with airplane mode on after buying: the cached flag holds;
  - the Italian paywall;
  - the release manifest still has no INTERNET (`aapt dump permissions`).
- R8: an x86_64 release build on the a16 first, like `fix/r8-obfuscation`, to catch missing keep rules for billing.

## R5: store and policy (medium)
- **Screenshots:** a new set in EN + IT, with the Coach tab, the live row, the weekly review and the paywall. Reuse the `~/platelog-store/` crops (phone 1080×2160, 7" tablet 1080×1820) and the a16 AVD with the restored backup, Pro debug toggle on.
- **Listing texts:** add the coach and the Pro list, in EN + IT.
- **The privacy policy:** an Italian page (N8 left it for later), and a check that the "In-app purchase" section still matches.
- **Data safety form:** no data collected, no data shared. The purchase is handled by Google.
- **Content rating, target audience, the ads declaration (none):** check that they are still filled in.

## R6: production rollout (low, owner-driven)
- 2.0.0+N AAB → closed testing for 7 days (Play requires a 14-day closed test with 12 testers for new personal accounts. Check whether it applies to this account first).
- Then production at a 20% staged rollout, then 100%. Watch the Play pre-launch report and Android vitals (crashes, ANRs) in the console, since the app has no telemetry of its own.
- Tag `v2.0.0` and keep the AAB + mapping in `~/platelog-release/2.0.0/` and off-box.

## Open questions (defaults applied, the owner decides R1)
1. The split in R1. Default: coach v1 free, coach v2 Pro.
2. The price: €2.99 or €3.99. Default: €2.99, as decided in October.
3. Grandfather internal testers? Default: no special case. Testers are license testers and buy for free.
4. Does the 12-tester / 14-day closed-test rule apply? To be checked in the Play Console. It can add two weeks.
