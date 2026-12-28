# Plan 9: the 3D body, habits and body plan

The owner's old web page ("Forma"), rebuilt inside PlateLog with every function it had, on PlateLog's data and in PlateLog's style. Owner, 28 Dec 2026: "every single function", better looking than the page, the design is ours to choose. The page is the owner's own; its maths was checked first ([`../BODY.md`](../BODY.md)).

## Decisions

| Question | Decision | Why |
|---|---|---|
| Where it lives | A **Body** card on Home (can be hidden), opening a full screen with five tabs: Today, Body, Photos, Plan, Progress | The bottom bar is full |
| Look | A studio in the theme's accent; a matte anatomy figure in training clothes, sculpted and lit in Blender, on a rubber weight plate; worked muscles turn red, fibres and tendons included; light and dark; the light follows the time of day | The page's lake and glass are not PlateLog's language. The first figure was steel with glowing muscles: the owner didn't like it (28 Dec) |
| Drawing | Flutter's canvas only: no new 3D package, no web view | Offline, testable, and no native view (see `EnableHcpp` in `CLAUDE.md`) |
| Ticking off sets | The rows show the real workout's sets and open it | A set here needs a weight and reps; a bare tick would feed the coach made-up sets |
| How much a muscle worked | Working sets, each counted once for every muscle the exercise lists | The rule of Analytics and the weekly review |
| Measurements and weight | The ones PlateLog already keeps; new values are logged with today's date | One source of truth |
| Photos | In the app's private folder, never in a backup or export; the screen says so | They are the most private thing in the app |
| Weekly plan | Built from the lifter's own exercise library, saved as templates only when asked | Templates and the coach already run the training |
| Under 18 | No calories, no body fat figure, no photos | As on the page |

## Milestones

| | What | Status |
|---|---|---|
| B1 | The figure: shape, fit, material, light, plate | rebuilt on 28 Dec from a real sculpt with a baked Blender material (`docs/BODY.md` § 1); waiting for the owner's eye and a phone |
| B2 | Data: schema v18 (`daily_habits`, body and plan columns), backups, provider | built, not checked on a phone |
| B3 | The Body screen and Home card: rotate, tap a muscle, periods, Today with habits and score | built, not checked on a phone |
| B4 | Body tab: labels on the figure, now and in 12 weeks, the reading | built, not checked on a phone |
| B5 | Plan: goal, days, equipment, priorities, the week, calories | built, not checked on a phone |
| B6 | Photos: points, measurements, tilt, before and after | built, not checked on a phone (camera and gallery never opened) |
| B7 | Progress tab, device pass, docs, version 1.27.0 | tab and docs done; device pass, privacy policy and version to do |
