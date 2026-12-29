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
| Weekly plan | Built from the lifter's own exercise library, saved as templates only when asked | Templates and the coach already run the training. Saving offers to move the weekly goal to the plan's days, or the last ones would show as rest days |
| Food | The protein square is a macro tracker: 232 common foods in the app, the lifter's own, plain numbers, daily targets (owner, 28 Dec: "a proper macro tracker", still four squares) | A single number didn't say what was eaten. Everything offline, so no barcodes |
| Under 18 | No calories or food, no body fat figure, no photos | As on the page |

## Milestones

| | What | Status |
|---|---|---|
| B1 | The figure: shape, fit, material, light, plate | rebuilt on 28 Dec from a real sculpt with a baked Blender material (`docs/BODY.md` § 1); second pass on 29 Dec: Gemini's plain skin, hands at rest and sports bra, with sharp worked muscles, a closed mouth and eyes, no belly dot; checked on the spare Redmi; the owner is happy with it (29 Dec) |
| B2 | Data: schema v18 (`daily_habits`, `foods`, `food_entries`, body and plan columns), backups, provider | checked on the spare Redmi 28 Dec |
| B3 | The Body screen and Home card: rotate, tap a muscle, periods, Today with habits and score | checked on the spare Redmi 28 Dec |
| B4 | Body tab: labels on the figure, now and in 12 weeks, the reading | checked on the spare Redmi 28 Dec |
| B5 | Plan: goal, days, equipment, priorities, the week, calories | checked on the spare Redmi 28 Dec |
| B6 | Photos: points, measurements, tilt, before and after | checked on the spare Redmi 28 Dec, camera and gallery too |
| B7 | Progress tab, device pass, docs, version 1.27.0 | tab, docs and the pass on the spare Redmi done; the privacy policy is live, 1.27.0+67 merged 29 Dec; the owner's phone (Vulkan) to do |
| B8 | The macro tracker: targets, foods, a day's list, the week (`docs/BODY.md` § 4) | checked on the spare Redmi 29 Dec, IT and EN, dark and light |
