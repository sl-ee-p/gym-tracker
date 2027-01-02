# Device checks

One reusable checklist for the real phone. Run the **smoke set** on every build that goes on the phone. Run only the **groups the diff touches** for a milestone, and **every group** for a release (`quality-bar.md`).

Setup: the owner turns on Developer options → Wireless debugging → Pair device and gives the ip:port and the code (the IP moves; `nmap -p 30000-49999 <ip>` finds the port). Use the owner's newest backup, kept in `~/scratch/`, never in the repo. Helpers (`ui.py`, `shot.sh`, `find.sh`) are in `~/scratch/plan7/dev/`; point them at the phone's port. Emulators only for API levels the phone can't cover (24, 28/29, 31–33).

Each item is tagged with the code area it protects. **IT** = check in Italian too. Items marked *(pending)* have never run on the real phone; they come from plans 1–8 and must run once before the P1 release.

## Run log

### 16 Dec 2026: P1-M7 on the a16 emulator (Android 16), by the owner's choice

The real phone was not used (adb "unauthorized"), so this pass does not replace one on the phone. Evidence: `~/scratch/p1-m7/` (`shots/`, `counts-*.txt`, `NOTES.md`). Builds: `main` a7bf289, then the fixes on `fix/p1-m7-device-pass`.

| Area | Result |
|---|---|
| Upgrade 1.2.1+18 (c79b4b8, schema v10, built with Flutter 3.50.3) → 1.11.0+42 in place, the owner's 9 Dec backup + a workout, a rating and a rest | **Pass.** v10 → v17, every count identical (87 workouts, 1452 sets, 30 ratings), integrity ok, the open workout survived, pre-upgrade snapshot taken, About shows the commit |
| Finish with a rest running; Cancel with a rest running | **Pass.** No "Rest done", no alarm, no ongoing notification |
| `am kill` mid-rest, relaunch, Finish | **Pass.** Workout and its 7 template exercises back; ongoing notification cleared at start; the alarm kept while the workout is open (by design), cancelled by Finish |
| Force-stop mid-rest, relaunch | **Pass.** Workout back (the OS drops the alarm itself) |
| Notifications denied; exact alarms denied | **Pass.** The rest runs in the app; the alarm falls back to inexact (1 h window). Each launch's first rest re-opens the "Alarms & reminders" page while denied (Low) |
| Weekly reminder 2–3 min ahead, screen off | **Partial.** Fired once (09:37); the first try (09:29) posted nothing and could not be reproduced. Recheck on the phone |
| Dated backup on Finish; Restore + Undo; Clear + Undo | **Pass** (counts back exactly). The coach-block part was not checked |
| Archive, Archived filter, Unarchive; Merge | **Pass** after two fixes (Undo SnackBar stayed up; "All" didn't leave Archived) |
| Backfill (10 Dec, 18:00) | **Pass.** Asks the duration; workout and set dated 10 Dec |
| Pull-ups as bodyweight; assisted Dips; Low Row both sides | **Pass** after a fix (set rows showed "25 kg"). Coach gap: after a break, a bodyweight lift says "start 5% lighter" but targets one more rep (Low) |
| History and Details volume with an assisted lift | **Pass** (no kg total) |
| Italian at 360 dp, every tab and Progress sub-tab | **Pass** after a fix (History cards overflowed 21 px). Open: the nav label "Allenamento" breaks onto two lines; the chart's date labels collide (Low) |
| Dark theme on Coach, History, Details; lbs | **Pass.** Coach targets after a kg → lb switch are unrounded conversions ("230,46 lbs") (Low) |
| API 28 emulator: Restore | **Fail (High).** "Could not save a copy… Permission denied" on Download/PlateLog, also with WRITE_EXTERNAL_STORAGE granted by adb; so backups, exports and restores fail on Android 7–9. Closed by minSdk 29 (1.12.0+44, owner's call) |
| API 24, API 31–33, the PDF, the home-screen widget, the coach-block and template items | Not run |

## Smoke set (about 15 minutes)

1. Install over the previous build without force-stopping: data, language and an open workout survive.
2. Home: ring, heatmap, Customise home order. *(home)*
3. Start a workout from a template, log 2 sets, let the rest timer finish with the screen locked: one notification, Pause works. *(workout, rest timer)*
4. Coach tab: next workout, lift board, a row → Exercise details. **IT** *(coach)*
5. Finish the workout: no "Rest done" afterwards; History shows it with the derived name. *(lifecycle, history)*
6. Export a backup; the dated copy appears in Files → Download/PlateLog/auto. *(backups)*
7. Switch the language EN ↔ IT; scroll every tab for overflow. *(l10n)*

## Lifecycle

- Finish with a rest running: no "Rest done" afterwards. *(workout_provider, rest timer; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*
- Finish an empty workout: Discard / Keep Workout. *(workout_screen; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*
- Cancel and Discard stop the timer and the OS alarms. *(rest timer)*
- Kill the process mid-workout, reopen: the workout, its template members and groups come back. *(workout_provider)*
- Start a rest, background the app, `adb shell am kill com.slp.platelog` (not force-stop, which drops the alarm itself), relaunch: the same countdown goes on, with no stale ongoing notification. Then Finish: no "Rest done" afterwards. Also with a paused rest, with one that ends while the app is dead ("Rest done", no second sound), and with a kill on screen. *(rest_timer_store, startup; done on the spare Redmi, IT light and EN dark, 30 Dec 2026)*
- Restore, Clear and Undo with a rest running stop it. *(rest timer, data_reload; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*
- Safe mode (debug build with a failing upgrade): Export saves the `.db`, and its `-wal`/`-shm` if any, to Downloads. *(safe_mode_screen; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, with a database that can’t be upgraded: every set is in the exported file)*
- Backfill a workout from last week; its coach row; no set stamped in the future. *(backfill; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.0, EN; the sets keep the past date)*
- Readiness check-in: switch it on, a bad-sleep day lowers the plan one step, the Why sheet, then cancel. **IT** *(coach/readiness; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT)*

## Timer and notifications

- Rest notification and its buttons. **IT** *(notifications; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT)*
- A weekly reminder set 2 minutes ahead fires with the phone locked. *(reminders; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1: all three, within the alarm’s window (2.5 minutes late))*
- Notification sound switch: silent channels stay silent. *(notifications)*
- New install without "Alarms & reminders": the first rest asks once, while the rest runs. "Open settings" goes to Android's page; back in the app, nothing asks again, also after a relaunch. **IT** *(exact_alarm_prompt)*

## Data actions

- Restore then Undo; Clear all then Undo (the Coach tab loses the block; Undo brings it back and names the workouts it drops). *(backups, snapshots; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*
- Archive then unarchive an exercise; a category with an archived exercise; a template with an archived exercise starts without it. *(archive; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1; a category with an archived exercise only in tests)*
- Merge two exercises, on a copy of the owner's data. *(merge; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*
- Merge a bodyweight exercise into an external one: the confirmation warns about the load types. **IT** *(merge; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT)*
- Add an exercise named like an archived one (from Exercises and from a workout's picker): the Unarchive offer brings it back, Cancel leaves the field message. **IT** *(exercise form, picker; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT, from Exercises; the message under the name was cut off, fixed in 1.45.2; from the picker of a workout only in tests)*
- Repeat a workout that had a superset and came from a template: the group and the planned set counts come back; the Coach tab's rotation moves on after it. *(repeat; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*
- Dated backups across two real days in the Files app; the shrink warning. *(backups; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1: the warning, and the larger copy kept; two real days pending)*
- Restore a cut file and one without its sets (made from an export): both are refused, the second naming the sets. A file with one value edited: the restore dialog warns. A fresh export restores with no warning. **IT** *(backup_inspector, restore dialog; done 23 Dec 2026 in EN, P2-M5)*
- Back up now, a finished workout and a JSON export: each time Settings → Backups shows "Last verified backup" with the right time and counts, with no noticeable wait. Then a restore: its safety copy passes. **IT** *(backup_verification, MediaStore read-back; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT)*
- Settings → Backups → Test restore: it says the copy can be restored and shows the time, and the workouts are as before. Then a real restore with the full history: note how long it takes, since it now loads the data twice. **IT** *(trial_restore; done 23 Dec 2026 in IT, 86 workouts restored in under 10 s, P2-M7)*
- Restore a large backup and run `adb shell am kill com.slp.platelog` (or `kill -9` of its PID through `run-as` while it is in front) before it ends, then relaunch: the restore is complete, Undo is offered, and Undo brings the old data back. *(data_journal, resumeInterrupted; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1: killed at seven moments, 0.6 to 3.5 s into a restore of 1,300 workouts, each time all old or all new)*
- Merge two exercises, then Undo from Settings → Backups; the same with a coach reset. The card names each. **IT** *(undo card; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT)*
- With the phone's storage nearly full, a restore stops and says how many MB it needs (the StatFs channel answers). **IT** *(device_storage, MainActivity; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT)*
- Settings → About → System health: every value is right, none "Unknown"; delete a dated copy in Files and it is counted as gone; turn notifications off and come back, and the row changes; Check; Copy diagnostics pastes the text shown. **IT** *(system_health, MediaStore lookup; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT; the paste in another app pending)*
- Reinstall, then check that the dated-backup index points at the right file. *(MediaStore; done on the spare Redmi, 30 Dec 2026, with the reinstall of the second audit)*
- Delete + Undo a workout (the N2 leftover test workout on the debug phone); a date change that moves a record; change the date close to now. *(history; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1; a date close to now only in tests)*
- History search by exercise and by an Italian muscle name; derived names. **IT** *(history; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT)*

- Clear all data, then Exercises: every default exercise is under its category, and the category chips filter. Undo. *(database_helper; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*
- With a workout open and an exercise added but no set logged, delete an old workout from History: the exercise is still in the workout. *(workout_provider; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*

## Upgrade

- Install over the oldest schema still on a phone (the owner's is v10) with real data: every migration runs, data and settings survive, a snapshot is taken. *(database_helper migrations, safety net)*
- Do not force-stop before the upgrade: a stopped app misses MY_PACKAGE_REPLACED (reminders re-registered). *(boot/upgrade receivers)*

## Performance

- Once per phase: `integration_test/perf_test.dart` in profile mode (its header has the command). It **replaces the app's data**, so back up first. Frames build and raster under 16 ms. *(performance; pending for phase 2, P2-M10)*
- With the full history: History filtered by an exercise opens with no noticeable wait. *(history; pending, P2-M10)*

## Calculations

- Mark Pull-ups as bodyweight, rewrite 0.1 → 0; the lift board row, a session target, a mid-workout next set, the charts; an assisted dip created by hand. *(body_load, coach; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT; an assisted dip made in the database, not by hand)*
- History, Details and the PDF volume with an assisted lift. *(analytics volume; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1; the PDF only in tests)*
- An lb exercise and a plate-loaded exercise: the plate calculator from the set form. *(units; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1; pounds: see plan 13, release B)*
- The five both-sides lifts show ranges per side. *(repsBothSides)*

## Coach

- The Why sheet's confidence line, from the Coach card and from a workout; the signal bars on the lift board, light and dark, a long press names the level. **IT** *(coach/confidence; Why sheet in a workout and the bars done 23 Dec 2026, dark, IT; light and the long press pending, P3-M3)*
- Workout row on a plate-loaded lift: the plates per side match the plate sheet; "Warm-up sets" opens filled with the target, and goes once warm-ups are logged. The row fits with the chips on one phone width. **IT** *(coach_suggestion_row; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT)*
- Exercise details → Coach: the change says the time it covers; a bodyweight lift's last top set reads "BW + 10 kg". **IT** *(coach_card; pending, 1.21.0)*
- Log a few sets in a row: the Coach tab and the row stay right after an edit and a delete, with no flicker. *(coach_provider; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*
- Weekly review: the card, Show all, Hide until next week. **IT** *(coach/weekly_review; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT: it hides the suggestion, the card stays)*
- Deload: a week running today (seed `coach_deload_weeks` via `run-as`) shows the strip, the "Coach · deload" target and End deload week; a week that ended yesterday shows "Deload week done". *(coach/deload_week; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT; the week that ended is told by each lift in its "Why?")*
- Goals and blocks: a block's deload week reached (prefs edit). *(coach goals; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*
- Templates: save Push and Legs from history, set counts, rotation on, the Coach tab picks the next day, "Set 3 of 3 → Planned sets done", edit a template, the "Add … to Push" nudge, a superset saved as a template. *(templates; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1; the nudge and a superset saved as a template only in tests)*
- Deload weeks on the charts (seed `coach_deload_weeks` via `run-as` with a past week that has workouts): hollow dots on the trend and the strength chart, rings on the heatmap, the notes on week over week, balance and rep ranges; light and dark. Touch a hollow dot: one tooltip, and it says "Deload week". **IT** *(analytics, progress charts, heatmap; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, light; dark and IT on 23 Dec 2026)*
- Open Progress → Analytics straight after a cold start with the full history: it now waits for the coach's deload weeks, with no noticeable delay. *(analytics_tab; done 23 Dec 2026, P3-M5)*
- The same lift first, then after three sets for the same muscles: a step lighter with its reason in the row and in the Why sheet; it follows a deleted set and stays put once the lift has started. The next-workout card's note about the order. **IT** *(workout_context; done 23 Dec 2026, P3-M6, except light theme)*

## Set entry

- The last session above the fields: the next set's match stands out and moves on after a set; a tap shows three sessions; a both-sides lift says so; with the coach off too. **IT** *(last_session_line; done on the spare Redmi, IT dark and EN light, 30 Dec 2026, 1.28.0; an assisted lift, pounds, a superset and a past workout only in tests)*
- Log a set with "Same as last", − and + and a note, without typing a number: the step is the lift's own, the note closes after the set, and the target, the fields and the rating fit on one screen. **IT** *(set_input_form, value_stepper; done on the spare Redmi, IT light and EN dark, 30 Dec 2026; pounds, an assisted lift, a bar and TalkBack pending)*
- On the Workout tab and on the page opened from Home: with the keyboard open nothing covers the weight field; after a set, Add Set is clear of the Rest Timer button. *(workout_screen, set_input_form; tab done on the spare Redmi, 30 Dec 2026)*
- Undo a set: from the message and from the row's menu; with a rest it started (the timer, its alarm and notification go), with one already running (it goes on), from the superset's next exercise (the form goes back), after a rating (asked again). After a restart the menu has only Edit and Delete. **IT** *(workout_provider, set_input_form; done on the spare Redmi, IT light and EN dark, 30 Dec 2026, 1.36.0; a past workout only in tests)*

## Body screen

- Home → Body: the figure appears in under a second and turns with the finger without stutter; it breathes, then rests. Measure frames in a profile build, with a few muscles worked. *(body_figure, body_scene; done on the spare Redmi (OpenGL), 28 Dec 2026: 117 fps in a debug build, no frames at rest; the owner's phone pending, plan 9)*
- Log a set, come back: its muscle turns red and the figure turns to it. Tap a muscle: its sheet opens. 7 and 30 days; Front, Side, Back. **IT** *(done on the spare Redmi (OpenGL), 28 Dec 2026)*
- The figure's edges and texture are clean on Vulkan (the owner's phone) and OpenGL (the spare Redmi), in light and dark. *(OpenGL done 29 Dec 2026 on the reworked figure, man and woman; Vulkan pending, plan 9)*
- Shape: change a girth, and the figure and its label follow; "In 12 weeks"; man and woman. **IT** *(done on the spare Redmi (OpenGL), 28 Dec 2026)*
- Photos: one from the camera and one from the gallery, upright and not mirrored; drag the points with the loupe; take the girths over; before and after; delete. Kill the app behind the camera: the photo still arrives, as the view it was taken for. **IT** *(image_picker; done on the spare Redmi (OpenGL), 28 Dec 2026, with a gradient for a photo; a real person from the gallery on 1 Jan 2027, from the camera pending)*
- Turning the figure right after logging a food is as smooth as before it; `integration_test/body_perf_test.dart` counts the frames. *(body_figure, frame_hints; done on the owner's phone (Vulkan, Helio G99), 29 Dec 2026: 119 frames a second, 0 to 3 gaps in 3 s of dragging, at half the work per frame; the build before had 2 to 7)*
- The macro square: the plus opens the foods, search finds a plural ("uova"), the plus on a row logs its amount, a tap asks how much; the keyboard doesn't come back over "Done". A food of one's own, only numbers, a day before. Delete and Undo. Own targets show on the Plan tab too. **IT** *(macros_screen, food_screen; done on the spare Redmi, 29 Dec 2026)*
- A JSON export holds habits and food but no photo; the CSV holds none of them. *(done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*

## Body and habits, expanded (plan 11)

All done on the spare Redmi (OpenGL), 30 Dec 2026, IT light and EN dark, on a separate copy of the app with made-up data; what wasn't is marked.

- Upgrade v18 → v19 over a used app: every row the same, a copy made before it. *(schema v19; done over the spare Redmi's own data, checked in the database)*
- Home → Body card: a habit's drawing opens the habit, the ring opens the food. A day before filled in from the sheet and from the Habits card; a new habit of one's own; what the score is made of. **IT** *(habit_sheet, habits_card, habit_editor)*
- The evening reminder: the time is set and Android has the alarm. **IT** *(reminder_setting; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT)*
- Macros: meals, a saved meal, the day before copied, fibre, the day's targets; "What you use, by your logs" and its target used. **IT** *(macros_screen, energy_card)*
- Progress: the weight's trend and pace, girths over time, five weeks of sets, habits, sleep and protein, habits over the weeks, patterns. Shape: the notes on weight and fat, 12 weeks. **IT** *(progress_panel, habit_trends_card, patterns_card, weight_note)*
- The recovery view: only what is still recovering is red, and a muscle's sheet says the same. **IT** *(body_state, muscle_sheet)*
- The coach's check-in comes filled in from the day's habits. **IT** *(readiness check-in)*
- Photos: any two dates; in the editor the level lines and the photo before, in the corner. **IT** *(photos_panel, photo_editor_screen; with renders of the figure, and a real person on 1 Jan 2027)*
- Export: habits and food as CSV, the PDF with body and habits ticked. **IT** *(body_report)*
- The figure still turns at 118 to 120 frames a second in a profile build. *(`integration_test/body_perf_test.dart`, two runs)*
- TalkBack on the new cards; the owner's phone (Vulkan). *(pending)*

## Second audit (plan 10)

- Home greets by name; the recent workouts, the heatmap and the Body card are right after scrolling. **IT** *(home_screen; done on the spare Redmi, 29 Dec 2026)*
- Progress → History has one app bar; a search narrows the list, the cross clears it. **IT** *(workout_history_screen; done on the spare Redmi, 29 Dec 2026)*
- The picker finds "curl" with the keyboard up. A rest runs on through the tabs with notifications refused, and ends in the pulsing "Rest done" pill, which a tap puts away. **IT** *(exercise_picker_sheet, workout_header_clock; done on the spare Redmi, 29 Dec 2026)*
- Coach tab: every card fills in. **IT** *(coach_today; done on the spare Redmi, 29 Dec 2026)*
- Body: a glass of water added and taken away, 30 days, Shape; Back goes to the first tab, then Home. **IT** *(done on the spare Redmi, 29 Dec 2026)*
- The PDF report in the app's language, and "Back up now". **IT** *(pdf_report_service, backups; done on the spare Redmi, 29 Dec 2026)*
- Light theme and English: every tab, Body, Settings. *(done on the spare Redmi, 29 Dec 2026)*
- A double tap on "Start workout" makes one workout, with the template's exercises; a set logged and the workout finished. *(start_workout; done on the spare Redmi, 29 Dec 2026)*
- Merge two exercises: sets moved, records worked out again; Undo puts both back. Restore a daily copy, then Undo: the data and the theme follow. *(exercise merge, backups; done on the spare Redmi, 29 Dec 2026, checked in the database)*
- A HEIC photo, a new day in the background. *(the photo done on 1 Jan 2027; the new day pending)*
- Uninstall, install again, restore, back up twice: the second backup writes over the first, no new "(n)" file in Download/PlateLog or its `auto`. *(backup_service; done on the spare Redmi, 30 Dec 2026)*
- Habits more than 35 days back: the day loads once, then the app is idle (`/proc/<pid>/stat`). The figure breathes for 40 s after a touch, so wait that long. *(body_provider; done on the spare Redmi, 30 Dec 2026)*
- Water in ml: change the glass and the goal, save, open again: the same numbers. Hide calories with a wrong kcal typed: it saves. *(habit_editor, food_sheets; done on the spare Redmi, 30 Dec 2026)*

## Plan 13, release A

On the spare Redmi (OpenGL), 31 Dec 2026, on a separate copy with a real history, unless marked.

- A workout from a template, one exercise removed and one added without a set, then `am kill` in the background: the same list, in the same order. *(active_outline_store; done, IT)*
- Merge an exercise of that workout that is also a pinned key lift, then Undo in Backups: list and pin move, and both come back. *(backup_service; done, IT, checked in the preferences)*
- A past workout: the superset drawn as one; delete a set, Undo: the tables are the same as before. Add a duration shorter than the sets: it warns and saves. **IT** *(workout_detail_screen; done in IT, checked in the database; EN on 1 Jan 2027, in a release build)*
- The exercise form: chips, the figure in sight, Main, a tap on a lit muscle turns it off. **IT** *(exercise_form_screen; done in EN, dark, and IT, light)*
- Key lifts: 3 and 6 months, 12 greyed out with its date, pin two, back to automatic, a tap opens the exercise. **IT** *(key_lifts_card; done, IT light and EN dark)*
- Swap an exercise that has no sets: similar muscles first, Undo brings the old one back, the template's set count stays. Once it has a set, the menu says why not. **IT** *(workout_screen, exercise_picker_sheet; done, IT; the running workout in EN, dark)*
- Reorder in a template: the last lift dragged to the top while the page scrolls, then saved; the set counts and the superset follow. **IT** *(template_editor_screen; done, IT and EN, checked in the database)*
- Reorder in a workout: inside a superset, and the superset as a whole; then `am kill`: the same order, the swap and the superset. **IT** *(reorder_exercises_sheet; done, IT light and EN dark)*
- A set of last time tapped: weight and reps in the fields, nothing logged. "Last time: 95 kg" before the first set. *(last_session_line, set_input_form; done, IT light and EN dark, in kg and lbs)*
- Round a superset with "Next", from the message and from the form: the form it opens is in sight each time, in one movement. After the last exercise the message offers the rest. *(workout_screen, set_input_form; done, IT light and EN dark)*
- Warm-ups with one unticked: only the others are logged. **IT** *(warmup_sheet; done, IT)*
- 1000 kg typed for 100: "Is that right?", then "Correct it": the fields as they were, nothing logged. **IT** *(odd_set_dialog; done, IT)*
- Log a set, change tab, "Start rest" in the message: the rest runs and the message says so. **IT** *(workout_screen; done, IT)*
- `am kill` in a workout logged after the fact: the exercise without a set is still there, the sets keep the past date. A key lift with the "big jump" line: grey, no better or worse. *(done on 1 Jan 2027, EN dark, in a release build)*

## Plan 13, release B

On the spare Redmi, 31 Dec 2026, on a separate copy with a real history, unless marked.

- Coach tab, the next workout: a row opens its "Why?" with the lift's name, the confidence and what the coach learned from earlier sets. **IT** *(next_workout_card, coach_why_sheet; done, EN dark and IT light)*
- The same history in pounds: every target can be loaded. *(load_grid; done, EN)*
- The confidence mark on the coach card of an exercise in Italian (Scarico, In stallo, Stabile) and in the lift list next to "Scarico consigliato", the long one; "Log weight" on a bodyweight lift without a body weight: it opens the weight screen, and the plan is there on the way back. **IT** *(coach_card; done)*
- A planned deload week on made-up data with pull-ups: same weight, fewer reps; after the week it goes on from where it was. **IT** *(progression_engine; done, and it found the push-ups asked for as many reps as last time)*
- The next workout while it loads: the rows don't jump. *(next_workout_card; done, frame by frame)*

## Plan 13, release C

On the spare Redmi, 31 Dec 2026, on a separate copy with made-up food and habits, IT (light, kg) and EN (dark, lbs), unless marked.

- Edit a saved meal: an amount, a food dragged by its handle, one added, Save, Undo. **IT** *(meal_edit_screen; done in IT)*
- The energy over time, with a gap of weeks not logged. *(energy_card; done)*
- The line about weight and waist gives the same weight as the comparison of two photos of those dates. *(girths_card; done, and it found that it didn't)*
- The meals with enough protein; sleep and steps on training and rest days. *(macros_screen, habit_trends_card; done in IT)*
- Opposite muscles: a tap goes up to the figure, turned to the one with fewer. *(balance_card; done)*
- The photo before: in the corner, over this one with head and feet in place, away; it hides while a point is dragged and follows the head. *(photo_editor_screen; done with drawings, and on 1 Jan 2027 with photos of people: one turned by EXIF, a HEIC, one of 68 megapixels)*

## Plan 13, release D

On the spare Redmi, 31 Dec 2026, on a separate copy with a damaged history, IT (light, kg) and EN (dark, lbs), unless marked.

- Records from Home and Analytics: by month, a long name keeps its weight and reps, on a second line if needed. *(records_screen; done, and it found that it didn't)*
- System health → Check on a damaged database, Clean up, then Undo in Backups: every table has as many rows as before. *(leftover_repair; done in IT, up to the dialog in EN)*
- A dated copy deleted outside the app: "The file is gone", Remove from the list. Not with `rm` over adb as root: Android's own index doesn't notice. *(backups_screen; done in IT)*
- Export → Everything (.zip), then restore from it over other data. *(zip_export; done in IT)*
- Share to a mail and a files app. *(file_share; the sheet lists Gmail and Drive on the a11 emulator. On 1 Jan 2027 a shared archive arrived byte for byte in a small test app on the spare Redmi, which has no mail or files app that takes one; a real one pending)*
- The PDF by period, with body and habits. Five years (1,300 workouts, 2.1 MB) in under 10 s on a profile build. *(pdf_report_service; done: 7.5 s, a year 1.6 s, 90 days 0.7 s)*

## Plan 13, release E

On the spare Redmi, 1 Jan 2027, on a separate copy with made-up data, IT (light) and EN (dark), unless marked.

- A long press on the app's icon: four shortcuts in the app's language, each to its page; with the app running, closed, and over an open page. *(app_links; done)*
- After a shortcut: Back to Home, the process killed, opened again from the recent apps and from the icon. Home both times, not the shortcut's page. *(MainActivity; done)*
- Both widgets placed from Settings → About, theme on "System": the phone's dark mode switched with the app killed turns them at once. A tap opens Training consistency and Body, also with the app killed. *(PictureWidgetProvider; done in IT)*
- The habits widget after five quick taps on a habit and Home straight away; the new date after midnight, once the app was opened. *(habits_widget_sync; done in IT)*
- A widget whose picture is cut short or gone: no "Problem loading widget", and right again once the app was opened. *(PictureWidgetProvider; done)*
- Encrypted backups: turn on, delete the readable copies, back up again; the file opened by `tool/sealed_file.py`; after a reinstall a wrong passphrase, then the right one, and the restore. *(backup_encryption; done with five years of workouts)*
- An archive of 100 pictures (86 MB) made, and added after a reinstall: every file the same. Once more: none doubled. *(photo_archive; done with drawings; on 1 Jan 2027 with four real photos: a wrong passphrase, then the right one, every picture the same)*
- Android's own move to a new phone with encryption on: the backup must say that the key is missing. *(backup_encryption; pending, needs two phones)*

## Plan 13, release G

On the spare Redmi, 1 Jan 2027, on a separate copy with made-up data, IT (light, kg) and EN (dark, lbs), unless marked.

- Exercise form → Your targets: a rest, a rep range and (with effort tracked) an RPE, saved, shown again, taken back; half a range says what is missing. *(exercise_form_screen; done in IT)*
- The timer's sheet after a set: "Keep … for …", the line that replaces it, and another exercise's sheet afterwards. *(own_rest, workout_undo_set; done in IT, the other exercise's sheet in the tests only)*
- A range above and one below the usual reps: the target, "Why?" and the coach card. *(own_range; done)*
- A linear block: planned on the Coach tab, its weeks in words, the card, a main lift and another one, "Why?", the first two sets in a workout; ended early and planned again. *(linear_block, training_block_card; done, the heavy week with its dates moved by hand)*
- The update from 1.44.0 (v19 to v20) with a workout open. *(database_migration; done on 1 Jan 2027 on the a11 emulator with the release bundle, an open workout and a rest running, and on the spare Redmi with release builds of a separate copy, an open workout and a body photo)*

## Plan 14: settings of features

- Workout screen's ⋮ → Customise this screen, and Settings → Workout → Workout screen: the same page. **IT**: no title or choice cut off, also with Reset showing. *(Redmi, 2 Jan 2027)*
- Weight step 1.25 kg, reps step 2: the buttons say so and count so; Automatic brings the learned step back; pounds have steps of their own. *(Redmi, 2 Jan 2027)*
- Rest Timer and superset button off: both are in ⋮, and work. *(Redmi, 2 Jan 2027)*
- The settings survive a kill, and Reset brings today's screen back. *(Redmi, 2 Jan 2027)*
- The card Coach: with details, weight and reps only, off; the coach's row, the question after a set and the page follow. **IT** and EN, dark. *(Redmi, 2 Jan 2027)*
- Rest timer, from Settings and from the sheet: start by itself after a set, over a rest still running; preset times out and in; − and + of 5 and 15 s. **IT** and EN, dark. *(Redmi, 2 Jan 2027)*
- In the background: the notification's "-5s" moves the end by 5 seconds; the end comes on the channel without vibration, and on the one without either; no countdown when it is off. *(Redmi, 2 Jan 2027; seen in the system's records, not heard: Do Not Disturb was on)*
- A backup carries them to another phone. *(pending: tests only)*

## Plan 15: a set that completes the one before it

- A failed set, then "Completes last set" with less weight: one set in the header, the card and on the Body screen; the row says what it completes and the reps in all. **IT** and EN, dark, lbs. *(Redmi, 2 Jan 2027)*
- Edit shows it; the next workout shows the two as one under "Last time". *(Redmi, 2 Jan 2027)*
- A database from v19 upgraded to v21: every set as it was. *(Redmi, 2 Jan 2027)*
- The PDF with such a set; TalkBack. *(pending)*

## TalkBack (plan 13)

On the spare Redmi, 1 Jan 2027, IT, in a release build. It has no TalkBack: Google's own was built from source (github.com/google/talkback), with a small speech engine that writes what it is told to say to the log. Every screen gone through by swiping on from item to item.

- Home, the workout (coach row, last time's sets, the fields, steps, the rating, the superset, its menus), the timer's sheet, the exercise list and form with "Your targets". *(done; fixed: a superset's first exercise was skipped, "Space" read between the fields, the message after a set was gone before its Undo could be reached)*
- Coach: the next workout, the week, the lifts with their confidence, the block planner. Progress: Analytics with the key lifts. *(done; fixed: nameless bars that repeat the words beside them, "90g" read as grams)*
- Body: Today, Photos, the photo editor. *(done; fixed: the left and right point of a pair had the same name, three numbers were read before their three names, "7 g" read as grams)*
- Macros, the template editor, Backups, reordering (each row moves with TalkBack's actions, without dragging), Settings, Records. *(done; fixed: in Settings all the names of a card were read before all its buttons, two of them only "System"; the weekly goal said "50%"; in Records the month ran into its first record)*
- Not gone through: the food search and its sheets, the habits editor, a saved meal, the encryption dialogs, English. *(pending)*

## L10n and themes

- Italian sweep: every tab and Progress sub-tab, the PDF, the home-screen widget **placed on a real home screen**. *(l10n, widget; the widget done on the spare Redmi, 30 Dec 2026; the rest pending, plan 1 / N7)*
- The Progress chip "Tutto" fits on a 360 dp phone. *(l10n; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*
- Progress charts and body weight in Italian: decimals with a comma, axis labels that don't collide. **IT** *(charts; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1; the last date ran over the card, fixed in 1.45.2)*
- Dark theme on the Coach tab and the template screens; light theme on one workout. *(theme; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1)*

## Permissions

- Notifications permission prompt on a fresh install; denying it doesn't break the rest timer screen. *(notifications)*
- Release build only: no INTERNET in the merged manifest (`release_check.sh`, P1-M6). *(privacy)*
- Settings → About shows `<ver>+<code> · <commit>` for a build from `tool/build_release.sh` (or one built with `--dart-define=GIT_SHA=...`) and `· dev` for any other build; it fits on one line in IT. *(about_section; done on the spare Redmi, 1 Jan 2027, a release build of 1.45.1, IT)*

## Old Android (emulator)

- API 30, the oldest supported: install, a workout, a backup, a restore, Undo. *(minSdk; done 23 Dec 2026 on the a11 emulator, 1.25.0+61, except a workout)*
